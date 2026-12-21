import 'dart:async';

import 'package:android_intent_plus/android_intent.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:uuid/uuid.dart';

import '../dominio/acesso_fotos.dart';
import '../dominio/galeria_camera.dart';
import 'banco.dart';
import 'cofre_fotos.dart';
import 'desempenho.dart';
import 'processador_foto.dart';
import 'retorno_camera.dart';
import 'trava_app.dart';

/// Grande-angular em aparelhos que escondem a ultra-wide dos apps (ex.: Xiaomi):
/// abre a câmera do próprio celular e, na volta, importa as fotos tiradas
/// desde a saída do app, atribuindo ao item atual. Regra do dono: foto de vistoria
/// NÃO fica na galeria. O app de câmera do Android grava lá sozinho; depois de
/// guardar a foto na pasta do app, [apagarDaGaleria] tira a cópia da galeria
/// (o Android 11+ pede uma confirmação do sistema). A bolha "Voltar ao Renova"
/// e a notificação (RetornoCamera) trazem o vistoriador de volta — só quando
/// ele toca; sem limite de fotos.
///
/// A importação é em duas etapas para a tela aparecer na hora:
/// [fotosNovasDesde] só lista (rápido) e [importar] prepara uma por vez (ou 2
/// em celular rápido) em segundo plano, entregando cada foto pronta.
class ImportadorGaleria {
  final Banco banco;
  final CofreFotos cofre;

  const ImportadorGaleria(this.banco, this.cofre);

  /// Fotos da galeria sendo importadas agora (não importar duas vezes se o
  /// vistoriador sair de novo para a câmera antes de terminar).
  static final _emAndamento = <String>{};

  /// Pedido ao plugin: SÓ imagens. O padrão do plugin pede imagens E vídeos, e o manifesto não declara
  /// READ_MEDIA_VIDEO (os vídeos ficam como estão): com o padrão, o plugin nunca responde "autorizado"
  /// (Android 14+: "limitado"; Android 13: "negado"), mesmo com as fotos liberadas.
  static const pedidoSoImagens = PermissionRequestOption(
    androidPermission: AndroidPermission(type: RequestType.image, mediaLocation: false),
  );

  static EstadoGaleria _doPlugin(PermissionState estado) => switch (estado) {
        PermissionState.authorized => EstadoGaleria.autorizado,
        PermissionState.limited => EstadoGaleria.limitado,
        _ => EstadoGaleria.negado,
      };

  /// A permissão das fotos no Android (READ_MEDIA_IMAGES; READ_EXTERNAL_STORAGE até o Android 12), lida
  /// direto do sistema pelo `MainActivity`. Nulo = não deu para ler.
  static Future<bool?> _permissaoNativa() async => (await Aparelho.estadoLiberacoes())['fotos'];

  /// Confere (e pede, se ainda couber) o acesso às fotos. Nunca lança erro. Com acesso parcial ou negado,
  /// abre as configurações do app; se não deu para conferir, devolve [AcessoFotos.desconhecido] e NÃO abre
  /// as configurações (a tela abre a câmera do celular mesmo assim). Regra em `dominio/acesso_fotos.dart`.
  Future<AcessoFotos> pedirAcesso() async {
    final acesso = await conferirAcessoFotos(
      nativa: _permissaoNativa,
      pedir: () async => _doPlugin(await PhotoManager.requestPermissionExtend(requestOption: pedidoSoImagens)),
    );
    if (mandaParaConfiguracoes(acesso)) {
      try {
        TravaApp.instancia.saindoParaOutroApp();
        await PhotoManager.openSetting();
      } catch (_) {
        // Sem a tela de configurações, fica o aviso da tela.
      }
    }
    return acesso;
  }

  /// Acesso parcial (Android 14: "só algumas fotos"). Falso se não deu para conferir.
  static Future<bool> acessoParcial() async {
    final acesso = await conferirAcessoFotos(
      nativa: _permissaoNativa,
      pedir: () async => _doPlugin(await PhotoManager.getPermissionState(requestOption: pedidoSoImagens)),
    );
    return acesso == AcessoFotos.parcial;
  }

  /// Abre o app de câmera do celular no modo foto (várias fotos seguidas), com a
  /// bolha (se liberada) e a notificação "Voltar ao Renova".
  Future<void> abrirCameraDoCelular() async {
    await RetornoCamera.iniciar();
    TravaApp.instancia.saindoParaOutroApp();
    await const AndroidIntent(action: 'android.media.action.STILL_IMAGE_CAMERA').launch();
  }

  /// Apaga da galeria as fotos que já foram guardadas na pasta do app. Devolve quantas saíram.
  /// Só mexe nas que o app importou (ids em [ids]); nunca em outras fotos do celular.
  /// [pedirConfirmacao] falso: só o caminho sem confirmação (varredura silenciosa).
  Future<int> apagarDaGaleria(Iterable<String> ids, {bool pedirConfirmacao = true}) =>
      apagar(ids, pedirConfirmacao: pedirConfirmacao);

  static Future<int> apagar(Iterable<String> ids, {bool pedirConfirmacao = true}) async {
    final lista = ids.toSet().toList();
    if (lista.isEmpty) return 0;
    // 1) Sem confirmação, se o "Gerenciar mídia" estiver liberado (Preparar o celular).
    final feitas = (await Aparelho.apagarMidias(lista)).toSet();
    final restantes = [for (final i in lista) if (!feitas.contains(i)) i];
    if (restantes.isEmpty || !pedirConfirmacao) return feitas.length;
    TravaApp.instancia.saindoParaOutroApp();
    // 2) O que sobrou: pelo caminho com a confirmação do sistema.
    try {
      final apagadas = await PhotoManager.editor.deleteWithIds(restantes);
      return feitas.length + apagadas.length;
    } catch (_) {
      return feitas.length;
    }
  }

