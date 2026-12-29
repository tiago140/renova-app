import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/medidor_consumo.dart';

void main() {
  test('cpu_pct sai da diferença entre duas leituras; app reaberto não inventa número', () {
    final a = {'cpu_ms': 1000, 'relogio_ms': 0, 'temp': 31.5};
    final b = {'cpu_ms': 31000, 'relogio_ms': 300000, 'temp': 39.0};
    expect(extraConsumo(null, a), {'temp': 31.5});
    expect(extraConsumo(a, b), {'temp': 39.0, 'cpu_pct': 10.0});
    expect(extraConsumo(b, a), {'temp': 31.5});
  });
}
