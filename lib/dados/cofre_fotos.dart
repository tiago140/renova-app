import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// Lado menor da miniatura das grades (px).
const ladoMiniatura = 240;

/// Lado maior do quadro do vídeo (px): a "cara" do vídeo no PDF, na página web do laudo e no painel.
const ladoQuadroVideo = 720;

/// Canal nativo do app (MainActivity.kt): "quadroDoVideo" grava um quadro do vídeo em JPEG.
const _canalAparelho = MethodChannel('br.com.renovavistoria/retorno_camera');

/// Puro (testável): a miniatura fica ao lado da foto, com o mesmo nome base:
/// `.../fotos/abc.jpg` → `.../fotos/abc.mini.jpg`.
String nomeMiniatura(String caminho) => '${p.withoutExtension(caminho)}.mini.jpg';

/// Registro de uma foto (ou vídeo) já gravada com segurança no armazenamento do app.
class FotoSalva {
  final String id;
  final String vistoriaId;
  final String ambiente;
  final String item;

  /// Item da vistoria (ou medidor) a que a foto pertence.
  final String itemId;
  final String caminho;
  final String sha256;
  final int bytes;
  final DateTime capturadaEm;
  final String lente;

  /// 'app' (câmera do app), 'celular' (câmera do próprio celular, devolvida
  /// direto ao app, sem passar pela galeria), 'galeria' (câmera do celular, importada) ou
  /// 'edicao' (versão editada; [origemId] = foto original, que fica guardada).
  final String origem;

  /// Id da foto na galeria (para não importar duas vezes) ou da foto original editada.
  final String? origemId;

  /// 'foto' ou 'video'.
  final String midia;
  final int? duracaoMs;

  /// Impressão digital (fotos repetidas) e nitidez da foto.
  final int? assinatura;
  final double? nitidez;

  /// Grupo de repetidas: id da foto representante (a mais nítida). Nulo = sem repetidas.
  final String? grupoId;

  /// Escondida das telas e do laudo (original de uma foto editada); continua guardada.
  final bool oculta;

  /// O que a foto mostra: "Canto 2", "Tomada", "Defeito: mancha"… (nulo = detalhe livre).
  final String? marcacao;

  const FotoSalva({
    required this.id,
    required this.vistoriaId,
    required this.ambiente,
    required this.item,
    required this.itemId,
    required this.caminho,
    required this.sha256,
    required this.bytes,
    required this.capturadaEm,
    required this.lente,
    this.origem = 'app',
    this.origemId,
    this.marcacao,
    this.midia = 'foto',
    this.duracaoMs,
    this.assinatura,
    this.nitidez,
    this.grupoId,
    this.oculta = false,
  });

  bool get ehVideo => midia == 'video';

  /// Miniaturas já vistas no disco (evita consultar o arquivo a cada redesenho).
  static final _miniaturasProntas = <String>{};

  /// Caminho da miniatura (~240 px) se ela já existe; senão a própria foto.
  /// Vídeo devolve o próprio arquivo (a grade mostra um ícone).
  String get miniatura {
    if (ehVideo) return caminho;
    final mini = nomeMiniatura(caminho);
    if (_miniaturasProntas.contains(mini)) return mini;
    if (File(mini).existsSync()) {
      _miniaturasProntas.add(mini);
      return mini;
    }
    return caminho;
  }

  /// A miniatura já foi gerada.
  bool get temMiniatura => ehVideo || miniatura != caminho;

  /// Foto escondida dentro de um grupo de repetidas (não é a representante).
  bool get repetidaEscondida => grupoId != null && grupoId != id;

  Map<String, Object?> paraMapa() => {
    'id': id,
    'vistoria_id': vistoriaId,
    'ambiente': ambiente,
    'item': item,
    'item_id': itemId,
    'caminho': caminho,
    'sha256': sha256,
    'bytes': bytes,
    'capturada_em': capturadaEm.toUtc().toIso8601String(),
    'lente': lente,
    'origem': origem,
    'origem_id': origemId,
    'marcacao': marcacao,
    'midia': midia,
    'duracao_ms': duracaoMs,
    'assinatura': assinatura,
    'nitidez': nitidez,
    'grupo_id': grupoId,
    'oculta': oculta ? 1 : 0,
  };
}

/// Onde o registro das fotos é guardado (SQLite no app, memória nos testes).
abstract class RegistroFotos {
  Future<void> inserir(FotoSalva foto);
  Future<List<FotoSalva>> pendentesDeEnvio(String vistoriaId);
  Future<void> excluir(String id);
}

