import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/redator.dart';

void main() {
  const r = Redator();
  test('"ok" vira "em bom estado"', () {
    expect(r.corrigir('Tomada ok.').texto.toLowerCase(), contains('em bom estado'));
  });
  test('"não está ok" não vira "não em bom estado" (mudaria o fato)', () {
    final t = r.corrigir('Porta não está ok.').texto.toLowerCase();
    expect(t, isNot(contains('não em bom estado')));
    expect(t, isNot(contains('não está em bom estado')));
    expect(t, contains('não está ok'));
  });
  test('pintura nova não repete "em bom estado"', () {
    final t = r.corrigir('Porta de correr de madeira, com pintura esmalte nova, em bom estado, maçaneta nova.').texto;
    expect(t, isNot(contains('em bom estado')));
    expect(t, contains('pintura esmalte nova, maçaneta nova'));
  });
  test('pintura com desgastes mantém o estado dito', () {
    final t = r.corrigir('Porta de madeira, com pintura esmalte com desgastes, em bom estado.').texto;
    expect(t, contains('em bom estado'));
  });
  test('nomes de peças diferentes juntos concordam no plural', () {
    expect(r.corrigir('Interruptor e tomada completo.').texto, 'Interruptor e tomada completos.');
    expect(r.corrigir('Maçaneta e fechadura nova.').texto, 'Maçaneta e fechadura novas.');
    expect(r.corrigir('Pintura branca e piso novo.').texto, 'Pintura branca e piso novo.');
  });
}
