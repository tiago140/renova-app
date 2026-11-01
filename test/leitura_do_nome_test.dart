import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/marcas.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());
  final marcas = Marcas.deJson(File('assets/marcas.json').readAsStringSync());

  group('ficha pelo nome do item', () {
    test('ventilador e aparelhos do dia a dia caem em Eletrodomésticos e equipamentos', () {
      for (final n in ['Ventilador', 'Ventilador de teto', 'Ventilador de teto da sala', 'Cafeteira', 'Air fryer', 'Aspirador de pó', 'Bebedouro']) {
        expect(fichas.fichaPara(n).id, 'eletrodomestico', reason: n);
      }
    });

    test('móveis, utensílios e cortinas do dia a dia', () {
      expect(fichas.fichaPara('Banqueta').id, 'moveis');
      expect(fichas.fichaPara('Tapete').id, 'moveis');
      expect(fichas.fichaPara('Panela').id, 'utensilios');
      expect(fichas.fichaPara('Veneziana').id, 'cortina_persiana');
    });

    test('itens que já tinham ficha continuam nela', () {
      expect(fichas.fichaPara('Teto').id, 'teto');
      expect(fichas.fichaPara('Portão de garagem').id, 'portao');
      expect(fichas.fichaPara('Painel de TV').id, 'planejado');
    });
  });

  group('opções pelo nome do item', () {
    final eletro = fichas.fichas['eletrodomestico']!;
    List<String> valores(String campo, String nome) =>
        eletro.opcoesPara(eletro.campo(campo)!, nome).map((o) => o.valor).toList();

    test('ventilador de teto não vê geladeira, freezer nem fogão', () {
      final aparelhos = valores('aparelho', 'Ventilador de teto');
      expect(aparelhos, contains('ventilador de teto'));
      expect(aparelhos, isNot(contains('geladeira')));
      expect(aparelhos, isNot(contains('freezer')));
      expect(aparelhos, isNot(contains('fogão de quatro bocas')));
    });

    test('peças e defeitos do ventilador são de ventilador', () {
      final pecas = valores('acessorios', 'Ventilador de teto');
      expect(pecas, containsAll(['hélice', 'controle remoto']));
      expect(pecas, isNot(contains('prateleira')));
      expect(pecas, isNot(contains('queimador')));
      expect(valores('defeitos', 'Ventilador de teto'), containsAll(['hélice empenada', 'balançando', 'ferrugem']));
      expect(valores('defeitos', 'Ventilador de teto'), isNot(contains('queimador entupido')));
    });

    test('geladeira vê prateleira e gaveta de legumes, não hélice', () {
      final pecas = valores('acessorios', 'Geladeira');
      expect(pecas, containsAll(['prateleira', 'gaveta de legumes', 'porta-ovos']));
      expect(pecas, isNot(contains('hélice')));
    });

    test('nome genérico mostra tudo', () {
      expect(valores('aparelho', 'Eletrodomésticos'), contains('geladeira'));
      expect(valores('aparelho', 'Eletrodomésticos'), contains('ventilador de teto'));
    });

    test('componentes sugeridos acompanham o nome', () {
      final s = sugestoesComponentes(eletro, fichas.generica, nomeItem: 'Ventilador de teto');
      expect(s, contains('hélice'));
      expect(s, isNot(contains('prateleira')));
    });

    test('marca do ventilador vem de ventilação; TV, de TVs e eletrônicos', () {
      expect(categoriasDoItem('eletrodomestico', 'Ventilador de teto'), ['Ar-condicionado e ventilação']);
      expect(categoriasDoItem('eletrodomestico', 'Televisão da sala'), ['TVs e eletrônicos']);
      expect(categoriasDoItem('eletrodomestico', 'Geladeira'), ['Eletrodomésticos e linha branca']);
      expect(categoriasDoItem('eletrodomestico', 'Eletrodomésticos'), categoriasDaFicha['eletrodomestico']);
    });
  });

  group('estado por peça', () {
    test('portas, gavetas e prateleiras do planejado viram lista de peças com estado', () {
      final f = fichas.fichas['planejado']!;
      final c = f.campos.firstWhere((x) => x.id == 'compartimentos');
      expect(ehCampoDeComponentes(f, c), isTrue);
      expect(sugestoesComponentes(f, fichas.generica), containsAll(['porta', 'gaveta', 'prateleira']));
    });

    test('peça com defeito gera o defeito ligado a ela', () {
      final d = defeitosDosComponentes([const Componente(nome: 'gaveta', quantidade: 2, estado: 'danificado')]);
      expect(d.single, startsWith('2 gavetas'));
      expect(d.single, contains('danificadas'));
    });
  });

  group('marcas por categoria', () {
    test('sugere por categoria da ficha e pelo começo do nome', () {
      final cats = categoriasDaFicha['eletrodomestico']!;
      expect(marcas.sugerir(cats, 'bras'), contains('Brastemp'));
      expect(marcas.sugerir(cats, ''), isNotEmpty);
    });

    test('TV, ventilador e segurança têm marcas próprias', () {
      expect(marcas.sugerir(['TVs e eletrônicos'], 'sams'), contains('Samsung'));
      expect(marcas.sugerir(['Ar-condicionado e ventilação'], 'venti'), contains('Ventisol'));
      expect(marcas.sugerir(['Segurança e comunicação'], 'inte'), contains('Intelbras'));
      expect(marcas.sugerir(['Ar-condicionado e ventilação'], 'sony'), isEmpty);
    });

    test('não sugere marca de outra categoria', () {
      expect(marcas.sugerir(categoriasDaFicha['vaso']!, 'brastemp'), isEmpty);
    });

    test('reconhece nome ou apelido sem acento nem maiúscula', () {
      expect(marcas.reconhecer('black & decker')?.nome, 'Black+Decker');
    });
  });
}
