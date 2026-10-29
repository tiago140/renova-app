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
}
