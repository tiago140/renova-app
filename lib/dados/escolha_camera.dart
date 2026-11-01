import 'dart:io';

import 'package:flutter/foundation.dart';

import 'desempenho.dart';
import 'preferencias.dart';

/// Qual câmera o vistoriador quer (Perfil › Câmera).
enum ModoCamera {
  /// O app decide: a do celular; em aparelho lento ou se ela falhar, a do app.
  automatico,

  /// Sempre a câmera do próprio celular (se ela falhar, cai para a do app).
  celular,

  /// Sempre a câmera do app.
  app,
}

/// Câmera que vai abrir agora.
enum CameraEscolhida { celular, app }

String rotuloModoCamera(ModoCamera m) => switch (m) {
      ModoCamera.automatico => 'Auto',
      ModoCamera.celular => 'Do celular',
      ModoCamera.app => 'Do app',
    };

/// Seguidas vezes em que a câmera do celular voltou sem foto quase na hora
/// (não abriu de verdade) até o app passar a usar a câmera dele.
const limiteFalhasCameraCelular = 3;

/// Voltar sem foto em menos que isso = a câmera do celular nem abriu
/// (o vistoriador que desiste demora mais que isso).
const voltaRapidaSemFoto = Duration(milliseconds: 1500);

/// Puro (testável): qual câmera abrir.
/// - "Do app" → do app.
/// - Sem app de câmera no celular, ou falhou [limiteFalhasCameraCelular] vezes
///   seguidas → do app (mesmo em "Do celular": o vistoriador nunca fica sem câmera).
/// - "Automático" em celular lento/antigo ([Nivel.lento]) → do app (abre na
///   hora, resolução certa e estabilizador).
/// - Senão → a do celular (melhor qualidade e já conhecida).
CameraEscolhida cameraParaUsar({
  required ModoCamera modo,
  required Nivel nivel,
  required int falhasSeguidas,
  bool temCameraDoCelular = true,
}) {
  if (modo == ModoCamera.app || !temCameraDoCelular) return CameraEscolhida.app;
  if (falhasSeguidas >= limiteFalhasCameraCelular) return CameraEscolhida.app;
  // A câmera do celular grava a foto na galeria do aparelho (o app de câmera do Android faz isso sozinho).
  // Regra do dono (01/11/2026): nada de foto na galeria. Por isso o automático usa SEMPRE a câmera do app
  // (pasta privada); a do celular só quando o vistoriador escolhe "Do celular", e o app apaga da galeria o que importou.
  if (modo == ModoCamera.automatico) return CameraEscolhida.app;
  return CameraEscolhida.celular;
}

/// Puro (testável): a volta da câmera do celular conta como falha?
/// Só quando voltou sem foto e rápido demais para ter sido o vistoriador.
bool voltaContaComoFalha({required bool veioFoto, required Duration demorou}) =>
    !veioFoto && demorou < voltaRapidaSemFoto;

/// Escolha da câmera guardada no celular, falhas seguidas da câmera do
/// celular e o "abrir de novo sozinha" da tela ponte.
class EscolhaCamera extends ChangeNotifier {
  EscolhaCamera._();
  static final instancia = EscolhaCamera._();

  static const _modo = 'camera.modo';
  static const _falhas = 'camera.falhas_celular';
  static const _reabrir = 'camera.reabrir_sozinha';

  ModoCamera get modo =>
      ModoCamera.values.where((m) => m.name == Preferencias.instancia.lerTexto(_modo)).firstOrNull ??
      ModoCamera.automatico;

  set modo(ModoCamera m) {
    Preferencias.instancia.gravarTexto(_modo, m.name);
    // Escolheu de novo: a câmera do celular ganha outra chance.
    Preferencias.instancia.gravarInt(_falhas, 0);
    notifyListeners();
  }

  int get falhasSeguidas => Preferencias.instancia.lerInt(_falhas);

  void registrarFalha() {
    Preferencias.instancia.gravarInt(_falhas, falhasSeguidas + 1);
    notifyListeners();
  }

  /// A câmera do celular desistiu de vez (sem app de câmera, erro do sistema).
  void marcarIndisponivel() {
    Preferencias.instancia.gravarInt(_falhas, limiteFalhasCameraCelular);
    notifyListeners();
  }

  void registrarSucesso() {
    if (falhasSeguidas != 0) Preferencias.instancia.gravarInt(_falhas, 0);
  }

  /// Depois de cada foto, a câmera do celular abre de novo sozinha (padrão: sim).
  bool get reabrirSozinha => Preferencias.instancia.lerBool(_reabrir, padrao: true);

  set reabrirSozinha(bool v) {
    Preferencias.instancia.gravarBool(_reabrir, v);
    notifyListeners();
  }

  /// Câmera para a próxima foto (a do celular só existe no Android).
  CameraEscolhida decidir() => cameraParaUsar(
        modo: modo,
        nivel: Desempenho.instancia.nivel,
        falhasSeguidas: falhasSeguidas,
        temCameraDoCelular: !kIsWeb && Platform.isAndroid,
      );

  /// Texto curto do Perfil: o que vale agora neste celular.
  String get explicacao {
    final agora = decidir();
    return switch (modo) {
      ModoCamera.app => 'Sempre a câmera do app.',
      ModoCamera.celular when agora == CameraEscolhida.app =>
        'A câmera do celular falhou aqui; usando a do app. Escolha de novo para tentar outra vez.',
      ModoCamera.celular => 'A câmera do próprio celular, com a volta rápida para o app.',
      ModoCamera.automatico when agora == CameraEscolhida.app =>
        'Este celular é mais lento (ou a câmera dele falhou): usando a câmera do app.',
      ModoCamera.automatico => 'A câmera do próprio celular; se ela falhar, a do app.',
    };
  }
}
