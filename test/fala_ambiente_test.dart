import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/fala_ambiente.dart';

const itens = ['Porta', 'Porta de entrada', 'Parede', 'Piso', 'Janela', 'Tomada', 'Lâmpada'];

void main() {
  test('separa pelos nomes, aceita plural e acento, e o nome comprido ganha', () {
    final r = distribuirFala(
        'bom vamos lá, a porta de entrada está arranhada, as paredes com pintura branca e o piso de cerâmica trincado. '
        'Lampadas funcionando',
        itens);
    expect(r.porItem[1], 'A porta de entrada está arranhada.');
    expect(r.porItem[2], 'As paredes com pintura branca.');
    expect(r.porItem[3], 'O piso de cerâmica trincado.');
    expect(r.porItem[6], 'Lampadas funcionando.');
    expect(r.porItem.containsKey(0), isFalse);
    expect(r.sobra, 'Bom vamos lá.');
  });

  test('item citado dentro da frase de outro não corta; no começo da frase corta', () {
    final r = distribuirFala('tomada da parede quebrada, na janela falta o trinco', itens);
    expect(r.porItem[5], 'Tomada da parede quebrada.');
    expect(r.porItem[4], 'Na janela falta o trinco.');
    expect(r.porItem.length, 2);
  });

  test('"e na porta" começa a porta (não fica no item anterior)', () {
    final r = distribuirFala('o piso está lascado e na porta a fechadura está dura', itens);
    expect(r.porItem[3], 'O piso está lascado.');
    expect(r.porItem[0], 'Na porta a fechadura está dura.');
  });

  test('o mesmo item duas vezes junta; sem item nenhum, tudo é sobra', () {
    expect(distribuirFala('piso riscado. porta boa. piso manchado', itens).porItem[3], 'Piso riscado. Piso manchado.');
    final nada = distribuirFala('tudo certo por aqui', itens);
    expect(nada.porItem, isEmpty);
    expect(nada.sobra, 'Tudo certo por aqui.');
  });
}
