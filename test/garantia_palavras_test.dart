import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/coerencia.dart';

void main() {
  test('garantia que pede tudo novo acha velho/usado/danificado', () {
    expect(palavraProibidaNaGarantia('Paredes com pintura usada', 'fianca'), 'usada');
    expect(palavraProibidaNaGarantia('Porta danificada no canto', 'loft'), 'danificada');
    expect(palavraProibidaNaGarantia('Piso Velho e trincado', 'credaluga'), 'Velho');
  });
  test('sem garantia ou palavra parecida: nada', () {
    expect(palavraProibidaNaGarantia('Paredes com pintura usada', ''), isNull);
    expect(palavraProibidaNaGarantia('Paredes com pintura usada', 'fiador'), isNull);
    expect(palavraProibidaNaGarantia('Paredes com pintura nova, em bom estado', 'fianca'), isNull);
    expect(palavraProibidaNaGarantia('Usadinho não é palavra da regra', 'fianca'), isNull);
  });
}
