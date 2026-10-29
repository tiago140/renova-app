import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/estrutura.dart';

void main() {
  group('sugereEstrutura', () {
    test('sinais de estrutura sugerem o locador', () {
      for (final t in [
        'Com infiltração no canto do teto, manchas de umidade.',
        'Parede com trinca diagonal acima da porta.',
        'Rachadura na parede da sala.',
        'Mofo na parede atrás do armário.',
        'Goteira no canto.',
        'Vazamento embutido na parede do box.',
        'Telhas quebradas sobre a área de serviço.',
        'Laje com fissura.',
        'Piso afundado por recalque.',
        'Trinca estrutural na viga.',
        'Pintura sem manchas, mas com infiltração no rodapé.',
        'Infiltração não reparada.',
      ]) {
        expect(sugereEstrutura(t), isTrue, reason: t);
      }
    });

    test('trinca/rachadura/mofo só contam em parede, teto, piso… (pelo item ou pela frase)', () {
      expect(sugereEstrutura('Com trinca no canto superior.', item: 'Paredes'), isTrue);
      expect(sugereEstrutura('Com mofo.', item: 'Teto'), isTrue);
      expect(sugereEstrutura('Vidro trincado, fazer substituição.', item: 'Janela'), isFalse);
      expect(sugereEstrutura('Com rachadura na folha.', item: 'Porta'), isFalse);
      expect(sugereEstrutura('Mofo no interior do armário.', item: 'Armário'), isFalse);
    });

    test('negação não sugere ("sem infiltração", "não há umidade"…)', () {
      for (final t in [
        'Sem infiltração.',
        'Pintura com manchas de sujeira, sem infiltração.',
        'Não há umidade nem infiltração.',
        'Não apresenta infiltração.',
        'Nenhuma trinca na parede.',
        'Parede sem trincas, infiltração ou umidade.',
        'Ausência de umidade.',
        'Teto em laje com pintura branca e manchas de sujeira.',
        'Vazamento na torneira, trocar torneira.',
        'Com manchas de sujeira, fazer pintura.',
        '',
      ]) {
        expect(sugereEstrutura(t, item: 'Paredes'), isFalse, reason: t);
      }
    });
  });

  test('reparo a cargo do locador', () {
    expect(reparoACargoDoLocador('Fazer reparo'), 'A cargo do locador: fazer reparo');
    expect(reparoACargoDoLocador(reparosLocador.first.texto), reparosLocador.first.texto);
    expect(reparoACargoDoLocador(''), contains('locador'));
    for (final r in reparosLocador) {
      expect(r.texto, startsWith('A cargo do locador'));
      expect(r.rotulo, startsWith('Locador:'));
    }
    expect(reparoLocadorPara('Com infiltração no teto'), reparosLocador[1].texto);
    expect(reparoLocadorPara('Vazamento embutido'), reparosLocador[3].texto);
    expect(reparoLocadorPara('Trinca na parede'), reparosLocador[0].texto);
    expect(reparoLocadorPara('Com manchas'), isNull);
  });
}
