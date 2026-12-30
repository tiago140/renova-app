import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/desempenho.dart';

void main() {
  test('celular quente prepara no máximo 2 fotos; frio ou sem leitura, como antes', () {
    expect(paralelismoComCalor(3, null), 3);
    expect(paralelismoComCalor(3, {'termico': 0, 'temp': 33.0}), 3);
    expect(paralelismoComCalor(3, {'termico': 2}), 2);
    expect(paralelismoComCalor(3, {'temp': 41.5}), 2);
    expect(paralelismoComCalor(1, {'temp': 45.0}), 1);
  });
}
