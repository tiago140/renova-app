// Prints das telas simplificadas (24/12/2026), só com dados fictícios. O MESMO arquivo roda na versão de antes e na de
// agora (workflow validar.yml): por isso só usa telas e nomes que existem nas duas. Com ANTES=<pasta>, junta os dois
// estados lado a lado. Os erros de desenho (texto cortado ou vazando) reprovam a versão de agora.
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
import 'package:renova_vistoria/dados/preferencias.dart';
import 'package:renova_vistoria/dados/sessao.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/telas/agenda_page.dart';
import 'package:renova_vistoria/telas/ambiente_item_page.dart';
import 'package:renova_vistoria/telas/vistoria_page.dart';
import 'package:renova_vistoria/telas/visor_pdf.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const pasta = String.fromEnvironment('PRINTS', defaultValue: '/tmp/prints_simplificado');
const antes = String.fromEnvironment('ANTES');
const juntos = String.fromEnvironment('JUNTOS', defaultValue: '/tmp/prints_antes_depois');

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

Uint8List _foto(int n) {
  final i = img.Image(width: 640, height: 480);
  img.fill(i, color: img.ColorRgb8(226 - n * 6, 220 - n * 4, 208));
  img.fillRect(i, x1: 0, y1: 350, x2: 640, y2: 480, color: img.ColorRgb8(150, 122, 96));
  img.fillRect(i, x1: 200 + n * 25, y1: 120, x2: 330 + n * 25, y2: 350, color: img.ColorRgb8(122, 88, 62));
  return Uint8List.fromList(img.encodeJpg(i, quality: 80));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Servicos servicos;
  late Vistoria entrada, saida;
  late Ambiente sala, salaSaida;
  late Item paredes, paredesSaida;
  const email = 'vistoriador.exemplo@renovavistoria.com.br';

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // A versão de antes ainda usa a Poppins.
    final letra = File('assets/fonts/Inter-Regular.ttf').existsSync() ? 'Inter' : 'Poppins';
    await _fonte(letra, [
      for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/$letra-$p.ttf',
    ]);
    await _fonte('JetBrainsMono', ['assets/fonts/JetBrainsMono.ttf']);
    await _fonte('MaterialIcons', [
      '${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ]);
    Directory(pasta).createSync(recursive: true);
    final suporte = Directory.systemTemp.createTempSync('prints_simples_');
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
    entrada = await banco.iniciar((await banco.criarVistoria(
            endereco: 'Rua das Hortênsias, 88 · Apartamento 12',
            tipo: TipoVistoria.entrada,
            agendadaPara: as(8, 30),
            solicitante: 'Imobiliária Exemplo',
            vistoriador: 'Vistoriador Exemplo',
            agendaId: 'ag-1'))
        .id);
    sala = await banco.adicionarAmbiente(
        vistoriaId: entrada.id, tipo: 'Sala', itens: modelos.itensIniciais('Sala', ModeloAmbiente.painel));
    await banco.adicionarAmbiente(
        vistoriaId: entrada.id, tipo: 'Cozinha', itens: modelos.itensIniciais('Cozinha', ModeloAmbiente.painel));
    final itens = await banco.itens(sala.id);
    await banco.salvarItem(itens.first.copyWith(descricao: 'Laje com pintura em bom estado na cor branca, uma luminária plafon.'));
    paredes = itens.firstWhere((i) => i.nome == 'Paredes');
    await banco.salvarItem(paredes.copyWith(descricao: 'Alvenaria com pintura nova na cor branca, duas tomadas em bom estado.'));
    paredes = (await banco.itens(sala.id)).firstWhere((i) => i.nome == 'Paredes');
    for (var n = 1; n <= 3; n++) {
      await cofre.guardar(
          dados: _foto(n), id: 'f$n', vistoriaId: entrada.id, ambiente: sala.titulo, item: 'Paredes', itemId: paredes.id,
          lente: '0,5', marcacao: n == 3 ? null : 'Canto $n', assinatura: n * 0x1111111111, nitidez: 100);
    }

    saida = await banco.iniciar((await banco.criarVistoria(
            endereco: 'Av. dos Ipês, 1500 · Casa 3',
            tipo: TipoVistoria.saida,
            agendadaPara: as(10, 45),
            solicitante: 'Lar Modelo Imóveis',
            vistoriador: 'Vistoriador Exemplo',
            agendaId: 'ag-2'))
        .id);
    await banco.montarSaidaDaEntrada(saida.id, entrada.id);
    salaSaida = (await banco.ambientes(saida.id)).first;
    paredesSaida = (await banco.itens(salaSaida.id)).firstWhere((i) => i.nome == 'Paredes');
    paredesSaida = paredesSaida.copyWith(
        situacao: 'alterado', descricao: 'Com manchas de sujeira e furos de bucha, fazer pintura na mesma cor.', reparo: 'Fazer pintura', classificacao: 'dano');
    await banco.salvarItem(paredesSaida);

    // Medidores da saída resolvidos, para a tela Vistoria abrir.
    for (final (n, t) in TipoMedidor.values.indexed) {
      final m = Medidor(vistoriaId: saida.id, tipo: t, naoPossui: true);
      await banco.salvarMedidor(m);
      await cofre.guardar(
          dados: _foto(n + 5), id: 'm$n', vistoriaId: saida.id, ambiente: 'Medidores', item: 'Medidor', itemId: m.itemId,
          lente: '1', assinatura: (n + 9) * 0x1111111111, nitidez: 100);
    }

    // Finalizada que ainda não subiu (fictícia).
    final pronta = await banco.criarVistoria(
        endereco: 'Rua Projetada, 40 · Sala 2', tipo: TipoVistoria.constatacao, agendadaPara: as(7, 30), agendaId: 'ag-0');
    await banco.db.update('vistoria', {'status': StatusVistoria.finalizadaAguardandoEnvio.name}, where: 'id = ?', whereArgs: [pronta.id]);

    HttpOverrides.global = _SemInternet();
    await Supabase.instance.client.auth.setInitialSession(_sessaoFalsa(email, 'Vistoriador Exemplo'));
    final dia = DateTime(hoje.year, hoje.month, hoje.day);
    AgendaItem ag(String id, String h, TipoAgenda t, String end, String imob, {int mais = 0}) => AgendaItem(
        id: id, dia: dia.add(Duration(days: mais)), inicio: h, tipo: t, endereco: end, imobiliaria: imob,
        bairro: 'Jardim Exemplo', cidade: 'Sorocaba', m2: 68, codigo: 'RV-2026-0005$mais');
    final cache = montarCache(email, [
      ag('ag-0', '07:30', TipoAgenda.constatacao, 'Rua Projetada, 40 · Sala 2', 'Imobiliária Exemplo'),
      ag('ag-1', '08:30', TipoAgenda.entrada, 'Rua das Hortênsias, 88 · Apartamento 12', 'Imobiliária Exemplo'),
      ag('ag-2', '10:45', TipoAgenda.saida, 'Av. dos Ipês, 1500 · Casa 3', 'Lar Modelo Imóveis'),
      ag('ag-3', '14:00', TipoAgenda.saida, 'Rua das Acácias, 214 · Ap 32', 'Lar Modelo Imóveis'),
      ag('ag-4', 'Tarde', TipoAgenda.revistoria, 'Alameda dos Jacarandás, 7', 'Imobiliária Exemplo'),
      ag('ag-5', '09:00', TipoAgenda.entrada, 'Rua do Comércio, 1200', 'Imobiliária Exemplo', mais: 1),
      ag('ag-6', '11:00', TipoAgenda.saida, 'Rua das Palmeiras, 31', 'Lar Modelo Imóveis', mais: 2),
    ], hoje.subtract(const Duration(minutes: 12)));
    // Selo e PDF como o servidor manda (a versão de antes ignora).
    for (final i in (cache['itens'] as List).cast<Map<String, dynamic>>()) {
      final selo = const {'ag-2': 'terceiros', 'ag-3': 'renova', 'ag-4': 'terceiros'}[i['id']];
      if (selo != null) i['entrada'] = {'selo': selo, 'pdf': true, 'montar': selo == 'renova'};
    }
    File('${suporte.path}/agenda_remota.json').writeAsStringSync(jsonEncode(cache));
  });

  Future<void> printar(WidgetTester tester, String nome, Widget Function() tela, {Future<void> Function()? depois, int letras = 0, bool escuro = false}) async {
    // Celular pequeno (360 × 740).
    tester.view.physicalSize = const Size(720, 1480);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.platformBrightnessTestValue = escuro ? Brightness.dark : Brightness.light;
    CoresRenova.usar(escuro ? Brightness.dark : Brightness.light);
    Aparencia.instancia.letras = letras;
    final chave = GlobalKey();
    await tester.runAsync(() async {
      await tester.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: temaRenova(escuro ? Brightness.dark : Brightness.light),
          builder: (context, filho) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(Aparencia.instancia.escala)),
            child: filho!,
          ),
          home: tela(),
        ),
      ));
      Future<void> esperar(int n) async {
        for (var i = 0; i < n; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await esperar(14);
      if (depois != null) {
        await depois();
        await esperar(9);
      }
      for (final e in find.byType(Image).evaluate().toList()) {
        await precacheImage((e.widget as Image).image, e, onError: (_, _) {});
      }
      await tester.pump();
      final ro = chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final imagem = await ro.toImage(pixelRatio: 2);
      final png = await imagem.toByteData(format: ui.ImageByteFormat.png);
      File('$pasta/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('telas simplificadas', (tester) async {
    final erros = <String>[];
    final cortados = <String>[];
    final inicio = <String, int>{};
    var agora = '';
    final anterior = FlutterError.onError;
    FlutterError.onError = (d) => erros.add('$agora: ${d.exceptionAsString()}');
    Future<void> tocar(String t) async {
      if (find.text(t).evaluate().isNotEmpty) await tester.tap(find.text(t).first, warnIfMissed: false);
    }

    for (final (sufixo, letras) in [('', 0), ('_letra_grande', 2)]) {
      Future<void> p(String nome, Widget Function() tela, {Future<void> Function()? depois, bool escuro = false}) {
        agora = '$nome$sufixo';
        return printar(tester, agora, tela, depois: depois, letras: letras, escuro: escuro).then((_) {
          // Textos que terminaram em "…": não é erro de desenho, mas a letra grande não pode esconder nada importante.
          for (final e in find.byType(RichText).evaluate()) {
            final r = e.renderObject;
            if (r is RenderParagraph && r.didExceedMaxLines) cortados.add('$agora: ${r.text.toPlainText()}');
          }
        });
      }

      await p('1_inicio', () => AgendaPage(servicos: servicos));
      // Conferido no fim: com o relato de erros desviado, um expect aqui prenderia o teste até o tempo limite.
      inicio['$agora finalizada na lista'] = find.text('Rua Projetada, 40 · Sala 2').evaluate().length;
      inicio['$agora aviso de subindo'] = find.textContaining('1 finalizada ainda subindo').evaluate().length;
      inicio['$agora continuar'] = find.text('Continuar').evaluate().length;
      inicio['$agora em andamento repetida'] = find.text('Rua das Hortênsias, 88 · Apartamento 12').evaluate().length;
      await p('2_item', () => AmbienteItemPage(servicos: servicos, vistoria: entrada, ambiente: sala, itemIdInicial: paredes.id));
      await p('3_detalhes', () => AmbienteItemPage(servicos: servicos, vistoria: entrada, ambiente: sala, itemIdInicial: paredes.id),
          depois: () => tocar('Detalhes'));
      await p('4_item_saida',
          () => AmbienteItemPage(servicos: servicos, vistoria: saida, ambiente: salaSaida, itemIdInicial: paredesSaida.id));
      // Item com texto abre na própria lista e minimiza (25/12/2026).
      // Na saída: a entrada de exemplo tem medidor pendente e abre em Imóvel.
      final texto = find.text(paredesSaida.descricao);
      final linha = find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().startsWith('Paredes  '));
      Future<void> espera(int ms) async {
        await Future<void>.delayed(Duration(milliseconds: ms));
        await tester.pump(Duration(milliseconds: ms));
      }

      await p('8_item_aberto_na_lista', () => VistoriaPage(servicos: servicos, vistoriaId: saida.id), depois: () async {
        await tocar('Vistoria');
        await espera(400);
        await tester.ensureVisible(linha.first);
        await tester.tap(linha.first);
        await espera(500);
        inicio['$agora um toque abre'] = texto.evaluate().length;
        await tester.tap(linha.first);
        await espera(500);
        inicio['$agora outro toque fecha: texto na lista'] = texto.evaluate().length;
        await tester.tap(linha.first);
        await espera(500);
      });
      inicio['$agora aberto de novo'] = texto.evaluate().length;
      await p('9_dois_toques', () => VistoriaPage(servicos: servicos, vistoriaId: saida.id), depois: () async {
        await tocar('Vistoria');
        await espera(400);
        await tester.ensureVisible(linha.first);
        final onde = tester.getCenter(linha.first);
        await tester.tapAt(onde);
        await espera(80);
        await tester.tapAt(onde);
        await espera(600);
      });
      inicio['$agora entrou uma vez só'] = find.byType(AmbienteItemPage).evaluate().length;
      await p('5_medidores', () => VistoriaPage(servicos: servicos, vistoriaId: entrada.id), depois: () => tocar('Imóvel'));
      // Com o PDF em meia tela, no escuro: o caso dos prints do Tiago (24/12/2026). O miolo do PDF aqui é só um quadro.
      abrirPdfInicial(agendaId: 'ag-2', revistoria: false, endereco: 'Av. dos Ipês, 1500 · Casa 3');
      await p(
          '7_vistoria_pdf_aberto',
          () => ComPdfDaVistoria(
              miolo: (_, _) => const ColoredBox(color: Color(0xFF2A2F3A), child: Center(child: Text('PDF DE EXEMPLO'))),
              child: VistoriaPage(servicos: servicos, vistoriaId: saida.id)),
          depois: () => tocar('Vistoria'),
          escuro: true);
      VisorPdf.fechar();
      await p('6_vistoria_saida', () => VistoriaPage(servicos: servicos, vistoriaId: saida.id), depois: () => tocar('Vistoria'));
    }
    FlutterError.onError = anterior;
    File('$pasta/erros_de_desenho.txt').writeAsStringSync(erros.isEmpty ? 'nenhum\n' : erros.join('\n---\n'));
    File('$pasta/textos_com_reticencias.txt').writeAsStringSync(cortados.isEmpty ? 'nenhum\n' : '${cortados.join('\n')}\n');

    // ignore: avoid_print
    print('INICIO $inicio');
    if (antes.isEmpty) return;
    await tester.runAsync(() async {
      Directory(juntos).createSync(recursive: true);
      for (final f in Directory(pasta).listSync().whereType<File>().where((f) => f.path.endsWith('.png'))) {
        final nome = f.uri.pathSegments.last;
        final a = File('$antes/$nome');
        if (!a.existsSync()) continue;
        final x = img.decodePng(a.readAsBytesSync())!, y = img.decodePng(f.readAsBytesSync())!;
        final tudo = img.Image(width: x.width + y.width + 60, height: x.height + 90);
        img.fill(tudo, color: img.ColorRgb8(255, 255, 255));
        img.drawString(tudo, 'ANTES', font: img.arial48, x: 20, y: 20, color: img.ColorRgb8(180, 35, 24));
        img.drawString(tudo, 'DEPOIS', font: img.arial48, x: x.width + 60, y: 20, color: img.ColorRgb8(19, 122, 69));
        img.compositeImage(tudo, x, dstX: 0, dstY: 90);
        img.compositeImage(tudo, y, dstX: x.width + 60, dstY: 90);
        File('$juntos/$nome').writeAsBytesSync(img.encodePng(tudo, level: 9));
      }
    });
    // A finalizada saiu da lista, mas o Início diz que ela ainda está subindo; a em andamento aparece uma vez só.
    for (final e in inicio.entries) {
      expect(e.value, e.key.endsWith('na lista') ? 0 : 1, reason: e.key);
    }
    expect(erros, isEmpty, reason: 'texto cortado ou vazando na versão de agora');
    // Só pode terminar em "…" o trecho da descrição do item (termina em ponto ou já vem com "…"), que abre num toque. Botão,
    // endereço, hora e campo aparecem inteiros.
    expect(cortados.where((t) => !t.endsWith('.') && !t.endsWith('…')), isEmpty, reason: 'texto escondido');
  });
}