  /// Só lista as fotos novas da CÂMERA desde [desde] ainda não importadas em nenhuma vistoria (rápido).
  /// Print, WhatsApp e downloads ficam fora (Tiago, 20/12/2026). Vídeo do app de câmera não entra: o app não
  /// tem a permissão de vídeos do Android 13+ (ver docs/PARIDADE_APPS.md).
  Future<List<AssetEntity>> fotosNovasDesde(DateTime desde, {required String vistoriaId}) async {
    final filtro = FilterOptionGroup(
      createTimeCond: DateTimeCond(
        min: desde,
        max: DateTime.now().add(const Duration(minutes: 1)),
      ),
      orders: const [OrderOption(type: OrderOptionType.createDate, asc: true)],
    );
    final pastas = await PhotoManager.getAssetPathList(onlyAll: true, type: RequestType.image, filterOption: filtro);
    if (pastas.isEmpty) return const [];
    final total = await pastas.first.assetCountAsync;
    if (total == 0) return const [];
    final todas = await pastas.first.getAssetListRange(start: 0, end: total);
    final porId = {for (final a in todas) a.id: a};
    final vistas = [
      for (final a in todas)
        if (a.type == AssetType.image)
          MidiaGaleria(id: a.id, criadaEm: a.createDateTime, caminhoRelativo: a.relativePath),
    ];
    final escolhidas = midiasParaImportar(vistas,
        desde: desde, jaImportadas: {...await banco.todasOrigensImportadas(), ..._emAndamento});
    return [for (final m in escolhidas) porId[m.id]!];
  }

  /// Prepara e guarda as [novas] em segundo plano. Cada foto pronta sai no
  /// stream (em ordem de término) assim que é gravada; erros de uma foto saem
  /// como erro e a fila segue. O agrupamento de repetidas vem por trás, e o
  /// stream só fecha quando ele termina (aí a tela relê os grupos uma vez).
  /// A importação continua mesmo se a tela fechar.
  Stream<FotoSalva> importar(
    List<AssetEntity> novas, {
    required String vistoriaId,
    required String ambiente,
    required String item,
    required String itemId,
  }) {
    final saida = StreamController<FotoSalva>();
    _emAndamento.addAll(novas.map((a) => a.id));
    var proxima = 0;
    // Agrupar repetidas: sempre uma por vez (o banco compara com as anteriores),
    // numa fila própria que não segura o preparo da próxima foto.
    Future<void> agrupamento = Future.value();

    Future<void> trabalhador() async {
      while (proxima < novas.length) {
        final a = novas[proxima++];
        try {
          final arquivo = await a.originFile;
          if (arquivo == null) throw StateError('A foto ainda não estava pronta na galeria.');
          // Ficha da galeria (tamanho, datas, nome, pasta): a varredura só apaga se o id ainda apontar para
          // esta mesma foto. Sem ficha, a foto entra normalmente e só não sai da galeria sozinha.
          FichaGaleria? ficha;
          try {
            final fichas = await Aparelho.fichasDaGaleria([a.id]);
            ficha = fichas.isEmpty ? null : fichas.first;
          } catch (_) {
            ficha = null;
          }
          // Mesmo tratamento das fotos do app, numa passada: de pé, leve,
          // miniatura e assinatura juntas.
          final proc = await processarFoto(arquivo.path);
          // Foto preta ou com mão na frente: entra ESCONDIDA (guardada no cofre, fora do laudo) para poder
          // sair da galeria; nunca se perde uma foto (Tiago, 20/12/2026: 100% fora da galeria).
          final recusa = proc.recusa;
          final foto = await cofre.guardar(
            dados: proc.bytes,
            miniatura: proc.miniatura,
            hashPronto: proc.sha256,
            id: const Uuid().v4(),
            vistoriaId: vistoriaId,
            ambiente: ambiente,
            item: item,
            itemId: itemId,
            lente: 'celular',
            capturadaEm: a.createDateTime,
            origemFoto: 'galeria',
            origemId: a.id,
            assinatura: recusa != null || proc.hash == 0 ? null : proc.hash,
            nitidez: proc.nitidez,
            oculta: recusa != null,
            marcacao: recusa == null ? null : 'Recusada: ${recusa.titulo}',
          );
          if (ficha != null) {
            try {
              await banco.registrarFichaGaleria(foto.id, ficha);
            } catch (_) {
              // Sem ficha gravada a foto continua guardada; só não sai da galeria sozinha.
            }
          }
          if (!saida.isClosed) saida.add(foto);
          if (!foto.oculta) {
            agrupamento = agrupamento.then((_) => banco.agruparRepetida(foto)).then((_) {}, onError: (_) {});
          }
        } catch (e, pilha) {
          if (!saida.isClosed) saida.addError(e, pilha);
        } finally {
          _emAndamento.remove(a.id);
        }
      }
    }

    final n = paralelismoImportacao(Desempenho.instancia.nivel);
    Future.wait([for (var i = 0; i < n; i++) trabalhador()]).then((_) => agrupamento).whenComplete(saida.close);
    return saida.stream;
  }
}
