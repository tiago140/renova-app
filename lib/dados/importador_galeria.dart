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
import 'relatorio_erros.dart';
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

  /// As permissões das fotos no Android, lidas direto do sistema pelo `MainActivity`:
  /// READ_MEDIA_IMAGES (READ_EXTERNAL_STORAGE até o Android 12) e, no Android 14+,
  /// READ_MEDIA_VISUAL_USER_SELECTED (concedida sozinha = modo "Selecionar fotos").
  /// Sem resposta do canal = nulo (não deu para ler).
  static Future<({bool? imagens, bool? selecionadas})> _permissoesNativas() async {
    final estado = await Aparelho.estadoLiberacoes();
    if (estado.isEmpty) return (imagens: null, selecionadas: null);
    return (imagens: estado['fotos'], selecionadas: estado['fotos_selecionadas']);
  }

  /// Confere o acesso às fotos SEM abrir configurações e SEM travar nada (regra de 21/12/2026: a câmera do
  /// celular abre em qualquer estado). Só lê; quem pede a permissão é [pedirPermissaoUmaVez].
  /// Regra em `dominio/acesso_fotos.dart`.
  static Future<LeituraFotos> conferirAcesso() => conferirAcessoFotos(
        nativa: _permissoesNativas,
        pedir: () async => _doPlugin(await PhotoManager.getPermissionState(requestOption: pedidoSoImagens)),
      );

  /// Pede a permissão das fotos UMA vez (pergunta do sistema, se ainda couber) e devolve como ficou.
  /// Nunca abre configurações e nunca lança erro: mesmo recusada, a tela abre a câmera do celular.
  static Future<LeituraFotos> pedirPermissaoUmaVez() => conferirAcessoFotos(
        nativa: _permissoesNativas,
        pedir: () async => _doPlugin(await PhotoManager.requestPermissionExtend(requestOption: pedidoSoImagens)),
      );

  /// Botão "Abrir permissões" do aviso: abre as configurações do app. Só a pedido do vistoriador,
  /// nunca no caminho da câmera.
  static Future<void> abrirPermissoes() async {
    try {
      TravaApp.instancia.saindoParaOutroApp();
      await PhotoManager.openSetting();
    } catch (_) {
      // Sem a tela de configurações, fica o aviso fixo na tela.
    }
  }

  /// Botão "Importar da galeria" do aviso: no Android 14+ em "Selecionar fotos", abre a folha do sistema
  /// para o vistoriador entregar ao Renova as fotos que acabou de tirar. Depois disso elas passam a ser
  /// visíveis ao app COM o id da galeria, então entram pelo caminho normal de importação e ainda saem da
  /// galeria na varredura (regra do dono: foto de vistoria não fica na galeria).
  /// Antes do Android 14 o plugin não implementa esta folha e só responde nulo: aí fica "Abrir permissões".
  static Future<void> escolherFotosDoSistema() async {
    try {
      TravaApp.instancia.saindoParaOutroApp();
      await PhotoManager.presentLimited(type: RequestType.image);
    } catch (_) {
      // Sem a folha do sistema, fica o aviso fixo com "Abrir permissões".
    }
  }

  /// Abre o app de câmera do celular no modo foto (várias fotos seguidas), com a
  /// bolha (se liberada) e a notificação "Voltar ao Renova".
  /// [antesDeAbrir] roda com o serviço no ar e o Renova ainda na tela (é aí que o microfone abre); nunca segura
  /// nem impede a câmera (no máximo 1 s, e erro nela é ignorado).
  Future<void> abrirCameraDoCelular({Future<void> Function()? antesDeAbrir}) async {
    await RetornoCamera.iniciar();
    if (antesDeAbrir != null) {
      try {
        await RetornoCamera.esperarServico();
        await antesDeAbrir().timeout(const Duration(seconds: 1), onTimeout: () {});
      } catch (e, p) {
        RelatorioErros.instancia.registrar(e, p, origem: 'ditado');
      }
    }
    TravaApp.instancia.saindoParaOutroApp();
    await const AndroidIntent(action: 'android.media.action.STILL_IMAGE_CAMERA').launch();
  }

  /// Apaga da galeria as fotos que já foram guardadas na pasta do app. Devolve quantas saíram.
  /// Só mexe nas que o app importou (ids em [ids]); nunca em outras fotos do celular.
  /// [pedirConfirmacao] falso: só o caminho sem confirmação (varredura silenciosa).
  Future<int> apagarDaGaleria(Iterable<String> ids, {bool pedirConfirmacao = true}) =>
      apagar(ids, pedirConfirmacao: pedirConfirmacao);

  static Future<int> apagar(Iterable<String> ids, {bool pedirConfirmacao = true, bool semPerguntar = false}) async {
    final lista = ids.toSet().toList();
    if (lista.isEmpty) return 0;
    // 1) Direto: só vale para arquivo do próprio Renova ou Android antigo (o 11+ recusa foto de outro app).
    final feitas = (await Aparelho.apagarMidias(lista)).toSet();
    final restantes = [for (final i in lista) if (!feitas.contains(i)) i];
    if (restantes.isEmpty || !pedirConfirmacao) return feitas.length;
    TravaApp.instancia.saindoParaOutroApp();
    // 2) O que sobrou: pedido do sistema. Com "Gerenciar mídia" ligado, apaga sem perguntar: vai em grupos, e um
    // item problemático não segura os outros. Sem a liberação, um pedido só (uma pergunta só).
    var saiu = feitas.length;
    for (final grupo in emGrupos(restantes, semPerguntar ? 50 : restantes.length)) {
      var respondidas = 0;
      try {
        // Prazo: se a tela fechar no meio, o plugin não responde e a varredura ficaria presa para sempre.
        final r = await PhotoManager.editor
            .deleteWithIds(grupo)
            .timeout(semPerguntar ? const Duration(seconds: 20) : const Duration(minutes: 2),
                onTimeout: () => const <String>[]);
        respondidas = r.length;
      } catch (e, p) {
        RelatorioErros.instancia.registrar(e, p, origem: 'galeria');
      }
      // Quem diz se saiu é a galeria, não a resposta do pedido.
      final ficaram = await Aparelho.quantasFicaram(grupo);
      saiu += ficaram == null ? respondidas : grupo.length - ficaram;
    }
    return saiu;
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

    Aparelho.consumo()
        .then((leitura) {
          final n = paralelismoComCalor(paralelismoImportacao(Desempenho.instancia.nivel), leitura);
          return Future.wait([for (var i = 0; i < n; i++) trabalhador()]);
        })
        .then((_) => agrupamento)
        .whenComplete(saida.close);
    return saida.stream;
  }
}
