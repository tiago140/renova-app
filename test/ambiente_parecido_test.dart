import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';

/// Ambiente com nome livre monta os itens do tipo mais parecido (Tiago 06/11/2026).
void main() {
  final modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());

  test('nome conhecido fica como está (inclusive com número)', () {
    expect(modelos.tipoParecido('Cozinha'), 'Cozinha');
    expect(modelos.tipoParecido('Copa'), 'Copa');
    expect(modelos.tipoParecido('Dormitório 2'), 'Dormitório');
  });

  test('sinônimos e variações viram o tipo parecido', () {
    expect(modelos.tipoParecido('Cozinha americana'), 'Cozinha');
    expect(modelos.tipoParecido('Kitnet'), 'Cozinha');
    expect(modelos.tipoParecido('Sala de TV'), 'Sala');
    expect(modelos.tipoParecido('Living'), 'Sala');
    expect(modelos.tipoParecido('Quarto do casal'), 'Dormitório');
    expect(modelos.tipoParecido('Banheiro social'), 'Banheiro');
    expect(modelos.tipoParecido('WC'), 'Banheiro');
    expect(modelos.tipoParecido('Toalete'), 'Lavabo');
    expect(modelos.tipoParecido('Área de churrasco'), 'Área gourmet');
    expect(modelos.tipoParecido('Vaga coberta'), 'Garagem');
  });

  test('nome sem nada parecido continua com os itens gerais', () {
    expect(modelos.tipoParecido('Adega'), 'Adega');
  });

  test('itens iniciais de um nome livre são os do tipo parecido', () {
    final cozinha = modelos.itensIniciais('Cozinha', ModeloAmbiente.painel).map((i) => i.nome).toList();
    final americana = modelos.itensIniciais('Cozinha americana', ModeloAmbiente.painel).map((i) => i.nome).toList();
    expect(americana, cozinha);
  });
}