/// Grava cada foto de forma que uma queda do app nunca deixe arquivo corrompido
/// nem foto sem registro:
/// 1. escreve em arquivo temporário e força o flush para o disco;
/// 2. calcula o SHA-256 (conferido de novo antes do envio; o servidor confere o MD5 do que recebeu);
/// 3. renomeia para o nome final (operação atômica no mesmo volume);
/// 4. só então registra no banco local, já como pendente de envio.
/// O arquivo original da câmera só é apagado depois de tudo isso
/// (fotos importadas da galeria do celular nunca são apagadas de lá).
class CofreFotos {
  final Directory raiz;
  final RegistroFotos registro;

  CofreFotos({required this.raiz, required this.registro});

  /// Avisado logo depois que cada foto/vídeo fica guardado no celular (arquivo
  /// final + registro no banco): o envio põe na fila e começa a subir na hora.
  /// Falha aqui nunca afeta a foto, que já está guardada.
  static void Function(FotoSalva foto)? aoGuardar;

  /// Grava a partir de um arquivo ([origem]) ou de bytes já processados ([dados]).
  /// [miniatura] e [hashPronto] (SHA-256 de [dados]) vêm do processamento da
  /// foto: com eles não há segunda compressão nem hash na thread de UI.
  Future<FotoSalva> guardar({
    File? origem,
    Uint8List? dados,
    required String id,
    required String vistoriaId,
    required String ambiente,
    required String item,
    required String itemId,
    required String lente,
    DateTime? capturadaEm,
    String origemFoto = 'app',
    String? origemId,
    String? marcacao,
    String midia = 'foto',
    int? duracaoMs,
    int? assinatura,
    double? nitidez,
    bool apagarOrigem = true,
    Uint8List? miniatura,
    String? hashPronto,
    bool oculta = false,
  }) async {
    assert(origem != null || dados != null);
    final destino = arquivoDe(vistoriaId: vistoriaId, id: id, midia: midia);
    await destino.parent.create(recursive: true);
    final temporario = File('${destino.path}.parcial');

    dados ??= await origem!.readAsBytes();
    if (dados.isEmpty) throw StateError('A foto veio vazia da câmera. Tire de novo.');
    // Miniatura pronta já vai para o disco junto com a foto.
    final gravandoMini = midia != 'video' && miniatura != null && miniatura.isNotEmpty
        ? _gravarMiniatura(destino.path, miniatura)
        : null;
    final raf = await temporario.open(mode: FileMode.write);
    try {
      await raf.writeFrom(dados);
      await raf.flush();
    } finally {
      await raf.close();
    }
    final hash = hashPronto ?? sha256.convert(dados).toString();
    // O arquivo gravado tem que ter o tamanho que saiu da câmera; senão (disco cheio, falha de gravação) grava de novo uma vez.
    if (await temporario.length() != dados.length) {
      await temporario.writeAsBytes(dados, flush: true);
      if (await temporario.length() != dados.length) {
        await temporario.delete();
        throw StateError('O celular não gravou a foto inteira (espaço cheio?). Tire de novo.');
      }
    }
    await temporario.rename(destino.path);
    // Miniatura para as grades (falha aqui nunca impede guardar a foto).
    if (midia != 'video') {
      if (gravandoMini == null || !await gravandoMini) await gerarMiniatura(destino.path, dados: dados);
    }

    final foto = FotoSalva(
      id: id,
      vistoriaId: vistoriaId,
      ambiente: ambiente,
      item: item,
      itemId: itemId,
      caminho: destino.path,
      sha256: hash,
      bytes: dados.length,
      capturadaEm: capturadaEm ?? DateTime.now(),
      lente: lente,
      origem: origemFoto,
      origemId: origemId,
      marcacao: marcacao,
      midia: midia,
      duracaoMs: duracaoMs,
      assinatura: assinatura,
      nitidez: nitidez,
      oculta: oculta,
    );
    await registro.inserir(foto);
    try {
      aoGuardar?.call(foto);
    } catch (_) {
      // Só um aviso para o envio; a foto já está guardada.
    }

    if (origem != null && apagarOrigem && p.canonicalize(origem.path) != p.canonicalize(destino.path)) {
      try {
        await origem.delete();
      } on FileSystemException {
        // O arquivo da câmera é temporário do sistema; se não der para apagar, não é perda.
      }
    }
    return foto;
  }

  /// Onde a foto (ou o vídeo) de [id] fica dentro do cofre. Serve também para
  /// saber se uma foto já entrou numa tentativa anterior (ver [FilaFotos]).
  File arquivoDe({required String vistoriaId, required String id, String midia = 'foto'}) =>
      File(p.join(raiz.path, 'vistorias', vistoriaId, 'fotos', '$id.${midia == 'video' ? 'mp4' : 'jpg'}'));

  /// Exclui a foto do celular e do registro (só fotos ainda não enviadas).
  Future<void> excluir(FotoSalva foto) async {
    await registro.excluir(foto.id);
    await apagarArquivos(foto);
  }

