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
        'três tomadas de plástico em bom estado e tomada de plástico danificada');
  });

  test('luminária no feminino e lâmpada que não acende', () {
    final l = [
      const Componente(nome: 'luminária', material: 'plástico', estado: 'novo'),
      const Componente(nome: 'lâmpada', funcionamento: 'não funciona'),
    ];
    expect(fraseComponentes(l), 'luminária de plástico nova e lâmpada que não acende');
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
      expect(fraseComponentes([boas]), 'duas tomadas de plástico completas em bom estado, funcionando');
      expect(fraseComponentes([const Componente(nome: 'tomada', estado: 'danificado', funcionamento: 'não funciona')]),
          'tomada danificada, que não funciona');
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

  test('batente segue o padrão da porta e não tem completo/funcionamento', () {
    expect(ehEstruturaFixa('batente'), isTrue);
    expect(ehEstruturaFixa('fechadura'), isFalse);
    expect(conservacoesPara('batente').first, 'no mesmo padrão da porta');
    expect(materiaisDaPeca('batente'), ['madeira', 'MDF', 'metal', 'alumínio', 'PVC']);
    const b = Componente(nome: 'batente', material: 'madeira', estado: 'no mesmo padrão da porta');
    expect(fraseComponentes([b]), 'batente de madeira no mesmo padrão da porta');
    expect(b.temDefeito, isFalse);
  });

  test('dreno: sem vazamento / vazando / entupido', () {
    expect(funcionamentosPara('dreno'), ['sem vazamento', 'vazando', 'entupido']);
    const d = Componente(nome: 'dreno', estado: 'em bom estado', funcionamento: 'sem vazamento');
    expect(fraseComponentes([d]), 'dreno em bom estado, sem vazamento');
    expect(d.temDefeito, isFalse);
    expect(d.copiar(funcionamento: 'vazando').temDefeito, isTrue);
  });

  test('geladeira: gelando / não gela / sem teste', () {
    expect(funcionamentosPara('geladeira'), ['gelando', 'não gela', 'sem teste']);
    const g = Componente(nome: 'geladeira', estado: 'em bom estado', funcionamento: 'gelando');
    expect(fraseComponentes([g]), 'geladeira em bom estado, gelando');
    expect(fraseComponentes([g.copiar(funcionamento: 'não gela')]), 'geladeira em bom estado, que não gela');
    expect(g.copiar(funcionamento: 'não gela').temDefeito, isTrue);
  });

  group('exceções por quantidade', () {
    const gavetas = Componente(
      nome: 'gaveta',
      quantidade: 10,
      estado: 'em bom estado',
      excecoes: [ExcecaoComponente(quantidade: 2, problema: 'encostando nos trilhos')],
    );

    test('frase: o conjunto em bom estado e, depois, a parte com problema', () {
      expect(fraseComponentes([gavetas]), 'oito gavetas em bom estado; e duas encostando nos trilhos');
    });

    test('várias exceções', () {
      final c = gavetas.copiar(excecoes: const [
        ExcecaoComponente(quantidade: 2, problema: 'encostando nos trilhos'),
        ExcecaoComponente(quantidade: 1, problema: 'sem puxador'),
      ]);
      expect(fraseComponentes([c]), 'sete gavetas em bom estado; duas encostando nos trilhos; e uma sem puxador');
    });

    test('o problema concorda com a peça em gênero e número', () {
      expect(concordarProblema('quebrada', 'interruptor', 2), 'quebrados');
      expect(concordarProblema('quebrado', 'tomada', 2), 'quebradas');
      expect(concordarProblema('solta', 'interruptor', 1), 'solto');
      expect(concordarProblema('emperrado', 'gaveta', 1), 'emperrada');
      expect(concordarProblema('com corrediça quebrada', 'gaveta', 2), 'com corrediça quebrada');
      expect(concordarProblema('encostando nos trilhos', 'gaveta', 2), 'encostando nos trilhos');
      expect(concordarProblema('sem energia', 'tomada', 2), 'sem energia');
      expect(concordarProblema('emperrada e solta', 'gaveta', 3), 'emperradas e soltas');
      expect(concordarProblema('quebrada, solta', 'interruptor', 2), 'quebrados, soltos');
      const c = Componente(
        nome: 'interruptor',
        quantidade: 4,
        estado: 'em bom estado',
        excecoes: [ExcecaoComponente(quantidade: 2, problema: 'quebrada')],
      );
      expect(fraseComponentes([c]), 'dois interruptores em bom estado; e dois quebrados');
      expect(defeitosDosComponentes([c]), ['2 interruptores quebrados']);
    });

    test('gaveta e porta de armário têm funcionamento próprio (corre/abre), não "funcionando"', () {
      expect(funcionamentosPara('gaveta').first, 'correndo bem nos trilhos');
      expect(funcionamentosPara('porta de armário').first, 'abrindo e fechando bem');
      expect(funcionamentosPara('fechadura').first, 'trancando e destrancando bem');
      expect(funcionamentosPara('persiana').first, 'subindo e descendo bem');
      expect(funcionamentosPara('torneira').first, 'abrindo e fechando, sem vazamento');
      expect(funcionamentosPara('válvula de descarga (Hydra)').first, 'acionando bem');
      expect(funcionamentosPara('controle remoto'), contains('sem pilhas'));
      expect(funcionamentosPara('chave tetra').first, 'abrindo a fechadura');
      expect(funcionamentosPara('tomada'), ['funcionando', 'não funciona', 'sem teste']);
      const ok = Componente(nome: 'gaveta', quantidade: 4, estado: 'em bom estado', funcionamento: 'correndo bem');
      expect(fraseComponentes([ok]), 'quatro gavetas em bom estado, correndo bem');
      final ruim = ok.copiar(funcionamento: 'enroscando');
      expect(ruim.temDefeito, isTrue);
      expect(fraseComponentes([ruim]), 'quatro gavetas em bom estado, enroscando');
    });

    test('vira defeito para a sugestão de reparos', () {
      expect(defeitosDosComponentes([gavetas]), ['2 gavetas encostando nos trilhos']);
      expect(gavetas.temDefeito, isTrue);
    });

    test('guarda e lê do JSON', () {
      final volta = Componente.deJson(gavetas.paraJson());
      expect(volta.excecoes.single.problema, 'encostando nos trilhos');
      expect(volta.excecoes.single.quantidade, 2);
    });

    test('componente com exceção não se mistura com o vizinho', () {
      const portas = Componente(nome: 'porta', quantidade: 3, estado: 'em bom estado');
      expect(fraseComponentes([gavetas, portas]),
          'três portas em bom estado; oito gavetas em bom estado; e duas encostando nos trilhos');
    });

    test('ordem lógica e famílias: portas, gavetas, ferragens; não mistura porta com dobradiça', () {
      const l = [
        Componente(nome: 'dobradiça', quantidade: 7, material: 'MDF', estado: 'em bom estado'),
        Componente(nome: 'gaveta', quantidade: 4, estado: 'em bom estado'),
        Componente(nome: 'porta', quantidade: 7, completude: 'completo', estado: 'em bom estado', funcionamento: 'funcionando'),
        Componente(nome: 'dobradiça', quantidade: 1, estado: 'em bom estado'),
      ];
      expect(
          fraseComponentes(l),
          'sete portas completas em bom estado, funcionando; quatro gavetas em bom estado; '
          'sete dobradiças de MDF em bom estado; e dobradiça em bom estado');
    });
  });
  group('lâmpada em toda peça de iluminação', () {
    test('quais peças levam lâmpada', () {
      expect(ehIluminacao('spot de embutir'), isTrue);
      expect(ehIluminacao('plafon'), isTrue);
      expect(ehIluminacao('luminária de cristal'), isTrue);
      expect(ehIluminacao('ventilador de teto'), isTrue);
      expect(ehIluminacao('lâmpada de LED'), isFalse);
      expect(ehIluminacao('tomada'), isFalse);
    });

    test('com lâmpada, no singular e no plural', () {
      const s = Componente(nome: 'spot de embutir', quantidade: 2, estado: 'em bom estado', lampada: 'LED', funcionamento: 'funcionando');
      expect(fraseComponentes([s]), 'dois spots de embutir em bom estado, com lâmpadas de LED, funcionando');
      const p = Componente(nome: 'plafon', estado: 'em bom estado', lampada: 'fluorescente compacta', funcionamento: 'funcionando');
      expect(fraseComponentes([p]), 'plafon em bom estado, com lâmpada fluorescente compacta, funcionando');
      expect(textoLampada('fluorescente tubular', 3), 'com lâmpadas fluorescentes tubulares');
      expect(textoLampada('incandescente', 1), 'com lâmpada incandescente');
    });

    test('sem lâmpada: não sai funcionamento', () {
      const p = Componente(nome: 'plafon', estado: 'em bom estado', lampada: 'sem lâmpada', funcionamento: 'funcionando');
      expect(fraseComponentes([p]), 'plafon em bom estado, sem lâmpada');
      expect(fraseComponentes([p.copiar(quantidade: 2)]), 'dois plafons em bom estado, sem lâmpadas');
    });

    test('lâmpada diferente não junta; json leva e traz', () {
      const a = Componente(nome: 'spot de embutir', estado: 'em bom estado', lampada: 'LED');
      expect(agrupar([a, a.copiar(lampada: 'dicroica')]).length, 2);
      expect(Componente.deJson(a.paraJson()).lampada, 'LED');
    });
  });

  group('texto escrito à mão e componentes', () {
    test('sem ";" ou "," solto no fim', () {
      expect(textoSemPontuacaoSolta('Porcelanato novo, rejunte novo;'), 'Porcelanato novo, rejunte novo.');
      expect(textoSemPontuacaoSolta('Laje nova.'), 'Laje nova.');
      expect(textoSemPontuacaoSolta('Laje nova, '), 'Laje nova.');
    });

    test('componente novo entra depois de ";" e o texto escrito fica', () {
      const ralo = Componente(nome: 'ralo', estado: 'em bom estado');
      expect(textoComComponentesTrocados('Porcelanato polido, novo;', const [], const [ralo]),
          'Porcelanato polido, novo; ralo em bom estado.');
    });

    test('troca só o trecho dos componentes', () {
      const a = Componente(nome: 'ralo', estado: 'em bom estado');
      const b = Componente(nome: 'soleira', material: 'granito', estado: 'em bom estado');
      final antes = juntarFraseEComponentes('Porcelanato novo, escrito à mão', const [a]);
      expect(textoComComponentesTrocados(antes, const [a], const [a, b]),
          'Porcelanato novo, escrito à mão; ralo em bom estado e soleira de granito em bom estado.');
      expect(textoComComponentesTrocados(antes, const [a], const []), 'Porcelanato novo, escrito à mão.');
    });

    test('não achou o trecho: null (a tela oferece Refazer)', () {
      const a = Componente(nome: 'ralo', estado: 'em bom estado');
      expect(textoComComponentesTrocados('Texto todo reescrito.', const [a], const []), isNull);
    });
  });

  group('biblioteca de peças (entrega 3)', () {
    test('vidro tem tipo de vidro, não material geral, e não "funciona"', () {
      final v = perfilDaPeca('vidro');
      expect(v.tipos, containsAll(['jateado', 'canelado', 'mini boreal', 'temperado']));
      expect(materiaisDaPeca('vidro'), isEmpty);
      expect(v.funciona, isFalse);
      expect(v.completo, isFalse);
    });

    test('cada peça com o seu vocabulário e marcas', () {
      expect(perfilDaPeca('torneira').tipos, contains('monocomando'));
      expect(perfilDaPeca('sifão').tipos, contains('sanfonado'));
      expect(perfilDaPeca('assento').funciona, isFalse);
      expect(perfilDaPeca('cuba').marcas, contains('Louças e cubas'));
      expect(perfilDaPeca('torneira').marcas, contains('Torneiras e metais sanitários'));
      expect(perfilDaPeca('fechadura').tipos, contains('tetra'));
      expect(perfilDaPeca('ducha higiênica').tipos, contains('com registro'));
      expect(perfilDaPeca('qualquer coisa').tipos, isEmpty);
      expect(materiaisDaPeca('qualquer coisa'), materiaisComponente);
    });

    test('tipo e marca entram na frase', () {
      expect(fraseComponentes(const [Componente(nome: 'vidro', tipo: 'jateado', estado: 'em bom estado')]),
          'vidro jateado em bom estado');
      expect(fraseComponentes(const [Componente(nome: 'cuba', material: 'louça', marca: 'Deca', estado: 'em bom estado')]),
          'cuba de louça Deca em bom estado');
      expect(tipoConcordado('jateado', 'vidro', 2), 'jateados');
      expect(tipoConcordado('de mesa', 'torneira', 2), 'de mesa');
    });

    test('lâmpadas por peça e queimadas', () {
      expect(
        fraseComponentes(const [
          Componente(nome: 'lustre', estado: 'em bom estado', lampada: 'LED', lampadas: 4, queimadas: 1, funcionamento: 'funcionando'),
        ]),
        'lustre em bom estado, com quatro lâmpadas de LED, três funcionando e uma queimada',
      );
      expect(
        fraseComponentes(const [
          Componente(nome: 'plafon', quantidade: 2, estado: 'em bom estado', lampada: 'LED', lampadas: 2, funcionamento: 'funcionando'),
        ]),
        'dois plafons em bom estado, com duas lâmpadas de LED cada, funcionando',
      );
      final q = defeitosDosComponentes(const [Componente(nome: 'lustre', lampada: 'LED', lampadas: 4, queimadas: 1)]);
      expect(q.join(' '), contains('lâmpada queimada'));
    });

    test('tipo, marca e lâmpadas sobrevivem ao JSON', () {
      const c = Componente(nome: 'lustre', tipo: 'pendente', marca: 'Philips', lampada: 'LED', lampadas: 3, queimadas: 1);
      final d = Componente.deJson(c.paraJson());
      expect([d.tipo, d.marca, d.lampadas, d.queimadas], ['pendente', 'Philips', 3, 1]);
    });
  });

  test('observação com problema: peça não é nova', () {
    expect(problemaNaObservacao('solta'), isTrue);
    expect(problemaNaObservacao('com mancha no canto'), isTrue);
    expect(problemaNaObservacao('não acende'), isTrue);
    expect(problemaNaObservacao('ao lado da porta'), isFalse);
  });
}
