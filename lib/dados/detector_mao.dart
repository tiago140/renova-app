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
