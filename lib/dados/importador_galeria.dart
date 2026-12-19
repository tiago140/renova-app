import 'dart:async';

import 'package:android_intent_plus/android_intent.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:uuid/uuid.dart';

import '../dominio/fechamento.dart';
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

  /// Pede acesso às fotos. Falso = sem permissão (abre as configurações).
  Future<bool> pedirAcesso() async {
    final estado = await PhotoManager.requestPermissionExtend();
    if (estado.hasAccess) return true;
    TravaApp.instancia.saindoParaOutroApp();
    await PhotoManager.openSetting();
    return false;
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
  Future<int> apagarDaGaleria(Iterable<String> ids) async {
    final lista = ids.toList();
    if (lista.isEmpty) return 0;
    // 1) Sem confirmação, se o "Gerenciar mídia" estiver liberado (Preparar o celular).
    final feitas = (await Aparelho.apagarMidias(lista)).toSet();
    final restantes = [for (final i in lista) if (!feitas.contains(i)) i];
    if (restantes.isEmpty) return feitas.length;
    // 2) O que sobrou: pelo caminho com a confirmação do sistema.
    try {
      final apagadas = await PhotoManager.editor.deleteWithIds(restantes);
      return feitas.length + apagadas.length;
    } catch (_) {
      return feitas.length;
    }
  }

  /// Só lista as fotos novas desde [desde] ainda não importadas (rápido).
  Future<List<AssetEntity>> fotosNovasDesde(DateTime desde, {required String vistoriaId}) async {
    final filtro = FilterOptionGroup(
      createTimeCond: DateTimeCond(
        min: desde.subtract(const Duration(seconds: 5)),
        max: DateTime.now().add(const Duration(minutes: 1)),
      ),
      orders: const [OrderOption(type: OrderOptionType.createDate, asc: true)],
    );
    final pastas = await PhotoManager.getAssetPathList(onlyAll: true, type: RequestType.image, filterOption: filtro);
    if (pastas.isEmpty) return const [];
    final total = await pastas.first.assetCountAsync;
    if (total == 0) return const [];
    final fotos = await pastas.first.getAssetListRange(start: 0, end: total);
    return selecionarParaImportar(
      fotos,
      desde: desde,
      criadaEm: (a) => a.createDateTime,
      id: (a) => a.id,
      jaImportadas: {...await banco.origensImportadas(vistoriaId), ..._emAndamento},
    );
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
          if (arquivo == null) continue;
          // Mesmo tratamento das fotos do app, numa passada: de pé, leve,
          // miniatura e assinatura juntas.
          final proc = await processarFoto(arquivo.path);
          // Foto preta ou com mão na frente: não entra (avisa como erro desta foto; as outras seguem).
          final recusa = proc.recusa;
          if (recusa != null) throw StateError('${recusa.titulo}: não foi incluída.');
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
            assinatura: proc.hash == 0 ? null : proc.hash,
            nitidez: proc.nitidez,
          );
          if (!saida.isClosed) saida.add(foto);
          agrupamento = agrupamento.then((_) => banco.agruparRepetida(foto)).then((_) {}, onError: (_) {});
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
