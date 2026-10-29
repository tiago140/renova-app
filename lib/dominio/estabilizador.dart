import 'dart:math' as math;

/// Decide quando o celular "parou de tremer" para o disparo automático.
///
/// Recebe as leituras do acelerômetro (sem gravidade, m/s²) e do giroscópio
/// (rad/s). Considera estável quando todas as leituras da última [janela]
/// ficaram abaixo dos limites. Sem lógica de câmera aqui: testável sem celular.
class DetectorEstabilidade {
  final Duration janela;
  final double limiteAceleracao;
  final double limiteGiro;

  final _amostras = <({DateTime t, double acel, double giro})>[];
  double _ultimaAcel = 0;
  double _ultimoGiro = 0;

  DetectorEstabilidade({
    this.janela = const Duration(milliseconds: 350),
    this.limiteAceleracao = 0.35,
    this.limiteGiro = 0.12,
  });

  void aceleracao(double x, double y, double z, DateTime t) {
    _ultimaAcel = _modulo(x, y, z);
    _registrar(t);
  }

  void giro(double x, double y, double z, DateTime t) {
    _ultimoGiro = _modulo(x, y, z);
    _registrar(t);
  }

  void _registrar(DateTime t) {
    _amostras.add((t: t, acel: _ultimaAcel, giro: _ultimoGiro));
    final corte = t.subtract(janela * 2);
    _amostras.removeWhere((a) => a.t.isBefore(corte));
  }

  /// Estável = há leituras cobrindo a janela inteira e nenhuma passou do limite.
  bool estavel(DateTime agora) {
    if (_amostras.isEmpty) return false;
    final inicio = agora.subtract(janela);
    if (_amostras.first.t.isAfter(inicio)) return false;
    return _amostras
        .where((a) => !a.t.isBefore(inicio))
        .every((a) => a.acel <= limiteAceleracao && a.giro <= limiteGiro);
  }

  /// 0 = muito tremido, 1 = parado (para a barrinha do visor).
  double firmeza() {
    if (_amostras.isEmpty) return 0;
    final a = _amostras.last;
    final r = math.max(a.acel / limiteAceleracao, a.giro / limiteGiro);
    return (1 - (r - 1) / 3).clamp(0.0, 1.0);
  }

  static double _modulo(double x, double y, double z) => math.sqrt(x * x + y * y + z * z);
}
