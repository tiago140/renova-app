import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/limpeza_local.dart';
import 'package:renova_vistoria/dominio/limpeza.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('regras (nunca perder foto)', () {
    Limpar regra({
      bool confirmada = true,
      bool fechada = true,
      bool ajuste = false,
      bool liberada = true,
      bool servidorTem = true,
      bool toda = true,
      int? dias = 10,
      int minimos = 10,
      bool manual = false,
    }) =>
        oQueLimpar(
          confirmada: confirmada,
          vistoriaFechada: fechada,
          comAjuste: ajuste,
          liberadaNoServidor: liberada,
          servidorConfirmaAFoto: servidorTem,
          vistoriaTodaNaNuvem: toda,
          diasDesdeLiberacao: dias,
          diasMinimos: minimos,
          manual: manual,
        );

    test('foto não confirmada nunca sai, seja qual for a idade', () {
      expect(regra(confirmada: false), Limpar.nada);
      expect(regra(confirmada: false, dias: 30), Limpar.nada);
      expect(regra(confirmada: false, dias: 365, manual: true), Limpar.nada);
    });

    test('vistoria aberta ou com ajuste/refazer: tudo fica', () {
      expect(regra(fechada: false), Limpar.nada);
      expect(regra(ajuste: true), Limpar.nada);
      expect(regra(ajuste: true, dias: 30, manual: true), Limpar.nada);
    });

    test('confirmada mas ainda não liberada no painel: fica inteira (nem a foto grande sai)', () {
      expect(regra(liberada: false, servidorTem: false), Limpar.nada);
      expect(regra(liberada: false, servidorTem: false, dias: 30, manual: true), Limpar.nada);
    });

    test('liberada: precisa do servidor confirmar a foto e a vistoria estar toda na nuvem', () {
      expect(regra(servidorTem: false), Limpar.nada);
      expect(regra(toda: false), Limpar.nada);
      expect(regra(), Limpar.tudo);
    });

    test('janela de contestação: 9 dias fica, 10 dias sai, sem data fica', () {
      expect(regra(dias: 9), Limpar.nada);
      expect(regra(dias: 10), Limpar.tudo);
      expect(regra(dias: 30), Limpar.tudo);
      expect(regra(dias: null), Limpar.nada);
      // Dias configurados no servidor (rv_ajustes 'app_limpeza').
      expect(regra(dias: 10, minimos: 15), Limpar.nada);
      expect(regra(dias: 15, minimos: 15), Limpar.tudo);
    });

    test('"Liberar espaço" manual dispensa só a espera dos dias, nunca a confirmação', () {
      expect(regra(dias: 0, manual: true), Limpar.tudo);
      expect(regra(dias: null, manual: true), Limpar.tudo);
      expect(regra(dias: 0, manual: true, confirmada: false), Limpar.nada);
      expect(regra(dias: 0, manual: true, toda: false), Limpar.nada);
    });

    test('nunca apaga fora da pasta das vistorias', () {
      expect(dentroDaPasta('/app/vistorias', '/app/vistorias/v1/fotos/a.jpg'), isTrue);
      expect(dentroDaPasta('/app/vistorias', '/app/vistorias/../preferencias.json'), isFalse);
      expect(dentroDaPasta('/app/vistorias', '/storage/emulated/0/DCIM/a.jpg'), isFalse);
      expect(dentroDaPasta('/app/vistorias', '/app/vistorias'), isFalse);
    });

    test('lê a resposta do servidor (fotos, dias, mínimo) e ignora linhas estranhas', () {
      final r = lerLimpezaServidor([
        {'vistoria_id': 'v1', 'situacao': 'liberada', 'fotos_confirmadas': ['a', 'b', 3], 'dias_desde_liberacao': 12, 'dias_minimos': 10},
        {'vistoria_id': 'v2', 'situacao': 'encerrada', 'fotos_confirmadas': null, 'dias_desde_liberacao': null},
        {'vistoria_id': 'v3', 'situacao': 'em_revisao', 'fotos_confirmadas': ['c']},
        {'situacao': 'liberada'},
        'lixo',
      ]);
      expect(r.keys, ['v1', 'v2']);
      expect(r['v1']!.fotos, {'a', 'b'});
      expect(r['v1']!.diasDesdeLiberacao, 12);
      expect(r['v1']!.diasMinimos, 10);
      expect(r['v2']!.fotos, isEmpty);
      expect(r['v2']!.diasDesdeLiberacao, isNull);
      expect(r['v2']!.diasMinimos, diasLimpezaPadrao);
      expect(lerLimpezaServidor(null), isEmpty);
      expect(lerLimpezaServidor({'erro': 'x'}), isEmpty);
    });

    test('espaço formatado', () {
      expect(formatarEspaco(500), '1 KB');
      expect(formatarEspaco(5 * 1024 * 1024 + 300000), '5,3 MB');
      expect(formatarEspaco(250 * 1024 * 1024), '250 MB');
      expect(formatarEspaco(3 * 1024 * 1024 * 1024), '3,0 GB');
    });
  });

  group('limpeza no celular', () {
    late Banco banco;
    late Directory tmp;
    late CofreFotos cofre;

    setUp(() async {
      banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      tmp = await Directory.systemTemp.createTemp('limpeza_');
      cofre = CofreFotos(raiz: tmp, registro: banco);
    });
    tearDown(() async {
      await banco.db.close();
      await tmp.delete(recursive: true);
    });

    Future<FotoSalva> foto(String vistoriaId, String id, {bool confirmada = false}) async {
      final f = await cofre.guardar(
        dados: Uint8List.fromList(List.generate(4000, (i) => (i * 7) % 256)),
        miniatura: Uint8List.fromList(List.generate(300, (i) => i % 256)),
        id: id,
        vistoriaId: vistoriaId,
        ambiente: 'Sala',
        item: 'Paredes',
        itemId: 'i-$vistoriaId',
        lente: 'celular',
      );
      if (confirmada) {
        await banco.db.update('foto', {'enviada_em': DateTime.now().toUtc().toIso8601String()},
            where: 'id = ?', whereArgs: [id]);
      }
      return f;
    }

    Future<Vistoria> vistoria({bool concluir = true}) async {
      var v = await banco.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime.now());
      v = await banco.iniciar(v.id);
      if (concluir) v = await banco.concluir(v.id);
      return v;
    }

    LimpezaLocal limpeza({Object? servidor, bool toda = true}) => LimpezaLocal(
          banco: banco,
          pastaVistorias: Directory(p.join(tmp.path, 'vistorias')),
          consultarServidor: () async => servidor,
          todaNaNuvem: (_) async => toda,
        );

    bool existe(String c) => File(c).existsSync();

    List<Map<String, Object?>> servidorDiz(String vid, List<String> fotos, {int? dias, int minimos = 10}) => [
          {
            'vistoria_id': vid,
            'situacao': 'liberada',
            'fotos_confirmadas': fotos,
            'dias_desde_liberacao': dias,
            'dias_minimos': minimos,
          }
        ];

    test('confirmada e concluída mas sem resposta do servidor: fica tudo (até a foto grande)', () async {
      final v = await vistoria();
      final ok = await foto(v.id, 'ok', confirmada: true);
      final r = await limpeza().limpar();
      expect(existe(ok.caminho), isTrue);
      expect(existe(nomeMiniatura(ok.caminho)), isTrue);
      expect(r.arquivos, 0);
      expect(await banco.fotosDoItem('i-${v.id}'), hasLength(1));
    });

    test('liberada há 9 dias: fica tudo (janela de contestação)', () async {
      final v = await vistoria();
      final a = await foto(v.id, 'a', confirmada: true);
      final r = await limpeza(servidor: servidorDiz(v.id, ['a'], dias: 9)).limpar();
      expect(existe(a.caminho), isTrue);
      expect(existe(nomeMiniatura(a.caminho)), isTrue);
      expect(r.vistorias, 0);
      expect(r.aguardandoDias, 1);
      expect((await banco.vistorias()).map((x) => x.id), contains(v.id));
    });

    test('liberada há 10 dias e tudo confirmado: sai tudo (fotos, miniaturas e dados)', () async {
      final v = await vistoria();
      final a = await foto(v.id, 'a', confirmada: true);
      final b = await foto(v.id, 'b', confirmada: true);
      final r = await limpeza(servidor: servidorDiz(v.id, ['a', 'b'], dias: 10)).limpar();
      expect(existe(a.caminho), isFalse);
      expect(existe(nomeMiniatura(a.caminho)), isFalse);
      expect(existe(b.caminho), isFalse);
      expect(existe(nomeMiniatura(b.caminho)), isFalse);
      expect(r.vistorias, 1);
      expect(r.arquivos, 4);
      expect((await banco.vistorias()).map((x) => x.id), isNot(contains(v.id)));
      expect(await banco.fotosDoItem('i-${v.id}'), isEmpty);
      expect(Directory(p.join(tmp.path, 'vistorias', v.id)).existsSync(), isFalse);
    });

    test('liberada há 30 dias mas com UMA foto não confirmada: a vistoria inteira fica', () async {
      final v = await vistoria();
      final a = await foto(v.id, 'a', confirmada: true);
      final pend = await foto(v.id, 'pend');
      final r = await limpeza(servidor: servidorDiz(v.id, ['a', 'pend'], dias: 30)).limpar();
      expect(existe(a.caminho), isTrue);
      expect(existe(nomeMiniatura(a.caminho)), isTrue);
      expect(existe(pend.caminho), isTrue);
      expect(existe(nomeMiniatura(pend.caminho)), isTrue);
      expect(r.vistorias, 0);
      expect(r.naoConfirmadas, 1);
      expect((await banco.vistorias()).map((x) => x.id), contains(v.id));
    });

    test('liberada há 30 dias, foto que o servidor não lista: fica tudo', () async {
      final v = await vistoria();
      final a = await foto(v.id, 'a', confirmada: true);
      final b = await foto(v.id, 'b', confirmada: true);
      await limpeza(servidor: servidorDiz(v.id, ['a'], dias: 30)).limpar();
      expect(existe(a.caminho), isTrue);
      expect(existe(b.caminho), isTrue);
    });

    test('liberada há 30 dias mas snapshot não confirmado (não está toda na nuvem): fica', () async {
      final v = await vistoria();
      final a = await foto(v.id, 'a', confirmada: true);
      await limpeza(servidor: servidorDiz(v.id, ['a'], dias: 30), toda: false).limpar();
      expect(existe(a.caminho), isTrue);
    });

    test('dias mínimos vindos do servidor: 12 dias com mínimo 15 fica; 15 sai', () async {
      final v = await vistoria();
      final a = await foto(v.id, 'a', confirmada: true);
      await limpeza(servidor: servidorDiz(v.id, ['a'], dias: 12, minimos: 15)).limpar();
      expect(existe(a.caminho), isTrue);
      await limpeza(servidor: servidorDiz(v.id, ['a'], dias: 15, minimos: 15)).limpar();
      expect(existe(a.caminho), isFalse);
    });

    test('vistoria em andamento: nada sai, mesmo confirmado e liberado há 30 dias', () async {
      final v = await vistoria(concluir: false);
      final ok = await foto(v.id, 'ok', confirmada: true);
      await limpeza(servidor: servidorDiz(v.id, ['ok'], dias: 30)).limpar();
      expect(existe(ok.caminho), isTrue);
    });

    test('com refazer pendente: nada sai', () async {
      final v = await vistoria();
      final ok = await foto(v.id, 'ok', confirmada: true);
      await banco.db.insert('refazer', {
        'id': 'rf1',
        'vistoria_id': v.id,
        'dados': '{}',
        'estado': 'pendente',
        'atualizado_em': DateTime.now().toUtc().toIso8601String(),
      });
      await limpeza(servidor: servidorDiz(v.id, ['ok'], dias: 30)).limpar();
      expect(existe(ok.caminho), isTrue);
      expect(existe(nomeMiniatura(ok.caminho)), isTrue);
    });

    test('"Liberar espaço" manual: liberada hoje e confirmada sai; não confirmada fica', () async {
      final v1 = await vistoria();
      final a = await foto(v1.id, 'a', confirmada: true);
      final v2 = await vistoria();
      final pend = await foto(v2.id, 'pend');
      final r = await limpeza(servidor: [
        ...servidorDiz(v1.id, ['a'], dias: 0),
        ...servidorDiz(v2.id, ['pend'], dias: 0),
      ]).limpar(manual: true);
      expect(existe(a.caminho), isFalse);
      expect(existe(pend.caminho), isTrue);
      expect(r.vistorias, 1);
      expect(r.naoConfirmadas, 1);
    });

    group('backup de 24 h', () {
      LimpezaLocal comBackup(Set<String> noServidor, List<String> reenviadas) => LimpezaLocal(
            banco: banco,
            pastaVistorias: Directory(p.join(tmp.path, 'vistorias')),
            consultarServidor: () async => null,
            todaNaNuvem: (_) async => true,
            backup: tempoBackup,
            fotosNoServidor: (_) async => noServidor,
            reenviar: (vid, _) async => reenviadas.add(vid),
          );
      Future<void> envelhecer(String vid, Duration quanto) async {
        final em = DateTime.now().toUtc().subtract(quanto).toIso8601String();
        await banco.db.update('foto', {'enviada_em': em}, where: 'vistoria_id = ?', whereArgs: [vid]);
      }

      test('menos de 24 h: as fotos ficam guardadas', () async {
        final v = await vistoria();
        final a = await foto(v.id, 'a', confirmada: true);
        await comBackup({'a'}, []).limpar();
        expect(existe(a.caminho), isTrue);
      });
      test('24 h e tudo no servidor: as fotos saem, os textos ficam', () async {
        final v = await vistoria();
        final a = await foto(v.id, 'a', confirmada: true);
        await envelhecer(v.id, const Duration(hours: 25));
        await comBackup({'a'}, []).limpar();
        expect(existe(a.caminho), isFalse);
        expect(existe(nomeMiniatura(a.caminho)), isFalse);
        expect((await banco.vistorias()).map((x) => x.id), contains(v.id));
      });
      test('24 h, mas falta foto no servidor: não apaga e reenvia', () async {
        final v = await vistoria();
        final a = await foto(v.id, 'a', confirmada: true);
        final b = await foto(v.id, 'b', confirmada: true);
        await envelhecer(v.id, const Duration(hours: 25));
        final re = <String>[];
        await comBackup({'a'}, re).limpar();
        expect(existe(a.caminho) && existe(b.caminho), isTrue);
        expect(re, [v.id]);
      });
      test('em andamento ou liberada antes das 24 h: nada sai', () async {
        final v = await vistoria(concluir: false);
        final a = await foto(v.id, 'a', confirmada: true);
        await envelhecer(v.id, const Duration(hours: 40));
        await comBackup({'a'}, []).limpar();
        expect(existe(a.caminho), isTrue);
        final w = await vistoria();
        final b = await foto(w.id, 'b', confirmada: true);
        await LimpezaLocal(
          banco: banco,
          pastaVistorias: Directory(p.join(tmp.path, 'vistorias')),
          consultarServidor: () async => servidorDiz(w.id, ['b'], dias: 0, minimos: 0),
          todaNaNuvem: (_) async => true,
          backup: tempoBackup,
        ).limpar();
        expect(existe(b.caminho), isTrue);
      });
    });

    test('sem internet: nada sai; o espaço é medido', () async {
      final v = await vistoria();
      final a = await foto(v.id, 'a', confirmada: true);
      final l = LimpezaLocal(
        banco: banco,
        pastaVistorias: Directory(p.join(tmp.path, 'vistorias')),
        consultarServidor: () async => throw const SocketException('sem rede'),
        todaNaNuvem: (_) async => true,
      );
      final antes = await l.medirEspaco();
      final r = await l.limpar(manual: true);
      expect(existe(a.caminho), isTrue);
      expect(r.arquivos, 0);
      expect(l.espaco.value, antes);
    });

    test('arquivo registrado fora da pasta das vistorias nunca é apagado', () async {
      final v = await vistoria();
      final fora = File(p.join(tmp.path, 'fora.jpg'))..writeAsBytesSync([1, 2, 3]);
      await banco.db.insert('foto', {
        ...FotoSalva(
          id: 'fora',
          vistoriaId: v.id,
          ambiente: 'Sala',
          item: 'Paredes',
          itemId: 'x',
          caminho: fora.path,
          sha256: 'x',
          bytes: 3,
          capturadaEm: DateTime.now(),
          lente: '1',
        ).paraMapa(),
        'enviada_em': DateTime.now().toUtc().toIso8601String(),
      });
      await limpeza(servidor: servidorDiz(v.id, ['fora'], dias: 30)).limpar();
      expect(fora.existsSync(), isTrue);
    });
  });
}
