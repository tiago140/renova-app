import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/copiar_item.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());

  Item item(String id, String nome, Map<String, Object?> r) =>
      Item(id: id, ambienteId: 'a', nome: nome, ordem: 0, ficha: respostasParaJson(r));

  final tetoSala = item('t1', 'Teto', {
    'material': 'laje',
    'pintura': 'em bom estado',
    'cor': 'branca',
    'tinta': 'látex',
    'defeitos': ['manchas'],
    'observacao': 'perto da janela',
    chaveComponentes: [const Componente(nome: 'plafon', quantidade: 2).paraJson()],
  });

  test('copia a estrutura e deixa as peças, os defeitos e a observação do ambiente', () {
    final atual = {
      'material': 'gesso',
      'defeitos': ['furos de bucha'],
      chaveComponentes: [const Componente(nome: 'spot de embutir', quantidade: 4).paraJson()],
    };
    final r = aplicarCopia(atual, respostasDeJson(tetoSala.ficha));
    expect(r['material'], 'laje');
    expect(r['pintura'], 'em bom estado');
    expect(r['tinta'], 'látex');
    expect(r['defeitos'], ['furos de bucha']);
    expect(r.containsKey('observacao'), isFalse);
    expect(componentesDe(r).single.nome, 'spot de embutir');
  });

  test('modelos: só o mesmo tipo de item, de outros ambientes, sem repetir', () {
    final atual = item('t3', 'Teto', const {});
    final modelos = modelosParaCopiar(fichas: fichas, atual: atual, ambientes: [
      ('Sala', [tetoSala, item('p1', 'Paredes', {'material': 'alvenaria'})]),
      ('Quarto 1', [item('t2', 'Teto', respostasDeJson(tetoSala.ficha)), item('t4', 'Teto', const {})]),
      ('Quarto 2', [atual]),
    ]);
    expect(modelos.map((m) => m.ambiente), ['Sala']);
    expect(modelos.single.item.id, 't1');
  });

  test('escolha mais usada em cada campo', () {
    final m = escolhasMaisUsadas([
      {'material': 'laje', 'pintura': 'nova'},
      {'material': 'laje', 'pintura': 'em bom estado'},
      {'material': 'gesso', 'pintura': 'em bom estado'},
    ]);
    expect(m['material'], 'laje');
    expect(m['pintura'], 'em bom estado');
  });
}
