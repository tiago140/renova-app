// Acabamento separado da pintura, planejado x comum, peças que seguem o item, peças iguais com
// características diferentes, área revestida por ambiente e nome sem caixa alta (Tiago, 03/11/2026).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/nome_digitado.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());
  final modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());

  group('acabamento não é pintura', () {
    final porta = fichas.fichaPara('Porta');

    test('verniz e laca na porta', () {
      expect(
        fichas.comporFrase(porta, {'material': 'madeira maciça', 'acabamento_base': 'verniz', 'cor': 'imbuia', 'estado_material': 'em bom estado'}),
        contains('madeira maciça envernizada na cor imbuia em bom estado'),
      );
      expect(
        fichas.comporFrase(porta, {'material': 'MDF', 'acabamento_base': 'laqueado', 'cor': 'branca', 'brilho': 'alto brilho', 'estado_material': 'em bom estado'}),
        contains('MDF laqueada na cor branca alto brilho em bom estado'),
      );
      expect(
        fichas.comporFrase(porta, {'material': 'madeira', 'acabamento_base': 'pintura', 'pintura': 'nova', 'acabamento': 'esmalte'}),
        contains('com pintura esmalte nova'),
      );
    });

    test('com verniz, a pintura some e o estado do material aparece', () {
      final r = {'material': 'madeira', 'acabamento_base': 'verniz'};
      expect(porta.visivel(porta.campo('pintura')!, r), isFalse);
      expect(porta.visivel(porta.campo('estado_material')!, r), isTrue);
      expect(porta.visivel(porta.campo('brilho')!, r), isFalse);
      expect(porta.visivel(porta.campo('brilho')!, {'acabamento_base': 'laqueado'}), isTrue);
      final limpo = limparAoTrocarAcabamento({'pintura': 'nova', 'acabamento': 'esmalte', 'acabamento_base': 'verniz'}, 'acabamento_base');
      expect(limpo.containsKey('pintura'), isFalse);
      expect(limpo.containsKey('acabamento'), isFalse);
    });

    test('janela, portão e guarda-corpo também têm o acabamento', () {
      for (final n in ['Janela', 'Portão', 'Guarda-corpo']) {
        expect(fichas.fichaPara(n).campo('acabamento_base'), isNotNull, reason: n);
      }
    });

    test('piso de madeira e lambri', () {
      final piso = fichas.fichaPara('Piso');
      expect(fichas.comporFrase(piso, {'tipo': 'taco', 'acabamento_madeira': 'sinteco', 'estado': 'em bom estado'}), contains('Taco com sinteco'));
      expect(piso.visivel(piso.campo('acabamento_madeira')!, {'tipo': 'cerâmica'}), isFalse);
      final teto = fichas.fichaPara('Teto');
      expect(
        fichas.comporFrase(teto, {'material': 'forro de madeira (lambri)', 'acabamento_madeira': 'envernizado', 'estado': 'em bom estado'}),
        contains('envernizado'),
      );
    });
  });

  group('planejado ou comum', () {
    test('armário planejado com marca, laca e brilho', () {
      final f = fichas.fichaPara('Armário aéreo');
      expect(f.id, 'planejado');
      expect(
        fichas.comporFrase(f, {
          'tipo': 'armário aéreo', 'construcao': 'planejado', 'marca': 'Todeschini', 'material': 'MDF',
          'acabamento': 'laqueado', 'cor': 'off-white', 'brilho': 'fosco',
        }),
        startsWith('Armário aéreo planejado Todeschini de MDF laqueado na cor off-white fosco'),
      );
      expect(fichas.comporFrase(f, {'tipo': 'armário', 'construcao': 'solto (comum)', 'material': 'aço'}), startsWith('Armário de aço'));
    });

    test('móvel solto pode ser planejado', () {
      final f = fichas.fichaPara('Aparador');
      expect(
        fichas.comporFrase(f, {'aparelho': 'aparador', 'construcao': 'planejado', 'marca': 'Tok&Stok', 'material': ['MDF'], 'acabamento': 'laqueado'}),
        startsWith('Aparador planejado Tok&Stok em MDF laqueado'),
      );
    });

    test('gabinete planejado', () {
      final f = fichas.fichaPara('Pia e gabinete');
      expect(
        fichas.comporFrase(f, {'gabinete': 'MDF', 'gabinete_construcao': 'planejado', 'gabinete_acabamento': 'laqueado', 'gabinete_estado': 'em bom estado'}),
        contains('abinete planejado em MDF laqueado'),
      );
    });

    test('cozinha e lavanderia têm Armário; novos planejados têm ficha', () {
      for (final a in ['Cozinha', 'Copa', 'Área gourmet', 'Lavanderia', 'Área de serviço']) {
        expect(modelos.subitensPara(a), contains('Armário'), reason: a);
      }
      for (final n in ['Ilha', 'Nichos', 'Painel ripado', 'Maleiro', 'Nicho de máquinas', 'Armário de vassoura']) {
        expect(fichas.fichaPara(n).id, 'planejado', reason: n);
      }
      expect(modelos.subitensPara('Área gourmet'), containsAll(['Depurador', 'Exaustor', 'Ventilador de teto']));
      expect(modelos.subitensPara('Cozinha', principal: 'Teto'), contains('Ventilador de teto'));
    });
  });

  test('área revestida conforme o ambiente', () {
    final parede = fichas.fichaPara('Paredes');
    final c = parede.campo('rev_onde')!;
    List<String> em(String a) => parede.opcoesPara(c, 'Paredes', ambiente: a).map((o) => o.valor).toList();
    expect(em('Cozinha'), containsAll(['sobre a pia', 'atrás do fogão']));
    expect(em('Cozinha'), isNot(contains('área do box')));
    expect(em('Banheiro suíte'), contains('área do box'));
    expect(em('Banheiro suíte'), isNot(contains('atrás do fogão')));
    expect(em('Lavanderia'), contains('atrás do tanque'));
    for (final a in ['Cozinha', 'Banheiro', 'Lavanderia']) {
      expect(em(a), isNot(contains('área de banho')), reason: a);
    }
    // Vistoria antiga com "área de banho" continua saindo.
    expect(fichas.comporFrase(parede, {'material': 'alvenaria', 'rev_onde': 'área de banho', 'rev_material': 'cerâmica'}), contains('área de banho'));
  });

  group('peças', () {
    test('tomada e interruptor com duas características', () {
      expect(
        fraseComponentes(const [Componente(nome: 'tomada', quantidade: 2, tipo: 'dupla', variante: '20 A', estado: 'em bom estado')]),
        startsWith('duas tomadas duplas de 20 A'),
      );
      expect(
        fraseComponentes(const [Componente(nome: 'interruptor', tipo: 'paralelo', variante: 'de duas teclas', estado: 'em bom estado')]),
        startsWith('interruptor paralelo de duas teclas'),
      );
      expect(perfilDaPeca('tomada').variantes, contains('20 A'));
      const a = Componente(nome: 'tomada', variante: '10 A');
      expect(Componente.deJson(a.paraJson()).variante, '10 A');
    });

    test('peças diferentes ficam separadas; iguais podem somar', () {
      const plafon = Componente(nome: 'luminária', tipo: 'de sobrepor', material: 'acrílico', estado: 'em bom estado');
      const trilho = Componente(nome: 'luminária', tipo: 'de trilho', estado: 'em bom estado');
      expect(plafon.igualA(plafon.copiar(quantidade: 3)), isTrue);
      expect(plafon.igualA(trilho), isFalse);
      final f = fraseComponentes(const [plafon, trilho]);
      expect(f, contains('de sobrepor'));
      expect(f, contains('de trilho'));
    });

    test('peças que seguem o padrão do item', () {
      expect(conservacoesPara('batente').first, 'no mesmo padrão da porta');
      expect(conservacoesPara('rodapé').first, 'no mesmo padrão do piso');
      expect(conservacoesPara('soleira').first, 'no mesmo padrão do piso');
      expect(conservacoesPara('moldura de gesso').first, 'no mesmo padrão do teto');
      expect(conservacoesPara('sanca').first, 'no mesmo padrão do teto');
      expect(conservacoesPara('tomada').first, 'novo');
      expect(fraseComponentes(const [Componente(nome: 'moldura de gesso', estado: 'no mesmo padrão do teto')]),
          'moldura de gesso no mesmo padrão do teto');
      expect(materiaisDaPeca('rodapé'), contains('poliestireno'));
    });

    test('motor do portão com marca', () {
      expect(perfilDaPeca('motor', ficha: 'portao').marcas, contains('Segurança e comunicação'));
    });
  });

  test('nome digitado em caixa alta', () {
    expect(nomeSemCaixaAlta('ARMÁRIO PLANEJADO'), 'Armário planejado');
    expect(nomeSemCaixaAlta('TV DA SALA'), 'TV da sala');
    expect(nomeSemCaixaAlta('PAINEL DE LED'), 'Painel de LED');
    expect(nomeSemCaixaAlta('MESA E CADEIRA'), 'Mesa e cadeira');
    expect(nomeSemCaixaAlta('BLOCO A'), 'Bloco A');
    expect(nomeSemCaixaAlta('TV'), 'TV');
    expect(nomeSemCaixaAlta('Armário da Sala'), 'Armário da Sala');
  });
}
