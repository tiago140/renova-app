import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:photo_manager/photo_manager.dart';

import '../dominio/galeria_camera.dart';
import 'backup_fotos.dart';
import 'banco.dart';
import 'cofre_fotos.dart';
import 'importador_galeria.dart';
import 'preferencias.dart';
import 'relatorio_erros.dart';
import 'retorno_camera.dart';
import 'telemetria.dart';

/// Saída para a câmera do celular, gravada no disco ANTES de abrir a câmera: se o celular fechar o Renova por
/// trás (Xiaomi), na próxima abertura as fotos ainda entram no item certo e saem da galeria.
class SaidaParaCamera {
  final DateTime em;
  final String vistoriaId;
  final String ambiente;
  final String itemId;
  final String item;

  const SaidaParaCamera(
      {required this.em, required this.vistoriaId, required this.ambiente, required this.itemId, required this.item});

  Map<String, Object?> paraMapa() =>
      {'em': em.toIso8601String(), 'vistoriaId': vistoriaId, 'ambiente': ambiente, 'itemId': itemId, 'item': item};

  static SaidaParaCamera? deTexto(String? t) {
    if (t == null || t.isEmpty) return null;
    try {
      final m = jsonDecode(t) as Map;
      final em = DateTime.tryParse('${m['em']}');
      if (em == null) return null;
      return SaidaParaCamera(
          em: em,
          vistoriaId: '${m['vistoriaId']}',
          ambiente: '${m['ambiente']}',
          itemId: '${m['itemId']}',
          item: '${m['item']}');
    } catch (_) {
      return null;
    }
  }
}

/// Fotos da câmera do celular fora da galeria, 100% (Tiago, 20/12/2026).
///
/// - A hora de saída fica no disco (não se perde se o celular fechar o app).
/// - Toda foto importada que ainda está na galeria é tentada de novo: ao abrir o app, ao voltar para ele e
///   depois de cada importação, até sair. Inclusive as de vistorias antigas.
/// - Só sai da galeria o que está no cofre do app com a impressão digital (SHA-256) conferida.
class GaleriaCamera {
  GaleriaCamera._();

  static const _chaveSaida = 'galeria.saida';
  static const _chaveUltima = 'galeria.ultima_importacao';

  static bool get _android => !kIsWeb && Platform.isAndroid;

  // ---------- Hora de saída ----------

  static Future<void> marcarSaida(SaidaParaCamera s) =>
      Preferencias.instancia.gravarAgora(_chaveSaida, jsonEncode(s.paraMapa()));

  static SaidaParaCamera? get saidaPendente => SaidaParaCamera.deTexto(Preferencias.instancia.lerTexto(_chaveSaida));

  /// Importação terminou (todas as passadas): esquece a saída e guarda a hora como "última importação".
  static Future<void> concluirSaida() async {
    await Preferencias.instancia.remover(_chaveSaida);
    await Preferencias.instancia.gravarAgora(_chaveUltima, DateTime.now().toIso8601String());
  }

  static DateTime? get ultimaImportacao => DateTime.tryParse(Preferencias.instancia.lerTexto(_chaveUltima) ?? '');

  /// Desde quando procurar (regra em [inicioDaJanela]).
  static DateTime janelaDe(SaidaParaCamera? s) =>
      inicioDaJanela(saida: s?.em, ultimaImportacao: ultimaImportacao, agora: DateTime.now());

  // ---------- Recuperação na abertura ----------

  static bool _iniciado = false;
  /// Ouvinte da volta ao app (fica vivo enquanto o app roda).
  static AppLifecycleListener? vigiaVolta;
  static DateTime? _ultimaVarredura;

  /// Chamado uma vez ao abrir o app: recupera a importação que ficou pela metade (app fechado pelo celular)
  /// e varre a galeria. Depois, varre de novo a cada volta ao app (no máximo uma vez por minuto).
  static void iniciar({required Banco banco, required CofreFotos cofre, void Function(String aviso)? avisar}) {
    if (!_android || _iniciado) return;
    _iniciado = true;
    Future<void>.delayed(const Duration(seconds: 4), () async {
      await recuperarPendente(banco: banco, cofre: cofre, avisar: avisar);
      await varrer(banco, podePedirConfirmacao: true);
    });
    vigiaVolta = AppLifecycleListener(onResume: () {
      if (voltandoDaLiberacao) {
        voltandoDaLiberacao = false;
        unawaited(varrer(banco, podePedirConfirmacao: true, voltaDaCamera: true));
        return;
      }
      final u = _ultimaVarredura;
      if (u != null && DateTime.now().difference(u) < const Duration(minutes: 1)) return;
      // A tela de fotos cuida da volta da câmera; aqui só o que sobrou.
      if (RetornoCamera.ativa || saidaPendente != null) return;
      unawaited(varrer(banco));
    });
  }

