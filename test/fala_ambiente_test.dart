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

  test('o que o ambiente não tem vira item novo, em subitem de Paredes ou Piso', () {
    const sala = ['Teto', 'Paredes', 'Porta', 'Janela', 'Piso'];
    final r = distribuirFala('armário embutido de madeira em bom estado', sala);
    expect(r.novos, ['Armário embutido']);
    expect(r.porItem[5], 'Armário embutido de madeira em bom estado.');
    expect(paiDoNovo('Armário embutido', [...sala, ...r.novos]), 1);
    expect(paiDoNovo('Vaso sanitário', sala), 4);
    expect(paiDoNovo('Pia/gabinete', sala), 1);
    final b = distribuirFala('pia gabinete vaso sanitário mesa fogão mesa cadeira', sala);
    expect(b.novos, ['Pia e gabinete', 'Vaso sanitário', 'Mesa', 'Fogão', 'Cadeira']);
    expect(b.sobra, '');
  });

  test('peça pequena fica no item a que pertence', () {
    const sala = ['Teto', 'Paredes', 'Porta', 'Janela', 'Piso'];
    final r = distribuirFala('teto branco com plafon e ventilador tomada quebrada porta boa com trinco na janela a persiana rasgada ralo entupido', sala);
    expect(r.porItem[0], 'Teto branco com plafon e ventilador.');
    expect(r.porItem[1], 'Tomada quebrada.');
    expect(r.porItem[2], 'Porta boa com trinco.');
    expect(r.porItem[3], 'Na janela a persiana rasgada.');
    expect(r.porItem[4], 'Ralo entupido.');
    expect(r.novos, isEmpty);
    final m = distribuirFala('mesa com quatro cadeiras', sala);
    expect(m.novos, ['Mesa']);
    final q = distribuirFala('piso em cerâmica quatro mesas novas três cadeiras', sala);
    expect(q.porItem[4], 'Piso em cerâmica.');
    expect(q.porItem[5], 'Quatro mesas novas.');
    expect(q.porItem[6], 'Três cadeiras.');
    // A peça dentro da frase de um móvel é do móvel.
    expect(distribuirFala('o armário tem a dobradiça solta', sala).porItem.length, 1);
  });
}
