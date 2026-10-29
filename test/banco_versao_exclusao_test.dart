import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Banco> _bancoNovo() => Banco.abrir(caminho: '${Directory.systemTemp.createTempSync('versao_').path}/t.db');

Future<int> _versao(Banco b, String id) async {
  final l = await b.db.query('vistoria_versao', where: 'vistoria_id = ?', whereArgs: [id]);
  return l.isEmpty ? 0 : l.first['versao'] as int;
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('cada mudança na vistoria, ambiente ou item soma a versão; outra vistoria não muda', () async {
    final b = await _bancoNovo();
    final v = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
    final outra = await b.criarVistoria(endereco: 'Rua B, 2', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
    final a = await b.adicionarAmbiente(
        vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Paredes'), ItemModelo('Piso')]);
    final v1 = await _versao(b, v.id);
    final outra1 = await _versao(b, outra.id);
    expect(v1, greaterThan(0));

    final item = (await b.itens(a.id)).first;
    await b.salvarItem(item.copyWith(descricao: 'Paredes em bom estado.'));
    final v2 = await _versao(b, v.id);
    expect(v2, greaterThan(v1));
    expect(await _versao(b, outra.id), outra1);
  });

  test('excluir ambiente leva itens e subitens juntos', () async {
    final b = await _bancoNovo();
    final v = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
    final a = await b.adicionarAmbiente(
        vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Paredes'), ItemModelo('Piso')]);
    final antes = await _versao(b, v.id);
    await b.excluirAmbiente(a.id);
    expect(await b.ambientes(v.id), isEmpty);
    expect(await b.db.query('item', where: 'ambiente_id = ?', whereArgs: [a.id]), isEmpty);
    expect(await _versao(b, v.id), greaterThan(antes));
  });
}
