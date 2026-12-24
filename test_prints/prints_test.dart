// Gera prints das telas com dados de exemplo (fora de test/, não roda no CI).
// Uso: flutter test test_prints/prints_test.dart --dart-define=PRINTS=<pasta>
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/entrada_saida.dart';
import 'package:renova_vistoria/dados/ia_remota.dart';
import 'package:renova_vistoria/dados/limpeza_local.dart';
import 'package:renova_vistoria/dados/preferencias.dart';
import 'package:renova_vistoria/dados/rastreio.dart';
import 'package:renova_vistoria/dados/sessao.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/jornada.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/dominio/reparos.dart';
import 'package:renova_vistoria/dominio/revisao.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/dominio/lentes.dart';
import 'package:renova_vistoria/telas/agenda_page.dart';
import 'package:renova_vistoria/telas/ambiente_item_page.dart';
import 'package:renova_vistoria/telas/camera_sequencia_page.dart';
import 'package:renova_vistoria/telas/comparar_fotos_page.dart';
import 'package:renova_vistoria/telas/correcao_sheet.dart';
import 'package:renova_vistoria/telas/editor_foto_page.dart';
import 'package:renova_vistoria/telas/fotos_item_page.dart';
import 'package:renova_vistoria/telas/localizacao_expediente_page.dart';
import 'package:renova_vistoria/telas/login_page.dart';
import 'package:renova_vistoria/telas/marcacao_sheet.dart';
import 'package:renova_vistoria/telas/nuvem_widgets.dart';
import 'package:renova_vistoria/telas/ponte_camera_page.dart';
import 'package:renova_vistoria/telas/preparar_celular_page.dart';
import 'package:renova_vistoria/telas/refazer_page.dart';
import 'package:renova_vistoria/telas/reparos_page.dart';
import 'package:renova_vistoria/telas/ui.dart';
import 'package:renova_vistoria/telas/visualizador_fotos_page.dart';
import 'package:renova_vistoria/telas/vistoria_page.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const pasta = String.fromEnvironment('PRINTS', defaultValue: '/tmp/prints');

Future<void> _fonte(String familia, List<String> arquivos) async {
  final l = FontLoader(familia);
  for (final a in arquivos) {
    l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
  }
  await l.load();
}

Uint8List _foto(int seed) {
  final w = 800, h = 600;
  final i = img.Image(width: w, height: h);
  final base = [
    [235, 232, 225],
    [210, 205, 195],
    [190, 200, 210],
    [225, 215, 200]
  ][seed % 4];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final piso = y > h * 0.72;
      final sombra = ((x + seed * 37) % 400) / 400 * 25;
      final r = piso ? 150 + (x ~/ 80 + y ~/ 40).isEven.hashCode % 2 * 20 : base[0] - sombra;
      final g = piso ? 120 : base[1] - sombra;
      final b = piso ? 95 : base[2] - sombra;
      i.setPixelRgb(x, y, r.toInt(), g.toInt(), b.toInt());
    }
  }
  img.fillRect(i, x1: 300 + seed * 10, y1: 180, x2: 470 + seed * 10, y2: 430, color: img.ColorRgb8(120, 85, 60));
  img.fillRect(i, x1: 560, y1: 300, x2: 590, y2: 345, color: img.ColorRgb8(250, 250, 250));
  return Uint8List.fromList(img.encodeJpg(i, quality: 80));
}

/// Sem internet de verdade: toda conexão vai para uma porta fechada (a agenda
/// do painel cai no cache e a equipe/IA mostram o aviso de sem conexão).
class _SemInternet extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)..findProxy = (_) => 'PROXY 127.0.0.1:9';
}

