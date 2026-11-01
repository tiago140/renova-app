import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/marcas.dart';

void main() {
  final m = Marcas.deJson(
      '{"marcas":[{"n":"AOC","c":["TVs e eletrônicos"]},{"n":"Acer","c":["TVs e eletrônicos"]},'
      '{"n":"Agratto","c":["Eletrodomésticos e linha branca"]},{"n":"Brastemp","c":["Eletrodomésticos e linha branca"]},'
      '{"n":"Consul","c":["Eletrodomésticos e linha branca","Ar-condicionado e ventilação"]},'
      '{"n":"Electrolux","c":["Eletrodomésticos e linha branca"]}]}');

  test('geladeira sugere as marcas de linha branca mais comuns primeiro', () {
    final cats = categoriasDoItem('eletrodomestico', 'Geladeira')!;
    expect(cats, ['Eletrodomésticos e linha branca']);
    expect(m.sugerir(cats, '').take(3), ['Brastemp', 'Consul', 'Electrolux']);
  });

  test('digitando, continua filtrando', () {
    expect(m.sugerir(['Eletrodomésticos e linha branca'], 'ele'), ['Electrolux']);
  });

  group('biblioteca real (assets/marcas.json)', () {
    final j = jsonDecode(File('assets/marcas.json').readAsStringSync()) as Map<String, dynamic>;
    final lista = (j['marcas'] as List<dynamic>).cast<Map<String, dynamic>>();
    final real = Marcas.deJson(File('assets/marcas.json').readAsStringSync());

    test('sem nome repetido e toda marca tem categoria', () {
      final nomes = lista.map((m) => m['n'] as String).toList();
      expect(nomes.toSet().length, nomes.length);
      expect(lista.every((m) => (m['c'] as List).isNotEmpty), isTrue);
    });

    test('categorias novas existem e têm marcas', () {
      for (final c in const [
        'Eletroportáteis e cozinha',
        'Utensílios e louças de mesa',
        'Colchões e estofados',
        'Cortinas e persianas',
      ]) {
        expect(lista.where((m) => (m['c'] as List).contains(c)), isNotEmpty, reason: c);
      }
    });

    test('linha branca sem marca de monitor/informática e com as comuns na frente', () {
      final lb = real.sugerir(['Eletrodomésticos e linha branca'], '', limite: 200);
      expect(lb, isNot(contains('Dell')));
      expect(lb, isNot(contains('AOC')));
      expect(lb.take(3), ['Brastemp', 'Consul', 'Electrolux']);
    });

    test('liquidificador, utensílio e colchão puxam a categoria certa', () {
      expect(categoriasDoItem('eletrodomestico', 'Liquidificador'), ['Eletroportáteis e cozinha']);
      expect(categoriasDoItem('utensilios', 'Panelas'), ['Utensílios e louças de mesa', 'Eletroportáteis e cozinha']);
      expect(real.sugerir(categoriasDoItem('utensilios', 'Panelas')!, '').first, 'Tramontina');
      expect(real.sugerir(['Colchões e estofados'], '').first, 'Ortobom');
    });
  });
}
