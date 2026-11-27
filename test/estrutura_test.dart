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

  group('classificacaoSugerida (26/11/2026)', () {
    test('piso oco ou solto é estrutura', () {
      for (final t in ['Piso oco próximo à porta.', 'Porcelanato solto no corredor.', 'Revestimento com som cavo ao bater.',
          'Duas peças ocas ao toque.']) {
        expect(classificacaoSugerida(t, item: 'Piso'), 'manutencao', reason: t);
      }
    });
    test('desgaste do uso normal', () {
      for (final t in ['Riscos leves de uso na área de circulação.', 'Pintura com desgaste natural.',
          'Marcas de uso normal.', 'Cortina desbotada.']) {
        expect(classificacaoSugerida(t), 'desgaste', reason: t);
      }
    });
    test('causa do locatário vence estrutura e desgaste', () {
      for (final t in ['Infiltração causada pelo ralo entupido.', 'Trinca na parede por batida do móvel.',
          'Umidade por falta de rejunte no box.', 'Piso solto por impacto.']) {
        expect(classificacaoSugerida(t, item: 'Paredes'), isNull, reason: t);
      }
    });
    test('sem sinal nenhum: nulo', () {
      expect(classificacaoSugerida('Seis furos na parede da TV.'), isNull);
      expect(classificacaoSugerida('Sem desgaste.'), isNull);
    });
  });
}
