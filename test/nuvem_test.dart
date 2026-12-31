import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/fila_envio.dart';
import 'package:renova_vistoria/dados/sincronizacao.dart';
import 'package:renova_vistoria/dados/snapshot_vistoria.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Servidor TUS de mentira (guarda os bytes recebidos por envio).
class _TusFalso {
  final envios = <String, List<int>>{};
  final tamanhos = <String, int>{};
  var patches = 0;
  int? falharNoPatch;
  var cabecalhosCriacao = <String, String>{};

  MockClient cliente() => MockClient((r) async {
        if (r.method == 'POST') {
          cabecalhosCriacao = r.headers;
          final id = 'u${envios.length + 1}';
          envios[id] = [];
          tamanhos[id] = int.parse(r.headers['Upload-Length']!);
          return http.Response('', 201, headers: {'location': '/storage/v1/upload/resumable/$id'});
        }
        final id = r.url.pathSegments.last;
        if (!envios.containsKey(id)) return http.Response('', 404);
        if (r.method == 'HEAD') {
          return http.Response('', 200, headers: {'upload-offset': '${envios[id]!.length}'});
        }
        if (r.method == 'PATCH') {
          patches++;
          if (patches == falharNoPatch) throw http.ClientException('conexão caiu');
          final offset = int.parse(r.headers['Upload-Offset']!);
          if (offset != envios[id]!.length) return http.Response('', 409);
          envios[id]!.addAll(r.bodyBytes);
          return http.Response('', 204, headers: {'upload-offset': '${envios[id]!.length}'});
        }
        return http.Response('', 405);
      });
}

/// Storage + tabelas de mentira para o motor de envio.
class _ServidorFalso {
  final objetos = <String, List<int>>{};
  final linhas = <String, Map<String, Map<String, Object?>>>{};
  var falharUploads = 0;
  var infoPedidos = 0;

  /// Simula a falha de 21/12/2026: o gravar responde 200 e a linha da vistoria
  /// não fica no servidor. A conferência tem de pegar isso.
  var engolirVistorias = false;

  /// Quantas vezes a conferência da vistoria foi pedida.
  var conferencias = 0;

