import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'trava_app.dart';

/// A câmera do sistema não existe ou deu erro (não adianta insistir).
class CameraSistemaIndisponivel implements Exception {
  final String motivo;
  const CameraSistemaIndisponivel(this.motivo);

  @override
  String toString() => motivo;
}

/// Câmera do próprio celular (o app de câmera do sistema), uma foto por vez.
///
/// A foto volta direto para a pasta temporária PRIVADA do app (o Android
/// grava no arquivo que o app indica) — não passa pela galeria nem pelo DCIM.
/// O cofre copia para a pasta da vistoria e o temporário é apagado.
class CameraSistema {
  CameraSistema._();

  static final _picker = ImagePicker();

  /// Abre a câmera do celular. Caminho da foto, ou nulo se o vistoriador
  /// voltou sem tirar. Sem app de câmera / erro → [CameraSistemaIndisponivel].
  static Future<String?> tirar() async {
    TravaApp.instancia.saindoParaOutroApp();
    try {
      final f = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        requestFullMetadata: false,
      );
      return f?.path;
    } on PlatformException catch (e) {
      throw CameraSistemaIndisponivel(e.message ?? e.code);
    } on MissingPluginException {
      throw const CameraSistemaIndisponivel('Câmera do celular indisponível');
    }
  }

  /// O Android pode fechar o app enquanto a câmera do celular está aberta
  /// (celular com pouca memória). Na volta, a foto fica guardada aqui.
  static Future<String?> recuperarPerdida() async {
    try {
      final r = await _picker.retrieveLostData();
      if (r.isEmpty) return null;
      return r.file?.path ?? r.files?.firstOrNull?.path;
    } catch (_) {
      return null;
    }
  }
}
