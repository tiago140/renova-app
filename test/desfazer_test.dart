import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/desfazer.dart';
import 'package:renova_vistoria/dados/estrutura_entrada.dart' show EstruturaTravada;
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Banco> _bancoNovo() => Banco.abrir(caminho: '${Directory.systemTemp.createTempSync('desfazer_').path}/t.db');

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('excluir ambiente e item, editar e duplicar: desfaz até as 3 últimas (Tiago, 26/11/2026)', () async {
    final b = await _bancoNovo();
    final v = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
    final sala = await b.adicionarAmbiente(vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Paredes'), ItemModelo('Piso')]);
    final coz = await b.adicionarAmbiente(vistoriaId: v.id, tipo: 'Cozinha', itens: const [ItemModelo('Pia')]);

    await Desfazer.editarAmbiente(b, sala, nome: 'Sala de estar', complemento: 'térreo', observacao: '');
    expect((await b.ambientes(v.id)).first.nome, 'Sala de estar');

    final piso = (await b.itens(sala.id)).firstWhere((i) => i.nome == 'Piso');
    await Desfazer.excluirItem(b, piso.id, piso.nome);
    expect((await b.itens(sala.id)).map((i) => i.nome), ['Paredes']);

    await Desfazer.excluirAmbiente(b, coz);
    expect((await b.ambientes(v.id)).length, 1);
    expect(Desfazer.lista(v.id).map((a) => a.rotulo), ['Excluir Cozinha', 'Excluir Piso', 'Editar Sala']);

    // desfaz a última: a cozinha volta com o item
    await Desfazer.desfazer(b, v.id);
    final ambs = await b.ambientes(v.id);
    expect(ambs.length, 2);
    expect((await b.itens(coz.id)).map((i) => i.nome), ['Pia']);

    // desfaz as 2 restantes: o piso volta e o nome também
    await Desfazer.desfazer(b, v.id, quantas: 2);
    expect((await b.itens(sala.id)).map((i) => i.nome).toSet(), {'Paredes', 'Piso'});
    expect((await b.ambientes(v.id)).firstWhere((a) => a.id == sala.id).nome, 'Sala');
    expect(Desfazer.lista(v.id), isEmpty);

    // duplicar: desfazer tira a cópia
    final ordem = await Desfazer.ordemDosAmbientes(b, v.id);
    final copia = await b.duplicarAmbiente(sala.id);
    await Desfazer.registrarDuplicado(b, v.id, copia, ordem);
    expect((await b.ambientes(v.id)).length, 3);
    await Desfazer.desfazer(b, v.id);
    expect((await b.ambientes(v.id)).length, 2);
    expect(await b.itens(copia.id), isEmpty);
  });

  test('fala do ambiente: desfazer volta o texto de todos os itens', () async {
    final b = await _bancoNovo();
    final v = await b.criarVistoria(endereco: 'Rua C, 3', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
    final sala = await b.adicionarAmbiente(vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Teto'), ItemModelo('Piso')]);
    final ids = [for (final i in await b.itens(sala.id)) i.id];
    await Desfazer.editarItens(b, v.id, ids, 'Fala em Sala');
    for (final id in ids) {
      await b.gravarDescricao(id, 'Falado.');
    }
    await Desfazer.desfazer(b, v.id);
    expect((await b.itens(sala.id)).map((i) => i.descricao), ['', '']);
  });

  test('só as 3 últimas ficam', () async {
    final b = await _bancoNovo();
    final v = await b.criarVistoria(endereco: 'Rua B, 2', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
    final a = await b.adicionarAmbiente(vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Paredes')]);
    for (var i = 0; i < 5; i++) {
      final atual = (await b.ambientes(v.id)).first;
      await Desfazer.editarAmbiente(b, atual, nome: 'Sala $i', complemento: '', observacao: '');
    }
    expect(Desfazer.lista(v.id).length, 3);
    expect(a.id, isNotEmpty);
  });

  test('item da entrada: travado na saída, mas sai se veio em branco (Tiago, 27/12/2026)', () async {
    final b = await _bancoNovo();
    final v = await b.criarVistoria(endereco: 'Rua C, 3', tipo: TipoVistoria.saida, agendadaPara: DateTime(2026));
    final hall = await b.adicionarAmbiente(vistoriaId: v.id, tipo: 'Hall', itens: const [ItemModelo('Janela'), ItemModelo('Piso')]);
    final its = await b.itens(hall.id);
    for (final i in its) {
      await b.db.update('item', {'entrada_item_id': 'zip-${i.nome}'}, where: 'id = ?', whereArgs: [i.id]);
    }
    final janela = its.firstWhere((i) => i.nome == 'Janela');
    expect(await b.itemDaEntrada(janela.id), isTrue);
    // sem o aval da tela do item (que confere texto e foto), continua travado
    await expectLater(Desfazer.excluirItem(b, janela.id, janela.nome), throwsA(isA<EstruturaTravada>()));
    expect((await b.itens(hall.id)).length, 2);
    // item que veio em branco: sai e dá para desfazer
    await Desfazer.excluirItem(b, janela.id, janela.nome, entradaEmBranco: true);
    expect((await b.itens(hall.id)).map((i) => i.nome), ['Piso']);
    await Desfazer.desfazer(b, v.id);
    expect((await b.itens(hall.id)).map((i) => i.nome).toSet(), {'Janela', 'Piso'});
  });
}
