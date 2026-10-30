import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/catalogo.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:renova_vistoria/telas/chaves_sheet.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Banco> _bancoNovo() => Banco.abrir(caminho: '${Directory.systemTemp.createTempSync('chaves_').path}/t.db');

/// O que a folha das chaves devolveu (como no app, aberta num modal).
class _Resultado {
  RespostaChaves? resposta;
  bool fechou = false;
}

Future<_Resultado> _abrirFolha(WidgetTester tester, ChavesSheet Function() folha) async {
  final r = _Resultado();
  await tester.pumpWidget(MaterialApp(
    theme: temaRenova(),
    home: Builder(
      builder: (ctx) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async {
              r.resposta = await showModalBottomSheet<RespostaChaves>(
                  context: ctx, isScrollControlled: true, builder: (_) => folha());
              r.fechou = true;
            },
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return r;
}

Future<void> _tocar(WidgetTester tester, Finder alvo) async {
  await tester.ensureVisible(alvo);
  await tester.pumpAndSettle();
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

void main() {
  group('quantidade escrita na descrição (mesma regra do laudo)', () {
    test('conta por extenso e em algarismo, sem contar controle', () {
      expect(contarChavesNaDescricao('cinco simples'), 5);
      expect(contarChavesNaDescricao('uma simples e uma gorja.'), 2);
      expect(contarChavesNaDescricao('Três simples'), 3);
      expect(contarChavesNaDescricao('duas chaves simples e um controle do portão'), 2);
      expect(contarChavesNaDescricao('3 tetras'), 3);
      expect(contarChavesNaDescricao('tetra'), isNull);
    });
    test('sugere corrigir só quando a descrição conta mais que a quantidade', () {
      expect(quantidadeChavesSugerida(1, 'cinco simples'), 5);
      expect(quantidadeChavesSugerida(5, 'cinco simples'), isNull);
      expect(quantidadeChavesSugerida(3, 'duas chaves e um controle'), isNull); // a quantidade conta o controle
      expect(quantidadeChavesSugerida(0, ''), isNull);
    });
  });

  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('o que falta nas chaves (trava a conclusão)', () {
    test('sem resposta: falta dizer se tem chaves', () {
      expect(faltasDasChaves(comChaves: null), [FaltaChaves.informar]);
    });

    test('com chaves: quantidade, ao menos 1 foto e onde estão', () {
      expect(faltasDasChaves(comChaves: true), [FaltaChaves.quantidade, FaltaChaves.foto, FaltaChaves.local]);
      expect(faltasDasChaves(comChaves: true, quantidade: 3, fotos: 1, local: 'Entregues na imobiliária'), isEmpty);
      expect(faltasDasChaves(comChaves: true, quantidade: 3, fotos: 0, local: 'Ficaram no imóvel'), [FaltaChaves.foto]);
      expect(faltasDasChaves(comChaves: true, quantidade: 3, fotos: 2, local: '   '), [FaltaChaves.local]);
      expect(faltasDasChaves(comChaves: true, quantidade: 0, fotos: 2, local: 'Com o inquilino'),
          [FaltaChaves.quantidade]);
    });

    test('sem chaves: só o motivo (foto e onde estão não são pedidos)', () {
      expect(faltasDasChaves(comChaves: false), [FaltaChaves.motivo]);
      expect(faltasDasChaves(comChaves: false, motivo: '  '), [FaltaChaves.motivo]);
      expect(faltasDasChaves(comChaves: false, motivo: 'Fechadura eletrônica com senha'), isEmpty);
    });

    test('textos da lista do que falta e o resumo curto', () {
      expect(FaltaChaves.quantidade.descricao, 'Chaves: falta a quantidade');
      expect(FaltaChaves.foto.descricao, 'Chaves: falta a foto');
      expect(FaltaChaves.local.descricao, 'Chaves: falta dizer onde estão');
      expect(resumoFaltaChaves(const []), '');
      expect(resumoFaltaChaves(const [FaltaChaves.foto]), 'Falta: a foto.');
      expect(resumoFaltaChaves(const [FaltaChaves.foto, FaltaChaves.local]), 'Falta: a foto e onde estão.');
      expect(resumoFaltaChaves(const [FaltaChaves.quantidade, FaltaChaves.foto, FaltaChaves.local]),
          'Falta: a quantidade, a foto e onde estão.');
    });

    test('vistoria salva antes do "onde estão" (com chaves) fica pendente só disso', () {
      final v = Vistoria(
          id: 'v',
          endereco: 'Rua A, 1',
          tipo: TipoVistoria.entrada,
          agendadaPara: DateTime(2026),
          comChaves: true,
          quantidadeChaves: 4);
      expect(v.localChaves, '');
      expect(faltasChaves(v, 1), [FaltaChaves.local]);
      expect(faltasChaves(v, 0), [FaltaChaves.foto, FaltaChaves.local]);
    });

    test('opções rápidas de onde estão', () {
      expect(locaisChaves, containsAll(['Entregues na imobiliária', 'Ficaram no imóvel', 'Com o proprietário']));
    });
  });

  group('ambiente das chaves não é criado', () {
    test('mesma regra do laudo: chave/chaves e "chaves …", sem acento nem maiúscula', () {
      for (final n in [
        'Chave',
        'chaves',
        'CHAVES',
        '  Chaves ',
        'Chaves da casa',
        'Chave mestra',
        'Chaves/controles',
        'Chaves e controles',
        'Chávês',
      ]) {
        expect(ehAmbienteChaves(n), isTrue, reason: n);
      }
      for (final n in ['Chaveiro', 'Sala', 'Quarto das chaves', 'Hall de entrada', '']) {
        expect(ehAmbienteChaves(n), isFalse, reason: n);
      }
    });

    test('tipos de chaves vindos do painel não aparecem para escolher', () {
      final lista = listaDeAmbientes(['Banheiro suíte', 'Chaves', 'Chaves e controles', 'Chave']);
      expect(lista, contains('Banheiro suíte'));
      expect(lista.where(ehAmbienteChaves), isEmpty);
    });

    test('o aviso aponta para o lugar único das chaves', () {
      expect(avisoAmbienteChaves, contains('Geral › Chaves'));
      expect(avisoAmbienteChaves, contains('onde estão'));
    });
  });

  group('banco (v13) e snapshot', () {
    test('"onde estão" fica salvo e vai no snapshot; sem ele, a chave fica de fora', () async {
      final b = await _bancoNovo();
      final v = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
      expect((await b.vistoria(v.id)).localChaves, '');
      expect((await exportarVistoria(b, v.id))['vistoria'] as Map, isNot(contains('local_chaves')));

      await b.salvarChaves(v.id,
          comChaves: true, quantidade: 3, descricao: 'simples', local: ' Entregues na imobiliária ');
      final lida = await b.vistoria(v.id);
      expect(lida.localChaves, 'Entregues na imobiliária');
      expect(lida.quantidadeChaves, 3);
      final snap = (await exportarVistoria(b, v.id))['vistoria'] as Map;
      expect(snap['local_chaves'], 'Entregues na imobiliária');
      expect(snap['qtd_chaves'], 3);

      // Sem chaves: o "onde estão" some (vale o motivo) e a chave sai do snapshot.
      await b.salvarChaves(v.id, comChaves: false, motivo: 'Fechadura eletrônica com senha', local: 'Ficaram no imóvel');
      final sem = await b.vistoria(v.id);
      expect(sem.localChaves, '');
      expect(sem.quantidadeChaves, 0);
      expect(sem.motivoSemChaves, 'Fechadura eletrônica com senha');
      expect((await exportarVistoria(b, v.id))['vistoria'] as Map, isNot(contains('local_chaves')));

      // Com chaves de novo: o motivo some.
      await b.salvarChaves(v.id, comChaves: true, quantidade: 2, motivo: 'x', local: 'Com o inquilino');
      expect((await b.vistoria(v.id)).motivoSemChaves, '');
      await b.db.close();
    });

    test('vistoria sem "onde estão" sai igual no snapshot (mesmo hash de antes)', () {
      final linha = <String, Object?>{'id': 'v', 'com_chaves': 1, 'qtd_chaves': 2, 'codigo_rv': null, 'local_chaves': ''};
      const antes = <String, Object?>{'id': 'v', 'com_chaves': 1, 'qtd_chaves': 2};
      expect(vistoriaParaSnapshot(linha), antes);
      expect(hashSnapshot({'vistoria': vistoriaParaSnapshot(linha)}), hashSnapshot({'vistoria': antes}));
      expect(vistoriaParaSnapshot(<String, Object?>{'id': 'v', 'local_chaves': null}), {'id': 'v'});
      expect(vistoriaParaSnapshot(<String, Object?>{'id': 'v', 'local_chaves': 'Com o inquilino', 'codigo_rv': 'RV-1'}),
          {'id': 'v', 'local_chaves': 'Com o inquilino', 'codigo_rv': 'RV-1'});
    });

    test('banco da v12 ganha a coluna "onde estão" sem perder a vistoria', () async {
      final caminho = '${Directory.systemTemp.createTempSync('chaves_v12_').path}/v12.db';
      final antigo = await openDatabase(caminho, version: 12, onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE vistoria (
            id TEXT PRIMARY KEY,
            endereco TEXT,
            com_chaves INTEGER,
            qtd_chaves INTEGER NOT NULL DEFAULT 0,
            desc_chaves TEXT NOT NULL DEFAULT '',
            motivo_sem_chaves TEXT NOT NULL DEFAULT ''
          )''');
        await db.insert('vistoria', {'id': 'v-antiga', 'endereco': 'Rua Velha, 9', 'com_chaves': 1, 'qtd_chaves': 4});
      });
      await antigo.close();
      final b = await Banco.abrir(caminho: caminho);
      final cols = {for (final c in await b.db.rawQuery('PRAGMA table_info(vistoria)')) c['name']};
      expect(cols, contains('local_chaves'));
      final v = await b.vistoria('v-antiga');
      expect(v.endereco, 'Rua Velha, 9');
      expect(v.comChaves, isTrue);
      expect(v.quantidadeChaves, 4);
      expect(v.localChaves, '');
      await b.db.close();
    });
  });

  group('folha das chaves', () {
    testWidgets('com chaves: só confirma com quantidade, foto e onde estão', (tester) async {
      final r = await _abrirFolha(tester, () => ChavesSheet(abrirFotos: () async => 2));
      expect(find.text('Escolha com ou sem chaves'), findsOneWidget);

      await _tocar(tester, find.text('Com chaves'));
      expect(find.text('Falta: a quantidade, a foto e onde estão.'), findsOneWidget);
      expect(find.text('Salvar o que já tem'), findsOneWidget);

      await _tocar(tester, find.byIcon(Icons.add_circle_outline));
      await _tocar(tester, find.text('Fotografar as chaves'));
      expect(find.text('2 fotos das chaves'), findsOneWidget);
      expect(find.text('Falta: onde estão.'), findsOneWidget);

      await _tocar(tester, find.text('Entregues na imobiliária'));
      expect(find.textContaining('Falta:'), findsNothing);
      await _tocar(tester, find.text('Confirmar'));

      expect(r.fechou, isTrue);
      final resposta = r.resposta!;
      expect(resposta.comChaves, isTrue);
      expect(resposta.quantidade, 1);
      expect(resposta.local, 'Entregues na imobiliária');
      expect(resposta.motivo, '');
      expect(resposta.faltas(2), isEmpty);
    });

    testWidgets('incompleta: "Salvar o que já tem" devolve o que falta', (tester) async {
      final r = await _abrirFolha(tester, () => ChavesSheet(comChaves: true, quantidade: 2, abrirFotos: () async => 0));
      await _tocar(tester, find.text('Salvar o que já tem'));
      final resposta = r.resposta!;
      expect(resposta.quantidade, 2);
      expect(resposta.faltas(0), [FaltaChaves.foto, FaltaChaves.local]);
    });

    testWidgets('sem chaves: pede o motivo e não pergunta onde estão', (tester) async {
      final r = await _abrirFolha(tester, () => ChavesSheet(abrirFotos: () async => 0));
      await _tocar(tester, find.text('Sem chaves'));
      expect(find.text('Falta: o motivo.'), findsOneWidget);
      expect(find.text('ONDE ESTÃO AS CHAVES'), findsNothing);
      await _tocar(tester, find.text('Chaves ficaram com a imobiliária'));
      await _tocar(tester, find.text('Confirmar'));
      final resposta = r.resposta!;
      expect(resposta.comChaves, isFalse);
      expect(resposta.motivo, 'Chaves ficaram com a imobiliária');
      expect(resposta.local, '');
      expect(resposta.faltas(0), isEmpty);
    });

    testWidgets('"Voltar sem salvar" não devolve nada', (tester) async {
      final r = await _abrirFolha(tester, () => ChavesSheet(abrirFotos: () async => 0));
      await _tocar(tester, find.text('Voltar sem salvar'));
      expect(r.fechou, isTrue);
      expect(r.resposta, isNull);
    });

    testWidgets('abre com o que já foi salvo e, na saída, mostra a entrada', (tester) async {
      final r = await _abrirFolha(
          tester,
          () => ChavesSheet(
                comChaves: true,
                quantidade: 3,
                local: 'Com o inquilino',
                fotos: 1,
                naEntrada: '4 · simples e tetra',
                rotuloConfirmar: 'Confirmar e concluir',
                abrirFotos: () async => 1,
              ));
      expect(find.text('Na entrada: 4 · simples e tetra'), findsOneWidget);
      expect(find.text('1 foto das chaves'), findsOneWidget);
      await _tocar(tester, find.text('Confirmar e concluir'));
      expect(r.resposta!.quantidade, 3);
      expect(r.resposta!.local, 'Com o inquilino');
    });
  });
}
