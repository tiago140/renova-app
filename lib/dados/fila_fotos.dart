// Fila de preparo das fotos da câmera do app (rajada, 21/12/2026).
//
// Tiago pediu que a câmera de dentro do app dispare como a câmera do celular: "um clique atrás do outro sem
// parar". Para isso o disparo não pode esperar NADA. O que o disparo faz agora é só guardar o arquivo cru que a
// câmera devolveu e devolver o controle; girar, reduzir, fazer a miniatura, olhar se saiu preta/vazia/com mão,
// gravar no cofre e agrupar repetidas acontece aqui, em segundo plano, com no máximo 1 ou 2 fotos por vez.
//
// NUNCA PERDER FOTO (regra do Tiago):
// - o arquivo cru entra numa pasta do app (`fotos_pendentes`) com um bilhete `.json` ao lado, antes de qualquer
//   processamento. A limpeza automática não mexe nessa pasta (LimpezaLocal só apaga dentro de `vistorias`);
// - o cru só é apagado depois de a versão final estar no cofre COM o SHA-256 conferido no disco;
// - se o app for fechado no meio, [retomar] acha os bilhetes na próxima abertura e termina o serviço;
// - se o preparo falhar, a foto entra no cofre como veio da câmera (crua), com aviso ao revisor
//   (rv_app_desempenho, tipo 'foto_alerta', motivo 'crua'). Nunca descartar.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../dominio/alerta_foto.dart';
import '../dominio/foto_preta.dart' show mensagemFotoVazia;
import '../dominio/mao_na_foto.dart' show RecusaFoto;
import '../dominio/rajada.dart';
import '../dominio/tremida.dart';
import 'banco.dart';
import 'cofre_fotos.dart';
import 'desempenho.dart';
import 'processador_foto.dart';
import 'relatorio_erros.dart';
import 'telemetria.dart';

/// Uma foto tirada e ainda não preparada. O que está aqui é gravado no bilhete
/// `.json` ao lado do arquivo cru: tudo o que o preparo precisa para terminar
/// o serviço mesmo depois de o app ser fechado e aberto de novo.
class PedidoFoto {
  final String id;
  final String caminho;
  final String vistoriaId;
  final String ambiente;
  final String item;
  final String itemId;
  final String lente;
  final String? marcacao;
  final int graus;
  final DateTime capturadaEm;

  /// Movimento do celular em volta do disparo (só existe na foto desta sessão;
  /// uma foto retomada depois de reabrir o app não tem como medir). Não vai
  /// para o bilhete.
  final Future<MovimentoDisparo?>? movimento;

  /// Tempo (ms) entre o toque no disparador e o botão ficar livre para o
  /// próximo toque — o que o Tiago sente. Vai na telemetria 'foto_gravada'
  /// como `ms_livre`. Nulo numa foto retomada (o toque foi noutra sessão).
  final int? msLivre;

  /// Foto sem imagem que esta veio substituir (id dela) e qual nova tentativa é (1 ou 2). Nulo e 0 = foto normal,
  /// de um toque. Vão no bilhete: se o app fechar no meio, a troca termina na próxima abertura.
  final String? refazId;
  final int tentativa;

  const PedidoFoto({
    required this.id,
    required this.caminho,
    required this.vistoriaId,
    required this.ambiente,
    required this.item,
    required this.itemId,
    required this.lente,
    required this.graus,
    required this.capturadaEm,
    this.marcacao,
    this.movimento,
    this.msLivre,
    this.refazId,
    this.tentativa = 0,
  });

  Map<String, Object?> paraMapa() => {
        'id': id,
        'caminho': caminho,
        'vistoria_id': vistoriaId,
        'ambiente': ambiente,
        'item': item,
        'item_id': itemId,
        'lente': lente,
        'marcacao': marcacao,
        'graus': graus,
        'capturada_em': capturadaEm.toUtc().toIso8601String(),
        'refaz_id': ?refazId,
        if (tentativa > 0) 'tentativa': tentativa,
      };

