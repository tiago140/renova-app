import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';

void main() {
  test('iguais se juntam e diferentes saem separados', () {
    final l = [
      const Componente(nome: 'tomada', quantidade: 2, material: 'plástico', estado: 'em bom estado'),
      const Componente(nome: 'tomada', quantidade: 1, material: 'plástico', estado: 'em bom estado'),
      const Componente(nome: 'tomada', quantidade: 1, material: 'plástico', estado: 'danificado'),
    ];
    expect(fraseComponentes(l),
        'três tomadas de plástico em bom estado e uma tomada de plástico danificada');
  });

  test('luminária no feminino e lâmpada que não acende', () {
    final l = [
      const Componente(nome: 'luminária', material: 'plástico', estado: 'novo'),
      const Componente(nome: 'lâmpada', funcionamento: 'não funciona'),
    ];
    expect(fraseComponentes(l), 'uma luminária de plástico nova e uma lâmpada que não acende');
    expect(defeitosDosComponentes(l), ['lâmpada que não acende']);
  });

  test('junta com a frase do item', () {
    const l = [Componente(nome: 'interruptor', quantidade: 2, estado: 'em bom estado')];
    expect(juntarFraseEComponentes('Alvenaria com pintura nova na cor branca.', l),
        'Alvenaria com pintura nova na cor branca; dois interruptores em bom estado.');
    expect(juntarFraseEComponentes('', l), 'Dois interruptores em bom estado.');
  });

  test('guarda e lê das respostas', () {
    final r = comComponentes({'material': 'alvenaria'}, [const Componente(nome: 'ralo', estado: 'em bom estado')]);
    expect(componentesDe(r).single.resumo, '1 ralo · em bom estado');
    expect(comComponentes(r, []).containsKey(chaveComponentes), isFalse);
  });

  group('vários estados', () {
    const boas = Componente(
      nome: 'tomada',
      quantidade: 2,
      material: 'plástico',
      estado: 'em bom estado',
      completude: 'completo',
      funcionamento: 'funcionando',
    );

    test('frase com concordância nos três estados', () {
      expect(fraseComponentes([boas]), 'duas tomadas completas de plástico em bom estado, funcionando');
      expect(fraseComponentes([const Componente(nome: 'tomada', estado: 'danificado', funcionamento: 'não funciona')]),
          'uma tomada danificada, que não funciona');
      expect(fraseComponentes([const Componente(nome: 'interruptor', quantidade: 3, completude: 'incompleto')]),
          'três interruptores incompletos');
      expect(
          fraseComponentes(
              [const Componente(nome: 'lâmpada', quantidade: 2, estado: 'com desgastes', funcionamento: 'não funciona')]),
          'duas lâmpadas com desgastes, que não acendem');
    });

    test('resumo', () {
      expect(boas.resumo, '2 tomadas · plástico · em bom estado · completas · funcionando');
      expect(const Componente(nome: 'ralo', completude: 'faltando peça').resumo, '1 ralo · faltando peça');
    });

    test('agrupar só junta linhas iguais em tudo', () {
      final l = agrupar([
        boas,
        boas.copiar(quantidade: 1),
        boas.copiar(funcionamento: 'sem teste'),
        boas.copiar(completude: ''),
      ]);
      expect(l.map((c) => c.quantidade), [3, 2, 2]);
    });

    test('temDefeito e defeitos só com o que é problema', () {
      expect(boas.temDefeito, isFalse);
      expect(boas.copiar(completude: 'incompleto').temDefeito, isTrue);
      expect(boas.copiar(completude: 'faltando peça').temDefeito, isTrue);
      expect(boas.copiar(funcionamento: 'não funciona').temDefeito, isTrue);
      expect(boas.copiar(estado: 'danificado').temDefeito, isTrue);
      expect(boas.copiar(funcionamento: 'sem teste').temDefeito, isFalse);
      expect(defeitosDosComponentes([boas.copiar(completude: 'incompleto', funcionamento: 'não funciona')]),
          ['2 tomadas incompletas, que não funcionam']);
    });

    test('json leva e traz os campos novos', () {
      final j = boas.paraJson();
      expect(j['completude'], 'completo');
      expect(j['funcionamento'], 'funcionando');
      final c = Componente.deJson(j);
      expect(c.resumo, boas.resumo);
    });

    test('dado antigo com funcionamento no estado migra na leitura', () {
      final c = Componente.deJson({'nome': 'tomada', 'quantidade': 1, 'estado': 'não funciona'});
      expect(c.estado, '');
      expect(c.funcionamento, 'não funciona');
      expect(c.temDefeito, isTrue);
      final r = componentesDe({
        chaveComponentes: [
          {'nome': 'chuveiro', 'estado': 'sem teste'},
        ],
      });
      expect(r.single.funcionamento, 'sem teste');
      expect(r.single.estado, '');
      // Montado direto (ex.: contagem da IA) também se comporta como migrado.
      const ia = Componente(nome: 'lâmpada', estado: 'funcionando');
      expect(ia.conservacao, '');
      expect(ia.funcionamentoEfetivo, 'funcionando');
      expect(ia.paraJson().containsKey('estado'), isFalse);
      expect(agrupar([ia, const Componente(nome: 'lâmpada', funcionamento: 'funcionando')]).single.quantidade, 2);
    });
  });
}
