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
}
