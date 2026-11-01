import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/revisao_padrao.dart';

void main() {
  test('concluir retém o envio final quando a Nova está disponível', () {
    RevisaoPadrao.aoConcluir('v1', novaDisponivel: true);
    expect(RevisaoPadrao.retida('v1'), isTrue);
    expect(RevisaoPadrao.feita('v1'), isFalse);
  });

  test('sem Nova não retém (nunca fica preso)', () {
    RevisaoPadrao.aoConcluir('v2', novaDisponivel: false);
    expect(RevisaoPadrao.retida('v2'), isFalse);
  });

  test('liberar solta o envio e marca como feita; concluir depois não retém de novo', () {
    RevisaoPadrao.aoConcluir('v3', novaDisponivel: true);
    RevisaoPadrao.liberar('v3');
    expect(RevisaoPadrao.retida('v3'), isFalse);
    expect(RevisaoPadrao.feita('v3'), isTrue);
    RevisaoPadrao.aoConcluir('v3', novaDisponivel: true);
    expect(RevisaoPadrao.retida('v3'), isFalse);
  });

  test('reabrir pede a revisão de novo', () {
    RevisaoPadrao.liberar('v4');
    RevisaoPadrao.reabrir('v4');
    expect(RevisaoPadrao.feita('v4'), isFalse);
    RevisaoPadrao.aoConcluir('v4', novaDisponivel: true);
    expect(RevisaoPadrao.retida('v4'), isTrue);
  });
}
