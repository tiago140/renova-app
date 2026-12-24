import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:renova_vistoria/dados/agenda_remota.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/pdf_entrada.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/pagina_do_item.dart';
import 'package:renova_vistoria/telas/visor_pdf.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// PDF fictício de verdade (Helvetica), uma lista de linhas por página: (altura a partir do topo, texto).
List<int> pdfFicticio(List<List<(double, String)>> paginas) {
  final objetos = <String>[];
  final n = paginas.length;
  objetos.add('<< /Type /Catalog /Pages 2 0 R >>');
  objetos.add('<< /Type /Pages /Count $n /Kids [${[for (var i = 0; i < n; i++) '${4 + i * 2} 0 R'].join(' ')}] >>');
  objetos.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  for (var i = 0; i < n; i++) {
    final c = [
      for (final (y, t) in paginas[i]) 'BT /F1 12 Tf 50 ${(842 - y).toStringAsFixed(1)} Td ($t) Tj ET',
    ].join('\n');
    objetos.add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> '
        '/Contents ${5 + i * 2} 0 R >>');
    objetos.add('<< /Length ${latin1.encode(c).length} >>\nstream\n$c\nendstream');
  }
  final b = <int>[...latin1.encode('%PDF-1.4\n')];
  final onde = <int>[];
  for (var i = 0; i < objetos.length; i++) {
    onde.add(b.length);
    b.addAll(latin1.encode('${i + 1} 0 obj\n${objetos[i]}\nendobj\n'));
  }
  final xref = b.length;
  b.addAll(latin1.encode('xref\n0 ${objetos.length + 1}\n0000000000 65535 f \n'
      '${[for (final o in onde) '${o.toString().padLeft(10, '0')} 00000 n \n'].join()}'
      'trailer << /Size ${objetos.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n'));
  return b;
}