  /// O celular fechou o Renova enquanto o vistoriador estava na câmera do celular: importa agora para o item
  /// de onde ele saiu, e tira da galeria.
  static Future<void> recuperarPendente(
      {required Banco banco, required CofreFotos cofre, void Function(String aviso)? avisar}) async {
    final s = saidaPendente;
    if (s == null) return;
    // A tela de fotos ainda está aberta e vai importar ela mesma.
    if (_telaImportando.contains(s.itemId)) return;
    try {
      // Só imagens (o padrão do plugin inclui vídeo, que o app não declara: no Android 13 dava "negado"
      // com as fotos liberadas e a recuperação nunca rodava). Se a consulta falhar, tenta importar assim mesmo.
      try {
        final estado = await PhotoManager.getPermissionState(requestOption: ImportadorGaleria.pedidoSoImagens);
        if (!estado.hasAccess) return;
      } catch (_) {}
      final imp = ImportadorGaleria(banco, cofre);
      var entraram = 0;
      // Duas passadas: a segunda pega a foto que ainda estava sendo gravada (IS_PENDING) na primeira.
      for (var passada = 0; passada < 2; passada++) {
        final novas = await imp.fotosNovasDesde(janelaDe(s), vistoriaId: s.vistoriaId);
        if (novas.isEmpty) {
          if (passada == 0) await Future<void>.delayed(const Duration(seconds: 3));
          continue;
        }
        await for (final _ in imp
            .importar(novas, vistoriaId: s.vistoriaId, ambiente: s.ambiente, item: s.item, itemId: s.itemId)
            .handleError((Object e, StackTrace p) => RelatorioErros.instancia.registrar(e, p, origem: 'galeria'))) {
          entraram++;
        }
        if (passada == 0) await Future<void>.delayed(const Duration(seconds: 3));
      }
      await concluirSaida();
      registrarTelemetria('recuperacao', 'importadas=$entraram $folgaTelemetria');
      if (entraram > 0) {
        avisar?.call('$entraram ${entraram == 1 ? 'foto da câmera do celular entrou' : 'fotos da câmera do celular entraram'} '
            'em "${s.item}" (${s.ambiente}).');
      }
    } catch (e, p) {
      RelatorioErros.instancia.registrar(e, p, origem: 'galeria');
    }
  }

  /// Itens com a tela de fotos importando agora (a recuperação não importa em dobro).
  static final _telaImportando = <String>{};
  static void telaImportando(String itemId, bool sim) => sim ? _telaImportando.add(itemId) : _telaImportando.remove(itemId);

  // ---------- Varredura ----------

  static Future<ResultadoVarredura>? _varrendo;
  static bool _pediuNestaAbertura = false;
  static bool _haMais = false;

  /// Câmera do app aberta (quantas telas): a varredura não abre o pedido do sistema por cima dela.
  static int cameraDoAppAberta = 0;

  /// Convite para ligar "Gerenciar mídia" já apareceu nesta abertura do app.
  static bool jaOfereceuGerenciar = false;

  /// Foi ligar "Gerenciar mídia": na volta ao app, apaga na hora (sem esperar o intervalo da varredura).
  static bool voltandoDaLiberacao = false;

  /// Tira da galeria toda foto/vídeo importado que ainda está lá (de qualquer vistoria), se o cofre conferir
  /// a impressão digital. [podePedirConfirmacao]: no que o caminho silencioso não conseguir, usa a
  /// confirmação do sistema (no máximo uma vez por abertura do app, fora a volta da câmera).
  /// [voltaDaCamera]: acabou de voltar da câmera do celular; pode pedir sempre, não só uma vez por abertura.
  static Future<ResultadoVarredura> varrer(Banco banco,
      {bool podePedirConfirmacao = false, bool voltaDaCamera = false}) async {
    // Uma de cada vez. A volta da câmera espera a que estiver rodando e faz a dela (não herda uma sem direito de pedir).
    if (voltaDaCamera && _varrendo != null) await _varrendo;
    return _varrendo ??= _varrer(banco, podePedirConfirmacao, voltaDaCamera).whenComplete(() {
      _varrendo = null;
      if (_haMais) {
        _haMais = false;
        unawaited(varrer(banco)); // "Gerenciar mídia" ligado e mais fotos na fila: segue até acabar
      }
    });
  }

