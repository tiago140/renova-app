import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/fila_envio.dart';
import 'package:renova_vistoria/dados/lote_gravacao.dart';
import 'package:renova_vistoria/dados/medida_envio.dart';
import 'package:renova_vistoria/dados/sincronizacao.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ServidorNuvem _servidor(MockClient c) =>
    ServidorNuvem(cliente: c, url: 'https://x.supabase.co', chaveAnon: 'a', token: () async => 't');

/// Conferência da vistoria no servidor (21/12/2026): guarda o que foi gravado em
/// `app_vistorias` e responde o GET da leitura de volta. Devolve nulo quando o
/// pedido não é dessa conferência (o mock segue o fluxo dele).
Map<String, Object?>? _vistoriaGravada;
http.Response? _conferirVistoria(http.Request r) {
  final p = r.url.path;
  if (r.method == 'GET' && p == '/rest/v1/app_vistorias') {
    return http.Response(jsonEncode(_vistoriaGravada == null ? [] : [_vistoriaGravada]), 200);
  }
  if (r.method == 'POST' && p.endsWith('app_vistorias')) {
    final l = (jsonDecode(r.body) as List).first as Map<String, Object?>;
    _vistoriaGravada = {'id': l['id'], 'snapshot_hash': l['snapshot_hash'], 'total_fotos': l['total_fotos']};
  }
  return null;
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('puros', () {
    test('só Wi-Fi: vistoria concluída parada há 15 min ou mais libera as fotos pelo 4G', () {
      expect(fotosPodemSubir(soWifi: false, wifi: false), isTrue);
      expect(fotosPodemSubir(soWifi: true, wifi: true), isTrue);
      expect(fotosPodemSubir(soWifi: true, wifi: false), isFalse);
      expect(fotosPodemSubir(soWifi: true, wifi: null, concluidaParadaHa: const Duration(minutes: 14)), isFalse);
      expect(fotosPodemSubir(soWifi: true, wifi: false, concluidaParadaHa: const Duration(minutes: 15)), isTrue);
      expect(fotosPodemSubir(soWifi: true, wifi: false, forcando: true), isTrue);
    });

    test('paralelismo: 10 Wi-Fi, 8 móvel e reduz com quedas seguidas', () {
      expect(enviosSimultaneos(wifi: true), 10);
      expect(enviosSimultaneos(wifi: false), 8);
      expect(enviosSimultaneos(wifi: true, falhasRede: 1), 10);
      expect(enviosSimultaneos(wifi: true, falhasRede: 2), 5);
      expect(enviosSimultaneos(wifi: false, falhasRede: 3), 4);
      expect(enviosSimultaneos(wifi: true, falhasRede: 4), 1);
      expect(enviosSimultaneos(wifi: false, falhasRede: 9), 1);
    });

    test('espera dos dados e intervalos da varredura', () {
      expect(esperaDosDados(finalizada: false), esperaJuntarDados);
      expect(esperaDosDados(finalizada: true), Duration.zero);
      expect(esperaDosDados(finalizada: false, imediato: true), Duration.zero);
      expect(intervaloVarredura(pendencia: true), const Duration(seconds: 5));
      expect(intervaloVarredura(pendencia: false), const Duration(seconds: 10));
      expect(intervaloVarredura(pendencia: true, noFundo: true), const Duration(seconds: 30));
      expect(intervaloVarredura(pendencia: false, noFundo: true), const Duration(minutes: 2));
      expect(intervaloEnfileirar(pendencia: true), const Duration(seconds: 30));
      expect(intervaloEnfileirar(pendencia: false), const Duration(minutes: 1));
      // Pior caso dos dados: visto em até 10 s + espera de juntar 4 s.
      expect(intervaloVarredura(pendencia: false) + esperaJuntarDados, lessThanOrEqualTo(const Duration(seconds: 15)));
    });

    test('kbps, média móvel e quando mandar o resumo', () {
      expect(kbpsDe(125000, const Duration(seconds: 1)), 1000); // 1 Mbit/s
      expect(kbpsDe(0, const Duration(seconds: 1)), 0);
      expect(kbpsDe(10, Duration.zero), 0);
      expect(mediaMovel(0, 800), 800);
      expect(mediaMovel(1000, 0), 1000);
      expect(mediaMovel(1000, 2000), closeTo(1300, 0.001));
      final t = DateTime(2026, 12, 1, 10);
      expect(deveEnviarResumo(t, null, houveTrabalho: false), isTrue);
      expect(deveEnviarResumo(t.add(const Duration(seconds: 30)), t, houveTrabalho: true), isFalse); // 1x por minuto
      expect(deveEnviarResumo(t.add(const Duration(minutes: 1)), t, houveTrabalho: true), isTrue);
      expect(deveEnviarResumo(t.add(const Duration(minutes: 2)), t, houveTrabalho: false), isFalse);
      expect(deveEnviarResumo(t.add(const Duration(minutes: 5)), t, houveTrabalho: false), isTrue); // sinal de vida
    });

    test('medida: rodada, médias, ida e volta no JSON e linha da gerência', () {
      final m = MedidaEnvio()..aparelhoId = 'ap1';
      final t = DateTime.utc(2026, 12, 1, 10);
      m.abrirRodada(t);
      m.registrarEnvio(250000);
      m.registrarEnvio(250000);
      m.registrarFalha('Sem internet agora', agora: t);
      final r = m.fecharRodada(t.add(const Duration(seconds: 4)))!;
      expect(r.fotos, 2);
      expect(r.bytes, 500000);
      expect(r.falhas, 1);
      expect(r.kbps, 1000);
      expect(m.kbpsMedio, 1000);
      expect(m.fotosTotal, 2);
      expect(m.ultimoSucessoEm, isNull); // rodada com falha não conta como sucesso
      m.abrirRodada(t);
      m.registrarEnvio(125000);
      m.fecharRodada(t.add(const Duration(seconds: 2)));
      expect(m.ultimoSucessoEm, isNotNull);
      expect(m.kbpsMedio, closeTo(1000 * 0.7 + 500 * 0.3, 0.01));
      expect(m.fecharRodada(), isNull);

      final outra = MedidaEnvio()..aplicarJson(jsonDecode(jsonEncode(m.paraJson())));
      expect(outra.aparelhoId, 'ap1');
      expect(outra.fotosTotal, 3);
      expect(outra.bytesTotal, 625000);
      expect(outra.ultimoErro, 'Sem internet agora');
      expect(outra.kbpsMedio, closeTo(m.kbpsMedio, 0.01));
      outra.aplicarJson('lixo'); // nunca lança

      final l = linhaSyncEstado(
          usuarioId: 'u1', email: 'a@b.c', aparelhoId: 'ap1', versaoApp: 'apk-9', fotosPendentes: 4, dadosPendentes: 1,
          wifi: false, medida: m, agora: t);
      expect(l['id'], 'u1:ap1');
      expect(l['rede'], 'movel');
      expect(l['fotos_pendentes'], 4);
      expect(l['erro_recente'], 'Sem internet agora');
      expect(l['versao_app'], 'apk-9');
      expect(jsonEncode(l), isNotEmpty);
      expect(linhaSyncEstado(
          usuarioId: 'u', email: '', aparelhoId: 'a', versaoApp: '', fotosPendentes: 0, dadosPendentes: 0, wifi: null,
          medida: MedidaEnvio())['rede'], 'desconhecida');
    });

    test('medida salva e lê do arquivo', () async {
      final tmp = await Directory.systemTemp.createTemp('medida_');
      try {
        final a = MedidaEnvio(arquivo: File('${tmp.path}/m.json'));
        await a.carregar();
        expect(a.aparelhoId, isNotEmpty);
        a.registrarEnvio(1000);
        await a.salvar();
        final b = MedidaEnvio(arquivo: File('${tmp.path}/m.json'));
        await b.carregar();
        expect(b.aparelhoId, a.aparelhoId);
        expect(b.bytesTotal, 1000);
      } finally {
        await tmp.delete(recursive: true);
      }
    });
  });

  group('coletor de gravação em lote', () {
    test('várias linhas na janela vão num pedido só', () async {
      final lotes = <int>[];
      final c = ColetorGravacao(
          gravarLote: (l) async => lotes.add(l.length), gravarUma: (l) async => lotes.add(1));
      await Future.wait([for (var i = 0; i < 5; i++) c.gravar({'id': 'f$i'})]);
      expect(lotes, [5]);
      await c.gravar({'id': 'sozinha'});
      expect(lotes, [5, 1]);
    });

    test('no máximo N por pedido', () async {
      final lotes = <int>[];
      final c = ColetorGravacao(
          gravarLote: (l) async => lotes.add(l.length), gravarUma: (l) async => lotes.add(1), maximo: 3);
      await Future.wait([for (var i = 0; i < 7; i++) c.gravar({'id': 'f$i'})]);
      expect(lotes.fold<int>(0, (a, b) => a + b), 7);
      expect(lotes.every((n) => n <= 3), isTrue);
    });

    test('lote recusado: cada linha sozinha, só a ruim falha', () async {
      final individuais = <String>[];
      final c = ColetorGravacao(
        gravarLote: (l) async => throw const ErroEnvio('foto_divergente', permanente: true),
        gravarUma: (l) async {
          if (l['id'] == 'ruim') throw const ErroEnvio('foto_divergente', permanente: true);
          individuais.add(l['id'] as String);
        },
      );
      final r = [for (final id in ['a', 'ruim', 'b']) c.gravar({'id': id}).then((_) => true).catchError((_) => false)];
      expect(await Future.wait(r), [true, false, true]);
      expect(individuais, ['a', 'b']);
    });

    test('queda de rede no lote não vira N pedidos: todas falham juntas', () async {
      var individuais = 0;
      final c = ColetorGravacao(
        gravarLote: (l) async => throw const SocketException('sem rede'),
        gravarUma: (l) async => individuais++,
      );
      final r = [for (var i = 0; i < 3; i++) c.gravar({'id': 'f$i'}).then((_) => true).catchError((_) => false)];
      expect(await Future.wait(r), [false, false, false]);
      expect(individuais, 0);
      expect(recusadoPeloServidor(const ErroEnvio('x', semLogin: true)), isFalse);
      expect(recusadoPeloServidor(const ErroEnvio('x')), isFalse);
      expect(recusadoPeloServidor(const ErroEnvio('x', permanente: true)), isTrue);
    });
  });

  group('motor', () {
    late Directory tmp;
    late Banco banco;
    late FilaEnvio fila;
    late CofreFotos cofre;
    late String vid;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('rapido_');
      banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      await FilaEnvio.preparar(banco.db);
      await prepararTabelasRemotas(banco.db);
      fila = FilaEnvio(banco.db);
      cofre = CofreFotos(raiz: tmp, registro: banco);
      final v = await banco.criarVistoria(endereco: 'Rua C', tipo: TipoVistoria.entrada, agendadaPara: DateTime.utc(2026));
      await banco.iniciar(v.id);
      vid = v.id;
      _vistoriaGravada = null;
    });
    tearDown(() async {
      CofreFotos.aoGuardar = null;
      await banco.db.close();
      await tmp.delete(recursive: true);
    });

    Future<void> guardar(String id) => cofre.guardar(
        dados: Uint8List.fromList(List<int>.generate(3000, (i) => (i + id.hashCode) % 256)),
        id: id, vistoriaId: vid, ambiente: 'Sala', item: 'Piso', itemId: 'i1', lente: '1',
        miniatura: Uint8List.fromList([1, 2])).then((_) {});

    test('6 fotos: as originais sobem antes das miniaturas, tudo confirmado, gravação em lote', () async {
      for (var i = 0; i < 6; i++) {
        await guardar('p$i');
      }
      final pedidosFotos = <int>[];
      final objetos = <String>[];
      final cliente = MockClient((r) async {
        final conf = _conferirVistoria(r);
        if (conf != null) return conf;
        final p = r.url.path;
        if (r.method == 'POST' && p.startsWith('/storage/v1/object/vistorias/')) {
          objetos.add(p.split('/').last);
          return http.Response('{}', 200);
        }
        if (r.method == 'POST' && p.endsWith('app_fotos')) {
          pedidosFotos.add((jsonDecode(r.body) as List).length);
          return http.Response('', 201);
        }
        if (r.method == 'POST' && p.startsWith('/rest/v1/')) return http.Response('', 201);
        return http.Response('não esperado', 400);
      });
      final medida = MedidaEnvio();
      final motor = MotorEnvio(banco: banco, fila: fila, servidor: _servidor(cliente), medida: medida);
      await motor.enfileirarTudo();
      await motor.processar(paralelos: 6);
      expect(pedidosFotos.fold<int>(0, (a, b) => a + b), 6);
      expect(pedidosFotos.length, lessThan(6)); // juntou
      expect(objetos.where((o) => o.endsWith('.mini.jpg')).length, 6); // cada miniatura uma vez só
      final primeiraMini = objetos.indexWhere((o) => o.endsWith('.mini.jpg'));
      expect(objetos.take(primeiraMini).where((o) => !o.contains('.mini.') && !o.contains('.ia.')).length, 6);
      expect(await banco.db.query('fila_envio', where: "estado != 'confirmado'"), isEmpty);
      expect(await banco.pendentesDeEnvio(vid), isEmpty);
      expect(medida.fotosTotal, 6);
      expect(medida.bytesTotal, greaterThan(6 * 3000));
      expect(medida.ultimaRodada!.fotos, 6);
    });

    test('lote recusado por uma foto divergente: só ela volta; as outras confirmam', () async {
      for (var i = 0; i < 4; i++) {
        await guardar('d$i');
      }
      final cliente = MockClient((r) async {
        final conf = _conferirVistoria(r);
        if (conf != null) return conf;
        final p = r.url.path;
        if (r.method == 'POST' && p.startsWith('/storage/v1/object/vistorias/')) return http.Response('{}', 200);
        if (r.method == 'POST' && p.endsWith('app_fotos')) {
          if (r.body.contains('"d2"')) {
            return http.Response('{"code":"P0001","message":"foto_divergente"}', 400);
          }
          return http.Response('', 201);
        }
        if (r.method == 'POST' && p.startsWith('/rest/v1/')) return http.Response('', 201);
        return http.Response('não esperado', 400);
      });
      final motor = MotorEnvio(banco: banco, fila: fila, servidor: _servidor(cliente), medida: MedidaEnvio());
      await motor.enfileirarTudo();
      await motor.processar(paralelos: 4, limite: const Duration(seconds: 5));
      for (final id in ['d0', 'd1', 'd3']) {
        expect((await fila.item('foto:$id'))!.estado, EstadoFila.confirmado, reason: id);
      }
      final ruim = (await fila.item('foto:d2'))!;
      expect(ruim.estado, EstadoFila.aguardando);
      expect(ruim.erro, contains('diferente'));
      // Nunca marca enviada sem o servidor confirmar.
      final enviadas = await banco.db.query('foto', columns: ['id'], where: 'enviada_em IS NOT NULL');
      expect(enviadas.map((l) => l['id']).toSet(), {'d0', 'd1', 'd3'});
    });

    test('miniatura que falha na subida junto não impede a foto e continua na fila', () async {
      await guardar('m1');
      final cliente = MockClient((r) async {
        final conf = _conferirVistoria(r);
        if (conf != null) return conf;
        final p = r.url.path;
        if (r.method == 'POST' && p.endsWith('.mini.jpg') && !p.contains('retry')) {
          return http.Response('{"statusCode":"500"}', 500);
        }
        if (r.method == 'POST' && p.startsWith('/storage/v1/object/vistorias/')) return http.Response('{}', 200);
        if (r.method == 'POST' && p.startsWith('/rest/v1/')) return http.Response('', 201);
        return http.Response('não esperado', 400);
      });
      final motor = MotorEnvio(banco: banco, fila: fila, servidor: _servidor(cliente), medida: MedidaEnvio());
      await motor.enfileirarTudo();
      await motor.processar(paralelos: 2, limite: const Duration(seconds: 3));
      expect((await fila.item('foto:m1'))!.estado, EstadoFila.confirmado);
      // A miniatura segue pendente (nada perdido); o caminho antigo tenta de novo com espera.
      final mini = (await fila.item('miniatura:m1'))!;
      expect(mini.estado, isNot(EstadoFila.confirmado));
    });

    Future<List<String>> conferencia(Object Function() noServidor, {required bool apagarArquivo}) async {
      for (var i = 0; i < 31; i++) {
        await guardar('c$i');
      }
      final reenviadas = <String>[];
      var conferiu = false;
      final cliente = MockClient((r) async {
        final conf = _conferirVistoria(r);
        if (conf != null) return conf;
        final p = r.url.path;
        if (r.method == 'GET' && p.endsWith('app_fotos')) {
          conferiu = true;
          if (apagarArquivo) {
            final l = await banco.db.query('foto', columns: ['caminho'], where: "id = 'c3'");
            await File(l.first['caminho'] as String).delete();
          }
          return http.Response(jsonEncode(noServidor()), 200);
        }
        if (r.method == 'POST' && p.startsWith('/storage/v1/object/vistorias/')) {
          final nome = p.split('/').last;
          if (conferiu && !nome.contains('.mini.') && !nome.contains('.ia.')) reenviadas.add(nome);
          return http.Response('{}', 200);
        }
        if (r.method == 'POST' && p.startsWith('/rest/v1/')) return http.Response('', 201);
        return http.Response('não esperado', 400);
      });
      final motor = MotorEnvio(banco: banco, fila: fila, servidor: _servidor(cliente), medida: MedidaEnvio());
      await motor.enfileirarTudo();
      await motor.processar(paralelos: 6, limite: const Duration(seconds: 20));
      expect(conferiu, isTrue);
      return reenviadas;
    }

    test('conferência a cada 30: a foto que o servidor não tem sobe de novo, uma vez', () async {
      final r = await conferencia(
          () => [for (var i = 0; i < 31; i++) if (i != 3) {'id': 'c$i'}], apagarArquivo: false);
      expect(r, ['c3.jpg']);
      expect(await banco.pendentesDeEnvio(vid), isEmpty);
    });

    test('conferência: lista vazia do servidor não reenvia nada', () async {
      expect(await conferencia(() => const [], apagarArquivo: false), isEmpty);
    });

    test('conferência: sem o arquivo no celular, não volta para a fila', () async {
      final r = await conferencia(
          () => [for (var i = 0; i < 31; i++) if (i != 3) {'id': 'c$i'}], apagarArquivo: true);
      expect(r, isEmpty);
      expect(await banco.pendentesDeEnvio(vid), isEmpty);
    });

    test('dados: mudança espera para juntar; finalizada e Sincronizar sobem já', () async {
      final cliente = MockClient((r) async => _conferirVistoria(r) ?? http.Response('', 201));
      final motor = MotorEnvio(
          banco: banco, fila: fila, servidor: _servidor(cliente), medida: MedidaEnvio(), juntarDados: true);
      await motor.enfileirarDados();
      await motor.processar(incluirArquivos: false);
      expect((await fila.item('dados:$vid'))!.estado, EstadoFila.confirmado);

      // Mudou enquanto fotografa: não sobe antes de ~4 s (junta as mudanças seguidas).
      await banco.salvarDescritivo(vid, tipoImovel: 'Apartamento');
      await motor.enfileirarDados();
      var it = (await fila.item('dados:$vid'))!;
      expect(it.estado, EstadoFila.aguardando);
      final falta = it.proximoEm!.difference(DateTime.now());
      expect(falta.inMilliseconds, inInclusiveRange(2500, 4000));
      expect((await fila.devidos(DateTime.now(), tipos: {TipoFila.dados})), isEmpty);
      // Passados os 4 s, sobe sozinho (nunca fica parado).
      expect((await fila.devidos(DateTime.now().add(esperaJuntarDados + const Duration(seconds: 1)))).map((i) => i.id),
          contains('dados:$vid'));

      // "Sincronizar" (imediato): sobe já.
      await motor.processar(incluirArquivos: false); // nada devido ainda
      expect((await fila.item('dados:$vid'))!.estado, EstadoFila.aguardando);
      await motor.enfileirarDados(imediato: true);
      expect((await fila.devidos(DateTime.now(), tipos: {TipoFila.dados})).length, 1);
      await motor.processar(incluirArquivos: false);
      expect((await fila.item('dados:$vid'))!.estado, EstadoFila.confirmado);

      // Vistoria finalizada: sobe já, sem esperar.
      await banco.salvarDescritivo(vid, tipoImovel: 'Casa');
      await banco.db.update('vistoria', {'status': StatusVistoria.finalizadaAguardandoEnvio.name}, where: 'id = ?', whereArgs: [vid]);
      await motor.enfileirarDados();
      it = (await fila.item('dados:$vid'))!;
      expect(it.estado, EstadoFila.aguardando);
      expect(it.proximoEm, isNull);
    });

    test('sem juntarDados (segundo plano e padrão) a mudança sobe na hora', () async {
      final cliente = MockClient((r) async => _conferirVistoria(r) ?? http.Response('', 201));
      final motor = MotorEnvio(banco: banco, fila: fila, servidor: _servidor(cliente), medida: MedidaEnvio());
      await motor.enfileirarDados();
      await motor.processar(incluirArquivos: false);
      await banco.salvarDescritivo(vid, tipoImovel: 'Apartamento');
      await motor.enfileirarDados();
      expect((await fila.item('dados:$vid'))!.proximoEm, isNull);
    });
  });
}