  /// Apaga só os arquivos (foto e miniatura); o registro já saiu do banco.
  Future<void> apagarArquivos(FotoSalva foto) async {
    final f = File(foto.caminho);
    if (await f.exists()) await f.delete();
    final mini = File(nomeMiniatura(foto.caminho));
    FotoSalva._miniaturasProntas.remove(mini.path);
    if (await mini.exists()) await mini.delete(); // foto: miniatura; vídeo: quadro do vídeo
  }

  /// Gera a miniatura JPEG (~[ladoMiniatura] px no lado menor) ao lado da foto.
  /// Usa o compressor nativo (rápido); sem ele (testes) usa o pacote image num
  /// isolate. Também serve para fotos antigas, sob demanda. Verdadeiro se gerou.
  static Future<bool> gerarMiniatura(String caminhoFoto, {Uint8List? dados}) async {
    final destino = File(nomeMiniatura(caminhoFoto));
    try {
      Uint8List? mini;
      try {
        mini = dados != null
            ? await FlutterImageCompress.compressWithList(
                dados,
                minWidth: ladoMiniatura,
                minHeight: ladoMiniatura,
                quality: 72,
                keepExif: false,
              )
            : await FlutterImageCompress.compressWithFile(
                caminhoFoto,
                minWidth: ladoMiniatura,
                minHeight: ladoMiniatura,
                quality: 72,
                keepExif: false,
              );
      } catch (_) {
        mini = null;
      }
      if (mini == null || mini.isEmpty) {
        mini = await compute(_miniaturaDart, dados ?? await File(caminhoFoto).readAsBytes());
      }
      if (mini == null) return false;
      final temporario = File('${destino.path}.parcial');
      await temporario.writeAsBytes(mini, flush: true);
      await temporario.rename(destino.path);
      FotoSalva._miniaturasProntas.add(destino.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Quadro do vídeo (poster, pedido do Tiago em 30/10/2026): grava `<vídeo>.mini.jpg` ao lado do vídeo, com um
  /// quadro de 0,5 s (Android: MediaMetadataRetriever, no aparelho, sem plugin). Sobe pela mesma fila das
  /// miniaturas e vira a imagem do vídeo no PDF e na web. Falha (aparelho sem decodificador, testes) devolve
  /// falso e nunca atrapalha o vídeo. Não entra no cache [FotoSalva.miniatura]: na grade do app o vídeo segue com
  /// o ícone.
  static Future<bool> gerarQuadroDoVideo(String caminhoVideo) async {
    try {
      final ok = await _canalAparelho.invokeMethod<bool>('quadroDoVideo', {
        'caminho': caminhoVideo,
        'destino': nomeMiniatura(caminhoVideo),
        'lado': ladoQuadroVideo,
      });
      return ok == true && await File(nomeMiniatura(caminhoVideo)).exists();
    } catch (_) {
      return false;
    }
  }

  /// Grava uma miniatura já pronta (atômico: temporário + renomear).
  static Future<bool> _gravarMiniatura(String caminhoFoto, Uint8List mini) async {
    final destino = File(nomeMiniatura(caminhoFoto));
    try {
      final temporario = File('${destino.path}.parcial');
      await temporario.writeAsBytes(mini, flush: true);
      await temporario.rename(destino.path);
      FotoSalva._miniaturasProntas.add(destino.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Confere se o arquivo no disco ainda bate com o hash gravado.
  static Future<bool> integra(FotoSalva foto) async {
    final f = File(foto.caminho);
    if (!await f.exists()) return false;
    return sha256.convert(await f.readAsBytes()).toString() == foto.sha256;
  }
}

/// Puro (testável): acrescenta a foto recém-gravada à lista da tela, sem reler
/// o banco. Mesma id substitui; senão entra na ordem de captura (a lista vem
/// do banco em ordem crescente de `capturada_em`).
List<FotoSalva> acrescentarFoto(List<FotoSalva> lista, FotoSalva nova) {
  final i = lista.indexWhere((f) => f.id == nova.id);
  if (i >= 0) return [...lista]..[i] = nova;
  var pos = lista.length;
  while (pos > 0 && lista[pos - 1].capturadaEm.isAfter(nova.capturadaEm)) {
    pos--;
  }
  return [...lista]..insert(pos, nova);
}

/// Miniatura em Dart puro (reserva quando o compressor nativo não existe).
Uint8List? _miniaturaDart(Uint8List bytes) {
  final foto = img.decodeImage(bytes);
  if (foto == null) return null;
  final retrato = foto.width <= foto.height;
  final menor = retrato ? foto.width : foto.height;
  final reduzida = menor <= ladoMiniatura
      ? foto
      : (retrato ? img.copyResize(foto, width: ladoMiniatura) : img.copyResize(foto, height: ladoMiniatura));
  return img.encodeJpg(reduzida, quality: 72);
}