  static Future<ResultadoVarredura> _varrer(Banco banco, bool podePedir, bool voltaDaCamera) async {
    if (!_android) return const ResultadoVarredura();
    _ultimaVarredura = DateTime.now();
    try {
      final fotos = await banco.fotosImportadasDaGaleria();
      if (fotos.isEmpty) return const ResultadoVarredura();
      final porOrigem = <String, FotoSalva>{};
      for (final f in fotos) {
        porOrigem.putIfAbsent(f.origemId!, () => f);
      }
      // O id sozinho não basta: a ficha de agora (tamanho, datas, nome, pasta) tem que bater com a gravada na
      // importação, e a foto tem que estar na pasta da câmera (mesmo filtro da importação).
      final atuais = await Aparelho.fichasDaGaleria(porOrigem.keys.toList());
      if (atuais.isEmpty) return const ResultadoVarredura();
      final registradas = await banco.fichasGaleriaRegistradas();
      final gerenciar = (await Aparelho.estadoLiberacoes())['gerenciarMidia'];
      bool naTela() =>
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          cameraDoAppAberta == 0 &&
          !RetornoCamera.ativa;
      bool podeAgora() => podePedirExclusao(
          gerenciarMidia: gerenciar,
          naTela: naTela(),
          voltaDaCamera: voltaDaCamera,
          podePedirConfirmacao: podePedir,
          jaPediuNestaAbertura: _pediuNestaAbertura);
      final conferir = valeConferirCofre(gerenciarMidia: gerenciar, vaiPedirConfirmacao: podeAgora());
      var esperandoLiberacao = 0; // apagáveis, mas o celular não deixa agora: nem lê o arquivo
      final conferidas = <String>[];
      var fichaDiferente = 0, cofreNaoConferiu = 0, semConferencia = 0, foraDaCamera = 0;
      // Até 300 leituras por vez (cada uma lê o arquivo do cofre para conferir o SHA-256). O limite conta só o que dá
      // para apagar: antes, 300 fotos antigas sem ficha ocupavam a vez e as novas nunca chegavam a sair.
      var lidas = 0, naProxima = 0;
      for (final atual in atuais) {
        final f = porOrigem[atual.id];
        if (f == null) continue;
        final registrada = registradas[f.id];
        // O SHA-256 só é lido quando o resto já conferiu (ler o arquivo custa).
        final previa = decidirVarredura(
            foto: FotoImportada(fotoId: f.id, origemId: atual.id, hashRegistrado: f.sha256, hashDoArquivo: f.sha256),
            registrada: registrada,
            atual: atual);
        var decisao = previa;
        if (previa == DecisaoVarredura.apagar && !conferir) {
          esperandoLiberacao++;
          continue;
        }
        if (previa == DecisaoVarredura.apagar && lidas >= 300) {
          naProxima++;
          continue;
        }
        if (previa == DecisaoVarredura.apagar) {
          lidas++;
          // Sem o arquivo porque o backup de 24 h venceu: o servidor já conferiu a foto antes de ela sair daqui.
          final hash = await hashDoArquivo(f.caminho) ?? (BackupFotos.semArquivos(f.vistoriaId) ? f.sha256 : null);
          decisao = decidirVarredura(
              foto: FotoImportada(fotoId: f.id, origemId: atual.id, hashRegistrado: f.sha256, hashDoArquivo: hash),
              registrada: registrada,
              atual: atual);
        }
        switch (decisao) {
          case DecisaoVarredura.apagar:
            conferidas.add(atual.id);
          case DecisaoVarredura.foraDaCamera:
            foraDaCamera++;
          case DecisaoVarredura.semConferencia:
            semConferencia++;
          case DecisaoVarredura.fichaDiferente:
            fichaDiferente++;
          case DecisaoVarredura.cofreNaoConferiu:
            cofreNaoConferiu++;
        }
      }
      var apagadas = 0;
      if (conferidas.isNotEmpty) {
        final pedir = podeAgora(); // de novo: a conferência demora e o vistoriador pode ter voltado para a câmera
        if (pedir && gerenciar != true) _pediuNestaAbertura = true;
        apagadas = await ImportadorGaleria.apagar(conferidas, pedirConfirmacao: pedir, semPerguntar: gerenciar == true);
      }
      _haMais = gerenciar == true && naProxima > 0 && apagadas > 0;
      final r = ResultadoVarredura(
        apagadas: apagadas,
        sobraram: conferidas.length - apagadas + esperandoLiberacao + naProxima,
        gerenciarMidia: gerenciar,
        naoConferidas: fichaDiferente + cofreNaoConferiu,
        fichaDiferente: fichaDiferente,
        semConferencia: semConferencia,
        foraDaCamera: foraDaCamera,
      );
      if (!r.vazio) registrarTelemetria('varredura', '${r.resumo} gerenciar_midia=${gerenciar ?? 'nulo'}');
      return r;
    } catch (e, p) {
      RelatorioErros.instancia.registrar(e, p, origem: 'galeria');
      return const ResultadoVarredura();
    }
  }

  /// SHA-256 do arquivo, fora da thread da tela. Nulo = não existe ou não deu para ler.
  static Future<String?> hashDoArquivo(String caminho) async {
    try {
      return await Isolate.run(() {
        final f = File(caminho);
        if (!f.existsSync()) return null;
        return sha256.convert(f.readAsBytesSync()).toString();
      });
    } catch (_) {
      return null;
    }
  }

  /// Telemetria sem dado pessoal (contagens), em rv_app_desempenho (tipo `galeria_<evento>`). Não entra mais em
  /// app_erros: telemetria não é erro e atrapalhava a conferência de erros novos da versão.
  static void registrarTelemetria(String evento, String resumo) {
    Telemetria.instancia.anotar('galeria_$evento', extra: {'resumo': resumo});
  }
}
