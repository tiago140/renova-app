import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';

import '../dominio/mao_na_foto.dart';

/// Reconhecedor de imagens do celular (ML Kit, modelo que vem no app, sem internet). Um só para o app inteiro.
ImageLabeler? _rotulador;

/// A foto em [caminho] tem mão ou dedo na frente? Qualquer falha do detector (celular sem suporte, arquivo
/// ilegível) responde `false`: a foto segue como antes, nunca trava a vistoria.
Future<bool> detectarMao(String caminho) async {
  try {
    final r = _rotulador ??= ImageLabeler(options: ImageLabelerOptions(confidenceThreshold: 0.5));
    final rotulos = await r.processImage(InputImage.fromFilePath(caminho));
    return maoNaFoto(rotulos.map((l) => (l.label, l.confidence)));
  } catch (_) {
    return false;
  }
}

var _vez = 0;

/// O mesmo, sobre a foto já REDUZIDA: abrir a original do sensor (12 a 50 MP) de novo só para isto pesava no
/// processador, e o reconhecedor trabalha numa imagem pequena de qualquer jeito (Xiaomi esquentando, 01/01/2027).
Future<bool> detectarMaoNaReduzida(Uint8List jpeg) async {
  final arquivo = File('${Directory.systemTemp.path}/mao_${DateTime.now().microsecondsSinceEpoch}_${_vez++}.jpg');
  try {
    await arquivo.writeAsBytes(jpeg);
    return await detectarMao(arquivo.path);
  } catch (_) {
    return false;
  } finally {
    try {
      await arquivo.delete();
    } catch (_) {}
  }
}
