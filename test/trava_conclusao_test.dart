import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/trava_conclusao.dart';

void main() {
  test('texto de preenchimento', () {
    expect(textoDePreenchimento('Sistema.'), isTrue);
    expect(textoDePreenchimento('ok'), isTrue);
    expect(textoDePreenchimento('....'), isTrue);
    expect(textoDePreenchimento(''), isFalse);
    expect(textoDePreenchimento('Pintura nova na cor branca, em bom estado.'), isFalse);
  });
  test('palavra de preenchimento (aviso na hora) não pega texto pela metade', () {
    expect(palavraDePreenchimento('Sistema.'), isTrue);
    expect(palavraDePreenchimento('Si'), isFalse);
    expect(palavraDePreenchimento(''), isFalse);
  });
}
