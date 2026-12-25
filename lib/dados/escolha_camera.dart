import 'dart:io';

import 'package:flutter/foundation.dart';

import '../dominio/acesso_fotos.dart';
import 'importador_galeria.dart';
import 'preferencias.dart';

/// Qual câmera o vistoriador quer (Perfil › Câmera).
enum ModoCamera {
  /// O app decide: a do celular onde ele permite; onde não permite (ou se ela falhar), a do app.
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
      ModoCamera.app => 'Do Renova',
    };

/// Marca de que a câmera do celular não abriu neste aparelho: o app passa a usar a câmera dele.
const limiteFalhasCameraCelular = 3;

/// Puro (testável): qual câmera abrir (Tiago, 24/12/2026: "aonde permitir, usar diretamente a câmera do celular").
/// - "Do app" → do app.
/// - Sem app de câmera no celular, ou falhou [limiteFalhasCameraCelular] vezes seguidas → do app (mesmo em "Do
///   celular": o vistoriador nunca fica sem câmera).
/// - "Automático" → a do celular quando o Renova enxerga todas as fotos ([veTodasAsFotos]): só assim elas entram
///   sozinhas no item e saem da galeria. Sem essa liberação, a do app.
/// - "Do celular" → a do celular; se faltar a liberação, ela é pedida no caminho.
CameraEscolhida cameraParaUsar({
  required ModoCamera modo,
  required int falhasSeguidas,
  required bool veTodasAsFotos,
  bool temCameraDoCelular = true,
}) {
  if (modo == ModoCamera.app || !temCameraDoCelular) return CameraEscolhida.app;
  if (falhasSeguidas >= limiteFalhasCameraCelular) return CameraEscolhida.app;
  return modo == ModoCamera.celular || veTodasAsFotos ? CameraEscolhida.celular : CameraEscolhida.app;
}

/// Escolha da câmera guardada no celular e se a câmera do próprio celular deixou de abrir.
class EscolhaCamera extends ChangeNotifier {
  EscolhaCamera._();
  static final instancia = EscolhaCamera._();

  static const _modo = 'camera.modo';
  static const _falhas = 'camera.falhas_celular';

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

  /// A câmera do celular desistiu de vez (sem app de câmera, erro do sistema).
  void marcarIndisponivel() {
    Preferencias.instancia.gravarInt(_falhas, limiteFalhasCameraCelular);
    notifyListeners();
  }

  /// Câmera para a próxima foto (a do celular só existe no Android). Nunca lança erro: na dúvida, a do app.
  Future<CameraEscolhida> decidir() async {
    if (kIsWeb || !Platform.isAndroid) return CameraEscolhida.app;
    if (modo == ModoCamera.app) return CameraEscolhida.app;
    var veTudo = false;
    try {
      veTudo = (await ImportadorGaleria.conferirAcesso()).acesso == AcessoFotos.total;
    } catch (_) {}
    return cameraParaUsar(modo: modo, falhasSeguidas: falhasSeguidas, veTodasAsFotos: veTudo);
  }

  /// Texto curto do Perfil: o que vale agora neste celular ([agora] = resposta de [decidir]).
  String explicacao(CameraEscolhida agora) => switch (modo) {
        ModoCamera.app => 'Sempre a câmera do Renova: foto inteira, 1× e 0,5 sem aproximar.',
        ModoCamera.celular when agora == CameraEscolhida.app =>
          'A câmera do celular falhou aqui; usando a do Renova. Escolha de novo para tentar outra vez.',
        ModoCamera.celular => 'Abre direto a câmera do próprio celular. As fotos entram sozinhas no item.',
        ModoCamera.automatico when agora == CameraEscolhida.app =>
          'Este celular ainda não libera todas as fotos para o Renova: usando a câmera do Renova. Libere em Preparar o celular.',
        ModoCamera.automatico => 'Abre direto a câmera do próprio celular. Se ela falhar, abre a do Renova.',
      };
}
