// Prints da vistoria em equipe (3 vistoriadores, 3 cores). Fora de test/, não roda no CI.
// Uso: flutter test test_prints/equipe_prints_test.dart --dart-define=PRINTS=<pasta>
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/equipe_vistoria.dart';
import 'package:renova_vistoria/dados/sessao.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/telas/vistoria_page.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const pasta = String.fromEnvironment('PRINTS', defaultValue: '/tmp/prints_equipe');

const ana = 'ana.souza@renova.test';
const bruno = 'bruno.lima@renova.test';
const carla = 'carla.dias@renova.test';

Future<void> _fonte(String familia, List<String> arquivos) async {
  final l = FontLoader(familia);
  for (final a in arquivos) {
    l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
  }
  await l.load();
}

class _SemInternet extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)..findProxy = (_) => 'PROXY 127.0.0.1:9';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Servicos servicos;
  late String vistoriaAna;
  late String vistoriaBruno;

  setUpAll(() async {
    HttpOverrides.global = _SemInternet();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await _fonte('Poppins', [
      for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Poppins-$p.ttf',
    ]);
    await _fonte('JetBrainsMono', ['assets/fonts/JetBrainsMono.ttf']);
    await _fonte('MaterialIcons', ['/home/user/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    Directory(pasta).createSync(recursive: true);
    final suporte = Directory.systemTemp.createTempSync('prints_equipe_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => suporte.path);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    await Sessao.iniciar();

    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    final cofre = CofreFotos(raiz: Directory.systemTemp.createTempSync('prints_eq_cofre_'), registro: banco);
    final modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());
    servicos = Servicos(banco, cofre, modelos, Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync()));

    // A mesma vistoria vista em dois celulares (Ana, líder; Bruno, membro).
    Future<String> montar(String id, String eu) async {
      var v = await banco.criarVistoria(
          id: id,
          endereco: 'Rua das Palmeiras, 880 · Casa',
          tipo: TipoVistoria.entrada,
          agendadaPara: DateTime.now(),
          solicitante: 'Imobiliária Exemplo',
          agendaId: 'ag-$id',
          codigoRv: 'RV-2026-00127');
      v = await banco.iniciar(v.id);
      for (final t in TipoMedidor.values) {
        await banco.salvarMedidor(Medidor(vistoriaId: v.id, tipo: t, naoPossui: true));
      }
      final ids = <String, String>{};
      for (final t in ['Sala', 'Cozinha', 'Dormitório', 'Banheiro', 'Área de serviço']) {
        final a = await banco.adicionarAmbiente(
            vistoriaId: v.id, tipo: t, itens: modelos.itensIniciais(t, ModeloAmbiente.painel));
        ids[t] = a.id;
      }
      // O que este celular já escreveu (nos ambientes dele).
      final meus = eu == ana ? ['Sala'] : ['Cozinha', 'Banheiro'];
      for (final nome in meus) {
        final itens = await banco.itens(ids[nome]!);
        for (final i in itens.take(3)) {
          await banco.salvarItem(i.copyWith(descricao: '${i.nome} em bom estado de conservação, sem avarias aparentes.'));
        }
      }
      final estado = {
        'vistoria_id': v.id,
        'agenda_id': 'ag-$id',
        'lider': ana,
        'membros': [
          {'email': ana, 'nome': 'Ana Souza'},
          {'email': bruno, 'nome': 'Bruno Lima'},
          {'email': carla, 'nome': 'Carla Dias'},
        ],
        'estrutura': [
          for (final e in ids.entries) {'chave': e.value, 'nome': e.key, 'ordem': ids.keys.toList().indexOf(e.key)},
        ],
        'divisao': [
          {'chave': ids['Sala'], 'responsavel': ana, 'situacao': 'em_andamento', 'atualizado_em': DateTime.now().toUtc().toIso8601String()},
          {'chave': ids['Cozinha'], 'responsavel': bruno, 'situacao': 'em_andamento', 'atualizado_em': DateTime.now().toUtc().toIso8601String()},
          {'chave': ids['Banheiro'], 'responsavel': bruno, 'situacao': 'em_andamento', 'atualizado_em': DateTime.now().toUtc().toIso8601String()},
          {'chave': ids['Dormitório'], 'responsavel': carla, 'situacao': 'em_andamento', 'atualizado_em': DateTime.now().toUtc().toIso8601String()},
        ],
        'partes': [
          {
            'membro': ana,
            'atualizado_em': DateTime.now().toUtc().toIso8601String(),
            'ambientes': {ids['Sala']: {'itens': 9, 'prontos': 3, 'fotos': 6}},
          },
          {
            'membro': bruno,
            'atualizado_em': DateTime.now().toUtc().toIso8601String(),
            'ambientes': {
              ids['Cozinha']: {'itens': 10, 'prontos': 7, 'fotos': 14},
              ids['Banheiro']: {'itens': 9, 'prontos': 3, 'fotos': 5},
            },
          },
          {
            'membro': carla,
            'atualizado_em': DateTime.now().toUtc().toIso8601String(),
            'concluida': false,
            'ambientes': {ids['Dormitório']: {'itens': 8, 'prontos': 6, 'fotos': 11}},
          },
        ],
      };
      await EquipeVistoria.preparar(banco.db);
      await banco.db.insert('equipe_local', {
        'vistoria_id': v.id,
        'agenda_id': 'ag-$id',
        'meu_email': eu,
        'estado': jsonEncode(estado),
        'pendentes': '[]',
        'parte_concluida': 0,
        'atualizado_em': DateTime.now().toUtc().toIso8601String(),
      });
      return v.id;
    }

    vistoriaAna = await montar('11111111-1111-4111-8111-111111111111', ana);
    vistoriaBruno = await montar('22222222-2222-4222-8222-222222222222', bruno);
  });

  Future<void> printar(WidgetTester tester, String nome, Widget tela,
      {bool escuro = false, Future<void> Function()? depois}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    final brilho = escuro ? Brightness.dark : Brightness.light;
    tester.platformDispatcher.platformBrightnessTestValue = brilho;
    CoresRenova.usar(brilho);
    final chave = GlobalKey();
    debugDisableShadows = false; // sombra como no celular (o teste desenha dura por padrão)
    await tester.runAsync(() async {
      await tester.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: temaRenova(brilho), home: tela),
      ));
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (depois != null) {
        await depois();
        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      final ro = chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final imagem = await ro.toImage(pixelRatio: 3);
      final png = await imagem.toByteData(format: ui.ImageByteFormat.png);
      File('$pasta/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    debugDisableShadows = true;
  }

  testWidgets('prints da equipe', (tester) async {
    await printar(tester, 'equipe_1_lider_ambientes', VistoriaPage(servicos: servicos, vistoriaId: vistoriaAna));
    await printar(tester, 'equipe_2_membro_ambientes', VistoriaPage(servicos: servicos, vistoriaId: vistoriaBruno));
    await printar(tester, 'equipe_3_membro_rolado', VistoriaPage(servicos: servicos, vistoriaId: vistoriaBruno),
        depois: () async {
      await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    });
    await printar(tester, 'equipe_4_membro_escuro', VistoriaPage(servicos: servicos, vistoriaId: vistoriaBruno),
        escuro: true);
    CoresRenova.usar(Brightness.light);
  });
}
