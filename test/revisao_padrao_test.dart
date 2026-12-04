import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/revisao_padrao.dart';

void main() {
  // 03/12/2026: a Revisão padrão não retém mais o envio (nada trava o app). Continua como botão opcional.
  test('concluir não retém o envio final', () {
    RevisaoPadrao.aoConcluir('v1', novaDisponivel: true);
    expect(RevisaoPadrao.retida('v1'), isFalse);
    expect(RevisaoPadrao.feita('v1'), isFalse);
  });

  test('liberar marca como feita', () {
    RevisaoPadrao.liberar('v3');
    expect(RevisaoPadrao.retida('v3'), isFalse);
    expect(RevisaoPadrao.feita('v3'), isTrue);
  });

  test('reabrir pede a revisão de novo (opcional)', () {
    RevisaoPadrao.liberar('v4');
    RevisaoPadrao.reabrir('v4');
    expect(RevisaoPadrao.feita('v4'), isFalse);
    expect(RevisaoPadrao.retida('v4'), isFalse);
  });
}