void main() {
  group('Página e ponto do item (mesmos resultados do iPhone)', () {
    const linhas = <LinhaPdf>[
      (p: 1, y: .05, t: 'Vistoria de entrada'),
      (p: 1, y: .2, t: '1. SALA'),
      (p: 1, y: .25, t: '1.1 Teto'),
      (p: 1, y: .28, t: 'Laje com pintura branca, nova.'),
      (p: 1, y: .4, t: '1.2 Paredes'),
      (p: 1, y: .43, t: 'Alvenaria com pintura branca.'),
      (p: 1, y: .8, t: '2. BANHEIRO DA SUÍTE'),
      (p: 1, y: .85, t: '2.1 Pia: cuba de louça'),
      (p: 2, y: .1, t: '3 - WC'),
      (p: 2, y: .15, t: '• Portas: madeira'),
      (p: 2, y: .3, t: 'Box de vidro e ralo com grelha.'),
      (p: 2, y: .6, t: '4. Dormitório 02'),
      (p: 2, y: .65, t: 'Janela'),
      (p: 3, y: .1, t: 'Tomadas e interruptores: 4'),
      (p: 3, y: .3, t: '5. Área de serviço'),
      (p: 3, y: .35, t: 'Tanque'),
    ];
    for (final (a, i, PontoPdf? e) in <(String, String, PontoPdf?)>[
      ('Sala', 'Paredes', (pagina: 1, y: .4, exato: true)),
      ('Sala', 'Teto', (pagina: 1, y: .25, exato: true)),
      ('Banheiro', 'Porta', (pagina: 2, y: .15, exato: true)),
      ('Banheiro', 'Ralo', (pagina: 2, y: .3, exato: true)),
      ('Banheiro', 'Pia', (pagina: 2, y: .1, exato: false)),
      ('Banheiro da suíte', 'Pia', (pagina: 1, y: .85, exato: true)),
      ('Quarto 2', 'Tomadas', (pagina: 3, y: .1, exato: true)),
      ('Dormitório 1', 'Janela', null),
      ('Lavanderia', 'Tanque', null),
      ('Área de serviço', 'Tanque', (pagina: 3, y: .35, exato: true)),
      ('Sala', '', (pagina: 1, y: .2, exato: false)),
      ('Sala', 'Tanque', (pagina: 1, y: .2, exato: false)),
    ]) {
      test('$a › $i', () => expect(acharPonto(linhas, a, i), e));
    }
    test('só pela página, quando não há título', () {
      const p = ['Sala: teto e paredes', 'Cozinha com piso', 'Bancada e torneira', 'Quintal'];
      expect(acharPagina(p, 'Sala', 'Parede'), (pagina: 1, exato: true));
      expect(acharPagina(p, 'Cozinha', 'Torneiras'), (pagina: 3, exato: true));
      expect(acharPagina(p, 'Cozinha', 'Janela'), (pagina: 2, exato: false));
      expect(acharPagina(p, 'Garagem', 'Piso'), isNull);
    });
    test('pedaços na mesma altura viram uma linha, da esquerda para a direita', () {
      expect(juntarLinhas(3, 800, const [(x: 90, y: 400, t: 'Teto'), (x: 50, y: 400, t: '1.1'), (x: 50, y: 80, t: 'SALA')]),
          const <LinhaPdf>[(p: 3, y: .1, t: 'SALA'), (p: 3, y: .5, t: '1.1 Teto')]);
    });
  });

  test('o leitor lê o texto do PDF e acha a altura do item', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final tmp = await Directory.systemTemp.createTemp('pdf_leitor_');
    addTearDown(() => tmp.delete(recursive: true));
    Pdfrx.cacheDirectoryPath = tmp.path;
    final f = File('${tmp.path}/a.pdf')
      ..writeAsBytesSync(pdfFicticio([
        [(80, 'Laudo de entrada'), (200, '1. Sala'), (240, '1.1 Teto: laje')],
        [(100, '2. Cozinha'), (421, '2.1 Piso'), (450, 'Porcelanato bege.')],
      ]));
    await pdfrxFlutterInitialize();
    final doc = await PdfDocument.openFile(f.path);
    addTearDown(doc.dispose);
    final linhas = <LinhaPdf>[];
    for (final p in doc.pages) {
      final t = await p.loadStructuredText(ensureLoaded: true);
      linhas.addAll(juntarLinhas(p.pageNumber, p.height, [
        for (final x in t.fragments)
          if (x.bounds.toRect(page: p) case final r) (x: r.left, y: r.top, t: x.text),
      ]));
    }
    expect([for (final l in linhas) l.t], containsAllInOrder(['1. Sala', '2. Cozinha', '2.1 Piso']));
    final ponto = acharPonto(linhas, 'Cozinha', 'Piso')!;
    expect(ponto.pagina, 2);
    expect(ponto.y, closeTo(.5, .03));
  });

  group('Guardado no celular', () {
    late Banco banco;
    late Directory pasta;
    late Map<String, List<int>> servidor;
    late List<String> pedidos;
    final hoje = DateTime(2026, 12, 24);
    final bom = pdfFicticio([
      [(100, 'Sala')]
    ]);

    AgendaItem agenda(String id, {DateTime? dia, bool minha = true, bool pdf = true, bool montar = false}) => AgendaItem(
        id: id, dia: dia ?? hoje, tipo: TipoAgenda.saida, minha: minha, temPdfEntrada: pdf, entradaMontar: montar);
    bool tem(String id) => File('${pasta.path}/$id.pdf').existsSync();

    setUp(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      pasta = await Directory.systemTemp.createTemp('pdfs_');
      servidor = {};
      pedidos = [];
      PdfEntrada.pastaDeTeste = pasta;
      PdfEntrada.linkDeTeste = (id) async => servidor.containsKey(id) ? 'https://exemplo.invalid/$id' : null;
      PdfEntrada.novoCliente = () => MockClient((r) async {
            final id = r.url.pathSegments.last;
            pedidos.add(id);
            return http.Response.bytes(servidor[id]!, 200);
          });
    });
    tearDown(() async {
      await banco.db.close();
      await pasta.delete(recursive: true);
      PdfEntrada.pastaDeTeste = null;
      PdfEntrada.linkDeTeste = null;
      PdfEntrada.novoCliente = http.Client.new;
    });

    test('baixa as minhas de hoje e de amanhã; as já montadas e as dos outros, não', () async {
      final l = [
        agenda('hoje'),
        agenda('amanha', dia: DateTime(2026, 12, 25)),
        agenda('depois', dia: DateTime(2026, 12, 26)),
        agenda('outro', minha: false),
        agenda('montada', montar: true),
        agenda('sem', pdf: false),
      ];
      servidor = {for (final a in l) a.id: bom};
      await PdfEntrada.preparar(banco, l, hoje: hoje, todaNoSistema: (_) async => false);
      expect(pedidos, ['hoje', 'amanha']);
      expect(tem('hoje') && tem('amanha'), isTrue);
      // Recente: não gasta internet de novo.
      await PdfEntrada.preparar(banco, l, hoje: hoje, todaNoSistema: (_) async => false);
      expect(pedidos, hasLength(2));
    });

    test('resposta que não é PDF não troca o que já está guardado, e sem servidor abre o guardado', () async {
      servidor['a'] = bom;
      expect(await PdfEntrada.baixar('a'), isNotNull);
      servidor['a'] = utf8.encode('<html>erro</html>' * 20);
      expect(await PdfEntrada.baixar('a'), isNull);
      expect(File('${pasta.path}/a.pdf').readAsBytesSync(), bom);
      expect(pasta.listSync().where((e) => e.path.endsWith('.parte')), isEmpty);
      // Velho e sem internet: vale a cópia.
      File('${pasta.path}/a.pdf').setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
      servidor.clear();
      expect((await PdfEntrada.pegar('a'))?.path, endsWith('a.pdf'));
      expect(await PdfEntrada.pegar('nunca'), isNull);
    });

    test('só sai do celular quando a vistoria está concluída E inteira no sistema', () async {
      servidor['a'] = bom;
      final v = await banco.criarVistoria(endereco: 'Rua Exemplo, 1', tipo: TipoVistoria.saida, agendadaPara: hoje, agendaId: 'a');
      final l = [agenda('a')];
      await PdfEntrada.preparar(banco, l, hoje: hoje, todaNoSistema: (_) async => false);
      expect(tem('a'), isTrue);

      // Em andamento com tudo o que tirou já no servidor: fica.
      expect(await PdfEntrada.apagarEnviados(banco, todaNoSistema: (_) async => true), isEmpty);
      expect(tem('a'), isTrue);

      // Concluída, mas ainda subindo: fica.
      await banco.db.update('vistoria', {'status': StatusVistoria.finalizadaAguardandoEnvio.name}, where: 'id = ?', whereArgs: [v.id]);
      expect(await PdfEntrada.apagarEnviados(banco, todaNoSistema: (_) async => false), isEmpty);
      expect(tem('a'), isTrue);

      // Concluída e inteira: sai, e não baixa de novo.
      expect(await PdfEntrada.apagarEnviados(banco, todaNoSistema: (_) async => true), ['a']);
      expect(tem('a'), isFalse);
      await PdfEntrada.preparar(banco, l, hoje: hoje, todaNoSistema: (_) async => true);
      expect(tem('a'), isFalse);
    });

    test('saiu da agenda e não tem vistoria no celular: some; em andamento fica', () async {
      servidor = {'fora': bom, 'uso': bom};
      await PdfEntrada.baixar('fora');
      await PdfEntrada.baixar('uso');
      await banco.criarVistoria(endereco: 'Rua Exemplo, 2', tipo: TipoVistoria.saida, agendadaPara: hoje, agendaId: 'uso');
      await PdfEntrada.preparar(banco, [agenda('nova', pdf: false)], hoje: hoje, todaNoSistema: (_) async => false);
      expect(tem('fora'), isFalse);
      expect(tem('uso'), isTrue);
      // Agenda vazia (erro de leitura) não apaga nada.
      await PdfEntrada.preparar(banco, const [], hoje: hoje, todaNoSistema: (_) async => false);
      expect(tem('uso'), isTrue);
    });
  });

  test('a agenda traz o selo e o PDF, e a cópia salva guarda os dois', () {
    final a = lerAgenda('[{"id":"1","dia":"2026-12-24","entrada":{"selo":"terceiros","pdf":true,"montar":false}},'
        '{"id":"2","dia":"2026-12-24","entrada":{"selo":"renova","pdf":true,"montar":true}},{"id":"3","dia":"2026-12-24"}]');
    final b = lerAgenda(jsonEncode(montarCache('a@b.c', a, DateTime(2026))));
    for (final l in [a, b]) {
      expect([for (final x in l) (x.seloEntrada, x.temPdfEntrada, x.entradaMontar)],
          [(SeloEntrada.terceiros, true, false), (SeloEntrada.renova, true, true), (null, false, false)]);
    }
  });

  group('Visor', () {
    Future<void> montar(WidgetTester t, {double teclado = 0}) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      addTearDown(VisorPdf.fechar);
      await t.pumpWidget(MaterialApp(
        builder: (c, f) => MediaQuery(
          data: MediaQuery.of(c).copyWith(viewInsets: EdgeInsets.only(bottom: teclado)),
          child: ComPdfDaVistoria(miolo: (x, _) => Material(child: Text('PDF ${x.item}')), child: f!),
        ),
        home: const Scaffold(body: Column(children: [Text('Item na tela'), TextField()])),
      ));
    }

    testWidgets('meia tela empurra a vistoria, minimiza e volta; o texto escrito não se perde', (t) async {
      await montar(t);
      await t.enterText(find.byType(TextField), 'texto do vistoriador');
      abrirPdfInicial(agendaId: 'a', revistoria: false, endereco: 'Rua Exemplo, 1', ambiente: 'Sala', item: 'Teto');
      await t.pump();
      expect(find.text('PDF Teto'), findsOneWidget);
      expect(t.getTopLeft(find.byType(Scaffold)).dy, 370);
      expect(t.getSize(find.byType(Scaffold)).height, 370);
      expect(find.text('texto do vistoriador'), findsOneWidget);

      VisorPdf.acompanhar('a', 'Sala', 'Piso');
      await t.pump();
      await t.pump();
      expect(find.text('PDF Piso'), findsOneWidget);
      VisorPdf.acompanhar('outra', 'Sala', 'Porta');
      await t.pump();
      await t.pump();
      expect(find.text('PDF Piso'), findsOneWidget);

      VisorPdf.trocar(ModoPdf.min);
      await t.pump();
      expect(find.text('PDF Piso'), findsNothing);
      expect(t.getTopLeft(find.byType(Scaffold)).dy, 0);
      expect(find.text('texto do vistoriador'), findsOneWidget);
      await t.tap(find.textContaining('PDF · pág.'));
      await t.pump();
      expect(find.text('PDF Piso'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('com o teclado aberto ou a câmera aberta, sai da frente e volta sozinho', (t) async {
      await montar(t, teclado: 300);
      abrirPdfInicial(agendaId: 'a', revistoria: false, endereco: 'Rua Exemplo, 1', item: 'Teto');
      await t.pump();
      expect(find.text('PDF Teto'), findsNothing);
      expect(t.getTopLeft(find.byType(Scaffold)).dy, 0);
      await montar(t);
      expect(find.text('PDF Teto'), findsOneWidget);
      VisorPdf.telasCheias.value = 1;
      await t.pump();
      expect(find.text('PDF Teto'), findsNothing);
      VisorPdf.telasCheias.value = 0;
      await t.pump();
      expect(find.text('PDF Teto'), findsOneWidget);
    });

    for (final largura in [320.0, 411.0]) {
      testWidgets('barra e cartão do PDF sem corte em $largura', (t) async {
        t.view.physicalSize = Size(largura, 600);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(MaterialApp(
          builder: (c, f) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.6)), child: f!),
          home: Scaffold(
            body: Column(children: [
              const BarraDoPdf(titulo: 'Banheiro da suíte › Interruptores: página 12', paginas: 48, cheia: true),
              CartaoPdfVisual(titulo: 'Vistoria de entrada: PDF de terceiros', noCelular: true, aoAbrir: () {}),
              const SeloDaEntrada(SeloEntrada.terceiros),
              const SeloDaEntrada(SeloEntrada.renova),
            ]),
          ),
        ));
        expect(t.takeException(), isNull);
      });
    }
  });
}
