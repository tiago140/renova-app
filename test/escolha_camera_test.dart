import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/escolha_camera.dart';
import 'package:renova_vistoria/dados/processador_foto.dart';

void main() {
  CameraEscolhida usar(ModoCamera m, {bool veTudo = true, int falhas = 0, bool tem = true}) =>
      cameraParaUsar(modo: m, veTodasAsFotos: veTudo, falhasSeguidas: falhas, temCameraDoCelular: tem);

  test('automático: a do celular onde ele libera as fotos; onde não libera, a do app', () {
    expect(usar(ModoCamera.automatico), CameraEscolhida.celular);
    expect(usar(ModoCamera.automatico, veTudo: false), CameraEscolhida.app);
  });

  test('"do celular" vale mesmo sem a liberação (é pedida no caminho), mas cai para a do app se não abrir', () {
    expect(usar(ModoCamera.celular, veTudo: false), CameraEscolhida.celular);
    for (final m in [ModoCamera.celular, ModoCamera.automatico]) {
      expect(usar(m, falhas: limiteFalhasCameraCelular), CameraEscolhida.app);
      expect(usar(m, tem: false), CameraEscolhida.app);
    }
  });

  test('"do app" sempre a do app', () {
    expect(usar(ModoCamera.app), CameraEscolhida.app);
  });

  test('aviso de foto tremida só com nitidez medida e baixa', () {
    expect(fotoTalvezTremida(0), isFalse);
    expect(fotoTalvezTremida(nitidezMinima - 1), isTrue);
    expect(fotoTalvezTremida(nitidezMinima + 50), isFalse);
  });
}
