import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/telas/ambiente_item_page.dart';

void main() {
  test('conta as negações (o corretor não pode mudar o número delas)', () {
    expect(negacoes('Porta não está ok, sem manchas.'), 2);
    expect(negacoes('Porta em bom estado.'), 0);
    expect(negacoes('Nenhum dano. Não há vazamento.'), 2);
  });
}
