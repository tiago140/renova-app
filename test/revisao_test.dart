import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/painel_remoto.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/revisao.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

PedidoRefazer _p(String id, {String amb = 'a1', String? item = 'i1', EstadoPedido estado = EstadoPedido.pendente, String motivo = ''}) =>
    PedidoRefazer(id: id, vistoriaId: 'v', ambienteId: amb, itemId: item, motivo: motivo, estado: estado);

/// Banco próprio de cada teste (o ":memory:" do ffi é compartilhado entre aberturas).
Future<Banco> _bancoNovo() => Banco.abrir(caminho: '${Directory.systemTemp.createTempSync('revisao_').path}/t.db');

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  tearDown(() => PainelRemoto.rpcDeTeste = null);

  group('situações (rv_app_situacoes)', () {
    test('lê as quatro situações, nula, liberada pela Nova e refazer', () {
      final l = lerSituacoes([
        {'vistoria_id': 'v1', 'codigo_rv': 'RV-2026-00042', 'situacao': 'em_revisao', 'refazer_pendentes': 0},
        {
          'vistoria_id': 'v2',
          'codigo_rv': 'RV-2026-00043',
          'situacao': 'liberada',
          'liberada_em': '2026-10-20T13:00:00Z',
          'liberada_pela_ia': true,
        },
        {'vistoria_id': 'v3', 'situacao': 'liberada', 'liberada_pela_ia': false},
        {'vistoria_id': 'v4', 'situacao': 'em_revisao', 'refazer_pendentes': '2'},
        {'vistoria_id': 'v5', 'situacao': null},
        {'vistoria_id': 'v6', 'situacao': 'encerrada'},
        {'vistoria_id': 'v7', 'situacao': 'em_contestacao'},
        {'situacao': 'liberada'}, // sem id: fora
        'lixo',
      ]);
      expect(l.map((s) => s.vistoriaId), ['v1', 'v2', 'v3', 'v4', 'v5', 'v6', 'v7']);
      expect(l[0].codigoRv, 'RV-2026-00042');
      expect(l[0].rotulo, 'Em revisão');
      expect(l[1].rotulo, 'Liberada pela Nova');
      expect(l[1].liberadaEm, DateTime.utc(2026, 10, 20, 13).toLocal());
      expect(l[1].liberadaOuDepois, isTrue);
      expect(l[2].rotulo, 'Liberada');
      expect(l[2].codigoRv, isNull);
      expect(l[3].refazerPendentes, 2);
      expect(l[3].rotuloRefazer, 'Refazer · 2');
      expect(l[0].rotuloRefazer, isNull);
      expect(l[4].situacao, isNull);
      expect(l[4].rotulo, isNull);
      expect(l[5].rotulo, 'Encerrada');
      expect(l[6].rotulo, 'Em contestação');
      expect(l[6].liberadaOuDepois, isTrue);
      expect(l[0].liberadaOuDepois, isFalse);
    });

    test('ida e volta pela cópia local', () {
      final s = lerSituacoes([
        {'vistoria_id': 'v2', 'codigo_rv': 'RV-1', 'situacao': 'liberada', 'liberada_em': '2026-10-20T13:00:00Z', 'liberada_pela_ia': true, 'refazer_pendentes': 1},
      ]).single;
      final volta = SituacaoRevisao.deJson(s.paraJson());
      expect(volta.paraJson(), s.paraJson());
    });

    test('resposta estranha vira lista vazia', () {
      expect(lerSituacoes(null), isEmpty);
      expect(lerSituacoes('x'), isEmpty);
      expect(lerSituacoes({'itens': [{'vistoria_id': 'a', 'situacao': 'liberada'}]}).single.vistoriaId, 'a');
    });
  });

  group('pedidos de refazer (rv_app_refazer)', () {
    test('lê ambiente/item/motivo; ignora cancelados, feitos e sem id', () {
      final l = lerPedidosRefazer([
        {'id': 'r1', 'ambiente_id': 'a1', 'ambiente': 'Sala', 'item_id': 'i1', 'item': 'Paredes', 'motivo': 'Foto tremida', 'situacao': 'pendente', 'em': '2026-10-21T10:00:00Z'},
        {'id': 'r2', 'ambiente_id': 'a2', 'ambiente': 'Cozinha', 'item_id': null, 'motivo': 'Faltou o ambiente todo'},
        {'id': 'r3', 'ambiente_id': 'a1', 'item_id': 'i2', 'situacao': 'cancelado'},
        {'id': 'r4', 'ambiente_id': 'a1', 'item_id': 'i3', 'situacao': 'feito'},
        {'ambiente_id': 'a1', 'item_id': 'i4'},
      ], vistoriaId: 'v');
      expect(l.map((p) => p.id), ['r1', 'r2']);
      expect(l[0].titulo, 'Sala › Paredes');
      expect(l[0].motivo, 'Foto tremida');
      expect(l[0].vistoriaId, 'v');
      expect(l[0].estado, EstadoPedido.pendente);
      expect(l[0].em, DateTime.utc(2026, 10, 21, 10).toLocal());
      expect(l[1].ambienteInteiro, isTrue);
      expect(l[1].titulo, 'Cozinha (ambiente inteiro)');
    });

    test('mesclar: novo entra pendente, conhecido mantém o estado, sumido sai (menos o enviado)', () {
      final locais = [
        _p('r1', estado: EstadoPedido.aberto, motivo: 'antigo'),
        _p('r2', estado: EstadoPedido.enviado),
        _p('r3', estado: EstadoPedido.pendente),
        _p('r4', estado: EstadoPedido.aberto),
      ];
      final remotos = [_p('r1', motivo: 'novo'), _p('r5')];
      final r = mesclarPedidos(locais, remotos);
      expect(r.map((p) => p.id), ['r1', 'r5', 'r2']);
      expect(r[0].estado, EstadoPedido.aberto);
      expect(r[0].motivo, 'novo');
      expect(r[1].estado, EstadoPedido.pendente);
      expect(r[2].estado, EstadoPedido.enviado);
    });

    test('itens liberados: só os pedidos; ambiente inteiro libera todos dele', () {
      Item it(String id, String amb) => Item(id: id, ambienteId: amb, nome: id, ordem: 0);
      final itens = {
        'a1': [it('i1', 'a1'), it('i2', 'a1')],
        'a2': [it('i3', 'a2'), it('i4', 'a2')],
      };
      final l = itensLiberados([
        _p('r1', item: 'i1', motivo: 'Foto tremida'),
        _p('r2', amb: 'a2', item: null, motivo: 'Refazer o ambiente'),
        _p('r3', item: 'i1', motivo: 'Texto incompleto'),
        _p('r4', item: 'nao-existe'),
      ], itens);
      expect(l.keys.toSet(), {'i1', 'i3', 'i4'});
      expect(l['i1'], 'Foto tremida · Texto incompleto');
      expect(l['i3'], 'Refazer o ambiente');
      expect(l.containsKey('i2'), isFalse, reason: 'item não pedido fica só leitura');
    });

    test('etapa no início: local manda; sem local vale o painel', () {
      const s = SituacaoRevisao(vistoriaId: 'v', situacao: SituacaoPainel.emRevisao, refazerPendentes: 2);
      expect(rotuloEtapaRefazer(etapaRefazer(s, const [])), 'Refazer · 2');
      expect(etapaRefazer(null, const []).etapa, EtapaRefazer.nenhum);
      expect(etapaRefazer(s, [_p('r1'), _p('r2')]).etapa, EtapaRefazer.pedido);
      final ajuste = etapaRefazer(s, [_p('r1', estado: EstadoPedido.aberto), _p('r2')]);
      expect(ajuste.etapa, EtapaRefazer.emAjuste);
      expect(rotuloEtapaRefazer(ajuste), 'Em ajuste · 2');
      final enviado = etapaRefazer(s, [_p('r1', estado: EstadoPedido.enviado), _p('r2', estado: EstadoPedido.enviado)]);
      expect(rotuloEtapaRefazer(enviado), 'Ajustes enviados', reason: 'o painel ainda conta 2 até confirmar');
      expect(etapaRefazer(const SituacaoRevisao(vistoriaId: 'v'), [_p('r1', estado: EstadoPedido.feito)]).etapa,
          EtapaRefazer.nenhum);
    });
  });

  group('erros do painel', () {
    test('"function does not exist" é reconhecido (painel em implantação)', () {
      expect(funcaoInexistente(404, '{"code":"PGRST202","message":"Could not find the function public.rv_app_situacoes(p_ids) in the schema cache"}'), isTrue);
      expect(funcaoInexistente(404, '{"code":"42883","message":"function rv_app_refazer(uuid) does not exist"}'), isTrue);
      expect(funcaoInexistente(400, '{"code":"P0001","message":"Não é possível"}'), isFalse);
      expect(erroDoPainel(404, '{"code":"PGRST202"}').indisponivel, isTrue);
      final nao = erroDoPainel(400, '{"code":"P0002","message":"Pedido não encontrado"}');
      expect(nao.naoEncontrado, isTrue);
      expect(nao.mensagem, 'Pedido não encontrado');
      expect(erroDoPainel(500, 'xx').mensagem, 'Erro 500 no painel.');
    });

    test('função ausente: o app segue sem situação e sem pedidos', () async {
      PainelRemoto.rpcDeTeste = (nome, _) async => throw erroDoPainel(404, '{"code":"PGRST202"}');
      expect(await PainelRemoto.situacoes(['v1']), isNull);
      expect(await PainelRemoto.refazer('v1'), isNull);
      expect(await PainelRemoto.refazerFeito('r1'), isFalse);
      final b = await _bancoNovo();
      final v = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
      await b.iniciar(v.id);
      await b.concluir(v.id);
      expect(await PainelRemoto.atualizar(b, naNuvem: (_) async => true), isFalse);
      expect(await b.situacoes(), isEmpty);
    });
  });

  group('banco (v10) e ajuste', () {
    test('código RV na vistoria, sem mudar o snapshot de quem não tem código', () async {
      final b = await _bancoNovo();
      final sem = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
      final com = await b.criarVistoria(
          endereco: 'Rua B, 2', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026), codigoRv: 'RV-2026-00042');
      expect((await b.vistoria(sem.id)).codigoRv, isNull);
      expect((await b.vistoria(com.id)).codigoRv, 'RV-2026-00042');
      expect((await exportarVistoria(b, sem.id))['vistoria'] as Map, isNot(contains('codigo_rv')));
      expect(((await exportarVistoria(b, com.id))['vistoria'] as Map)['codigo_rv'], 'RV-2026-00042');
      await b.salvarCodigoRv(sem.id, 'RV-2026-00050');
      expect((await b.vistoria(sem.id)).codigoRv, 'RV-2026-00050');
      await b.salvarCodigoRv(sem.id, '');
      expect((await b.vistoria(sem.id)).codigoRv, isNull);
    });

    test('banco da v9 sobe para a v10 sem perder a vistoria', () async {
      final caminho = '${Directory.systemTemp.createTempSync('revisao_v9_').path}/v9.db';
      final antigo = await openDatabase(caminho, version: 9, onCreate: (db, _) async {
        await db.execute('CREATE TABLE vistoria (id TEXT PRIMARY KEY, endereco TEXT)');
        await db.insert('vistoria', {'id': 'v-antiga', 'endereco': 'Rua Velha, 9'});
      });
      await antigo.close();
      final b = await Banco.abrir(caminho: caminho);
      final cols = {for (final c in await b.db.rawQuery('PRAGMA table_info(vistoria)')) c['name']};
      expect(cols, containsAll(['id', 'codigo_rv']));
      final l = await b.db.query('vistoria');
      expect(l.single['endereco'], 'Rua Velha, 9');
      expect(l.single['codigo_rv'], isNull);
      expect(await b.situacoes(), isEmpty);
      expect(await b.pedidosAguardandoPainel(), isEmpty);
    });

    test('situações ficam salvas para ver sem internet', () async {
      final b = await _bancoNovo();
      await b.salvarSituacoes(lerSituacoes([
        {'vistoria_id': 'v1', 'situacao': 'em_revisao'},
        {'vistoria_id': 'v2', 'situacao': 'liberada', 'liberada_pela_ia': true},
      ]));
      await b.salvarSituacoes(lerSituacoes([
        {'vistoria_id': 'v1', 'situacao': 'liberada'},
      ]));
      final s = await b.situacoes();
      expect(s['v1']!.rotulo, 'Liberada');
      expect(s['v2']!.rotulo, 'Liberada pela Nova');
    });

    test('fluxo: pedido → reabrir (só os itens pedidos) → enviar → painel avisado', () async {
      final b = await _bancoNovo();
      var v = await b.criarVistoria(endereco: 'Rua A, 1', tipo: TipoVistoria.entrada, agendadaPara: DateTime(2026));
      v = await b.iniciar(v.id);
      final sala = await b.adicionarAmbiente(
          vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Teto'), ItemModelo('Paredes'), ItemModelo('Piso')]);
      final itens = await b.itens(sala.id);
      await b.concluir(v.id);

      final chamadas = <String>[];
      PainelRemoto.rpcDeTeste = (nome, p) async {
        chamadas.add('$nome ${p.values.first}');
        return switch (nome) {
          'rv_app_situacoes' => [
              {'vistoria_id': v.id, 'codigo_rv': 'RV-2026-00042', 'situacao': 'em_revisao', 'refazer_pendentes': 1},
            ],
          // Formato do BACKEND.md: só ids, sem nomes.
          'rv_app_refazer' => [
              {'id': 'r1', 'ambiente_id': sala.id, 'item_id': itens[1].id, 'motivo': 'Foto tremida', 'em': '2026-10-21T10:00:00Z'},
            ],
          _ => null,
        };
      };
      expect(await PainelRemoto.atualizar(b, naNuvem: (_) async => false), isTrue);
      expect(chamadas, ['rv_app_situacoes [${v.id}]', 'rv_app_refazer ${v.id}']);
      expect((await b.situacoes())[v.id]!.codigoRv, 'RV-2026-00042');
      final pedidos = await b.pedidosRefazer(v.id);
      expect(pedidos.single.estado, EstadoPedido.pendente);
      expect(pedidos.single.titulo, 'Sala › Paredes', reason: 'nomes completados pelo celular');
      expect(await b.pedidosEmAjuste(v.id), isEmpty, reason: 'só abre quando o vistoriador pede');

      await b.reabrirParaAjuste(v.id);
      final ajuste = await b.pedidosEmAjuste(v.id);
      expect(ajuste.single.id, 'r1');
      final liberados = itensLiberados(ajuste, await b.itensDaVistoria(v.id));
      expect(liberados.keys, [itens[1].id]);
      expect(liberados[itens[1].id], 'Foto tremida');
      expect(liberados.containsKey(itens[0].id), isFalse);
      // A conclusão continua valendo: status e fim não mudam no ajuste.
      expect((await b.vistoria(v.id)).status, StatusVistoria.finalizadaAguardandoEnvio);

      // Atualizar no meio do ajuste não fecha nada.
      await PainelRemoto.atualizar(b, naNuvem: (_) async => false);
      expect((await b.pedidosEmAjuste(v.id)).single.id, 'r1');

      await b.marcarAjustesEnviados(v.id);
      expect(await b.pedidosEmAjuste(v.id), isEmpty);
      expect((await b.pedidosAguardandoPainel()).single.id, 'r1');

      // Ainda subindo: não avisa o painel.
      chamadas.clear();
      expect(await PainelRemoto.confirmarAjustes(b, naNuvem: (_) async => false), 0);
      expect(chamadas, isEmpty);
      // Tudo no servidor: rv_app_refazer_feito para cada pedido.
      expect(await PainelRemoto.confirmarAjustes(b, naNuvem: (_) async => true), 1);
      expect(chamadas, ['rv_app_refazer_feito r1']);
      expect(await b.pedidosAguardandoPainel(), isEmpty);
      expect(await b.pedidosRefazer(v.id), isEmpty);
      expect((await b.pedidosRefazer(v.id, comFeitos: true)).single.estado, EstadoPedido.feito);
    });

    test('pedido cancelado no painel some; o enviado espera a confirmação', () async {
      final b = await _bancoNovo();
      await b.salvarPedidosRefazer('v', [_p('r1'), _p('r2')]);
      await b.reabrirParaAjuste('v');
      await b.marcarAjustesEnviados('v');
      await b.salvarPedidosRefazer('v', [_p('r3')]);
      final l = await b.pedidosRefazer('v');
      expect(l.map((p) => '${p.id}:${p.estado.name}'), ['r3:pendente', 'r1:enviado', 'r2:enviado']);
      final porVistoria = await b.pedidosPorVistoria();
      expect(porVistoria['v']!.length, 3);
    });

    test('aviso de feito recusado por "não encontrado" conta como feito; erro de rede espera', () async {
      final b = await _bancoNovo();
      await b.salvarPedidosRefazer('v', [_p('r1'), _p('r2')]);
      await b.reabrirParaAjuste('v');
      await b.marcarAjustesEnviados('v');
      PainelRemoto.rpcDeTeste = (nome, p) async => p['p_refazer_id'] == 'r1'
          ? throw erroDoPainel(400, '{"code":"P0002","message":"não encontrado"}')
          : throw const ErroPainel('Sem internet.', temporario: true);
      expect(await PainelRemoto.confirmarAjustes(b, naNuvem: (_) async => true), 1);
      expect((await b.pedidosAguardandoPainel()).map((p) => p.id), ['r2']);
    });
  });
}