  MockClient cliente() => MockClient((r) async {
        final p = r.url.path;
        const obj = '/storage/v1/object/vistorias/';
        const info = '/storage/v1/object/info/vistorias/';
        if (r.method == 'POST' && p.startsWith(obj)) {
          // Falha só a foto (a miniatura sobe ao mesmo tempo, em paralelo).
          if (falharUploads > 0 && !p.endsWith('.mini.jpg')) {
            falharUploads--;
            return http.Response('{"statusCode":"500","error":"internal"}', 500);
          }
          expect(r.headers['x-upsert'], 'true');
          objetos[p.substring(obj.length)] = r.bodyBytes;
          return http.Response('{"Key":"ok"}', 200);
        }
        if (r.method == 'GET' && p.startsWith(info)) {
          infoPedidos++;
          final o = objetos[p.substring(info.length)];
          return o == null ? http.Response('{"statusCode":"404"}', 404) : http.Response(jsonEncode({'size': o.length}), 200);
        }
        // Conferência da vistoria no servidor (lida de volta depois de gravar).
        if (r.method == 'GET' && p == '/rest/v1/app_vistorias') {
          conferencias++;
          final id = (r.url.queryParameters['id'] ?? '').replaceFirst('eq.', '');
          final l = linhas['app_vistorias']?[id];
          if (l == null) return http.Response('[]', 200);
          return http.Response(
              jsonEncode([
                {'id': l['id'], 'snapshot_hash': l['snapshot_hash'], 'total_fotos': l['total_fotos']}
              ]),
              200);
        }
        if (r.method == 'POST' && p.startsWith('/rest/v1/')) {
          final tabela = p.substring('/rest/v1/'.length);
          for (final l in (jsonDecode(r.body) as List).cast<Map<String, Object?>>()) {
            // "Engolir": responde bem e não guarda (a vistoria some em silêncio).
            if (tabela == 'app_vistorias' && engolirVistorias) continue;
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

  group('backoff', () {
    test('30 s, 1, 2, 4 min… até 30 min, nunca desiste', () {
      expect(esperaBackoff(0), Duration.zero);
      expect(esperaBackoff(1), const Duration(seconds: 10));
      expect(esperaBackoff(2), const Duration(seconds: 30));
      expect(esperaBackoff(3), const Duration(minutes: 1));
      expect(esperaBackoff(4), const Duration(minutes: 2));
      expect(esperaBackoff(5), const Duration(minutes: 4));
      expect(esperaBackoff(8), const Duration(minutes: 30));
      expect(esperaBackoff(500), const Duration(minutes: 30));
    });
  });

  group('erros do servidor', () {
    test('passageiros e permanentes', () {
      expect(erroDeResposta(503, '').permanente, isFalse);
      expect(erroDeResposta(429, '').permanente, isFalse);
      expect(erroDeResposta(401, '{"message":"jwt expired"}').permanente, isFalse);
      expect(erroDeResposta(400, '{"statusCode":"413","error":"Payload too large"}').permanente, isTrue);
      expect(erroDeResposta(400, '{"statusCode":"403","message":"new row violates row-level security policy"}').permanente,
          isTrue);
      expect(erroDeResposta(400, '{"statusCode":"404","error":"Bucket not found"}').mensagem, contains('preparado'));
      expect(erroDeRede(const SocketException('x')), isTrue);
      expect(erroDeRede(StateError('x')), isFalse);
    });

    test('token da sessão salva só vale com folga', () {
      final agora = DateTime.utc(2026, 10, 26, 12);
      String sessao(DateTime exp) =>
          jsonEncode({'access_token': 'abc', 'expires_at': exp.millisecondsSinceEpoch ~/ 1000});
      expect(tokenDaSessaoSalva(sessao(agora.add(const Duration(minutes: 30))), agora), 'abc');
      expect(tokenDaSessaoSalva(sessao(agora.add(const Duration(seconds: 30))), agora), isNull);
      expect(tokenDaSessaoSalva('lixo', agora), isNull);
      expect(tokenDaSessaoSalva(null, agora), isNull);
      expect(chaveSessaoSupabase('https://xzpgufkdhtsyfiljvosi.supabase.co'), 'sb-xzpgufkdhtsyfiljvosi-auth-token');
    });
  });

  group('TUS', () {
    test('metadados em base64 e pedaços de 6 MB', () {
      expect(metadadosTus({'bucketName': 'vistorias', 'objectName': 'v/f.mp4'}),
          'bucketName ${base64.encode(utf8.encode('vistorias'))},objectName ${base64.encode(utf8.encode('v/f.mp4'))}');
      expect(proximoPedaco(0, 14 * 1024 * 1024), (inicio: 0, fim: tamanhoPedacoTus));
      expect(proximoPedaco(12 * 1024 * 1024, 14 * 1024 * 1024), (inicio: 12 * 1024 * 1024, fim: 14 * 1024 * 1024));
    });

    test('conexão cai no meio e o envio continua do último pedaço aceito', () async {
      final servidor = _TusFalso()..falharNoPatch = 2;
      final dados = List<int>.generate(14 * 1024 * 1024, (i) => (i * 7) % 251);
      final tus = ClienteTus(
        cliente: servidor.cliente(),
        endpoint: Uri.parse('https://x.supabase.co/storage/v1/upload/resumable'),
        cabecalhos: () async => {'Authorization': 'Bearer t'},
      );
      String? urlSalva;
      var offsetSalvo = 0;
      Future<void> enviar() => tus.enviar(
            bucket: 'vistorias',
            objeto: 'v1/f1.mp4',
            tamanho: dados.length,
            tipoConteudo: 'video/mp4',
            urlSalva: urlSalva,
            ler: (i, f) async => dados.sublist(i, f),
            aoAvancar: (url, offset) async {
              urlSalva = url;
              offsetSalvo = offset;
            },
          );

      await expectLater(enviar(), throwsA(isA<http.ClientException>()));
      expect(offsetSalvo, tamanhoPedacoTus); // primeiro pedaço ficou guardado
      expect(urlSalva, 'https://x.supabase.co/storage/v1/upload/resumable/u1');
      expect(servidor.cabecalhosCriacao['Upload-Metadata'], contains(base64.encode(utf8.encode('v1/f1.mp4'))));

      await enviar(); // retoma (HEAD) sem criar outro envio
      expect(servidor.envios.keys, ['u1']);
      expect(servidor.envios['u1'], dados);
      expect(offsetSalvo, dados.length);
    });

    test('envio vencido no servidor recomeça do zero', () async {
      final servidor = _TusFalso();
      final dados = List<int>.filled(3 * 1024 * 1024, 9);
      final tus = ClienteTus(
        cliente: servidor.cliente(),
        endpoint: Uri.parse('https://x.supabase.co/storage/v1/upload/resumable'),
        cabecalhos: () async => {},
      );
      await tus.enviar(
        bucket: 'vistorias',
        objeto: 'v1/f2.mp4',
        tamanho: dados.length,
        tipoConteudo: 'video/mp4',
        urlSalva: 'https://x.supabase.co/storage/v1/upload/resumable/sumiu',
        ler: (i, f) async => dados.sublist(i, f),
        aoAvancar: (_, _) async {},
      );
      expect(servidor.envios['u1'], dados);
    });
  });

  group('snapshot', () {
    test('filtra colunas que este celular não tem', () {
      expect(filtrarColunas({'id': 'a', 'nova': 1}, {'id', 'nome'}), {'id': 'a'});
    });

    test('exporta e importa ida e volta (outro celular)', () async {
      final a = await Banco.abrir(caminho: inMemoryDatabasePath);
      final v = await a.criarVistoria(
          endereco: 'Rua São João, 10', tipo: TipoVistoria.entrada, agendadaPara: DateTime.utc(2026), agendaId: 'ag1');
      await a.iniciar(v.id);
      final sala = await a.adicionarAmbiente(
          vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Teto'), ItemModelo('Paredes')]);
      final itens = await a.itens(sala.id);
      await a.salvarItem(itens[0].copyWith(descricao: 'Gesso liso.'));
      await a.salvarMedidor(Medidor(vistoriaId: v.id, tipo: TipoMedidor.agua, leitura: '12'));
      await a.inserir(FotoSalva(
          id: 'f1', vistoriaId: v.id, ambiente: 'Sala', item: 'Teto', itemId: itens[0].id,
          caminho: '/celular/a/f1.jpg', sha256: 'abc', bytes: 10, capturadaEm: DateTime.utc(2026, 1, 2), lente: '1',
          marcacao: 'Canto 1'));

      final snap = await exportarVistoria(a, v.id);
      expect(snap['versao'], 1);
      final foto = (snap['fotos'] as List).single as Map;
      expect(foto.containsKey('caminho'), isFalse);
      expect(foto['storage_path'], '${v.id}/f1.jpg');
      final hash = hashSnapshot(snap);
      expect(hashSnapshot(await exportarVistoria(a, v.id)), hash);
      await a.db.close();

      // Passa pelo JSON (como no servidor) e com uma coluna de versão futura.
      final viaJson = (jsonDecode(jsonEncode(snap)) as Map).cast<String, Object?>();
      ((viaJson['itens'] as List).first as Map)['coluna_futura'] = 'x';

      final b = await Banco.abrir(caminho: inMemoryDatabasePath);
      final id = await importarVistoria(b, viaJson, pastaFotos: '/cache');
      expect(id, v.id);
      final vb = await b.vistoria(id);
      expect(vb.endereco, 'Rua São João, 10');
      expect(vb.agendaId, isNull);
      final ambs = await b.ambientes(id);
      expect(ambs.single.nome, 'Sala');
      final itensB = await b.itens(ambs.single.id);
      expect(itensB.map((i) => i.nome), ['Teto', 'Paredes']);
      expect(itensB.first.descricao, 'Gesso liso.');
      expect((await b.medidores(id)).firstWhere((m) => m.tipo == TipoMedidor.agua).leitura, '12');
      final fotosB = await b.fotosDoItem(itensB.first.id);
      expect(fotosB.single.caminho, '/cache/vistorias/${v.id}/fotos/f1.jpg');
      expect(fotosB.single.marcacao, 'Canto 1');
      expect(await b.pendentesDeEnvio(id), isEmpty); // baixada não volta para a fila
      final remota = await b.db.query('foto_remota');
      expect(remota.single['storage_path'], '${v.id}/f1.jpg');

      // Mesmo conteúdo dos dois lados (fora a agenda, que fica com quem fez).
      final deNovo = await exportarVistoria(b, id);
      expect((deNovo['itens'] as List).length, 2);
      expect(deNovo['fotos'], viaJson['fotos']);
      expect(deNovo['ambientes'], viaJson['ambientes']);

      // Baixar de novo substitui (item apagado lá some aqui).
      (viaJson['itens'] as List).removeLast();
      await importarVistoria(b, viaJson, pastaFotos: '/cache');
      expect((await b.itens(ambs.single.id)).map((i) => i.nome), ['Teto']);
      await b.db.close();
    });

    test('versão desconhecida pede para atualizar o app', () async {
      final b = await Banco.abrir(caminho: inMemoryDatabasePath);
      expect(() => importarVistoria(b, {'versao': 99, 'vistoria': {'id': 'x'}}, pastaFotos: '/c'),
          throwsA(isA<FormatException>()));
      await b.db.close();
    });
  });

  group('fila', () {
    late Banco banco;
    late FilaEnvio fila;
    setUp(() async {
      banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      await FilaEnvio.preparar(banco.db);
      fila = FilaEnvio(banco.db);
    });
    tearDown(() => banco.db.close());

    test('idempotente, ordem dados → foto → miniatura, reserva exclusiva e espera crescente', () async {
      final t0 = DateTime.utc(2026, 10, 26, 12);
      expect(await fila.garantir(TipoFila.miniatura, 'f1', 'v1', agora: t0), isTrue);
      expect(await fila.garantir(TipoFila.foto, 'f1', 'v1', agora: t0), isTrue);
      expect(await fila.garantir(TipoFila.foto, 'f1', 'v1', agora: t0), isFalse);
      expect(await fila.garantir(TipoFila.dados, 'v1', 'v1', agora: t0), isTrue);
      expect((await fila.devidos(t0)).map((i) => i.tipo), ['dados', 'foto', 'miniatura']);

      expect(await fila.reservar('foto:f1', t0), isTrue);
      expect(await fila.reservar('foto:f1', t0), isFalse); // outro processo
      expect((await fila.devidos(t0)).map((i) => i.id), isNot(contains('foto:f1')));
      // Processo morreu: depois da reserva vencer, volta para a fila.
      expect((await fila.devidos(t0.add(reservaEnvio))).map((i) => i.id), contains('foto:f1'));

      await fila.falhar('foto:f1', t0, 'Sem internet');
      var it = (await fila.item('foto:f1'))!;
      expect(it.estado, EstadoFila.aguardando);
      expect(it.proximoEm, t0.add(const Duration(seconds: 10)));
      await fila.falhar('foto:f1', t0, 'Sem internet');
      expect((await fila.item('foto:f1'))!.proximoEm, t0.add(const Duration(seconds: 30)));

      await fila.falhar('miniatura:f1', t0, 'Recusado', permanente: true);
      it = (await fila.item('miniatura:f1'))!;
      expect(it.estado, EstadoFila.erro);
      expect(it.erro, 'Recusado');
      // Erro permanente não trava o resto.
      expect((await fila.devidos(t0)).map((i) => i.id), ['dados:v1']);

      await fila.salvarProgresso('foto:f1', 'https://u/1', 6, t0);
      expect((await fila.item('foto:f1'))!.offset, 6);
      await fila.tentarTodosAgora();
      expect((await fila.devidos(t0)).length, 3);
      await fila.confirmar('foto:f1', t0);
      it = (await fila.item('foto:f1'))!;
      expect(it.estado, EstadoFila.confirmado);
      expect(it.urlUpload, isNull);
      expect(it.offset, 0);
    });

    test('resumo para o selo e o painel', () {
      final r = resumirFila([
        {'vistoria_id': 'v1', 'tipo': 'foto', 'estado': 'confirmado', 'n': 38},
        {'vistoria_id': 'v1', 'tipo': 'foto', 'estado': 'erro', 'n': 2},
        {'vistoria_id': 'v2', 'tipo': 'foto', 'estado': 'confirmado', 'n': 5},
        {'vistoria_id': 'v2', 'tipo': 'dados', 'estado': 'confirmado', 'n': 1},
      ], [
        {'vistoria_id': 'v1', 'estado': 'erro', 'erro': 'A foto não está mais no celular.'},
      ], logado: true);
      expect(r['v1']!.total, 40);
      expect(r['v1']!.confirmadas, 38);
      expect(r['v1']!.erros, 2);
      expect(r['v1']!.mensagem, 'A foto não está mais no celular.');
      expect(r['v2']!.completo, isTrue);
      expect(r['v2']!.mensagem, 'Tudo na nuvem');
      expect(r['']!.total, 45);
      expect(resumirFila([
        {'vistoria_id': 'v1', 'tipo': 'foto', 'estado': 'aguardando', 'n': 1},
      ], const [], logado: false)['v1']!.mensagem, 'Entre para enviar');
    });

    // 21/12/2026, vistoria REVIST-2026-00461: as 83 fotos subiram, a vistoria não,
    // e o cartão dizia "Na nuvem 83/83". Fotos confirmadas NUNCA valem por enviada.
    test('fotos todas no servidor e vistoria não: nunca conta como enviada', () {
      // Com o item 'dados' ainda pendente.
      final pendente = resumirFila([
        {'vistoria_id': 'v1', 'tipo': 'foto', 'estado': 'confirmado', 'n': 83},
        {'vistoria_id': 'v1', 'tipo': 'dados', 'estado': 'aguardando', 'n': 1},
      ], const [], logado: true)['v1']!;
      expect(pendente.confirmadas, 83);
      expect(pendente.total, 83);
      expect(pendente.dadosConfirmados, isFalse);
      expect(pendente.completo, isFalse, reason: 'vistoria não está no servidor');

      // E o pior caso: o item 'dados' sumiu da fila (nem pendente ele está).
      final semDados = resumirFila([
        {'vistoria_id': 'v1', 'tipo': 'foto', 'estado': 'confirmado', 'n': 83},
      ], const [], logado: true)['v1']!;
      expect(semDados.pendentes, 0);
      expect(semDados.dadosConfirmados, isFalse);
      expect(semDados.completo, isFalse, reason: 'sem item de dados a vistoria nunca subiu');
      expect(semDados.soFotosNaNuvem, isTrue);
      expect(semDados.mensagem, contains('VISTORIA ainda não subiu'));

      // Tudo certo mesmo: fotos e vistoria confirmadas.
      final ok = resumirFila([
        {'vistoria_id': 'v1', 'tipo': 'foto', 'estado': 'confirmado', 'n': 83},
        {'vistoria_id': 'v1', 'tipo': 'dados', 'estado': 'confirmado', 'n': 1},
      ], const [], logado: true)['v1']!;
      expect(ok.completo, isTrue);
      expect(ok.soFotosNaNuvem, isFalse);
      expect(ok.mensagem, 'Tudo na nuvem');
    });

    test('servidor manteve a linha antiga (trava do escritório): não repete sem parar', () {
      final enviado = DateTime.utc(2026, 12, 31, 12);
      ConferenciaVistoria c(DateTime? em) =>
          ConferenciaVistoria(id: 'v1', snapshotHash: 'h', totalFotos: 1, atualizadoEm: em);
      expect(servidorNaoGravou(c(DateTime.utc(2026, 12, 28, 19)), enviado), isTrue);
      expect(servidorNaoGravou(c(enviado), enviado), isFalse);
      expect(servidorNaoGravou(c(null), enviado), isFalse);
      expect(servidorNaoGravou(null, enviado), isFalse);
    });

    test('conferência da vistoria no servidor: só bate com id, hash e nº de fotos', () {
      const c = ConferenciaVistoria(id: 'v1', snapshotHash: 'h1', totalFotos: 83);
      expect(vistoriaConfere(c, id: 'v1', hash: 'h1', totalFotos: 83), isTrue);
      // Servidor sem a vistoria: o caso que fez a vistoria sumir.
      expect(vistoriaConfere(null, id: 'v1', hash: 'h1', totalFotos: 83), isFalse);
      expect(vistoriaConfere(c, id: 'outra', hash: 'h1', totalFotos: 83), isFalse);
      expect(vistoriaConfere(c, id: 'v1', hash: 'h2', totalFotos: 83), isFalse);
      expect(vistoriaConfere(c, id: 'v1', hash: 'h1', totalFotos: 82), isFalse);
      expect(vistoriaConfere(const ConferenciaVistoria(id: 'v1', snapshotHash: null, totalFotos: 83),
          id: 'v1', hash: 'h1', totalFotos: 83), isFalse);
    });
  });

  test('motor: envia foto e dados, erro do servidor espera e repete, confirma só com o tamanho certo', () async {
    final tmp = await Directory.systemTemp.createTemp('nuvem_');
    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    try {
      await FilaEnvio.preparar(banco.db);
      await prepararTabelasRemotas(banco.db);
      final v = await banco.criarVistoria(endereco: 'Rua A', tipo: TipoVistoria.entrada, agendadaPara: DateTime.utc(2026));
      await banco.iniciar(v.id);
      final cofre = CofreFotos(raiz: tmp, registro: banco);
      final bytes = List<int>.generate(4000, (i) => i % 256);
      final foto = await cofre.guardar(
          dados: Uint8List.fromList(bytes), id: 'f1', vistoriaId: v.id, ambiente: 'Sala', item: 'Teto', itemId: 'i1',
          lente: '1', miniatura: Uint8List.fromList([1, 2, 3]));

      final falso = _ServidorFalso()..falharUploads = 1;
      final fila = FilaEnvio(banco.db);
      final motor = MotorEnvio(
        banco: banco,
        fila: fila,
        servidor: ServidorNuvem(cliente: falso.cliente(), url: 'https://x.supabase.co', chaveAnon: 'anon', token: () async => 't'),
      );
      await motor.enfileirarTudo();
      await motor.enfileirarTudo(); // idempotente
      expect((await banco.db.query('fila_envio')).length, 3);

      await motor.processar();
      var item = (await fila.item('foto:f1'))!;
      expect(item.estado, EstadoFila.aguardando); // 500 → espera e tenta de novo
      expect(item.tentativas, 1);
      expect(falso.linhas['app_vistorias']![v.id]!['endereco'], 'Rua A');
      expect((await fila.item('miniatura:f1'))!.estado, EstadoFila.confirmado);
      expect(falso.objetos['${v.id}/f1.mini.jpg'], [1, 2, 3]);

      await fila.tentarTodosAgora();
      await motor.processar();
      item = (await fila.item('foto:f1'))!;
      expect(item.estado, EstadoFila.confirmado);
      expect(falso.objetos['${v.id}/f1.jpg'], bytes);
      final linha = falso.linhas['app_fotos']!['f1']!;
      expect(linha['confirmada'], isTrue);
      expect(linha['sha256'], sha256.convert(bytes).toString());
      expect(await banco.pendentesDeEnvio(v.id), isEmpty);
      expect(foto.bytes, bytes.length);

      // Vistoria mudou depois do envio: o snapshot volta para a fila.
      await banco.salvarDescritivo(v.id, tipoImovel: 'Apartamento');
      await motor.enfileirarTudo();
      expect((await fila.item('dados:${v.id}'))!.estado, EstadoFila.aguardando);
      await motor.processar();
      expect((falso.linhas['app_vistorias']![v.id]!['snapshot'] as Map)['vistoria'], containsPair('tipo_imovel', 'Apartamento'));

      // Sem login: não gasta tentativas.
      await banco.salvarDescritivo(v.id, tipoImovel: 'Casa');
      await motor.enfileirarTudo();
      final semLogin = MotorEnvio(
        banco: banco,
        fila: fila,
        servidor: ServidorNuvem(cliente: falso.cliente(), url: 'https://x.supabase.co', chaveAnon: 'anon', token: () async => null),
      );
      expect(await semLogin.processar(), isFalse);
      final d = (await fila.item('dados:${v.id}'))!;
      expect(d.tentativas, 0);
      expect(d.erro, 'Entre para enviar');
    } finally {
      await banco.db.close();
      await tmp.delete(recursive: true);
    }
  });

  // 21/12/2026: o servidor responde 200 e a linha da vistoria não fica lá.
  // O app tem de NÃO confirmar, tentar de novo sozinho e mostrar a pendência.
  test('motor: servidor engole a vistoria (200 sem gravar) → nunca dá por enviada', () async {
    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    try {
      await FilaEnvio.preparar(banco.db);
      await prepararTabelasRemotas(banco.db);
      final v = await banco.criarVistoria(endereco: 'Rua B', tipo: TipoVistoria.entrada, agendadaPara: DateTime.utc(2026));
      await banco.iniciar(v.id);
      final falso = _ServidorFalso()..engolirVistorias = true;
      final fila = FilaEnvio(banco.db);
      final motor = MotorEnvio(
        banco: banco,
        fila: fila,
        servidor: ServidorNuvem(cliente: falso.cliente(), url: 'https://x.supabase.co', chaveAnon: 'anon', token: () async => 't'),
      );
      await motor.enfileirarTudo();
      await motor.processar();

      // Conferiu e não achou: segue pendente, com tentativa contada, para repetir sozinho.
      final d = (await fila.item('dados:${v.id}'))!;
      expect(falso.conferencias, greaterThan(0), reason: 'tem de ler de volta do servidor');
      expect(d.estado, isNot(EstadoFila.confirmado), reason: 'não pode confirmar sem a vistoria no servidor');
      expect(d.tentativas, greaterThan(0));
      expect(falso.linhas['app_vistorias'], anyOf(isNull, isEmpty));

      // O servidor volta a guardar: a mesma fila sobe e aí sim confirma.
      falso.engolirVistorias = false;
      await fila.tentarTodosAgora();
      await motor.processar();
      expect((await fila.item('dados:${v.id}'))!.estado, EstadoFila.confirmado);
      expect(falso.linhas['app_vistorias']![v.id]!['endereco'], 'Rua B');
    } finally {
      await banco.db.close();
    }
  });

  // Versões antigas davam a vistoria por enviada só com o "200 OK". O app novo
  // reconfere e, se o servidor não tem a vistoria, põe de volta na fila sozinho.
  test('motor: vistoria marcada como enviada e ausente no servidor volta para a fila', () async {
    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    try {
      await FilaEnvio.preparar(banco.db);
      await prepararTabelasRemotas(banco.db);
      final v = await banco.criarVistoria(endereco: 'Rua C', tipo: TipoVistoria.entrada, agendadaPara: DateTime.utc(2026));
      await banco.iniciar(v.id);
      final falso = _ServidorFalso();
      final fila = FilaEnvio(banco.db);
      final motor = MotorEnvio(
        banco: banco,
        fila: fila,
        servidor: ServidorNuvem(cliente: falso.cliente(), url: 'https://x.supabase.co', chaveAnon: 'anon', token: () async => 't'),
      );
      // Estado deixado por uma versão antiga: item 'dados' confirmado, servidor vazio.
      await fila.garantir(TipoFila.dados, v.id, v.id);
      await fila.confirmar(idFila(TipoFila.dados, v.id), DateTime.now(), hash: 'hash-velho');
      expect((await fila.item('dados:${v.id}'))!.estado, EstadoFila.confirmado);

      await motor.reconferirEnviadas();
      expect((await fila.item('dados:${v.id}'))!.estado, EstadoFila.aguardando,
          reason: 'sem a vistoria no servidor, tem de voltar para a fila');

      // E sobe de verdade na rodada seguinte.
      await motor.processar();
      expect(falso.linhas['app_vistorias']![v.id]!['endereco'], 'Rua C');
      expect((await fila.item('dados:${v.id}'))!.estado, EstadoFila.confirmado);

      // Já conferida e presente: não reabre de novo.
      motor.debugEsquecerReconferencia();
      await motor.reconferirEnviadas();
      expect((await fila.item('dados:${v.id}'))!.estado, EstadoFila.confirmado);
    } finally {
      await banco.db.close();
    }
  });

  group('envio no talo', () {
    test('quantos ao mesmo tempo, conferência extra e aviso', () {
      expect(enviosSimultaneos(wifi: true), 10);
      expect(enviosSimultaneos(wifi: false), 8);
      expect(enviosSimultaneos(), 8); // sem saber a rede
      // Simples de primeira: quem confere é o servidor (gatilho do app_fotos).
      expect(precisaConferirTamanho(simples: true, tentativas: 0), isFalse);
      expect(precisaConferirTamanho(simples: true, tentativas: 1), isTrue);
      expect(precisaConferirTamanho(simples: false, tentativas: 0), isTrue);
      expect(textoEnviando(1), 'Enviando 1 foto…');
      expect(textoEnviando(12), 'Enviando 12 fotos…');
    });

    late Directory tmp;
    late Banco banco;
    late FilaEnvio fila;
    late CofreFotos cofre;
    late String vid;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('talo_');
      banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      await FilaEnvio.preparar(banco.db);
      await prepararTabelasRemotas(banco.db);
      fila = FilaEnvio(banco.db);
      cofre = CofreFotos(raiz: tmp, registro: banco);
      final v = await banco.criarVistoria(endereco: 'Rua B', tipo: TipoVistoria.entrada, agendadaPara: DateTime.utc(2026));
      await banco.iniciar(v.id);
      vid = v.id;
    });
    tearDown(() async {
      CofreFotos.aoGuardar = null;
      await banco.db.close();
      await tmp.delete(recursive: true);
    });

    Future<FotoSalva> guardar(String id, {String midia = 'foto'}) => cofre.guardar(
        dados: Uint8List.fromList(List<int>.generate(3000, (i) => (i + id.hashCode) % 256)),
        id: id, vistoriaId: vid, ambiente: 'Sala', item: 'Piso', itemId: 'i1', lente: '1', midia: midia,
        miniatura: midia == 'foto' ? Uint8List.fromList([1, 2]) : null);

    test('foto nova entra na fila na hora (cofre avisa depois de guardar)', () async {
      final avisadas = <String>[];
      CofreFotos.aoGuardar = (f) {
        // Quando avisa, a foto já está no disco e no banco.
        expect(File(f.caminho).existsSync(), isTrue);
        avisadas.add(f.id);
      };
      final f = await guardar('n1');
      final v = await guardar('n2', midia: 'video');
      expect(avisadas, ['n1', 'n2']);
      await enfileirarFotoNova(fila, f);
      await enfileirarFotoNova(fila, f); // idempotente
      await enfileirarFotoNova(fila, v);
      final ids = (await banco.db.query('fila_envio')).map((l) => l['id']).toSet();
      expect(ids, {'foto:n1', 'miniatura:n1', 'foto:n2', 'miniatura:n2'}); // vídeo: o quadro (poster) do PDF
      // Já confirmada e refeita com o mesmo id: volta para a fila.
      await fila.confirmar('foto:n1', DateTime.now());
      await enfileirarFotoNova(fila, f);
      expect((await fila.item('foto:n1'))!.estado, EstadoFila.aguardando);
      // Aviso que falha nunca impede guardar a foto.
      CofreFotos.aoGuardar = (_) => throw StateError('x');
      expect((await guardar('n3')).id, 'n3');
    });

    test('várias fotos ao mesmo tempo, até o limite, cada uma uma vez só; dados antes', () async {
      for (var i = 0; i < 7; i++) {
        await guardar('p$i');
      }
      var agora = 0, pico = 0;
      final envios = <String, int>{};
      final ordem = <String>[];
      final objetos = <String, List<int>>{};
      Map<String, Object?>? dadosGravados;
      final cliente = MockClient((r) async {
        final p = r.url.path;
        if (r.method == 'POST' && p.startsWith('/storage/v1/object/vistorias/')) {
          final nome = p.split('/').last;
          envios[nome] = (envios[nome] ?? 0) + 1;
          ordem.add('arquivo');
          // A miniatura sobe junto com a foto (conforto, em paralelo): o limite vale para as fotos.
          final principal = !nome.endsWith('.mini.jpg') && !nome.endsWith('.ia.jpg');
          if (principal) agora++;
          pico = agora > pico ? agora : pico;
          await Future<void>.delayed(const Duration(milliseconds: 30));
          if (principal) agora--;
          objetos[nome] = r.bodyBytes;
          return http.Response('{"Key":"ok"}', 200);
        }
        // A conferência da vistoria (GET em app_vistorias) é esperada; perguntar o
        // TAMANHO do arquivo no envio simples de primeira, não.
        if (r.method == 'GET' && p == '/rest/v1/app_vistorias') {
          return http.Response(jsonEncode(dadosGravados == null ? [] : [dadosGravados]), 200);
        }
        if (r.method == 'GET') fail('não deveria perguntar o tamanho no envio simples de primeira');
        if (r.method == 'POST' && p.startsWith('/rest/v1/')) {
          if (p.endsWith('app_vistorias')) {
            ordem.add('dados');
            final l = (jsonDecode(r.body) as List).first as Map<String, Object?>;
            dadosGravados = {'id': l['id'], 'snapshot_hash': l['snapshot_hash'], 'total_fotos': l['total_fotos']};
          }
          return http.Response('', 201);
        }
        return http.Response('não esperado', 400);
      });
      final motor = MotorEnvio(
          banco: banco,
          fila: fila,
          servidor: ServidorNuvem(cliente: cliente, url: 'https://x.supabase.co', chaveAnon: 'a', token: () async => 't'));
      await motor.enfileirarTudo();
      expect(await motor.processar(paralelos: 3), isTrue);
      expect(pico, 3);
      expect(envios.length, 14); // 7 fotos + 7 miniaturas
      expect(envios.values.every((n) => n == 1), isTrue);
      expect(ordem.first, 'dados');
      expect(await banco.pendentesDeEnvio(vid), isEmpty);
      final pendentes = await banco.db.query('fila_envio', where: "estado != 'confirmado'");
      expect(pendentes, isEmpty);
    });

    test('queda de rede pausa todos e conta uma vez só', () async {
      for (var i = 0; i < 6; i++) {
        await guardar('r$i');
      }
      var pedidos = 0;
      Map<String, Object?>? dadosGravados;
      final cliente = MockClient((r) async {
        // Conferência da vistoria: devolve o que acabou de ser gravado (o servidor está de pé;
        // o que cai aqui é só o envio dos arquivos).
        if (r.method == 'GET' && r.url.path == '/rest/v1/app_vistorias') {
          return http.Response(jsonEncode(dadosGravados == null ? [] : [dadosGravados]), 200);
        }
        if (r.url.path.startsWith('/rest/v1/')) {
          if (r.url.path.endsWith('app_vistorias')) {
            final l = (jsonDecode(r.body) as List).first as Map<String, Object?>;
            dadosGravados = {'id': l['id'], 'snapshot_hash': l['snapshot_hash'], 'total_fotos': l['total_fotos']};
          }
          return http.Response('', 201);
        }
        if (!r.url.path.endsWith('.mini.jpg')) pedidos++; // a miniatura sobe junto e também cai (conforto)
        await Future<void>.delayed(const Duration(milliseconds: 10));
        throw const SocketException('sem rede');
      });
      final motor = MotorEnvio(
          banco: banco,
          fila: fila,
          servidor: ServidorNuvem(cliente: cliente, url: 'https://x.supabase.co', chaveAnon: 'a', token: () async => 't'));
      await motor.enfileirarTudo();
      expect(await motor.processar(paralelos: 4), isTrue);
      expect(motor.emPausaDeRede, isTrue);
      // Só os que já estavam no ar (no máximo 4); depois da queda ninguém pega outro.
      expect(pedidos, inInclusiveRange(1, 4));
      final falhas = await banco.db.query('fila_envio', where: 'erro IS NOT NULL');
      expect(falhas.length, pedidos);
      expect((await banco.db.query('fila_envio', where: "tipo != 'dados' AND erro IS NULL")).length, 12 - pedidos);
      expect(falhas.every((l) => l['tentativas'] == 0), isTrue); // rede não gasta tentativa
      // Uma queda = primeira espera (10 s), mesmo com 4 envios caindo juntos.
      final pausa = motor.debugPausaRede!;
      expect(pausa.inSeconds, inInclusiveRange(8, 10));
    });
  });
}
