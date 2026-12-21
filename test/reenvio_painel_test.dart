// "Reenviar agora" do painel (Tiago, 04/11/2026): o celular manda de novo a versão atual e as fotos que faltam.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/fila_envio.dart';
import 'package:renova_vistoria/dados/reenvio_painel.dart';
import 'package:renova_vistoria/dados/sincronizacao.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Servidor {
  final objetos = <String, List<int>>{};
  final linhas = <String, Map<String, Map<String, Object?>>>{};
  List<Object?> pedidos = [];
  final feitos = <Map<String, Object?>>[];
  var dadosEnviados = 0;

  MockClient cliente() => MockClient((r) async {
        final p = r.url.path;
        const obj = '/storage/v1/object/vistorias/';
        const info = '/storage/v1/object/info/vistorias/';
        if (r.method == 'POST' && p.startsWith(obj)) {
          objetos[p.substring(obj.length)] = r.bodyBytes;
          return http.Response('{"Key":"ok"}', 200);
        }
        if (r.method == 'GET' && p.startsWith(info)) {
          final o = objetos[p.substring(info.length)];
          return o == null ? http.Response('{"statusCode":"404"}', 404) : http.Response(jsonEncode({'size': o.length}), 200);
        }
        // Conferência da vistoria no servidor (lida de volta depois de gravar).
        if (r.method == 'GET' && p == '/rest/v1/app_vistorias') {
          final id = (r.url.queryParameters['id'] ?? '').replaceFirst('eq.', '');
          final l = linhas['app_vistorias']?[id];
          if (l == null) return http.Response('[]', 200);
          return http.Response(
              jsonEncode([
                {'id': l['id'], 'snapshot_hash': l['snapshot_hash'], 'total_fotos': l['total_fotos']}
              ]),
              200);
        }
        if (p == '/rest/v1/rpc/rv_app_reenvios') return http.Response(jsonEncode(pedidos), 200);
        if (p == '/rest/v1/rpc/rv_app_reenvio_feito') {
          feitos.add((jsonDecode(r.body) as Map).cast<String, Object?>());
          pedidos = [];
          return http.Response('', 204);
        }
        if (r.method == 'POST' && p.startsWith('/rest/v1/')) {
          final tabela = p.substring('/rest/v1/'.length);
          if (tabela == 'app_vistorias') dadosEnviados++;
          for (final l in (jsonDecode(r.body) as List).cast<Map<String, Object?>>()) {
            linhas.putIfAbsent(tabela, () => {})[l['id'] as String] = l;
          }
          return http.Response('', 201);
        }
        return http.Response('não esperado: ${r.method} $p', 400);
      });
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('pedido do painel: dados de novo, só as fotos que faltam, e avisa quando terminou', () async {
    ReenvioPainel.zerar();
    final tmp = await Directory.systemTemp.createTemp('reenvio_');
    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    try {
      await FilaEnvio.preparar(banco.db);
      await prepararTabelasRemotas(banco.db);
      final v = await banco.criarVistoria(endereco: 'Rua A', tipo: TipoVistoria.entrada, agendadaPara: DateTime.utc(2026));
      await banco.iniciar(v.id);
      final cofre = CofreFotos(raiz: tmp, registro: banco);
      for (final id in ['f1', 'f2']) {
        await cofre.guardar(
            dados: Uint8List.fromList(List<int>.generate(3000, (i) => i % 256)), id: id, vistoriaId: v.id, ambiente: 'Sala',
            item: 'Teto', itemId: 'i1', lente: '1', miniatura: Uint8List.fromList([1, 2, 3]));
      }
      final srv = _Servidor();
      final fila = FilaEnvio(banco.db);
      final motor = MotorEnvio(
          banco: banco, fila: fila,
          servidor: ServidorNuvem(cliente: srv.cliente(), url: 'https://x.supabase.co', chaveAnon: 'anon', token: () async => 't'));
      await motor.enfileirarTudo();
      await motor.processar();
      expect((await fila.item('foto:f2'))!.estado, EstadoFila.confirmado);
      expect(srv.dadosEnviados, 1);

      // Nada pedido: não mexe em nada.
      expect(await ReenvioPainel.conferir(motor, forcar: true), isFalse);

      // O painel pede; o servidor só tem a f1 (a f2 se perdeu). Pedido de outra vistoria é ignorado.
      srv.pedidos = [
        {'id': 'p1', 'vistoria_id': v.id, 'fotos': ['f1']},
        {'id': 'p2', 'vistoria_id': '00000000-0000-0000-0000-000000000000', 'fotos': []},
      ];
      expect(await ReenvioPainel.conferir(motor, forcar: true), isTrue);
      expect((await fila.item('dados:${v.id}'))!.estado, EstadoFila.aguardando);
      expect((await fila.item('foto:f2'))!.estado, EstadoFila.aguardando);
      expect((await fila.item('foto:f1'))!.estado, EstadoFila.confirmado);
      // O mesmo pedido de novo (antes de terminar) não reabre duas vezes; e respeita o intervalo.
      expect(await ReenvioPainel.conferir(motor, forcar: true), isFalse);
      expect(await ReenvioPainel.conferir(motor), isFalse);
      expect(await ReenvioPainel.concluir(motor), 0); // ainda não subiu

      srv.objetos.remove('${v.id}/f2.jpg');
      await motor.enfileirarTudo();
      await motor.processar();
      expect(srv.dadosEnviados, 2); // a versão atual subiu de novo, mesmo sem mudança
      expect(srv.objetos.containsKey('${v.id}/f2.jpg'), isTrue);
      expect(await ReenvioPainel.concluir(motor), 1);
      expect(srv.feitos.single['p_pedido'], 'p1');
      expect((srv.feitos.single['p_resultado'] as Map)['fotos_reenviadas'], 1);
      expect(await ReenvioPainel.concluir(motor), 0);
    } finally {
      await banco.db.close();
      await tmp.delete(recursive: true);
    }
  });

  test('servidor sem a função: segue em silêncio', () async {
    ReenvioPainel.zerar();
    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    try {
      await FilaEnvio.preparar(banco.db);
      final motor = MotorEnvio(
          banco: banco, fila: FilaEnvio(banco.db),
          servidor: ServidorNuvem(
              cliente: MockClient((r) async => http.Response('{"code":"PGRST202","message":"Could not find the function"}', 404)),
              url: 'https://x.supabase.co', chaveAnon: 'anon', token: () async => 't'));
      expect(await ReenvioPainel.conferir(motor, forcar: true), isFalse);
    } finally {
      await banco.db.close();
    }
  });
}
