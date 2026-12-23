// Prints dos cartões de vistoria (Início e Agenda), em celular pequeno, com letras normais e extra grandes.
// Roda no CI (passo "Prints dos cartões"): o resultado sai no artefato renova-prints-cartoes.
// Uso local: flutter test test_prints/cards_prints_test.dart --dart-define=PRINTS=<pasta>
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/preferencias.dart';
import 'package:renova_vistoria/dados/sessao.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/telas/agenda_page.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const pasta = String.fromEnvironment('PRINTS', defaultValue: '/tmp/prints_cartoes');

Future<void> _fonte(String familia, List<String> arquivos) async {
  final l = FontLoader(familia);
  for (final a in arquivos) {
    l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
  }
  await l.load();
}

/// Sem internet de verdade: a agenda do painel cai no cache.
class _SemInternet extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)..findProxy = (_) => 'PROXY 127.0.0.1:9';
}

String _sessaoFalsa(String email, String nome) {
  final exp = DateTime.now().add(const Duration(days: 3650)).millisecondsSinceEpoch ~/ 1000;
  String b64(Map<String, Object> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return jsonEncode({
    'access_token': '${b64({'alg': 'HS256'})}.${b64({'sub': 'u-exemplo', 'exp': exp, 'email': email})}.x',
    'token_type': 'bearer',
    'expires_in': 3600,
    'expires_at': exp,
    'refresh_token': 'r',
    'user': {
      'id': 'u-exemplo',
      'aud': 'authenticated',
      'email': email,
      'app_metadata': <String, Object>{},
      'user_metadata': {'nome': nome},
      'created_at': '2026-01-01T00:00:00Z',
    },
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Servicos servicos;
  late Directory suporte;
  const email = 'vistoriador.exemplo@renovavistoria.com.br';

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await _fonte('Poppins', [
      for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Poppins-$p.ttf',
    ]);
    await _fonte('JetBrainsMono', ['assets/fonts/JetBrainsMono.ttf']);
    await _fonte('MaterialIcons', [
      '${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ]);
    Directory(pasta).createSync(recursive: true);
    suporte = Directory.systemTemp.createTempSync('prints_cartoes_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => suporte.path);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    await Preferencias.instancia.carregar();
    await Sessao.iniciar();

    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    final cofre = CofreFotos(raiz: Directory.systemTemp.createTempSync('prints_cofre_'), registro: banco);
    final modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());
    servicos = Servicos(banco, cofre, modelos, Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync()));

    final hoje = DateTime.now();
    DateTime as(int h, int m) => DateTime(hoje.year, hoje.month, hoje.day, h, m);
    await banco.criarVistoria(
        endereco: 'Rua das Hortênsias, 88 · Apartamento 12 · Bloco B',
        tipo: TipoVistoria.entrada,
        agendadaPara: as(8, 30),
        solicitante: 'Imobiliária Exemplo Administração de Bens Ltda.');
    await banco.criarVistoria(
        endereco: 'Av. dos Ipês, 1500 · Casa 3', tipo: TipoVistoria.saida, agendadaPara: as(10, 45), solicitante: 'Lar Modelo Imóveis');
    await banco.criarVistoria(
        endereco: 'Rua Projetada, 40 · Sala 2', tipo: TipoVistoria.revistoria, agendadaPara: as(14, 0), solicitante: 'Imobiliária Exemplo');
    await banco.criarVistoria(
        endereco: 'Rua das Acácias, 214 · Ap 32', tipo: TipoVistoria.constatacao, agendadaPara: as(16, 15));

    HttpOverrides.global = _SemInternet();
    await Supabase.instance.client.auth.setInitialSession(_sessaoFalsa(email, 'Vistoriador Exemplo'));
    final dia = DateTime(hoje.year, hoje.month, hoje.day);
    final agenda = [
      AgendaItem(
          id: 'ag-1', dia: dia, inicio: '08:30', tipo: TipoAgenda.entrada,
          imobiliaria: 'Imobiliária Exemplo Administração de Bens Ltda.',
          endereco: 'Rua das Hortênsias, 88 · Apartamento 12 · Bloco B', bairro: 'Jardim Exemplo', cidade: 'Sorocaba', m2: 62,
          codigo: 'RV-2026-00051'),
      AgendaItem(
          id: 'ag-2', dia: dia, inicio: 'Manhã', tipo: TipoAgenda.saida, imobiliaria: 'Lar Modelo Imóveis',
          endereco: 'Av. dos Ipês, 1500 · Casa 3', bairro: 'Vila Fictícia', cidade: 'Sorocaba', m2: 240, mobiliado: true,
          obs: 'Chaves na portaria. Locatário acompanha a vistoria.', codigo: 'RV-2026-00052'),
      AgendaItem(
          id: 'ag-3', dia: dia, inicio: 'Tarde', tipo: TipoAgenda.revistoria, imobiliaria: 'Imobiliária Exemplo',
          endereco: 'Rua das Acácias, 214 · Ap 32', bairro: 'Jardim Exemplo', cidade: 'Sorocaba', m2: 68),
      AgendaItem(
          id: 'ag-4', dia: dia.add(const Duration(days: 1)), inicio: '09:00', tipo: TipoAgenda.constatacao,
          imobiliaria: 'Lar Modelo Imóveis', endereco: 'Rua Projetada, 40 · Sala 2', bairro: 'Centro', cidade: 'Sorocaba'),
    ];
    File('${suporte.path}/agenda_remota.json')
        .writeAsStringSync(jsonEncode(montarCache(email, agenda, hoje.subtract(const Duration(minutes: 12)))));
  });

  Future<void> printar(WidgetTester tester, String nome, Widget tela,
      {Future<void> Function()? depois, int letras = 0, Size tamanho = const Size(1080, 2160), double dpr = 3}) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = dpr;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    CoresRenova.usar(Brightness.light);
    Aparencia.instancia.letras = letras;
    final chave = GlobalKey();
    debugDisableShadows = false; // sombra como no celular (o teste desenha dura por padrão)
    await tester.runAsync(() async {
      await tester.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: temaRenova(Brightness.light),
          builder: (context, filho) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(Aparencia.instancia.escala)),
            child: filho!,
          ),
          home: tela,
        ),
      ));
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (depois != null) {
        await depois();
        for (var i = 0; i < 10; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      await tester.pump();
      final ro = chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final imagem = await ro.toImage(pixelRatio: dpr);
      final png = await imagem.toByteData(format: ui.ImageByteFormat.png);
      File('$pasta/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    debugDisableShadows = true;
  }

  testWidgets('prints dos cartões', (tester) async {
    // Os erros de desenho (texto vazando) não param os prints: ficam registrados no arquivo de erros.
    final erros = <String>[];
    final anterior = FlutterError.onError;
    FlutterError.onError = (d) => erros.add(d.exceptionAsString());
    for (final (sufixo, letras) in [('letras_normais', 0), ('letras_extra', 2)]) {
      await printar(tester, 'inicio_$sufixo', AgendaPage(servicos: servicos), letras: letras);
      await printar(tester, 'agenda_$sufixo', AgendaPage(servicos: servicos), letras: letras, depois: () async {
        await tester.tap(find.text('Agenda'));
      });
    }
    FlutterError.onError = anterior;
    File('$pasta/erros_de_desenho.txt').writeAsStringSync(erros.isEmpty ? 'nenhum\n' : erros.join('\n---\n'));
  });
}
