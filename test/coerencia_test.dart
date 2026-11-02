import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/coerencia.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fechamento.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());
  Item item(String nome, Map<String, Object?> r) =>
      Item(id: 'i', ambienteId: 'a', nome: nome, ordem: 0, ficha: respostasParaJson(r), descricao: 'x');

  test('item coerente não avisa nada', () {
    expect(coerenciaDoItem(item('Teto', {'material': 'laje', 'pintura': 'nova'}), fichas), isEmpty);
    expect(coerenciaDoItem(item('Teto', const {}), fichas), isEmpty);
  });

  test('sem estado', () {
    expect(coerenciaDoItem(item('Paredes', {'material': 'alvenaria', 'cor': 'branca'}), fichas),
        ['sem estado (da pintura ou do material)']);
  });

  test('"novo" com defeito', () {
    expect(coerenciaDoItem(item('Piso', {'tipo': 'cerâmica', 'estado': 'novo', 'defeitos': ['riscos']}), fichas),
        contains('marcado como novo, mas tem defeito'));
  });

  test('estado marcado duas vezes (dado antigo)', () {
    expect(
      coerenciaDoItem(item('Teto', {'material': 'laje', 'pintura': 'nova', 'estado': 'em bom estado'}), fichas),
      contains('estado marcado duas vezes (pintura e material): vale o da pintura'),
    );
  });

  test('ponto de luz sem lâmpada informada', () {
    final r = comComponentes({'material': 'laje', 'pintura': 'nova'}, [
      const Componente(nome: 'plafon', estado: 'em bom estado'),
      const Componente(nome: 'spot de embutir', estado: 'em bom estado', lampada: 'LED'),
    ]);
    expect(coerenciaDoItem(item('Teto', r), fichas), ['plafon: falta dizer a lâmpada (ou "sem lâmpada")']);
  });

  test('entra na lista de pendências ao concluir (como aviso, não trava)', () {
    const a = Ambiente(id: 'a', vistoriaId: 'v', nome: 'Sala', ordem: 0);
    final i = item('Paredes', {'material': 'alvenaria'});
    final p = pendencias([a], {'a': [i]}, {'i': ['Canto 1']}, fichas: fichas).where((p) => p.falta == Falta.coerencia);
    expect(p.single.detalhe, 'sem estado (da pintura ou do material)');
    expect(p.single.importante, isFalse);
  });
}