  /// Lê o bilhete. Bilhete estragado ou de outra versão devolve nulo.
  static PedidoFoto? deMapa(Map<String, Object?> m) {
    final id = m['id'];
    final caminho = m['caminho'];
    if (id is! String || id.isEmpty || caminho is! String || caminho.isEmpty) return null;
    return PedidoFoto(
      id: id,
      caminho: caminho,
      vistoriaId: '${m['vistoria_id'] ?? ''}',
      ambiente: '${m['ambiente'] ?? ''}',
      item: '${m['item'] ?? ''}',
      itemId: '${m['item_id'] ?? ''}',
      lente: '${m['lente'] ?? '1'}',
      marcacao: m['marcacao'] as String?,
      graus: (m['graus'] as num?)?.toInt() ?? 0,
      capturadaEm: DateTime.tryParse('${m['capturada_em']}')?.toLocal() ?? DateTime.now(),
      refazId: m['refaz_id'] as String?,
      tentativa: (m['tentativa'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Como terminou o preparo de uma foto.
enum FimDaFoto {
  /// Foto preparada e guardada no cofre.
  guardada,

  /// O preparo falhou e a foto entrou no cofre como veio da câmera.
  crua,

  /// Nem crua deu para guardar (arquivo sumiu, disco cheio). A única saída que
  /// perde a foto, e sempre com aviso e registro de erro.
  perdida,

  /// O celular gravou a foto diferente do SHA-256 conferido: a cópia errada foi
  /// tirada e o cru continua guardado para a próxima abertura do app tentar de
  /// novo. A foto NÃO se perdeu; só ainda não entrou na vistoria.
  adiada,
}

/// A fila de preparo. Uma por app (criada no `main`).
class FilaFotos {
  FilaFotos({
    required this.cofre,
    required this.agrupar,
    required this.pasta,
    this.esconder,
    this.processar = processarFoto,
  });

  /// A fila do app: a pasta fica ao lado das vistorias, dentro do cofre.
  /// A limpeza automática (LimpezaLocal) só apaga dentro de `vistorias`, então
  /// nada aqui some sem o preparo terminar.
  factory FilaFotos.doCofre(CofreFotos cofre, Banco banco) => FilaFotos(
      cofre: cofre,
      agrupar: banco.agruparRepetida,
      esconder: banco.ocultar,
      pasta: Directory(p.join(cofre.raiz.path, 'fotos_pendentes')));

  final CofreFotos cofre;

  /// Agrupar repetidas (`Banco.agruparRepetida`): devolve o tamanho do grupo.
  /// Entra como função para a fila não depender do banco inteiro.
  final Future<int> Function(FotoSalva foto) agrupar;

  /// Esconder a foto sem imagem que ganhou substituta (`Banco.ocultar`): sai da tela e do laudo, continua guardada.
  final Future<void> Function(String fotoId)? esconder;

  /// O preparo da foto (trocado só nos testes, que não têm o compressor nativo).
  final Future<FotoProcessada> Function(String caminho, {int rotacao}) processar;

  /// `<app>/fotos_pendentes`: o cru e o bilhete de cada foto ainda não guardada.
  final Directory pasta;

  static const _uuid = Uuid();

  /// Avisado UMA vez quando uma foto termina, qualquer que seja o fim: a
  /// câmera tira a foto do contador e põe na grade sem reler o banco. O
  /// [PedidoFoto] vem junto para quem escuta saber de que item era a foto
  /// (a câmera pode já estar noutro item). [foto] nula em
  /// [FimDaFoto.perdida] e em [FimDaFoto.adiada].
  void Function(PedidoFoto pedido, FotoSalva? foto, FimDaFoto fim)? aoTerminar;

  /// Aviso curto ao vistoriador (snack-bar). Nunca trava nada.
  void Function(String aviso)? aoAvisar;

  /// A foto saiu toda de uma cor só: quem está com a câmera aberta tira outra? Verdadeiro = vai tirar, e então a
  /// nova entra com [entrar] (`refazId`) ou a câmera chama [desistirDeRefazer]; até lá o aviso espera. Falso ou
  /// ninguém ouvindo = fica como sempre foi, guardada e com o aviso.
  bool Function(PedidoFoto pedido)? aoSairSemImagem;

  /// Avisos segurados enquanto a câmera tenta de novo, pelo id da primeira foto sem imagem.
  final _avisosEmEspera = <String, void Function()>{};

  /// A nova tentativa não deu (ou não coube mais): solta o aviso que a primeira foto teria dado.
  void desistirDeRefazer(PedidoFoto pedido) {
    _contarRefeita(pedido, salvou: false);
    _avisosEmEspera.remove(pedido.refazId ?? pedido.id)?.call();
  }

  /// O mesmo registro do iPhone (`foto_quadro_vazio`): sem vistoria, item nem foto.
  void _contarRefeita(PedidoFoto pedido, {required bool salvou}) =>
      Telemetria.instancia.anotar('foto_quadro_vazio',
          ms: DateTime.now().difference(pedido.capturadaEm).inMilliseconds,
          extra: {'tentativas': pedido.tentativa, 'salvou': salvou, 'lente': pedido.lente, 'fila': naFila});

  /// Avisado a cada mudança no tamanho da fila (contador "preparando…").
  void Function()? aoMudar;

  final _esperando = <PedidoFoto>[];
  int _preparando = 0;

  /// Agrupamento de repetidas: o banco compara com as anteriores, então é uma
  /// por vez, mas numa fila própria que não atrasa a próxima foto.
  Future<void> _agrupamento = Future.value();
  int _agrupando = 0;

  /// Fotos tiradas e ainda não guardadas (esperando ou sendo preparadas).
  int get naFila => _esperando.length + _preparando;

  /// Ainda tem serviço (inclusive agrupar repetidas).
  bool get ocupada => naFila > 0 || _agrupando > 0;

  final _vazia = <Completer<void>>[];

  /// Espera a fila esvaziar (o "Pronto" da câmera NÃO espera por isto: serve
  /// para quem quiser recarregar a grade quando tudo terminar).
  Future<void> aoEsvaziar() {
    if (!ocupada) return Future.value();
    final c = Completer<void>();
    _vazia.add(c);
    return c.future;
  }

  void _talvezAvisarVazia() {
    if (ocupada) return;
    for (final c in _vazia) {
      if (!c.isCompleted) c.complete();
    }
    _vazia.clear();
  }

  /// Entra na fila: move o arquivo cru da câmera para a pasta do app, grava o
  /// bilhete e volta. É a ÚNICA parte que o disparo espera, e ela não
  /// decodifica nada (só um `rename`, que no mesmo volume é instantâneo).
  Future<PedidoFoto> entrar({
    required String caminhoDaCamera,
    required String vistoriaId,
    required String ambiente,
    required String item,
    required String itemId,
    required String lente,
    required int graus,
    required DateTime capturadaEm,
    String? marcacao,
    Future<MovimentoDisparo?>? movimento,
    int? msLivre,
    String? refazId,
    int tentativa = 0,
  }) async {
    final id = _uuid.v4();
    await pasta.create(recursive: true);
    final destino = p.join(pasta.path, '$id.jpg');
    final pedido = PedidoFoto(
      id: id,
      caminho: destino,
      vistoriaId: vistoriaId,
      ambiente: ambiente,
      item: item,
      itemId: itemId,
      lente: lente,
      marcacao: marcacao,
      graus: graus,
      capturadaEm: capturadaEm,
      movimento: movimento,
      msLivre: msLivre,
      refazId: refazId,
      tentativa: tentativa,
    );
    // O bilhete vai ANTES de o cru chegar: assim nunca existe foto na pasta sem
    // bilhete (que seria uma foto que ninguém sabe de que item é). O contrário
    // — bilhete sem foto — [retomar] resolve sozinho, só apagando o bilhete.
    await File(_bilhete(destino)).writeAsString(jsonEncode(pedido.paraMapa()), flush: true);
    final cru = File(caminhoDaCamera);
    try {
      await cru.rename(destino);
    } on FileSystemException {
      // Pasta de cache em outro volume: copia e só então apaga o cru.
      await cru.copy(destino);
      await cru.delete().catchError((_) => cru);
    }
    _esperando.add(pedido);
    aoMudar?.call();
    _puxar();
    return pedido;
  }

  /// Fotos que ficaram de uma abertura anterior do app (fechado no meio do
  /// preparo, bateria acabou). Devolve quantas voltaram para a fila.
  Future<int> retomar() async {
    var achadas = 0;
    try {
      if (!await pasta.exists()) return 0;
      final arquivos = await pasta.list().where((e) => e is File).cast<File>().toList();
      final voltando = <PedidoFoto>[];
      final limpos = <String>{};
      for (final bilhete in arquivos.where((f) => f.path.endsWith('.json'))) {
        try {
          final m = jsonDecode(await bilhete.readAsString());
          final pedido = m is Map ? PedidoFoto.deMapa(m.cast<String, Object?>()) : null;
          if (pedido == null || !await File(pedido.caminho).exists()) {
            // Bilhete sem foto (ou ilegível): o cru já virou foto guardada numa
            // abertura anterior, ou nunca chegou. Só limpa o bilhete.
            await bilhete.delete().catchError((_) => bilhete);
            continue;
          }
          if (_esperando.any((e) => e.id == pedido.id)) continue;
          // Já entrou no cofre numa tentativa anterior (o app morreu entre
          // guardar a foto e soltar o cru): não repete, só limpa.
          if (await cofre.arquivoDe(vistoriaId: pedido.vistoriaId, id: pedido.id).exists()) {
            await File(pedido.caminho).delete().catchError((_) => File(pedido.caminho));
            await bilhete.delete().catchError((_) => bilhete);
            limpos.add(pedido.caminho);
            continue;
          }
          voltando.add(pedido);
        } catch (_) {
          // Um bilhete estragado não pode impedir os outros de voltar.
        }
      }
      // Mais antigas primeiro: entram na vistoria na ordem em que foram tiradas
      // (o nome do arquivo é sorteado, então a ordem vem do bilhete).
      voltando.sort((a, b) => a.capturadaEm.compareTo(b.capturadaEm));
      _esperando.addAll(voltando);
      achadas = voltando.length;
      // Foto sem bilhete não deveria existir (o bilhete vai primeiro em [entrar]).
      // Se aparecer, NÃO apaga: fica no celular e o painel fica sabendo.
      final orfas = arquivos
          .where((f) =>
              f.path.endsWith('.jpg') && !limpos.contains(f.path) && !voltando.any((pd) => pd.caminho == f.path))
          .length;
      if (orfas > 0) Telemetria.instancia.anotar('fotos_orfas', extra: {'fotos': orfas});
    } catch (_) {
      return achadas;
    }
    if (achadas > 0) {
      Telemetria.instancia.anotar('fotos_retomadas', extra: {'fotos': achadas});
      aoMudar?.call();
      _puxar();
    }
    return achadas;
  }

  static String _bilhete(String caminhoCru) => '${p.withoutExtension(caminhoCru)}.json';

  void _puxar() {
    final limite = fotosEmPreparo(celularRapido: Desempenho.instancia.nivel == Nivel.rapido);
    while (_preparando < limite && _esperando.isNotEmpty) {
      final pedido = _esperando.removeAt(0);
      _preparando++;
      unawaited(_preparar(pedido).whenComplete(() {
        _preparando--;
        aoMudar?.call();
        _puxar();
        _talvezAvisarVazia();
      }));
    }
  }

  /// Prepara e guarda uma foto. Nunca lança: o fim sai em [FimDaFoto] e
  /// [aoTerminar] é chamado uma vez só, com o fim e a foto que entrou.
  Future<FimDaFoto> _preparar(PedidoFoto pedido) async {
    FotoSalva? entrou;
    var fim = FimDaFoto.perdida;
    try {
      fim = await _tentar(pedido, (f) => entrou = f);
      return fim;
    } finally {
      aoTerminar?.call(pedido, entrou, fim);
      // A nova tentativa não entrou preparada: vale o aviso da primeira.
      if (pedido.refazId != null && fim != FimDaFoto.guardada) desistirDeRefazer(pedido);
    }
  }

  Future<FimDaFoto> _tentar(PedidoFoto pedido, void Function(FotoSalva) entrou) async {
    final cronometro = Stopwatch()..start();
    FotoSalva? guardada;
    try {
      final proc = await processar(pedido.caminho, rotacao: pedido.graus);
      final semImagem = proc.semImagem;
      final novaTentativa = pedido.refazId != null;
      final medido = await pedido.movimento;
      final decisao = decidirTremida(
          nitidez: proc.nitidez, movimento: medido, recusadasSeguidas: tremidasSeguidas.de(pedido.itemId));
      final tremeu = decisao == DecisaoTremida.refazer || decisao == DecisaoTremida.perguntar;
      final recusa = proc.recusa ?? (semImagem ? const RecusaFoto('Foto vazia', mensagemFotoVazia) : null);
      final alerta = alertaDaFoto(recusa: recusa, tremida: tremeu);
      if (semImagem) {
        // Sem imagem não há o que medir: não conta como tremida.
      } else if (tremeu) {
        tremidasSeguidas.recusou(pedido.itemId);
      } else {
        tremidasSeguidas.guardou(pedido.itemId);
      }
      guardada = await cofre.guardar(
        dados: proc.bytes,
        miniatura: proc.miniatura,
        hashPronto: proc.sha256,
        id: pedido.id,
        vistoriaId: pedido.vistoriaId,
        ambiente: pedido.ambiente,
        item: pedido.item,
        itemId: pedido.itemId,
        lente: pedido.lente,
        capturadaEm: pedido.capturadaEm,
        marcacao: pedido.marcacao,
        // Preta/vazia não entra no agrupamento de repetidas (todas as pretas se pareceriam).
        assinatura: proc.hash == 0 || proc.preta || proc.vazia ? null : proc.hash,
        nitidez: proc.nitidez,
        // Nova tentativa que também saiu sem imagem: guardada, mas quem aparece é a primeira.
        oculta: semImagem && novaTentativa,
      );
      if (!await _soltarCru(pedido, guardada)) return FimDaFoto.adiada;
      // Só depois de a boa estar conferida no disco a vazia sai da tela (nunca apagada).
      if (novaTentativa && !semImagem) await _trocarPelaBoa(pedido);
      entrou(guardada);
      Telemetria.instancia.anotar('foto_gravada',
          ms: cronometro.elapsedMilliseconds,
          vistoria: pedido.vistoriaId,
          extra: {
            'kb': proc.bytes.length ~/ 1024,
            'lente': pedido.lente,
            'fila': naFila,
            // Separados de propósito: `ms_livre` é o que o vistoriador sente
            // (toque → botão livre, meta de [metaBotaoLivre]); `ms` é o preparo
            // inteiro, que roda atrás e pode demorar sem atrapalhar a rajada.
            if (pedido.msLivre != null) 'ms_livre': pedido.msLivre,
            if (alerta != null) 'alerta': alerta.codigo,
            if (novaTentativa) 'tentativa': pedido.tentativa,
          });
      if (alerta != null) {
        void avisar() {
          Telemetria.instancia.anotar('foto_alerta', vistoria: pedido.vistoriaId, extra: {
            'foto': pedido.refazId ?? pedido.id,
            'item': pedido.itemId,
            'motivo': alerta.codigo,
            'nitidez': proc.nitidez,
          });
          aoAvisar?.call(alerta.aviso);
        }

        if (semImagem) {
          _tentarDeNovo(pedido, avisar);
        } else {
          avisar();
        }
      } else if (decisao == DecisaoTremida.avisar &&
          (medido != null || Desempenho.instancia.nivel == Nivel.lento)) {
        aoAvisar?.call('A foto pode ter saído tremida. Se quiser, tire outra.');
      }
      _agruparPorTras(guardada);
      return FimDaFoto.guardada;
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'camera');
      if (guardada != null) {
        // A foto já está no cofre; a falha foi depois (apagar o cru, agrupar).
        return FimDaFoto.guardada;
      }
      final crua = await _guardarCrua(pedido);
      Telemetria.instancia.anotar('foto_alerta', vistoria: pedido.vistoriaId, extra: {
        'foto': pedido.id,
        'item': pedido.itemId,
        'motivo': crua == null ? 'perdida' : 'crua',
        'erro': '$e'.split('\n').first,
      });
      aoAvisar?.call(crua == null
          ? 'O celular não conseguiu guardar esta foto. Tire de novo.'
          : 'Foto guardada sem o tratamento (o celular falhou ao prepará-la). O revisor foi avisado.');
      if (crua != null) {
        entrou(crua);
        return FimDaFoto.crua;
      }
      return FimDaFoto.perdida;
    }
  }

  /// Foto sem imagem: pede outra à câmera e segura o aviso até saber no que deu. Sem câmera para tirar, avisa já.
  void _tentarDeNovo(PedidoFoto pedido, void Function() avisar) {
    _avisosEmEspera.putIfAbsent(pedido.refazId ?? pedido.id, () => avisar);
    if (!(aoSairSemImagem?.call(pedido) ?? false)) desistirDeRefazer(pedido);
  }

  /// A nova saiu boa: entra no lugar da primeira. Não deu para esconder: ficam as duas à vista, nada se perde.
  Future<void> _trocarPelaBoa(PedidoFoto pedido) async {
    _avisosEmEspera.remove(pedido.refazId);
    try {
      await esconder?.call(pedido.refazId!);
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'camera');
    }
    _contarRefeita(pedido, salvou: true);
  }

  /// Solta o cru e o bilhete — e SÓ depois de conferir, no disco, que a foto
  /// final tem o SHA-256 que ficou gravado (regra "nunca perder foto": o cru é
  /// a única cópia até aqui). Falso = a conferência falhou, a cópia errada foi
  /// tirada do cofre e o cru continua guardado para a próxima tentativa.
  Future<bool> _soltarCru(PedidoFoto pedido, FotoSalva guardada) async {
    if (!await CofreFotos.integra(guardada)) {
      Telemetria.instancia.anotar('foto_alerta', vistoria: pedido.vistoriaId,
          extra: {'foto': pedido.id, 'item': pedido.itemId, 'motivo': 'sha_diferente'});
      // Tira a cópia errada (arquivo e registro) para a próxima tentativa achar
      // o caminho livre; o cru e o bilhete ficam onde estão.
      try {
        await cofre.excluir(guardada);
      } catch (_) {
        // Não deu para tirar: a próxima abertura vê a foto no cofre e não repete.
      }
      aoAvisar?.call('O celular gravou esta foto errada; ela vai ser preparada de novo.');
      return false;
    }
    // O cru sai primeiro: enquanto o bilhete existir sem a foto ao lado,
    // [retomar] sabe que é só limpar o bilhete (e nunca repete a foto).
    final cru = File(pedido.caminho);
    if (await cru.exists()) await cru.delete().catchError((_) => cru);
    final bilhete = File(_bilhete(pedido.caminho));
    if (await bilhete.exists()) await bilhete.delete().catchError((_) => bilhete);
    return true;
  }

  /// Última defesa: guarda o arquivo como veio da câmera. Nulo = nem isso deu.
  Future<FotoSalva?> _guardarCrua(PedidoFoto pedido) async {
    try {
      final arquivo = File(pedido.caminho);
      if (!await arquivo.exists()) return null;
      final foto = await cofre.guardar(
        origem: arquivo,
        id: pedido.id,
        vistoriaId: pedido.vistoriaId,
        ambiente: pedido.ambiente,
        item: pedido.item,
        itemId: pedido.itemId,
        lente: pedido.lente,
        capturadaEm: pedido.capturadaEm,
        marcacao: pedido.marcacao,
      );
      final bilhete = File(_bilhete(pedido.caminho));
      if (await bilhete.exists()) await bilhete.delete().catchError((_) => bilhete);
      return foto;
    } catch (_) {
      return null;
    }
  }

  void _agruparPorTras(FotoSalva foto) {
    _agrupando++;
    _agrupamento = _agrupamento.then((_) async {
      try {
        final grupo = await agrupar(foto);
        if (grupo > 1) {
          aoAvisar?.call('Foto repetida: juntei com as iguais (grupo de $grupo). A vistoria usa a mais nítida.');
        }
      } catch (_) {
        // Sem agrupar, a foto continua guardada; o agrupamento não é essencial.
      } finally {
        _agrupando--;
        aoMudar?.call();
        _talvezAvisarVazia();
      }
    });
  }
}
