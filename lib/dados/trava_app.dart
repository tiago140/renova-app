import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import 'retorno_camera.dart';

/// Situação da trava do app.
enum EstadoTrava {
  /// Aberto: o vistoriador já confirmou o bloqueio do celular.
  livre,

  /// Pede a digital / PIN / padrão / senha do celular para mostrar as vistorias.
  bloqueada,

  /// Celular sem bloqueio de tela: sem ele, o Android não protege (criptografa) os
  /// arquivos do app com a senha do aparelho. O app só abre depois de criar um.
  semBloqueioTela,
}

/// Trava do app com o bloqueio do próprio celular (digital, rosto, PIN, padrão ou senha).
///
/// - Ao abrir o app e ao voltar depois de [ausenciaMaxima] fora, pede o bloqueio.
/// - Saídas do próprio trabalho (câmera do celular, escolher PDF, bolha "Voltar ao Renova")
///   avisam antes com [saindoParaOutroApp] e não travam na volta.
/// - Celular sem bloqueio de tela: o app pede para criar um (é ele que liga a
///   criptografia do Android para a pasta do app, onde ficam as fotos e o banco).
class TravaApp {
  TravaApp._();

  static final instancia = TravaApp._();

  /// Tempo fora do app que faz pedir o bloqueio de novo.
  static const ausenciaMaxima = Duration(minutes: 5);

  final estado = ValueNotifier<EstadoTrava>(EstadoTrava.livre);

  bool _iniciada = false;
  bool _confirmando = false;
  bool _saidaDoTrabalho = false;
  DateTime? _saiuEm;
  AppLifecycleListener? _vigia;

  /// Testes: liga/desliga sem o Android.
  @visibleForTesting
  static bool desligadaNosTestes = false;

  bool get _ativa => !kIsWeb && Platform.isAndroid && !desligadaNosTestes;

  /// Chamar no main, antes do runApp. Já começa travado (no Android).
  Future<void> iniciar() async {
    if (_iniciada || !_ativa) return;
    _iniciada = true;
    estado.value = await Aparelho.temBloqueioTela() ? EstadoTrava.bloqueada : EstadoTrava.semBloqueioTela;
    _vigia = AppLifecycleListener(onHide: _aoSair, onPause: _aoSair, onResume: _aoVoltar);
  }

  /// Avisar antes de abrir a câmera do celular, o seletor de arquivos ou a bolha:
  /// a volta seguinte não pede o bloqueio.
  void saindoParaOutroApp() => _saidaDoTrabalho = true;

  void _aoSair() {
    if (_confirmando) return; // a própria tela do bloqueio tira o app da frente
    _saiuEm ??= DateTime.now();
  }

  Future<void> _aoVoltar() async {
    if (_confirmando) return;
    final saiu = _saiuEm;
    _saiuEm = null;
    final doTrabalho = _saidaDoTrabalho || RetornoCamera.ativa;
    _saidaDoTrabalho = false;
    if (estado.value == EstadoTrava.semBloqueioTela) {
      // Pode ter acabado de criar o bloqueio nas configurações.
      if (await Aparelho.temBloqueioTela()) {
        estado.value = EstadoTrava.bloqueada;
        unawaited(desbloquear());
      }
      return;
    }
    if (estado.value != EstadoTrava.livre || saiu == null || doTrabalho) return;
    if (DateTime.now().difference(saiu) >= ausenciaMaxima) estado.value = EstadoTrava.bloqueada;
  }

  /// Abre a tela do sistema (digital/PIN). Verdadeiro se liberou.
  Future<bool> desbloquear() async {
    if (!_ativa) {
      estado.value = EstadoTrava.livre;
      return true;
    }
    if (_confirmando) return false;
    _confirmando = true;
    try {
      final r = await Aparelho.confirmarBloqueio('Renova Vistoria', 'Confirme o bloqueio do celular para ver as vistorias');
      switch (r) {
        case 'ok':
          estado.value = EstadoTrava.livre;
          return true;
        case 'semBloqueio':
          estado.value = EstadoTrava.semBloqueioTela;
          return false;
        default:
          return false;
      }
    } finally {
      // A volta da tela do sistema dispara onResume logo depois: ignora essa.
      Timer(const Duration(milliseconds: 800), () => _confirmando = false);
      _saiuEm = null;
    }
  }

  @visibleForTesting
  void parar() {
    _vigia?.dispose();
    _vigia = null;
    _iniciada = false;
    estado.value = EstadoTrava.livre;
  }
}
