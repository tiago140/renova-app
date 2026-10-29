import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/desempenho.dart';
import 'package:renova_vistoria/dados/escolha_camera.dart';
import 'package:renova_vistoria/dados/processador_foto.dart';

void main() {
  CameraEscolhida usar(ModoCamera m, {Nivel n = Nivel.rapido, int falhas = 0, bool tem = true}) =>
      cameraParaUsar(modo: m, nivel: n, falhasSeguidas: falhas, temCameraDoCelular: tem);

  test('automático: celular em aparelho bom, app em aparelho lento/antigo', () {
    expect(usar(ModoCamera.automatico), CameraEscolhida.celular);
    expect(usar(ModoCamera.automatico, n: Nivel.medio), CameraEscolhida.celular);
    expect(usar(ModoCamera.automatico, n: Nivel.lento), CameraEscolhida.app);
  });

  test('"do celular" vale até em aparelho lento, mas cai para a do app se falhar ou não existir', () {
    expect(usar(ModoCamera.celular, n: Nivel.lento), CameraEscolhida.celular);
    expect(usar(ModoCamera.celular, falhas: limiteFalhasCameraCelular - 1), CameraEscolhida.celular);
    expect(usar(ModoCamera.celular, falhas: limiteFalhasCameraCelular), CameraEscolhida.app);
    expect(usar(ModoCamera.celular, tem: false), CameraEscolhida.app);
  });

  test('"do app" sempre a do app', () {
    expect(usar(ModoCamera.app), CameraEscolhida.app);
  });

  test('volta sem foto só conta como falha quando é rápida demais', () {
    expect(voltaContaComoFalha(veioFoto: false, demorou: const Duration(milliseconds: 300)), isTrue);
    expect(voltaContaComoFalha(veioFoto: false, demorou: const Duration(seconds: 5)), isFalse);
    expect(voltaContaComoFalha(veioFoto: true, demorou: const Duration(milliseconds: 300)), isFalse);
  });

  test('aviso de foto tremida só com nitidez medida e baixa', () {
    expect(fotoTalvezTremida(0), isFalse);
    expect(fotoTalvezTremida(nitidezMinima - 1), isTrue);
    expect(fotoTalvezTremida(nitidezMinima + 50), isFalse);
  });
}
