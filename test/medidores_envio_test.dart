import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/entrada_saida.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Banco> _bancoNovo() => Banco.abrir(caminho: '${Directory.systemTemp.createTempSync('medidores_').path}/t.db');

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const v = 'v1';
  Medidor m(TipoMedidor t,
          {bool naoPossui = false,
          String numero = 'A123',
          String leitura = '00456',
          bool semAcesso = false,
          String motivo = ''}) =>
      Medidor(
          vistoriaId: v,
          tipo: t,
          naoPossui: naoPossui,
          numero: numero,
          leitura: leitura,
          semAcesso: semAcesso,
          motivoSemAcesso: motivo);

  test('sem medidores informados, não pode enviar', () {
    expect(faltasMedidores(const [], (_) => 0), isNotEmpty);
    expect(faltasDosMedidores(const [], (_) => 0).single.tipo, isNull);
  });

  test('cada medidor precisa de 2 fotos; a lista diz quais faltam', () {
    final ms = [m(TipoMedidor.energia), m(TipoMedidor.agua), m(TipoMedidor.gas)];
    final fotos = {ms[0].itemId: 2, ms[1].itemId: 1};
    final f = faltasMedidores(ms, (id) => fotos[id] ?? 0);
    expect(f, hasLength(2));
    expect(f[0], contains('água: 1 de 2'));
    expect(f[1], contains('gás: 0 de 2'));
  });

  test('"não possui" dispensa o nº e a leitura, mas pede 1 foto do local', () {
    final ms = [
      m(TipoMedidor.energia),
      m(TipoMedidor.agua),
      m(TipoMedidor.gas, naoPossui: true, numero: '', leitura: ''),
    ];
    final sem = faltasMedidores(ms, (id) => id.endsWith('gas') ? 0 : 2);
    expect(sem, hasLength(1));
    expect(sem.single, contains('falta 1 foto do local'));
    expect(faltasMedidores(ms, (id) => id.endsWith('gas') ? 1 : 2), isEmpty);
  });

  test('nº e leitura são obrigatórios em todo medidor que existe', () {
    final ms = [
      m(TipoMedidor.energia, numero: '', leitura: ''),
      m(TipoMedidor.agua, leitura: ''),
      m(TipoMedidor.gas, numero: ''),
    ];
    final f = faltasDosMedidores(ms, (_) => 2);
    expect(f.map((x) => x.tipo), [TipoMedidor.energia, TipoMedidor.agua, TipoMedidor.gas]);
    expect(f[0].descricao, 'Medidor de energia: falta o nº do medidor e a leitura (ou marque "Sem acesso")');
    expect(f[1].descricao, contains('falta a leitura'));
    expect(f[2].descricao, contains('falta o nº do medidor'));
  });

  test('fotos e dados faltando aparecem separados, os dois levando ao mesmo medidor', () {
    final f = faltasDosMedidores([m(TipoMedidor.agua, numero: '')], (_) => 1);
    expect(f, hasLength(2));
    expect(f.every((x) => x.tipo == TipoMedidor.agua), isTrue);
  });

  test('nº e leitura sem algarismo não valem ("-", "x", "não tem")', () {
    expect(erroNumeroMedidor(''), 'Obrigatório');
    expect(erroNumeroMedidor('  - '), isNotNull);
    expect(erroNumeroMedidor('não tem'), isNotNull);
    expect(erroNumeroMedidor('Y17S023422'), isNull);
    expect(erroLeituraMedidor(''), 'Obrigatória');
    expect(erroLeituraMedidor('x'), isNotNull);
    expect(erroLeituraMedidor('1.234,5'), isNull);
    expect(faltasDosMedidores([m(TipoMedidor.energia, numero: 'xx', leitura: '--')], (_) => 2), hasLength(1));
  });

  test('"sem acesso" dispensa o nº e a leitura, mas pede o motivo (e as fotos)', () {
    final sem = m(TipoMedidor.agua, numero: '', leitura: '', semAcesso: true);
    final f = faltasDosMedidores([sem], (_) => 2);
    expect(f.single.descricao, 'Medidor de água: sem acesso, falta escrever o motivo');
    expect(faltasDosMedidores([m(TipoMedidor.agua, numero: '', leitura: '', semAcesso: true, motivo: '  ')], (_) => 2),
        hasLength(1));
    final comMotivo = m(TipoMedidor.agua, numero: '', leitura: '', semAcesso: true, motivo: 'Caixa ou porta trancada');
    expect(faltasDosMedidores([comMotivo], (_) => 2), isEmpty);
    expect(faltasDosMedidores([comMotivo], (_) => 1).single.descricao, contains('1 de 2 fotos'));
  });

  test('resumo curto para os selos', () {
    expect(resumoFaltaMedidor(m(TipoMedidor.energia), 1), '1/2 fotos');
    expect(resumoFaltaMedidor(m(TipoMedidor.energia, numero: '', leitura: ''), 2), 'falta nº e leitura');
    expect(resumoFaltaMedidor(m(TipoMedidor.energia, numero: ''), 2), 'falta o nº');
    expect(resumoFaltaMedidor(m(TipoMedidor.energia, leitura: ''), 2), 'falta a leitura');
    expect(resumoFaltaMedidor(m(TipoMedidor.energia, semAcesso: true), 2), 'falta o motivo');
    expect(resumoFaltaMedidor(m(TipoMedidor.energia, semAcesso: true, motivo: 'Visor ilegível'), 2), isNull);
    expect(resumoFaltaMedidor(m(TipoMedidor.energia), 2), isNull);
    expect(resumoFaltaMedidor(m(TipoMedidor.gas, naoPossui: true, numero: ''), 0), 'falta a foto do local');
    expect(resumoFaltaMedidor(m(TipoMedidor.gas, naoPossui: true, numero: ''), 1), isNull);
  });

  test('entrada da saída guarda o "sem acesso" só quando marcado', () {
    const normal = MedidorEntrada(tipo: TipoMedidor.agua, leitura: '12');
    expect(normal.paraJson(), isNot(contains('semAcesso')));
    const sem = MedidorEntrada(tipo: TipoMedidor.agua, semAcesso: true);
    expect(MedidorEntrada.deJson(sem.paraJson()).semAcesso, isTrue);
    expect(MedidorEntrada.deJson(normal.paraJson()).semAcesso, isFalse);
  });

  group('banco e snapshot', () {
    test('"sem acesso" e o motivo ficam salvos e vão no snapshot; o medidor normal sai como antes', () async {
      final b = await _bancoNovo();
      final vis = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
      await b.salvarMedidor(Medidor(vistoriaId: vis.id, tipo: TipoMedidor.energia, numero: 'Y17S023422', leitura: '0012345'));
      await b.salvarMedidor(Medidor(
          vistoriaId: vis.id, tipo: TipoMedidor.agua, semAcesso: true, motivoSemAcesso: ' Caixa ou porta trancada '));
      final lidos = await b.medidores(vis.id);
      final agua = lidos.firstWhere((x) => x.tipo == TipoMedidor.agua);
      expect(agua.semAcesso, isTrue);
      expect(agua.motivoSemAcesso, 'Caixa ou porta trancada');
      expect(lidos.firstWhere((x) => x.tipo == TipoMedidor.energia).semAcesso, isFalse);

      final snap = await exportarVistoria(b, vis.id);
      final medidores = [for (final x in snap['medidores'] as List) x as Map];
      final energia = medidores.firstWhere((x) => x['tipo'] == 'energia');
      expect(energia.keys, isNot(contains('sem_acesso')));
      expect(energia.keys, isNot(contains('motivo_sem_acesso')));
      final aguaSnap = medidores.firstWhere((x) => x['tipo'] == 'agua');
      expect(aguaSnap['sem_acesso'], 1);
      expect(aguaSnap['motivo_sem_acesso'], 'Caixa ou porta trancada');

      // Desmarcou o "sem acesso": o motivo some (não vai para o laudo).
      await b.salvarMedidor(Medidor(vistoriaId: vis.id, tipo: TipoMedidor.agua, motivoSemAcesso: 'Caixa ou porta trancada'));
      expect((await b.medidores(vis.id)).firstWhere((x) => x.tipo == TipoMedidor.agua).motivoSemAcesso, '');
      await b.db.close();
    });

    test('snapshot de outro celular sem as colunas novas entra como medidor normal', () {
      expect(medidorParaSnapshot({'tipo': 'gas', 'nao_possui': 1, 'sem_acesso': 0, 'motivo_sem_acesso': ''}),
          {'tipo': 'gas', 'nao_possui': 1});
    });

    test('banco da v11 ganha as colunas do "sem acesso" sem perder o medidor', () async {
      final caminho = '${Directory.systemTemp.createTempSync('medidores_v11_').path}/v11.db';
      final antigo = await openDatabase(caminho, version: 11, onCreate: (db, _) async {
        await db.execute('CREATE TABLE vistoria (id TEXT PRIMARY KEY, endereco TEXT)');
        await db.execute('''
          CREATE TABLE medidor (
            vistoria_id TEXT NOT NULL,
            tipo TEXT NOT NULL,
            ligado INTEGER,
            numero TEXT NOT NULL DEFAULT '',
            leitura TEXT NOT NULL DEFAULT '',
            nao_possui INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (vistoria_id, tipo)
          )''');
        await db.insert('medidor', {'vistoria_id': 'v-antiga', 'tipo': 'energia', 'numero': 'N1', 'leitura': '10'});
      });
      await antigo.close();
      final b = await Banco.abrir(caminho: caminho);
      final cols = {for (final c in await b.db.rawQuery('PRAGMA table_info(medidor)')) c['name']};
      expect(cols, containsAll(['sem_acesso', 'motivo_sem_acesso']));
      final energia = (await b.medidores('v-antiga')).firstWhere((x) => x.tipo == TipoMedidor.energia);
      expect(energia.numero, 'N1');
      expect(energia.semAcesso, isFalse);
      expect(energia.motivoSemAcesso, '');
      await b.db.close();
    });
  });
}
