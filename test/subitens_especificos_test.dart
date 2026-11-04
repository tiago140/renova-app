// Subitens específicos no lugar dos genéricos, enxoval, vários tipos na mesma peça e peça
// conforme o item (Tiago, 02/11/2026).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fichas.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());

  List<String> pecas(String item) {
    final f = fichas.fichaPara(item);
    return sugestoesComponentes(f, f, nomeItem: item);
  }

  test('móvel um a um: sofá com o tipo e as peças dele', () {
    final f = fichas.fichaPara('Sofá');
    expect(f.id, 'moveis');
    final tipos = f.opcoesPara(f.campo('aparelho')!, 'Sofá').map((o) => o.valor).toList();
    expect(tipos, contains('sofá de três lugares'));
    expect(tipos.every((t) => t.startsWith('sofá')), isTrue, reason: '$tipos');
    final frase = fichas.comporFrase(f, {'aparelho': 'sofá de três lugares', 'material': ['tecido'], 'estado': 'em bom estado'});
    expect(frase, startsWith('Sofá de três lugares em tecido'));
    expect(pecas('Sofá'), containsAll(['almofada', 'braço', 'assento']));
    expect(pecas('Sofá'), isNot(contains('cabeceira')));
    expect(pecas('Cama'), containsAll(['cabeceira', 'estrado']));
    expect(fichas.comporFrase(fichas.fichaPara('Cama'), {'aparelho': 'cama de casal', 'estado': 'novo'}), contains('nova'));
  });

  test('geladeira: peças internas dela, sem boca de fogão; inox é material', () {
    expect(pecas('Geladeira'), containsAll(['porta-ovos', 'prateleira', 'borracha de vedação']));
    expect(pecas('Geladeira'), isNot(contains('boca')));
    final f = fichas.fichaPara('Geladeira');
    final frase = fichas.comporFrase(f, {'aparelho': 'geladeira', 'cor': 'inox', 'estado': 'em bom estado'});
    expect(frase, contains('em inox'));
    expect(frase, isNot(contains('na cor inox')));
    expect(perfilDaPeca('porta-ovos').funciona, isFalse);
    expect(perfilDaPeca('borracha de vedação').completo, isFalse);
    expect(perfilDaPeca('prateleira', ficha: 'eletrodomestico').materiais, contains('vidro'));
    final f2 = fraseComponentes(const [
      Componente(nome: 'porta-ovos', estado: 'em bom estado'),
      Componente(nome: 'prateleira', estado: 'em bom estado'),
      Componente(nome: 'borracha de vedação', estado: 'em bom estado'),
    ]);
    expect('em bom estado'.allMatches(f2).length, 1, reason: f2);
  });

  test('utensílios peça a peça e enxoval com a mesma ideia', () {
    expect(pecas('Utensílios domésticos'), containsAll(['garfo', 'faca', 'colher', 'concha', 'prato raso', 'xícara', 'panela']));
    expect(pecas('Utensílios domésticos'), isNot(contains('lençol')));
    expect(fichas.fichaPara('Enxoval').id, 'enxoval');
    expect(pecas('Enxoval'), containsAll(['toalha de banho', 'toalha de rosto', 'lençol', 'fronha', 'edredom', 'travesseiro']));
    expect(perfilDaPeca('toalha de banho').funciona, isFalse);
    expect(perfilDaPeca('garfo').materiais, contains('inox'));
    expect(problemasComuns('toalha de banho'), contains('puído'));
    expect(problemasComuns('xícara'), contains('lascado'));
    expect(fraseComponentes(const [Componente(nome: 'lençol', quantidade: 2, estado: 'novo')]), 'dois lençóis novos');
  });

  test('vários tipos na mesma peça, cada um com o seu contador', () {
    const pt = Componente(
      nome: 'porta-toalha',
      quantidade: 3,
      material: 'metal cromado',
      marca: 'Deca',
      estado: 'em bom estado',
      porTipo: {'de barra': 1, 'de argola': 1, 'de gancho': 1},
    );
    expect(fraseComponentes(const [pt]),
        'três porta-toalhas de metal cromado Deca em bom estado: um de barra, um de argola e um de gancho');
    expect(Componente.deJson(pt.paraJson()).porTipo, pt.porTipo);
    expect(
      fraseComponentes(const [
        Componente(nome: 'tomada', quantidade: 3, estado: 'em bom estado', funcionamento: 'funcionando', porTipo: {'10 A': 2, '20 A': 1}),
      ]),
      'três tomadas em bom estado (duas de 10 A e uma de 20 A), funcionando',
    );
  });

  test('a peça muda conforme o item', () {
    expect(perfilDaPeca('puxador', ficha: 'box').tipos, containsAll(['tubular (barra)', 'em H', 'tipo bola', 'tipo alça']));
    expect(perfilDaPeca('puxador', ficha: 'box').materiais, contains('acrílico'));
    expect(perfilDaPeca('roldana', ficha: 'box').tipos, isNotEmpty);
    expect(perfilDaPeca('porta', ficha: 'pia_gabinete', item: 'Pia e gabinete').tipos, ['de giro', 'de correr']);
    expect(perfilDaPeca('porta', ficha: 'pia_gabinete').materiais, containsAll(['MDF', 'MDP', 'laca', 'fórmica', 'aço', 'PVC']));
    expect(perfilDaPeca('porta', ficha: 'pia_gabinete').marcas, contains('Móveis e planejados'));
    expect(perfilDaPeca('porta', ficha: 'planejado', item: 'Armário').tipos, contains('com espelho'));
    expect(perfilDaPeca('porta', ficha: 'planejado', item: 'Rack').tipos, isNot(contains('com espelho')));
    expect(problemasComuns('porta-toalha'), contains('torto'));
  });

  test('massa corrida, textura e grafiato são acabamento da superfície, não material', () {
    final p = fichas.fichaPara('Paredes');
    final mat = p.campo('material')!.opcoes.map((o) => o.valor);
    expect(mat, isNot(contains('massa corrida')));
    expect(p.campo('superficie')!.opcoes.map((o) => o.valor), containsAll(['massa corrida', 'textura', 'grafiato']));
    expect(fichas.comporFrase(p, {'material': 'alvenaria', 'superficie': 'massa corrida', 'pintura': 'nova', 'cor': 'branca'}),
        startsWith('Alvenaria com massa corrida e pintura nova'));
    final sem = fichas.comporFrase(p, {'material': 'drywall', 'superficie': 'grafiato', 'pintura': 'sem pintura', 'estado': 'danificado'});
    expect(sem, startsWith('Drywall com grafiato, sem pintura, danificado'));
    // Revestimento cerâmico não tem massa corrida por cima.
    expect(p.visivel(p.campo('superficie')!, {'material': 'azulejo'}), isFalse);
    // Vistoria antiga com "massa corrida" no material continua saindo.
    expect(fichas.comporFrase(p, {'material': 'massa corrida', 'pintura': 'nova'}), startsWith('Massa corrida com pintura nova'));
    expect(fichas.comporFrase(fichas.fichaPara('Teto'), {'material': 'laje', 'superficie': 'textura', 'pintura': 'em bom estado'}),
        startsWith('Laje com textura e pintura em bom estado'));
  });

  test('marca do item vem logo depois do tipo, antes das peças (Tiago, 03/11/2026)', () {
    for (final id in ['moveis', 'planejado', 'vaso', 'box', 'luminaria', 'cortina_persiana', 'lareira', 'acessorios_banheiro', 'seguranca', 'brinquedos']) {
      final f = fichas.fichas[id]!;
      final ids = f.campos.map((c) => c.id).toList();
      expect(ids, contains('marca'), reason: id);
      expect(ids.indexOf('marca'), lessThanOrEqualTo(2), reason: '$id: $ids');
      if (ids.contains('componentes')) expect(ids.indexOf('componentes'), greaterThan(ids.indexOf('estado')), reason: '$id: $ids');
    }
    final a = fichas.fichaPara('Aparador');
    expect(fichas.comporFrase(a, {'aparelho': 'aparador', 'marca': 'Tok&Stok', 'material': ['MDF'], 'estado': 'em bom estado'}),
        startsWith('Aparador Tok&Stok em MDF'));
    final p = fichas.fichaPara('Armário aéreo');
    expect(fichas.comporFrase(p, {'tipo': 'armário aéreo', 'construcao': 'planejado', 'marca': 'Todeschini', 'material': 'MDF'}),
        startsWith('Armário aéreo planejado Todeschini de MDF'));
  });
}