/// Sessão falsa (nunca vence) só para as telas que pedem login.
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
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Servicos servicos;
  late Vistoria vistoria;
  late Ambiente sala;
  late Item paredes;
  late Vistoria saida;
  late Vistoria saidaNova;
  late Vistoria revistoriaNova;
  late Ambiente salaSaida;
  late Item paredesSaida;
  late Item teto;
  late Directory suporte;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await _fonte('Poppins', [
      for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Poppins-$p.ttf',
    ]);
    await _fonte('JetBrainsMono', ['assets/fonts/JetBrainsMono.ttf']);
    await _fonte('MaterialIcons', ['${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    Directory(pasta).createSync(recursive: true);
    // Pasta do app (preferências e cache da agenda) e Supabase sem sessão.
    suporte = Directory.systemTemp.createTempSync('prints_suporte_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => suporte.path);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    await Sessao.iniciar();

    final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
    final tmp = Directory.systemTemp.createTempSync('prints_');
    final cofre = CofreFotos(raiz: tmp, registro: banco);
    final modelos = ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync());
    servicos = Servicos(banco, cofre, modelos, Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync()));

    vistoria = await banco.criarVistoria(
        endereco: 'Rua das Acácias, 214 · Ap 32',
        tipo: TipoVistoria.entrada,
        agendadaPara: DateTime.now(),
        solicitante: 'Imobiliária Exemplo',
        vistoriador: 'Fernando');
    await banco.criarVistoria(
        endereco: 'Av. Brasil, 1020 · Casa', tipo: TipoVistoria.saida, agendadaPara: DateTime.now().add(const Duration(hours: 3)));
    await banco.criarVistoria(
        endereco: 'R. Pe. Anchieta, 55 · Sala comercial',
        tipo: TipoVistoria.entrada,
        agendadaPara: DateTime.now().add(const Duration(hours: 5)));
    vistoria = await banco.iniciar(vistoria.id);
    await banco.salvarDescritivo(vistoria.id, tipoImovel: 'Apartamento', metragem: 68, faxinado: true);

    sala = await banco.adicionarAmbiente(
        vistoriaId: vistoria.id, tipo: 'Sala', itens: modelos.itensIniciais('Sala', ModeloAmbiente.painel));
    final cozinha = await banco.adicionarAmbiente(
        vistoriaId: vistoria.id, tipo: 'Cozinha', itens: modelos.itensIniciais('Cozinha', ModeloAmbiente.painel));
    await banco.adicionarAmbiente(
        vistoriaId: vistoria.id, tipo: 'Dormitório', itens: modelos.itensIniciais('Dormitório', ModeloAmbiente.painel));
    await banco.adicionarAmbiente(
        vistoriaId: vistoria.id, tipo: 'Banheiro', itens: modelos.itensIniciais('Banheiro', ModeloAmbiente.painel));

    final itens = await banco.itens(sala.id);
    final textos = {
      'Teto': ('laje', 'em bom estado', 'branca', '', 'Laje com pintura em bom estado na cor branca, uma luminária plafon funcionando.'),
      'Paredes': ('alvenaria', 'nova', 'branca', '', ''),
      'Portas': ('de giro em madeira', 'em bom estado', 'branca', 'em bom estado', 'De giro em madeira com pintura em bom estado na cor branca, em bom estado.'),
    };
    for (final i in itens) {
      final t = textos[i.nome];
      if (t == null) continue;
      await banco.salvarItem(i.copyWith(material: t.$1, pintura: t.$2, cor: t.$3, estado: t.$4, descricao: t.$5));
    }
    paredes = (await banco.itens(sala.id)).firstWhere((i) => i.nome == 'Paredes');
    var resp = comComponentes({
      'material': 'alvenaria',
      'pintura': 'nova',
      'cor': corEscolhida(marca: 'Genéricas', nome: 'branca', hex: '#FFFFFF'),
    }, const [
      Componente(nome: 'tomada', quantidade: 2, material: 'plástico', estado: 'em bom estado'),
      Componente(nome: 'tomada', material: 'plástico', estado: 'danificado', obs: 'espelho quebrado'),
      Componente(nome: 'interruptor', material: 'plástico', estado: 'em bom estado'),
    ]);
    resp = guardarDefeitosIa(resp, [(descricao: 'mancha próxima ao rodapé da parede da janela', reparo: 'Fazer pintura')]);
    await banco.salvarItem(paredes.copyWith(ficha: respostasParaJson(resp)));
    paredes = (await banco.itens(sala.id)).firstWhere((i) => i.nome == 'Paredes');
    await banco.adicionarItem(sala.id, 'Planejados', paiId: paredes.id);
    await banco.adicionarItem(sala.id, 'Ar-condicionado', paiId: paredes.id);
    final piso = itens.firstWhere((i) => i.nome == 'Piso');
    await banco.adicionarItem(sala.id, 'Móveis', paiId: piso.id);

    Future<void> foto(Item i, int seed, String? marcacao, {int? assinatura}) async {
      final f = await cofre.guardar(
        dados: _foto(seed),
        id: 'f-${i.nome}-$seed-${marcacao ?? 'x'}',
        vistoriaId: vistoria.id,
        ambiente: sala.titulo,
        item: i.nome,
        itemId: i.id,
        lente: '0,5',
        marcacao: marcacao,
        assinatura: assinatura ?? seed * 0x1111111111,
        nitidez: 100.0 + seed,
      );
      await banco.agruparRepetida(f);
    }

    teto = itens.firstWhere((i) => i.nome == 'Teto');
    for (var n = 1; n <= 4; n++) {
      await foto(teto, n, 'Canto $n');
    }
    await foto(paredes, 1, 'Canto 1');
    await foto(paredes, 2, 'Canto 2', assinatura: 0x0F0F0F0F0F0F0F0F);
    await foto(paredes, 3, null, assinatura: 0x0F0F0F0F0F0F0F0E);
    await foto(paredes, 4, null, assinatura: 0x0F0F0F0F0F0F0F0C);
    await foto(paredes, 5, 'Tomada');
    // Medidores resolvidos para a aba Ambientes abrir (no print: "não possui").
    for (final t in TipoMedidor.values) {
      await banco.salvarMedidor(Medidor(vistoriaId: vistoria.id, tipo: t, naoPossui: true));
    }
    // Saída montada a partir da entrada acima.
    await banco.salvarChaves(vistoria.id, comChaves: true, quantidade: 4, descricao: 'simples e tetra');
    saida = await banco.criarVistoria(
        endereco: 'Rua das Acácias, 214 · Ap 32', tipo: TipoVistoria.saida, agendadaPara: DateTime.now());
    saida = await banco.iniciar(saida.id);
    await banco.montarSaidaDaEntrada(saida.id, vistoria.id);
    for (final t in TipoMedidor.values) {
      await banco.salvarMedidor(Medidor(vistoriaId: saida.id, tipo: t, naoPossui: true));
    }
    salaSaida = (await banco.ambientes(saida.id)).first;
    final itensSaida = await banco.itens(salaSaida.id);
    await banco.salvarItem(itensSaida.first.copyWith(situacao: 'igual'));
    paredesSaida = itensSaida.firstWhere((i) => i.nome == 'Paredes');
    await banco.salvarItem(paredesSaida.copyWith(
        situacao: 'alterado',
        descricao: 'Com manchas de sujeira e furos de bucha na parede da TV, fazer pintura na mesma cor.',
        reparo: 'Fazer pintura',
        classificacao: 'dano'));
    paredesSaida = (await banco.itens(salaSaida.id)).firstWhere((i) => i.nome == 'Paredes');
    await banco.salvarFaxina(salaSaida.id, true, '');
    saidaNova = await banco.criarVistoria(
        endereco: 'Rua das Acácias, 214 · Ap 32', tipo: TipoVistoria.saida, agendadaPara: DateTime.now(),
        origemRemota: OrigemIndicada(
                id: 'remota-entrada', tipo: 'entrada', data: DateTime(2025, 3, 12, 9), vistoriador: 'Marina Costa',
                endereco: 'Rua das Acácias, 214 · Ap 32, Jardim Exemplo, Sorocaba')
            .paraTexto());
    revistoriaNova = await banco.criarVistoria(
        endereco: 'Rua das Acácias, 214 · Ap 32', tipo: TipoVistoria.revistoria, agendadaPara: DateTime.now(),
        origemRemota: OrigemIndicada(
                id: 'remota-saida', tipo: 'saida', data: DateTime(2026, 10, 1, 14), vistoriador: 'Bruno Almeida',
                endereco: 'Rua das Acácias, 214 · Ap 32')
            .paraTexto());
    for (final v in [saidaNova, revistoriaNova]) {
      for (final t in TipoMedidor.values) {
        await banco.salvarMedidor(Medidor(vistoriaId: v.id, tipo: t, naoPossui: true));
      }
    }
    final itensCoz = await banco.itens(cozinha.id);
    await banco.salvarItem(itensCoz.first.copyWith(descricao: 'Laje com pintura em bom estado na cor branca.'));
  });

  Future<void> printar(WidgetTester tester, String nome, Widget tela,
      {Future<void> Function()? depois,
      bool aparencia = false,
      bool escuro = false,
      Size tamanho = const Size(1170, 2532),
      double dpr = 3}) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = dpr;
    // Tema do celular: claro (padrão) ou escuro.
    // --dart-define=ESCURO=true: todas as telas no modo escuro, para revisar as cores.
    escuro = escuro || const bool.fromEnvironment('ESCURO');
    final brilho = escuro ? Brightness.dark : Brightness.light;
    tester.platformDispatcher.platformBrightnessTestValue = brilho;
    CoresRenova.usar(brilho);
    final chave = GlobalKey();
    await tester.runAsync(() async {
      await tester.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: temaRenova(brilho),
          // Letras maiores e alto contraste como no app (RenovaApp), só onde pedido.
          builder: !aparencia
              ? null
              : (context, filho) => ListenableBuilder(
                    listenable: Aparencia.instancia,
                    builder: (context, _) {
                      final a = Aparencia.instancia;
                      Widget t = MediaQuery(
                        data: MediaQuery.of(context)
                            .copyWith(textScaler: TextScaler.linear(a.escala), boldText: a.altoContraste),
                        child: filho!,
                      );
                      if (a.altoContraste) {
                        t = ColorFiltered(
                            colorFilter: ColorFilter.matrix(matrizContraste(1.25, escuro: escuro)), child: t);
                      }
                      return t;
                    },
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
      // Garante que as miniaturas (Image.file) terminaram de decodificar.
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      await tester.pump();
      final ro = chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final imagem = await ro.toImage(pixelRatio: dpr);
      final png = await imagem.toByteData(format: ui.ImageByteFormat.png);
      File('$pasta/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('prints', (tester) async {
    await printar(tester, '1_inicio', AgendaPage(servicos: servicos));
    await printar(tester, '2_vistoria_ambientes', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id));
    await printar(tester, '3_vistoria_geral', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id), depois: () async {
      await tester.tap(find.text('Geral e medidores'));
    });
    await printar(tester, '4_item_paredes',
        AmbienteItemPage(servicos: servicos, vistoria: vistoria, ambiente: sala, itemIdInicial: paredes.id));
    await printar(
        tester,
        '5_fotos_paredes',
        FotosItemPage(
          servicos: servicos,
          temProximo: true,
          alvo: AlvoFotos(
              vistoriaId: vistoria.id,
              ambienteNome: sala.titulo,
              itemId: paredes.id,
              itemNome: 'Paredes',
              texto: 'Alvenaria com pintura nova na cor branca, duas tomadas e uma mancha.',
              exigeCantos: true),
        ));
    await printar(tester, '6_adicionar_ambiente', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id), depois: () async {
      await tester.tap(find.text('Ambiente'));
    });
    await printar(tester, '7_item_detalhes',
        AmbienteItemPage(servicos: servicos, vistoria: vistoria, ambiente: sala, itemIdInicial: paredes.id),
        depois: () async {
      await tester.tap(find.text('Detalhes'));
    });
    await printar(tester, '8_reparos',
        ReparosPage(servicos: servicos, vistoria: vistoria, abrirItem: (_, _) async {}));
    await printar(tester, '9_preparar_celular', const PrepararCelularPage());
    await printar(tester, '10_vistoria_fim_da_lista', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id),
        depois: () async {
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    });
    await printar(tester, '11_saida_ambientes', VistoriaPage(servicos: servicos, vistoriaId: saida.id));
    await printar(tester, '12_saida_item_paredes',
        AmbienteItemPage(servicos: servicos, vistoria: saida, ambiente: salaSaida, itemIdInicial: paredesSaida.id));
    await printar(tester, '13_saida_montar', VistoriaPage(servicos: servicos, vistoriaId: saidaNova.id));
    await printar(tester, '14_geral_finalizar', VistoriaPage(servicos: servicos, vistoriaId: saida.id),
        depois: () async {
      await tester.tap(find.text('Geral e medidores'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    });
    await printar(tester, '15_pendencias', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id), depois: () async {
      await tester.tap(find.byIcon(Icons.checklist_rounded));
    });
    await printar(tester, '16_revistoria_montar', VistoriaPage(servicos: servicos, vistoriaId: revistoriaNova.id));
    await printar(tester, '17_revistoria_montar_fim', VistoriaPage(servicos: servicos, vistoriaId: revistoriaNova.id),
        depois: () async {
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    });

    // ---------------- Tour completo (18 em diante) ----------------
    final banco = servicos.banco;
    Future<T> real<T>(Future<T> Function() f) async => (await tester.runAsync(f)) as T;
    // Deixa a folha/animação assentar antes do próximo toque.
    Future<void> assentar() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    BuildContext contexto(Type t) => tester.element(find.byType(t).first);
    Future<void> abrirFolha(Type t, Widget folha) async {
      showModalBottomSheet<void>(
          context: contexto(t), isScrollControlled: true, useSafeArea: true, builder: (_) => folha);
    }

    Widget item(Vistoria v, Ambiente a, Item i) =>
        AmbienteItemPage(servicos: servicos, vistoria: v, ambiente: a, itemIdInicial: i.id);
    final alvoParedes = AlvoFotos(
        vistoriaId: vistoria.id,
        ambienteNome: sala.titulo,
        itemId: paredes.id,
        itemNome: 'Paredes',
        texto: 'Alvenaria com pintura nova na cor branca, duas tomadas e uma mancha.',
        exigeCantos: true);

    // Login (senha e código por e-mail).
    await printar(tester, '18_login_senha', const LoginPage(), depois: () async {
      await tester.enterText(find.byType(TextField).at(0), 'fernando.lima');
      await tester.enterText(find.byType(TextField).at(1), 'senha123');
      FocusManager.instance.primaryFocus?.unfocus();
    });
    await printar(tester, '19_login_codigo_email', const LoginPage(), depois: () async {
      await tester.tap(find.text('Entrar com código por e-mail'));
      await assentar();
      await tester.enterText(find.byType(TextField).first, 'fernando@exemplo.com.br');
      FocusManager.instance.primaryFocus?.unfocus();
    });

    // Item: Detalhes (Componentes, Dicas), componente, menu ⋮, favoritas, correção, marcação.
    await printar(tester, '20_item_detalhes_componentes', item(vistoria, sala, paredes), depois: () async {
      await tester.tap(find.text('Detalhes'));
      await assentar();
      await tester.tap(find.textContaining('Componentes ·'));
    });
    await printar(tester, '21_item_detalhes_dicas', item(vistoria, sala, paredes), depois: () async {
      await tester.tap(find.text('Detalhes'));
      await assentar();
      await tester.tap(find.text('Dicas'));
    });
    await printar(tester, '22_componente_editar', item(vistoria, sala, paredes), depois: () async {
      await tester.tap(find.text('Detalhes'));
      await assentar();
      await tester.tap(find.textContaining('Componentes ·'));
      await assentar();
      await tester.tap(find.byIcon(Icons.edit_outlined).at(1));
    });
    final fichaParedes = servicos.fichas.fichaPara('Paredes');
    Preferencias.instancia.gravarLista('favoritas.${fichaParedes.id}', [
      'Alvenaria com pintura nova na cor branca, sem marcas ou furos.',
      'Alvenaria com pintura em bom estado na cor branca, com pequenas marcas de uso.',
      'Revestimento cerâmico até o teto, rejuntes íntegros.',
    ]);
    await printar(tester, '23_item_menu', item(vistoria, sala, paredes), depois: () async {
      await tester.tap(find.byType(PopupMenuButton<String>));
    });
    await printar(tester, '24_frases_favoritas', item(vistoria, sala, paredes), depois: () async {
      await tester.tap(find.byType(PopupMenuButton<String>));
      await assentar();
      await tester.tap(find.text('Frases favoritas'));
    });
    await printar(tester, '25_correcao_ia', item(vistoria, sala, paredes), depois: () async {
      await abrirFolha(
          AmbienteItemPage,
          const CorrecaoSheet(
            proposta: PropostaIa(
              antes: 'alvenaria com pintura nova na cor branca, 2 tomada em bom estado e uma mancha perto do rodape',
              texto: 'Alvenaria com pintura nova na cor branca, duas tomadas em bom estado e uma mancha próxima ao rodapé.',
              fotosLidas: 5,
              alteracoes: [
                Alteracao(de: '2 tomada', para: 'duas tomadas', motivo: 'número por extenso e plural'),
                Alteracao(de: 'perto do rodape', para: 'próxima ao rodapé', motivo: 'termo do padrão e acento'),
                Alteracao(de: 'em bom estado', para: 'danificada', motivo: 'foto mostra espelho quebrado', tipo: 'fato'),
              ],
              avisos: ['A foto "Tomada" mostra um espelho quebrado que o texto não cita.'],
              defeitos: [DefeitoIa(descricao: 'mancha próxima ao rodapé', reparo: 'Fazer pintura')],
            ),
          ));
    });
    final planejados = (await real(() => banco.itens(sala.id))).firstWhere((i) => i.nome == 'Planejados');
    await printar(tester, '26_item_subitem_planejados', item(vistoria, sala, planejados));

    // Fotos: grade do Teto, opções, iguais, marcação, visualizador, editor.
    final alvoTeto = AlvoFotos(
        vistoriaId: vistoria.id,
        ambienteNome: sala.titulo,
        itemId: teto.id,
        itemNome: 'Teto',
        texto: 'Laje com pintura em bom estado na cor branca, uma luminária plafon funcionando.',
        exigeCantos: true);
    await printar(tester, '27_fotos_teto_cantos', FotosItemPage(servicos: servicos, alvo: alvoTeto, temProximo: true));
    await printar(tester, '28_foto_opcoes', FotosItemPage(servicos: servicos, alvo: alvoParedes), depois: () async {
      await tester.tap(find.byIcon(Icons.more_horiz).at(1));
    });
    await printar(tester, '29_fotos_iguais', FotosItemPage(servicos: servicos, alvo: alvoParedes), depois: () async {
      await tester.tap(find.byIcon(Icons.burst_mode_rounded).first);
    });
    await printar(tester, '30_marcacao_foto', FotosItemPage(servicos: servicos, alvo: alvoParedes), depois: () async {
      escolherMarcacao(contexto(FotosItemPage), texto: alvoParedes.texto, exigeCantos: true, atual: 'Canto 2');
    });
    final fotosTeto = await real(() => banco.fotosDoItem(teto.id));
    await printar(tester, '31_visualizador_foto', VisualizadorFotosPage(servicos: servicos, fotos: fotosTeto, inicial: 1));
    await printar(tester, '32_editor_foto', EditorFotoPage(caminho: fotosTeto.first.caminho));

    // Saída: fotos da saída, comparar entrada × saída, classificação.
    Future<void> fotoSaida(int seed, String marcacao) async {
      final f = await servicos.cofre.guardar(
        dados: _foto(seed),
        id: 'f-saida-$seed',
        vistoriaId: saida.id,
        ambiente: salaSaida.titulo,
        item: paredesSaida.nome,
        itemId: paredesSaida.id,
        lente: '0,5',
        marcacao: marcacao,
        assinatura: seed * 0x2222222222,
        nitidez: 120.0 + seed,
      );
      await banco.agruparRepetida(f);
    }

    await real(() async {
      await fotoSaida(6, 'Canto 1');
      await fotoSaida(7, 'Mancha');
    });
    final entradaParedes = await real(() => banco.fotosDaEntrada(paredesSaida));
    final saidaParedes = await real(() => banco.fotosDoItem(paredesSaida.id));
    await printar(
        tester,
        '33_comparar_entrada_saida',
        CompararFotosPage(
            titulo: '${salaSaida.titulo} › Paredes', entrada: entradaParedes, saida: saidaParedes, inicialEntrada: 1));
    await printar(tester, '34_saida_item_classificacao', item(saida, salaSaida, paredesSaida), depois: () async {
      await tester.dragFrom(const Offset(200, 650), const Offset(0, -700));
    });
    await printar(tester, '35_saida_editar_faxina', VistoriaPage(servicos: servicos, vistoriaId: saida.id),
        depois: () async {
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await assentar();
      FocusManager.instance.primaryFocus?.unfocus();
    });
    // Mais um apontamento na saída (Piso) para a revistoria ter dois itens.
    final pisoSaida = (await real(() => banco.itens(salaSaida.id))).firstWhere((i) => i.nome == 'Piso');
    await real(() => banco.salvarItem(pisoSaida.copyWith(
        situacao: 'alterado',
        descricao: 'Com riscos no piso próximo à porta da varanda, fazer reparo.',
        reparo: 'Fazer reparo',
        classificacao: 'dano')));
    await printar(tester, '36_reparos_saida',
        ReparosPage(servicos: servicos, vistoria: saida, abrirItem: (_, _) async {}));
    await printar(tester, '37_reparo_editar',
        ReparosPage(servicos: servicos, vistoria: saida, abrirItem: (_, _) async {}), depois: () async {
      await tester.tap(find.textContaining('Fazer pintura').first);
    });

    // Revistoria montada a partir da saída: Aprovado / Reprovado.
    final revistoria = await real(() async {
      var r = await banco.criarVistoria(
          endereco: 'Rua das Acácias, 214 · Ap 32', tipo: TipoVistoria.revistoria, agendadaPara: DateTime.now());
      r = await banco.iniciar(r.id);
      await banco.montarRevistoriaDaSaida(r.id, saida.id);
      for (final t in TipoMedidor.values) {
        await banco.salvarMedidor(Medidor(vistoriaId: r.id, tipo: t, naoPossui: true));
      }
      return r;
    });
    final salaRev = (await real(() => banco.ambientes(revistoria.id))).first;
    final itensRev = await real(() => banco.itens(salaRev.id));
    final paredesRev = itensRev.firstWhere((i) => i.nome == 'Paredes');
    final pisoRev = itensRev.firstWhere((i) => i.nome == 'Piso');
    await real(() async {
      await banco.salvarItem(paredesRev.copyWith(
          situacao: 'reprovado', descricao: 'Pintura com manchas na parede da TV, refazer a pintura.'));
      await banco.salvarItem(pisoRev.copyWith(situacao: 'aprovado', descricao: ''));
    });
    final paredesRev2 = (await real(() => banco.itens(salaRev.id))).firstWhere((i) => i.nome == 'Paredes');
    await printar(tester, '38_revistoria_ambientes', VistoriaPage(servicos: servicos, vistoriaId: revistoria.id));
    await printar(tester, '39_revistoria_item_reprovado', item(revistoria, salaRev, paredesRev2));

    // Organizar: menu "…" do ambiente, duplicar e reordenar.
    await printar(tester, '40_ambiente_opcoes', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id),
        depois: () async {
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
    });
    await printar(tester, '41_duplicar_ambiente', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id),
        depois: () async {
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
      await assentar();
      await tester.tap(find.text('Duplicar ambiente'));
    });
    await printar(tester, '42_reordenar_ambientes', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id),
        depois: () async {
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
      await assentar();
      await tester.tap(find.text('Reordenar ambientes'));
    });

    // Concluir: pendências e chaves (o deslize para concluir na aba Geral).
    Future<void> deslizarConcluir() async {
      await tester.tap(find.text('Geral e medidores'));
      await assentar();
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await assentar();
      final slider = find.byType(DeslizarParaConfirmar);
      await tester.dragFrom(tester.getTopLeft(slider) + const Offset(32, 32), const Offset(600, 0));
    }

    await printar(tester, '43_pendencias_concluir', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id),
        depois: deslizarConcluir);
    await printar(tester, '44_chaves', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id), depois: () async {
      await deslizarConcluir();
      await assentar();
      await tester.tap(find.text('Concluir assim mesmo'));
    });
    // Pendências com "Concluir assim mesmo" e as chaves (obrigatórias: quantidade, foto e onde estão), também no escuro.
    await printar(tester, '94_escuro_pendencias_concluir', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id),
        escuro: true, depois: deslizarConcluir);
    await printar(tester, '95_escuro_chaves', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id), escuro: true,
        depois: () async {
      await deslizarConcluir();
      await assentar();
      await tester.tap(find.text('Concluir assim mesmo'));
    });

    // Perfil, aparência e nuvem (logado como gestor, sessão falsa e sem internet).
    HttpOverrides.global = _SemInternet();
    const email = 'fernando.lima@renovavistoria.com.br';
    await real(() => Supabase.instance.client.auth.setInitialSession(_sessaoFalsa(email, 'Fernando Lima')));
    final hoje = DateTime.now();
    final dia = DateTime(hoje.year, hoje.month, hoje.day);
    final agenda = [
      AgendaItem(
          id: 'ag-1', dia: dia, inicio: '08:30', tipo: TipoAgenda.entrada, imobiliaria: 'Imobiliária Exemplo',
          endereco: 'Rua das Hortênsias, 88 · Ap 12', bairro: 'Jardim Exemplo', cidade: 'Sorocaba', m2: 62,
          codigo: 'RV-2026-00051'),
      AgendaItem(
          id: 'ag-2', dia: dia, inicio: '10:30', tipo: TipoAgenda.saida, imobiliaria: 'Lar Modelo Imóveis',
          endereco: 'Av. dos Ipês, 1500 · Casa 3', bairro: 'Vila Fictícia', cidade: 'Sorocaba', m2: 240, mobiliado: true,
          obs: 'Chaves na portaria. Inquilino acompanha.', codigo: 'RV-2026-00052'),
      AgendaItem(
          id: 'ag-3', dia: dia, inicio: '14:00', tipo: TipoAgenda.revistoria, imobiliaria: 'Imobiliária Exemplo',
          endereco: 'Rua das Acácias, 214 · Ap 32', bairro: 'Jardim Exemplo', cidade: 'Sorocaba', m2: 68),
      AgendaItem(
          id: 'ag-4', dia: dia.add(const Duration(days: 1)), inicio: '09:00', tipo: TipoAgenda.constatacao,
          imobiliaria: 'Lar Modelo Imóveis', endereco: 'Rua Projetada, 40 · Sala 2', bairro: 'Centro', cidade: 'Sorocaba'),
    ];
    File('${suporte.path}/agenda_remota.json').writeAsStringSync(
        jsonEncode(montarCache(email, agenda, hoje.subtract(const Duration(minutes: 42)))));
    await printar(tester, '45_agenda_painel', AgendaPage(servicos: servicos), depois: () async {
      await tester.tap(find.text('Agenda'));
    });
    await printar(tester, '46_perfil', AgendaPage(servicos: servicos), aparencia: true, depois: () async {
      Aparencia.instancia.letras = 0;
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
    });
    // Perfil: câmera (do celular / do app / automático) e espaço usado no celular.
    // ignore: invalid_use_of_visible_for_testing_member
    LimpezaLocal.usar(LimpezaLocal(
        banco: servicos.banco,
        pastaVistorias: Directory('${servicos.cofre.raiz.path}/vistorias'),
        consultarServidor: () async => null,
        todaNaNuvem: (_) async => false));
    Future<void> perfilAbaixo() async {
      Aparencia.instancia.letras = 0;
      Aparencia.instancia.altoContraste = false;
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      await assentar();
      await tester.drag(find.text('Tamanho das letras'), const Offset(0, -500));
    }

    await printar(tester, '92_perfil_camera_espaco', AgendaPage(servicos: servicos), aparencia: true, depois: perfilAbaixo);
    await printar(tester, '93_escuro_perfil_camera_espaco', AgendaPage(servicos: servicos),
        aparencia: true, escuro: true, depois: perfilAbaixo);
    await printar(tester, '47_perfil_contraste_letras_extra', AgendaPage(servicos: servicos), aparencia: true,
        depois: () async {
      Aparencia.instancia.letras = 2;
      Aparencia.instancia.altoContraste = true;
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
    });
    // Localização no expediente: explicação do "Permitir o tempo todo" e o estado no Perfil.
    await printar(tester, '56_localizacao_explicacao',
        LocalizacaoExpedientePage(aoPermitir: () async => EstadoLocalizacao.soAppAberto));
    await printar(tester, '57_localizacao_explicacao_fim',
        LocalizacaoExpedientePage(aoPermitir: () async => EstadoLocalizacao.soAppAberto), depois: () async {
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    });
    final rastreio = Rastreio.instancia;
    for (final (nome, estado) in [
      ('58_perfil_localizacao_ativa_minimizado', EstadoLocalizacao.soAppAberto),
      ('59_perfil_localizacao_ativa', EstadoLocalizacao.ativa),
      ('59b_perfil_localizacao_desligada', EstadoLocalizacao.desligada),
    ]) {
      rastreio
        ..estado = estado
        ..compartilhando = estado != EstadoLocalizacao.desligada
        ..ultimoEnvio = DateTime(hoje.year, hoje.month, hoje.day, 10, 42);
      await printar(tester, nome, AgendaPage(servicos: servicos), aparencia: true, depois: () async {
        Aparencia.instancia.letras = 1;
        Aparencia.instancia.altoContraste = false;
        await tester.tap(find.byIcon(Icons.person_outline_rounded));
      });
    }
    rastreio
      ..estado = EstadoLocalizacao.desligada
      ..compartilhando = false
      ..ultimoEnvio = null;
    await printar(tester, '48_item_contraste_letras_extra', item(vistoria, sala, paredes), aparencia: true);
    Aparencia.instancia.letras = 1;
    Aparencia.instancia.altoContraste = false;
    await printar(tester, '49_nuvem', AgendaPage(servicos: servicos), depois: () async {
      abrirTelaNuvem(contexto(AgendaPage));
    });

    // ---------------- Painel Renova: código RV, situação da revisão e refazer ----------------
    final (conclRefazer, salaRefazer, itensRefazer) = await real(() async {
      Future<Vistoria> concluida(String endereco, String codigo, TipoVistoria tipo, int diasAtras) async {
        var v = await banco.criarVistoria(
            endereco: endereco, tipo: tipo, agendadaPara: DateTime.now().subtract(Duration(days: diasAtras)),
            solicitante: 'Imobiliária Exemplo', vistoriador: 'Fernando', codigoRv: codigo);
        v = await banco.iniciar(v.id);
        for (final t in TipoMedidor.values) {
          await banco.salvarMedidor(Medidor(vistoriaId: v.id, tipo: t, naoPossui: true));
        }
        return banco.concluir(v.id);
      }

      final r = await concluida('Rua dos Girassóis, 300 · Ap 81', 'RV-2026-00042', TipoVistoria.entrada, 2);
      final salaR = await banco.adicionarAmbiente(
          vistoriaId: r.id, tipo: 'Sala', itens: servicos.modelos.itensIniciais('Sala', ModeloAmbiente.painel));
      final itensR = await banco.itens(salaR.id);
      for (final i in itensR) {
        await banco.salvarItem(i.copyWith(descricao: '${i.nome == 'Teto' ? 'Laje' : 'Alvenaria'} com pintura em bom estado na cor branca.'));
      }
      final l1 = await concluida('Av. das Palmeiras, 77 · Casa', 'RV-2026-00038', TipoVistoria.saida, 3);
      final l2 = await concluida('Rua Ipiranga, 1200 · Sala 4', 'RV-2026-00031', TipoVistoria.entrada, 5);
      final emRev = await concluida('Rua Bela Vista, 18', 'RV-2026-00045', TipoVistoria.constatacao, 1);
      await banco.salvarSituacoes(lerSituacoes([
        {'vistoria_id': r.id, 'codigo_rv': 'RV-2026-00042', 'situacao': 'em_revisao', 'refazer_pendentes': 2},
        {'vistoria_id': l1.id, 'codigo_rv': 'RV-2026-00038', 'situacao': 'liberada', 'liberada_pela_ia': true, 'liberada_em': '2026-10-24T15:00:00Z'},
        {'vistoria_id': l2.id, 'codigo_rv': 'RV-2026-00031', 'situacao': 'liberada', 'liberada_pela_ia': false},
        {'vistoria_id': emRev.id, 'codigo_rv': 'RV-2026-00045', 'situacao': 'em_revisao'},
      ]));
      final paredesR = itensR.firstWhere((i) => i.nome == 'Paredes');
      final tetoR = itensR.firstWhere((i) => i.nome == 'Teto');
      await banco.salvarPedidosRefazer(r.id, lerPedidosRefazer([
        {
          'id': 'rf-1', 'ambiente_id': salaR.id, 'ambiente': salaR.titulo, 'item_id': paredesR.id, 'item': 'Paredes',
          'motivo': 'Foto da tomada tremida. Refaça a foto e cite o espelho quebrado no texto.',
          'situacao': 'pendente', 'em': '2026-10-25T14:10:00Z',
        },
        {
          'id': 'rf-2', 'ambiente_id': salaR.id, 'ambiente': salaR.titulo, 'item_id': tetoR.id, 'item': 'Teto',
          'motivo': 'Faltou a foto em X do canto da janela.', 'situacao': 'pendente', 'em': '2026-10-25T14:12:00Z',
        },
      ], vistoriaId: r.id));
      return (r, salaR, itensR);
    });
    await printar(tester, '50_inicio_refazer_codigo', AgendaPage(servicos: servicos));
    await printar(tester, '51_inicio_situacoes', AgendaPage(servicos: servicos), depois: () async {
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await assentar();
      await tester.tap(find.textContaining('CONCLUÍDAS ·'));
      await assentar();
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    });
    await printar(tester, '52_refazer_lista', RefazerPage(servicos: servicos, vistoriaId: conclRefazer.id));
    await real(() => banco.reabrirParaAjuste(conclRefazer.id));
    await printar(tester, '53_vistoria_em_ajuste', VistoriaPage(servicos: servicos, vistoriaId: conclRefazer.id));
    final liberados = itensLiberados(
        await real(() => banco.pedidosEmAjuste(conclRefazer.id)), await real(() => banco.itensDaVistoria(conclRefazer.id)));
    await printar(
        tester,
        '54_item_reaberto_ajuste',
        AmbienteItemPage(
            servicos: servicos,
            vistoria: conclRefazer,
            ambiente: salaRefazer,
            itemIdInicial: itensRefazer.firstWhere((i) => i.nome == 'Paredes').id,
            ajustes: liberados));
    await printar(tester, '55_geral_em_ajuste', VistoriaPage(servicos: servicos, vistoriaId: conclRefazer.id),
        depois: () async {
      await tester.tap(find.text('Geral e medidores'));
    });
    binding.platformDispatcher.clearAllTestValues();
  });

  // Câmera: o plugin não roda em teste; a tela usa uma foto no lugar da prévia.
  testWidgets('prints da câmera', (tester) async {
    Widget camera({bool video = false, bool gravando = false}) => Scaffold(
          backgroundColor: Colors.black,
          body: TelaCamera(
            visor: Image.memory(_foto(1), fit: BoxFit.cover, width: double.infinity, height: double.infinity),
            itemNome: 'Paredes',
            dica: video ? null : 'Fotos em X: 2/4',
            proximaFoto: 'Canto 3',
            faltas: 'falta: tomada',
            modoVideo: video,
            gravandoVideo: gravando,
            tempoVideo: gravando ? const Duration(seconds: 6) : null,
            temProximo: true,
            grade: !video,
            flash: ModoFlash.automatico,
            cantosFeitos: const {1, 2},
            lentes: const [
              OpcaoLente('0,5', ModoLente.zoom, 0.5),
              OpcaoLente('1', ModoLente.zoom, 1),
              OpcaoLente('2', ModoLente.zoom, 2),
            ],
            lente: const OpcaoLente('1', ModoLente.zoom, 1),
            fotos: 3,
            miniatura: Image.memory(_foto(2), fit: BoxFit.cover, cacheWidth: 200),
            pontoFoco: video ? null : const Offset(150, 330),
            aoFechar: () {},
            aoPronto: () {},
            aoProximo: () {},
            aoDisparar: () {},
            aoFlash: () {},
            aoGrade: () {},
            aoEstabilizador: () {},
            aoTrocarModo: (_) {},
            aoLente: (_) {},
            aoMiniatura: () {},
            aoMarcacao: () {},
          ),
        );
    // Ponte da câmera do celular: depois de cada foto, contador azul e botões grandes.
    Widget ponte({int fotos = 3, bool abrindo = false, String? aviso}) => TelaPonte(
          itemNome: 'Paredes',
          ambiente: 'Sala',
          fotos: fotos,
          guardando: fotos == 3 ? 1 : 0,
          dica: 'Fotos em X: ${fotos.clamp(0, 4)}/4',
          proximaFoto: fotos == 0 ? 'Canto 1' : 'Canto ${fotos + 1}',
          faltas: 'falta: tomada · mancha',
          miniatura: fotos == 0 ? null : Image.memory(_foto(2), fit: BoxFit.cover, cacheWidth: 240),
          aviso: aviso,
          abrindo: abrindo,
          temProximo: true,
          aoTirarOutra: () {},
          aoPronto: () {},
          aoProximo: () {},
          aoMarcacao: () {},
          aoReabrirSozinha: (_) {},
          aoCameraDoApp: () {},
        );
    await printar(tester, '90_ponte_camera', ponte());
    await printar(tester, '91_ponte_camera_abrindo', ponte(fotos: 0, abrindo: true));
    await printar(tester, '96_ponte_camera_antigo_tremida', ponte(fotos: 5, aviso: 'A última foto pode ter saído tremida. Se quiser, tire outra.'),
        tamanho: const Size(720, 1280), dpr: 2);
    await printar(tester, '60_camera', camera());
    await printar(tester, '61_camera_celular_antigo', camera(), tamanho: const Size(720, 1280), dpr: 2);
    await printar(tester, '62_camera_video', camera(video: true, gravando: true));
    await printar(tester, '63_camera_video_antigo', camera(video: true, gravando: true),
        tamanho: const Size(720, 1280), dpr: 2);
    binding.platformDispatcher.clearAllTestValues();
  });

  // Melhorias de tela (dez/2026): aviso acima da barra, "Saiba mais", fim da agenda, letra grande.
  testWidgets('prints novos', (tester) async {
    await printar(tester, '97_aviso_sobre_barra',
        AmbienteItemPage(servicos: servicos, vistoria: vistoria, ambiente: sala, itemIdInicial: paredes.id),
        depois: () async {
      ScaffoldMessenger.of(tester.element(find.byType(AmbienteItemPage)))
          .showSnackBar(const SnackBar(content: Text('Entre para enviar as fotos à nuvem.')));
    });
    await printar(tester, '98_agenda_fim_da_lista', AgendaPage(servicos: servicos), depois: () async {
      await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
    });
    final hoje = DateTime.now();
    final r = Rastreio.instancia;
    r
      ..estado = EstadoLocalizacao.ativa
      ..compartilhando = true
      ..ultimoEnvio = DateTime(hoje.year, hoje.month, hoje.day, 10, 42);
    await printar(tester, '99_perfil_localizacao_saiba_mais', AgendaPage(servicos: servicos), aparencia: true,
        depois: () async {
      Aparencia.instancia.letras = 1;
      Aparencia.instancia.altoContraste = false;
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (find.text('Saiba mais').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text('Saiba mais'));
        await tester.tap(find.text('Saiba mais'));
      }
    });
    r
      ..estado = EstadoLocalizacao.desligada
      ..compartilhando = false
      ..ultimoEnvio = null;
    await printar(tester, '100_item_letras_grandes_detalhes',
        AmbienteItemPage(servicos: servicos, vistoria: vistoria, ambiente: sala, itemIdInicial: paredes.id),
        aparencia: true, depois: () async {
      Aparencia.instancia.letras = 2;
      Aparencia.instancia.altoContraste = true;
      await tester.tap(find.byIcon(Icons.tune_rounded));
    });
    await printar(tester, '101_escuro_aviso_sobre_barra',
        AmbienteItemPage(servicos: servicos, vistoria: vistoria, ambiente: sala, itemIdInicial: paredes.id),
        escuro: true, depois: () async {
      ScaffoldMessenger.of(tester.element(find.byType(AmbienteItemPage)))
          .showSnackBar(const SnackBar(content: Text('Entre para enviar as fotos à nuvem.')));
    });
    Aparencia.instancia.letras = 1;
    Aparencia.instancia.altoContraste = false;
    CoresRenova.usar(Brightness.light);
    binding.platformDispatcher.clearAllTestValues();
  });

  // Tema escuro (celular no modo escuro): as telas principais.
  testWidgets('prints escuro', (tester) async {
    Future<void> e(String nome, Widget tela, {Future<void> Function()? depois, bool aparencia = false}) =>
        printar(tester, nome, tela, depois: depois, aparencia: aparencia, escuro: true);
    await e('70_escuro_inicio', AgendaPage(servicos: servicos));
    await e('71_escuro_vistoria_ambientes', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id));
    await e('72_escuro_vistoria_geral', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id), depois: () async {
      await tester.tap(find.text('Geral e medidores'));
    });
    await e('73_escuro_item_paredes',
        AmbienteItemPage(servicos: servicos, vistoria: vistoria, ambiente: sala, itemIdInicial: paredes.id));
    await e('74_escuro_item_detalhes',
        AmbienteItemPage(servicos: servicos, vistoria: vistoria, ambiente: sala, itemIdInicial: paredes.id),
        depois: () async {
      await tester.tap(find.text('Detalhes'));
    });
    await e(
        '75_escuro_fotos_paredes',
        FotosItemPage(
          servicos: servicos,
          temProximo: true,
          alvo: AlvoFotos(
              vistoriaId: vistoria.id,
              ambienteNome: sala.titulo,
              itemId: paredes.id,
              itemNome: 'Paredes',
              texto: 'Alvenaria com pintura nova na cor branca, duas tomadas e uma mancha.',
              exigeCantos: true),
        ));
    await e('76_escuro_pendencias', VistoriaPage(servicos: servicos, vistoriaId: vistoria.id), depois: () async {
      await tester.tap(find.byIcon(Icons.checklist_rounded));
    });
    await e('77_escuro_saida_item', AmbienteItemPage(servicos: servicos, vistoria: saida, ambiente: salaSaida, itemIdInicial: paredesSaida.id));
    await e('78_escuro_reparos', ReparosPage(servicos: servicos, vistoria: vistoria, abrirItem: (_, _) async {}));
    await e('79_escuro_login', const LoginPage());
    await e('80_escuro_perfil', AgendaPage(servicos: servicos), aparencia: true, depois: () async {
      Aparencia.instancia.letras = 0;
      Aparencia.instancia.altoContraste = false;
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
    });
    await e('81_escuro_perfil_alto_contraste', AgendaPage(servicos: servicos), aparencia: true, depois: () async {
      Aparencia.instancia.letras = 0;
      Aparencia.instancia.altoContraste = true;
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
    });
    Aparencia.instancia.altoContraste = false;
    Aparencia.instancia.letras = 1;
    await e('82_escuro_preparar_celular', const PrepararCelularPage());
    CoresRenova.usar(Brightness.light);
    binding.platformDispatcher.clearAllTestValues();
  });
}
