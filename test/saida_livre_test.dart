import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Banco> _banco() => Banco.abrir(caminho: '${Directory.systemTemp.createTempSync('livre_').path}/t.db');

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('saída livre: só saída de entrada de terceiros; o snapshot leva livre: true e só então', () async {
    final b = await _banco();
    Future<Vistoria> nova(TipoVistoria t, {bool livre = false, String? origem}) =>
        b.criarVistoria(endereco: 'Rua A, 1', tipo: t, agendadaPara: DateTime(2026), livre: livre, origemRemota: origem);

    final livre = await nova(TipoVistoria.saida, livre: true);
    expect(await b.saidaLivre(livre.id), isTrue);
    final snap = await exportarVistoria(b, livre.id);
    expect((snap['vistoria'] as Map)['livre'], true);

    // saída nossa (sem marca) e as demais: nada muda, e o snapshot não ganha a chave
    final nossa = await nova(TipoVistoria.saida);
    expect(await b.saidaLivre(nossa.id), isFalse);
    expect((await exportarVistoria(b, nossa.id))['vistoria'], isNot(contains('livre')));
    final rev = await nova(TipoVistoria.revistoria, livre: true);
    expect(await b.saidaLivre(rev.id), isFalse);
    final ent = await nova(TipoVistoria.entrada, livre: true);
    expect(await b.saidaLivre(ent.id), isFalse);
    expect((await exportarVistoria(b, ent.id))['vistoria'], isNot(contains('livre')));

    // com entrada nossa indicada pelo painel: nunca é livre
    final comOrigem = await nova(TipoVistoria.saida, livre: true, origem: '{"id":"x","tipo":"entrada"}');
    expect(await b.saidaLivre(comOrigem.id), isFalse);

    // se a estrutura da entrada chegar depois (arquivo da entrada), deixa de ser livre
    final amb = await b.adicionarAmbiente(vistoriaId: livre.id, tipo: 'Hall', itens: const [ItemModelo('Janela')]);
    final it = (await b.itens(amb.id)).first;
    await b.db.update('item', {'entrada_item_id': 'zip-Janela'}, where: 'id = ?', whereArgs: [it.id]);
    expect(await b.saidaLivre(livre.id), isFalse);
    expect((await exportarVistoria(b, livre.id))['vistoria'], isNot(contains('livre')));
  });
}
