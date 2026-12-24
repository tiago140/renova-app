import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/fila_envio.dart';
import 'package:renova_vistoria/dominio/arrumar_inicio.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/resumo_envio.dart';
import 'package:renova_vistoria/telas/envio_page.dart';
import 'package:renova_vistoria/telas/inicio_widgets.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';

void main() {
  late Banco banco;
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestWidgetsFlutterBinding.ensureInitialized();
    final poppins = FontLoader('Poppins');
    for (final peso in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      poppins.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Poppins-$peso.ttf').readAsBytesSync())));
    }
    await poppins.load();
  });

  group('A finalizada sai do Início sem se perder', () {
    setUp(() async => banco = await Banco.abrir(caminho: inMemoryDatabasePath));
    tearDown(() => banco.db.close());

    Future<Vistoria> nova(String agenda, StatusVistoria s, {bool toda = false}) async {
      final v = await banco.criarVistoria(
          endereco: 'Rua $agenda, 1', tipo: TipoVistoria.saida, agendadaPara: DateTime(2026, 12, 24), agendaId: agenda);
      await banco.db.update('vistoria', {'status': s.name}, where: 'id = ?', whereArgs: [v.id]);
      if (toda) {
        await FilaEnvio.preparar(banco.db);
        await banco.db.insert('fila_envio', {
          'id': 'dados:${v.id}',
          'tipo': 'dados',
          'ref_id': v.id,
          'vistoria_id': v.id,
          'estado': 'confirmado',
          'atualizado_em': '2026-12-24T00:00:00Z',
        });
      }
      return v;
    }

    test('toda vistoria que não subiu inteira está em algum lugar', () async {
      final andando = await nova('andando', StatusVistoria.emAndamento);
      final presa = await nova('presa', StatusVistoria.finalizadaAguardandoEnvio);
      final pronta = await nova('pronta', StatusVistoria.finalizadaAguardandoEnvio, toda: true);
      final ajuste = await nova('ajuste', StatusVistoria.finalizadaAguardandoEnvio, toda: true);
      final naAgenda = await nova('na-agenda', StatusVistoria.agendada);
      final tirada = await nova('tirada', StatusVistoria.agendada);

      final envio = await AbaEnvio.ler(banco);
      // Finalizada que nem chegou à fila de envio também está no Envio.
      final faltando = {for (final l in envio) if (!l.completa) l.id};
      expect(faltando, contains(presa.id));
      expect(faltando, isNot(contains(pronta.id)));
      expect(faltamNoEnvio(envio), 1);

      final i = arrumarInicio(await banco.vistorias(),
          naAgenda: {'na-agenda', 'pronta', 'presa'},
          pedeAjuste: (v) => v.id == ajuste.id,
          inteiraNoSistema: (v) => !faltando.contains(v.id));
      List<String> ids(List<Vistoria> l) => [for (final v in l) v.id];
      expect(ids(i.andamento), [andando.id]);
      expect(ids(i.subindo), [presa.id]);
      expect(ids(i.ajustes), [ajuste.id]);
      expect(ids(i.foraDaAgenda), [tirada.id]);
      final mostradas = {...ids(i.andamento), ...ids(i.subindo), ...ids(i.ajustes), ...ids(i.foraDaAgenda)};
      expect(mostradas.contains(pronta.id), isFalse);
      expect(mostradas.contains(naAgenda.id), isFalse); // aparece pela agenda
    });

    test('foto que ainda não entrou na fila conta como faltando', () async {
      final v = await nova('a', StatusVistoria.finalizadaAguardandoEnvio, toda: true);
      expect((await AbaEnvio.ler(banco)).where((l) => !l.completa), isEmpty);
      final colunas = await banco.db.rawQuery("PRAGMA table_info('foto')");
      await banco.db.insert('foto', {
        for (final c in colunas)
          if (c['notnull'] == 1 && c['dflt_value'] == null) c['name'] as String: '${c['type']}'.contains('INT') ? 0 : 'x',
        'id': 'f1',
        'vistoria_id': v.id,
      });
      final l = (await AbaEnvio.ler(banco)).single;
      expect((l.total, l.ok, l.completa), (1, 0, false));
    });
  });

  test('contagem de itens', () {
    expect(contagemDeItens((prontos: 0, total: 0)), 'sem ambientes ainda');
    expect(contagemDeItens((prontos: 1, total: 1)), '1 de 1 item pronto');
    expect(contagemDeItens((prontos: 3, total: 9)), '3 de 9 itens prontos');
  });

  for (final largura in [320.0, 411.0]) {
    for (final letra in [1.0, 1.6]) {
      testWidgets('Início sem corte em $largura com letra $letra', (t) async {
        t.view.physicalSize = Size(largura, 2000);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        var trocou = false;
        await t.pumpWidget(MaterialApp(
          theme: temaRenova(),
          builder: (c, f) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)), child: f!),
          home: Scaffold(
            body: ListView(children: [
              TopoInicio(
                  agora: DateTime(2026, 12, 24),
                  envio: false,
                  hoje: 12,
                  faltam: 1240,
                  parado: true,
                  aoTrocar: (_) => trocou = true,
                  aoPerfil: () {}),
              HeroVistoria(
                  tipo: 'Constatação',
                  cor: CoresRenova.azul,
                  hora: '08:30',
                  endereco: 'Rua das Hortênsias, 88 · Apartamento 12 · Bloco B',
                  imobiliaria: 'Imobiliária Exemplo Administração de Bens Ltda.',
                  contagem: (prontos: 12, total: 48),
                  aoContinuar: () {},
                  aoMapa: () {}),
              for (final h in ['08:30', 'Manhã', ''])
                LinhaCurta(
                    hora: h,
                    titulo: 'Av. dos Ipês, 1500 · Casa 3',
                    apoio: 'Revistoria · Jardim Exemplo · Sorocaba',
                    cor: CoresRenova.laranja,
                    nova: true,
                    selo: SeloEntrada.terceiros,
                    aoTocar: () {}),
              BotoesDoCartao(aoMapa: () {}, aoPdf: () {}, principal: 'Iniciar vistoria', aoPrincipal: () {}),
              LinhaSubindo(quantas: 3, aoTocar: () {}),
            ]),
          ),
        ));
        expect(t.takeException(), isNull);
        expect(find.text('Quinta, 24/12'), findsOneWidget);
        expect(find.text('Hoje · 12 vistorias'), findsOneWidget);
        expect(find.text('999+'), findsOneWidget);
        expect(find.text('PDF'), findsOneWidget);
        // A hora e os botões aparecem inteiros.
        for (final x in ['08:30', 'Manhã', 'Mapa', 'PDF', 'Continuar']) {
          for (final e in find.text(x).evaluate()) {
            expect((e.renderObject! as RenderBox).size.width, lessThan(largura - 20));
          }
        }
        await t.tap(find.text('Envio'));
        expect(trocou, isTrue);
      });
    }
  }
}
