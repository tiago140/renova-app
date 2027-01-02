import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/equipe_vistoria.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/divisao.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const ana = 'ana@exemplo.test';
const bruno = 'bruno@exemplo.test';
const carla = 'carla@exemplo.test';
const vid = '7d1f2c4e-0000-4000-8000-000000000001';

EstadoEquipe estado({
  Map<String, Map<String, Object?>> divisao = const {},
  List<Map<String, Object?>> partes = const [],
  List<Map<String, Object?>> estrutura = const [],
}) =>
    EstadoEquipe.deJson({
      'vistoria_id': vid,
      'agenda_id': 'ag-1',
      'lider': ana,
      'membros': [
        {'email': ana, 'nome': 'Ana Paula Souza'},
        {'email': bruno, 'nome': 'Bruno Lima'},
        {'email': carla, 'nome': 'Carla Dias'},
      ],
      'estrutura': estrutura,
      'divisao': [
        for (final d in divisao.entries) {'chave': d.key, ...d.value},
      ],
      'partes': partes,
    });

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('nomes e pastas', () {
    test('iniciais e primeiro nome', () {
      expect(iniciaisDe('Ana Paula Souza'), 'AS');
      expect(iniciaisDe('bruno.lima@x.com'), 'BL');
      expect(iniciaisDe('carla'), 'CA');
      expect(iniciaisDe(''), '?');
      expect(const MembroDaEquipe(bruno, 'Bruno Lima').primeiroNome, 'Bruno');
      expect(const MembroDaEquipe('dani.reis@x.com', 'dani.reis@x.com').primeiroNome, 'Dani');
    });

    test('subpasta do membro no Storage', () {
      expect(pastaDoMembro('Ana.Souza@Renova.com.br'), 'ana_souza_renova_com_br');
      pastasEquipe.clear();
      expect(caminhoNoServidor(vid, 'f1'), '$vid/f1.jpg');
      pastasEquipe[vid] = pastaDoMembro(bruno);
      expect(caminhoNoServidor(vid, 'f1', video: true), '$vid/bruno_exemplo_test/f1.mp4');
      expect(caminhoNoServidor('outra', 'f1'), 'outra/f1.jpg', reason: 'vistoria comum não muda');
      pastasEquipe.clear();
    });
  });

  group('agenda', () {
    test('equipe chega no item da agenda (e no cache)', () {
      final itens = lerAgenda(jsonEncode([
        {
          'id': 'ag-1',
          'dia': '2026-10-26',
          'tipo': 'ENTRADA',
          'equipe': {
            'vistoria_id': vid,
            'lider': ana,
            'membros': [
              {'email': ana, 'nome': 'Ana'},
              {'email': bruno, 'nome': 'Bruno'},
              {'email': carla, 'nome': 'Carla'},
            ],
          },
        },
        {'id': 'ag-2', 'dia': '2026-10-26'},
      ]));
      expect(itens.first.equipe!.vistoriaId, vid);
      expect(itens.first.equipe!.membros.map((m) => m.email), [ana, bruno, carla]);
      expect(itens.last.equipe, isNull);
      final ida = lerAgenda(jsonEncode([itens.first.toJson()]));
      expect(ida.single.equipe!.lider, ana);
    });
  });

  group('divisão por ambientes', () {
    test('dono: servidor, e o pedido local (otimista) manda', () {
      final e = estado(divisao: {
        'sala': {'responsavel': ana, 'situacao': 'em_andamento'},
        'coz': {'responsavel': null, 'situacao': 'livre'},
      });
      expect(donoDe(e, 'sala'), ana);
      expect(donoDe(e, 'coz'), isNull);
      expect(donoDe(e, 'dorm'), isNull);
      final pend = [PedidoEquipe('coz', 'pegar', DateTime.utc(2026))];
      expect(donoDe(e, 'coz', pendentes: pend, eu: bruno), bruno);
      expect(podeEditarAmbiente(e, 'coz', bruno, pendentes: pend), isTrue);
      expect(podeEditarAmbiente(e, 'sala', bruno, pendentes: pend), isFalse);
      // o último pedido do ambiente vale
      final p2 = acrescentarPedido(pend, PedidoEquipe('coz', 'liberar', DateTime.utc(2026, 1, 2)));
      expect(p2, hasLength(1));
      expect(donoDe(e, 'coz', pendentes: p2, eu: bruno), isNull);
    });

    test('pegar: livre, meu, com outro, abandonado, líder pode passar por cima', () {
      final agora = DateTime.utc(2026, 10, 26, 12);
      final e = estado(divisao: {
        'sala': {'responsavel': ana, 'situacao': 'em_andamento', 'atualizado_em': '2026-10-26T11:50:00Z'},
        'coz': {'responsavel': bruno, 'situacao': 'em_andamento', 'atualizado_em': '2026-10-26T11:55:00Z'},
        'dorm': {'responsavel': carla, 'situacao': 'em_andamento', 'atualizado_em': '2026-10-26T09:00:00Z'},
        'banh': {'responsavel': carla, 'situacao': 'concluido', 'atualizado_em': '2026-10-26T09:00:00Z'},
      });
      expect(podePegar(e, 'quintal', carla, agora: agora), PodePegar.livre);
      expect(podePegar(e, 'coz', bruno, agora: agora), PodePegar.jaEMeu);
      expect(podePegar(e, 'coz', carla, agora: agora), PodePegar.comOutro);
      expect(podePegar(e, 'coz', ana, agora: agora), PodePegar.forcarComoLider);
      expect(podePegar(e, 'dorm', bruno, agora: agora), PodePegar.abandonado);
      // concluído não é "abandonado"
      expect(podePegar(e, 'banh', bruno, agora: agora), PodePegar.comOutro);
      // sinal recente na parte da Carla salva o dormitório dela
      final e2 = estado(divisao: {
        'dorm': {'responsavel': carla, 'situacao': 'em_andamento', 'atualizado_em': '2026-10-26T09:00:00Z'},
      }, partes: [
        {'membro': carla, 'atualizado_em': '2026-10-26T11:59:00Z'},
      ]);
      expect(podePegar(e2, 'dorm', bruno, agora: agora), PodePegar.comOutro);
    });

    test('progresso de cada membro (o deste celular vale mais)', () {
      final e = estado(divisao: {
        'sala': {'responsavel': ana, 'situacao': 'em_andamento'},
        'coz': {'responsavel': bruno, 'situacao': 'em_andamento'},
        'dorm': {'responsavel': bruno, 'situacao': 'concluido'},
      }, partes: [
        {
          'membro': bruno,
          'concluida': true,
          'ambientes': {
            'coz': {'itens': 8, 'prontos': 8, 'fotos': 12},
            'dorm': {'itens': 6, 'prontos': 3, 'fotos': 4},
          },
        },
        {
          'membro': ana,
          'ambientes': {
            'sala': {'itens': 9, 'prontos': 1, 'fotos': 1},
          },
        },
      ]);
      final p = progressoDosMembros(e,
          eu: ana, local: {'sala': const ProgressoAmbiente(itens: 9, prontos: 5, fotos: 7)}, chaves: ['sala', 'coz', 'dorm']);
      expect(p.map((x) => x.membro.email), [ana, bruno, carla]);
      expect([p[0].ambientes, p[0].prontos, p[0].itens], [1, 5, 9]);
      expect([p[1].ambientes, p[1].prontos, p[1].itens, p[1].concluiu], [2, 11, 14, true]);
      expect(p[2].ambientes, 0);
      expect(p[1].fracao, closeTo(11 / 14, 1e-9));
    });

    test('ambientes que faltam neste celular e estrutura para publicar', () {
      final e = estado(estrutura: [
        {'chave': 'sala', 'nome': 'Sala', 'ordem': 0},
        {'chave': 'coz', 'nome': 'Cozinha', 'ordem': 1},
        {'chave': 'dorm', 'nome': 'Dormitório 2', 'tipo': 'Dormitório', 'ordem': 1002},
      ]);
      final f = ambientesFaltando(e, ['sala']);
      expect(f.map((a) => a.chave), ['coz', 'dorm']);
      expect(f.last.tipo, 'Dormitório');
      final pub = estruturaParaPublicar([
        {'id': 'x', 'nome': 'Varanda', 'complemento': 'gourmet', 'ordem': 3},
      ]);
      expect(pub.single, {'chave': 'x', 'nome': 'Varanda', 'complemento': 'gourmet', 'tipo': 'Varanda', 'ordem': 3});
    });
  });

  group('preparação da parte (junção)', () {
    Map<String, Object?> snapshotDe(String eu) => {
          'versao': 1,
          'vistoria': {'id': vid, 'status': 'emAndamento'},
          'ambientes': [
            {'id': 'sala', 'nome': 'Sala'},
            {'id': 'coz', 'nome': 'Cozinha'},
            {'id': 'dorm', 'nome': 'Dormitório'},
          ],
          'itens': [
            {'id': '$eu-sala-1', 'ambiente_id': 'sala', 'nome': 'Piso', 'descricao': ''},
            {'id': '$eu-coz-1', 'ambiente_id': 'coz', 'nome': 'Pia', 'descricao': eu == carla ? 'Pia manchada' : 'Pia ok'},
            {'id': '$eu-dorm-1', 'ambiente_id': 'dorm', 'nome': 'Paredes', 'descricao': ''},
          ],
          'medidores': [
            {'vistoria_id': vid, 'tipo': 'agua'},
          ],
          'fotos': [
            {'id': '$eu-f1', 'item_id': '$eu-coz-1'},
            {'id': '$eu-f2', 'item_id': '$eu-dorm-1'},
            {'id': '$eu-f3', 'item_id': 'medidor:$vid:agua'},
          ],
        };

    final e = estado(divisao: {
      'sala': {'responsavel': ana, 'situacao': 'em_andamento'},
      'coz': {'responsavel': bruno, 'situacao': 'em_andamento'},
      'dorm': {'responsavel': carla, 'situacao': 'em_andamento'},
    });

    test('membro: os ambientes dele + os que ele mexeu; autoria em itens e fotos', () {
      final parte = prepararParte(snapshotDe(carla), estado: e, eu: carla, concluida: true);
      final amb = [for (final a in parte['ambientes'] as List) (a as Map)['id']];
      // dorm é dela; cozinha é do Bruno mas ela escreveu lá (vai como conflito, nada se perde); sala vazia fica fora
      expect(amb, ['coz', 'dorm']);
      final itens = (parte['itens'] as List).cast<Map>();
      expect(itens.map((i) => i['id']), ['$carla-coz-1', '$carla-dorm-1']);
      expect(itens.every((i) => i['autor_email'] == carla), isTrue);
      final fotos = (parte['fotos'] as List).cast<Map>().map((f) => f['id']).toList();
      // foto do medidor (fora de item) vai; nenhuma foto de item excluído
      expect(fotos, ['$carla-f1', '$carla-f2', '$carla-f3']);
      expect(parte['parte'], {'membro': carla, 'lider': false, 'meus': ['dorm'], 'concluida': true});
      expect(conflitosLocais(e, carla, {'coz': const ProgressoAmbiente(itens: 1, prontos: 1), 'dorm': const ProgressoAmbiente()}),
          ['coz']);
    });

    test('ambiente vazio de outro membro não vai (e a foto dele também não)', () {
      final s = snapshotDe(bruno);
      (s['itens'] as List)[1] = {'id': '$bruno-coz-1', 'ambiente_id': 'coz', 'nome': 'Pia', 'descricao': ''};
      final parte = prepararParte(s, estado: e, eu: bruno);
      // cozinha é dele (entra mesmo vazia); dorm tem foto do Bruno → entra como conteúdo
      expect([for (final a in parte['ambientes'] as List) (a as Map)['id']], ['coz', 'dorm']);
      final semFoto = Map<String, Object?>.of(s)..['fotos'] = [];
      final p2 = prepararParte(semFoto, estado: e, eu: bruno);
      expect([for (final a in p2['ambientes'] as List) (a as Map)['id']], ['coz']);
    });

    test('líder manda todos os ambientes (esqueleto) e os medidores', () {
      final parte = prepararParte(snapshotDe(ana), estado: e, eu: ana);
      expect((parte['ambientes'] as List).length, 3);
      expect((parte['medidores'] as List).length, 1);
      expect((parte['parte'] as Map)['lider'], isTrue);
    });

    test('3 membros: ids nunca colidem e a união cobre todos os ambientes', () {
      final partes = [for (final m in [ana, bruno, carla]) prepararParte(snapshotDe(m), estado: e, eu: m)];
      final ids = [for (final p in partes) for (final i in p['itens'] as List) (i as Map)['id']];
      expect(ids.toSet().length, ids.length);
      final ambientes = {for (final p in partes) for (final a in p['ambientes'] as List) (a as Map)['id']};
      expect(ambientes, {'sala', 'coz', 'dorm'});
      final fotos = [for (final p in partes) for (final f in p['fotos'] as List) (f as Map)['id']];
      expect(fotos.toSet().length, fotos.length);
    });
  });

  group('no celular (banco)', () {
    late Banco banco;
    setUp(() async => banco = await Banco.abrir(caminho: inMemoryDatabasePath));
    tearDown(() async {
      await banco.db.close();
      pastasEquipe.clear();
    });

    test('vistoria nasce com o id da equipe; parte, pedidos sem internet e pasta do membro', () async {
      final v = await banco.criarVistoria(
          endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026, 10, 26), agendaId: 'ag-1', id: vid);
      expect(v.id, vid);
      final eq = EquipeAgenda.deJson({
        'vistoria_id': vid,
        'lider': ana,
        'membros': [
          {'email': ana, 'nome': 'Ana'},
          {'email': bruno, 'nome': 'Bruno'},
        ],
      })!;
      final local = await EquipeVistoria.registrar(banco, eq, agendaId: 'ag-1', meuEmail: 'Bruno@Exemplo.test');
      expect(local.souAjudante, isTrue);
      expect(local.meuEmail, bruno);
      expect(pastasEquipe[vid], 'bruno_exemplo_test');

      // Sem login/internet: o pedido fica guardado e já vale neste celular.
      final modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());
      final r = await EquipeVistoria.pedir(banco, modelos, vid, 'amb-1', 'pegar');
      expect(r.online, isFalse);
      expect(r.equipe!.pendentes.single.chave, 'amb-1');
      expect(r.equipe!.podeEditar('amb-1'), isTrue);

      await EquipeVistoria.concluirMinhaParte(banco, vid);
      expect((await EquipeVistoria.daVistoria(banco, vid))!.parteConcluida, isTrue);
      await EquipeVistoria.concluirMinhaParte(banco, vid, concluida: false);
      expect((await EquipeVistoria.daVistoria(banco, vid))!.parteConcluida, isFalse);

      // Reabrir o app: a pasta do membro volta do banco.
      pastasEquipe.clear();
      await EquipeVistoria.carregarPastas(banco.db);
      expect(caminhoNoServidor(vid, 'f'), '$vid/bruno_exemplo_test/f.jpg');

      // Vistoria comum continua igual.
      final solo = await banco.criarVistoria(endereco: 'Rua B', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
      expect(await EquipeVistoria.daVistoria(banco, solo.id), isNull);
      expect(caminhoNoServidor(solo.id, 'f'), '${solo.id}/f.jpg');
    });

    test('progresso local por ambiente', () async {
      await banco.criarVistoria(endereco: 'Rua A', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026), id: vid);
      final modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());
      final a = await banco.adicionarAmbiente(
          vistoriaId: vid, tipo: 'Sala', itens: modelos.itensIniciais('Sala', ModeloAmbiente.painel));
      final p = await EquipeVistoria.progressoLocal(banco, vid);
      expect(p[a.id]!.itens, greaterThan(0));
      expect(p[a.id]!.prontos, 0);
    });
  });
}
