part of 'editor_foto_page.dart';

// ============================================================================
// Salvamento em segundo plano.
// ============================================================================

/// Grava a edição: desenha no tamanho final, faz o JPEG uma vez só e guarda no
/// cofre (que calcula o SHA-256). Não roda o processamento da câmera de novo:
/// a foto de origem já está reduzida e na posição certa.
Future<FotoSalva?> salvarEdicao(Servicos servicos, FotoSalva original, Edicao edicao,
    {ScaffoldMessengerState? avisos}) async {
  edicoesEmAndamento.value = {...edicoesEmAndamento.value, original.id: edicao};
  try {
    final (jpeg, assinatura) = await renderizarEdicao(edicao);
    final nova = await servicos.cofre.guardar(
      dados: jpeg,
      id: const Uuid().v4(),
      vistoriaId: original.vistoriaId,
      ambiente: original.ambiente,
      item: original.item,
      itemId: original.itemId,
      lente: original.lente,
      capturadaEm: original.capturadaEm,
      origemFoto: 'edicao',
      origemId: original.id,
      // Atalho de defeito usado = foto marcada com o defeito (já na gravação).
      marcacao: marcacaoDaEdicao(original.marcacao, edicao.defeitos),
      assinatura: assinatura,
      // As marcações quase não mudam a nitidez: vale a da original.
      nitidez: original.nitidez,
    );
    await servicos.banco.ocultar(original.id);
    avisos?.showSnackBar(const SnackBar(
        content: Text('Foto editada salva. A original continua guardada.'), duration: Duration(seconds: 2)));
    return nova;
  } catch (e) {
    avisos?.showSnackBar(SnackBar(content: Text('Não foi possível salvar a edição: $e')));
    return null;
  } finally {
    edicoesEmAndamento.value = {...edicoesEmAndamento.value}..remove(original.id);
  }
}

// ============================================================================
// Gravação: desenho no tamanho final + JPEG.
// ============================================================================

/// Desenha foto + marcações no tamanho final e devolve (JPEG, impressão digital).
Future<(Uint8List, int)> renderizarEdicao(Edicao e) async {
  final original = e.tamanhoOriginal;
  final (largura, altura, fator) = tamanhoFinal(original, e.giro);
  // Já decodifica no tamanho final: nada de foto gigante na memória.
  final codec = await ui.instantiateImageCodec(
    e.bytes,
    targetWidth: (original.width * fator).round(),
    targetHeight: (original.height * fator).round(),
  );
  final quadro = await codec.getNextFrame();
  codec.dispose();
  final imagem = quadro.image;

  final girado = e.tamanhoGirado;
  final gravador = ui.PictureRecorder();
  final canvas = Canvas(gravador);
  canvas.scale(fator);
  canvas.save();
  switch (e.giro) {
    case 1:
      canvas.translate(girado.width, 0);
      canvas.rotate(math.pi / 2);
    case 2:
      canvas.translate(girado.width, girado.height);
      canvas.rotate(math.pi);
    case 3:
      canvas.translate(0, girado.height);
      canvas.rotate(-math.pi / 2);
  }
  canvas.drawImageRect(
    imagem,
    Rect.fromLTWH(0, 0, imagem.width.toDouble(), imagem.height.toDouble()),
    Offset.zero & original,
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();
  for (final m in e.marcas) {
    desenharMarca(canvas, m, original.longestSide, girado);
  }
  final foto = await gravador.endRecording().toImage(largura, altura);
  imagem.dispose();
  final rgba = await foto.toByteData(format: ui.ImageByteFormat.rawRgba);
  foto.dispose();
  if (rgba == null) throw StateError('Falha ao ler a imagem editada');

  // Fora da tela (outro isolate): BMP cru + impressão digital (dHash).
  final (bmp, hash) = await compute(_prepararBmp, (rgba.buffer.asUint8List(), largura, altura));
  try {
    // JPEG nativo do celular, uma vez só (BMP não tem compressão: decodificar é imediato).
    final jpeg = await FlutterImageCompress.compressWithList(
      bmp,
      minWidth: largura,
      minHeight: altura,
      quality: 88,
      autoCorrectionAngle: false,
      keepExif: false,
      format: CompressFormat.jpeg,
    );
    if (jpeg.isEmpty) throw StateError('JPEG vazio');
    return (jpeg, hash);
  } catch (_) {
    // Sem o plugin (testes) ou se o nativo falhar: JPEG em Dart, em outro isolate.
    return (await compute(_jpegEmDart, (rgba.buffer.asUint8List(), largura, altura)), hash);
  }
}

(Uint8List, int) _prepararBmp((Uint8List, int, int) entrada) {
  final (rgba, w, h) = entrada;
  return (bmpDeRgba(rgba, w, h), dHashDeRgba(rgba, w, h));
}

Uint8List _jpegEmDart((Uint8List, int, int) entrada) {
  final (rgba, w, h) = entrada;
  final imagem = img.Image.fromBytes(width: w, height: h, bytes: rgba.buffer, numChannels: 4, order: img.ChannelOrder.rgba);
  return img.encodeJpg(imagem, quality: 88);
}

/// BMP 24 bits (linhas de baixo para cima, alinhadas a 4 bytes) a partir de RGBA.
Uint8List bmpDeRgba(Uint8List rgba, int w, int h) {
  final linha = (w * 3 + 3) & ~3;
  final tamanhoPixels = linha * h;
  final out = Uint8List(54 + tamanhoPixels);
  final cab = ByteData.view(out.buffer);
  out[0] = 0x42; // 'B'
  out[1] = 0x4D; // 'M'
  cab.setUint32(2, out.length, Endian.little);
  cab.setUint32(10, 54, Endian.little);
  cab.setUint32(14, 40, Endian.little);
  cab.setInt32(18, w, Endian.little);
  cab.setInt32(22, h, Endian.little);
  cab.setUint16(26, 1, Endian.little);
  cab.setUint16(28, 24, Endian.little);
  cab.setUint32(34, tamanhoPixels, Endian.little);
  cab.setInt32(38, 2835, Endian.little); // 72 dpi
  cab.setInt32(42, 2835, Endian.little);
  for (var y = 0; y < h; y++) {
    var o = 54 + (h - 1 - y) * linha;
    var i = y * w * 4;
    for (var x = 0; x < w; x++, i += 4) {
      out[o++] = rgba[i + 2];
      out[o++] = rgba[i + 1];
      out[o++] = rgba[i];
    }
  }
  return out;
}

/// Impressão digital (dHash 9×8 em cinza, média por bloco) direto dos pixels:
/// a mesma ideia do processamento da câmera, sem decodificar JPEG de novo.
int dHashDeRgba(Uint8List rgba, int w, int h) {
  final soma = List<double>.filled(72, 0);
  final conta = List<int>.filled(72, 0);
  // Um pixel a cada 2 em cada direção basta para a média de 72 blocos.
  for (var y = 0; y < h; y += 2) {
    final by = y * 8 ~/ h;
    for (var x = 0; x < w; x += 2) {
      final i = (y * w + x) * 4;
      final k = by * 9 + x * 9 ~/ w;
      soma[k] += rgba[i] * 0.299 + rgba[i + 1] * 0.587 + rgba[i + 2] * 0.114;
      conta[k]++;
    }
  }
  var hash = 0;
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      final a = soma[y * 9 + x] / math.max(1, conta[y * 9 + x]);
      final b = soma[y * 9 + x + 1] / math.max(1, conta[y * 9 + x + 1]);
      hash = (hash << 1) | (a > b ? 1 : 0);
    }
  }
  return hash;
}
