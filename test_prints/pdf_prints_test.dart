// Prints do PDF da entrada em meia tela, tela cheia e minimizado, com um PDF fictício desenhado pelo leitor de verdade.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:renova_vistoria/dados/banco.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/dados/pdf_entrada.dart';
import 'package:renova_vistoria/dados/preferencias.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/modelos.dart';
import 'package:renova_vistoria/dominio/modelos_painel.dart';
import 'package:renova_vistoria/main.dart';
import 'package:renova_vistoria/telas/ambiente_item_page.dart';
import 'package:renova_vistoria/telas/visor_pdf.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../test/pdf_entrada_test.dart' show pdfFicticio;

const juntos = String.fromEnvironment('JUNTOS', defaultValue: '/tmp/prints_antes_depois');

Future<void> _fonte(String familia, List<String> arquivos) async {
  final l = FontLoader(familia);
  for (final a in arquivos) {
    l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  testWidgets('PDF da entrada', (tester) async {
    late Servicos servicos;
    late Vistoria v;
    late Ambiente a;
    late Item item;
    await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      await _fonte('Poppins', [
        for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Poppins-$p.ttf',
      ]);
      await _fonte('MaterialIcons', [
        '${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
      ]);
      Directory(juntos).createSync(recursive: true);
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      await Preferencias.instancia.carregar();
      final tmp = Directory.systemTemp.createTempSync('pdf_prints_');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'), (_) async => tmp.path);
      Pdfrx.cacheDirectoryPath = tmp.path;
      // ignore: invalid_use_of_visible_for_testing_member
      PdfEntrada.pastaDeTeste = Directory('${tmp.path}/pdfs')..createSync();
      File('${tmp.path}/pdfs/ag-1.pdf').writeAsBytesSync(pdfFicticio([
        [(70, 'LAUDO DE VISTORIA DE ENTRADA - EXEMPLO FICTICIO'), (110, 'Avenida dos Ipes, 1500 - Casa 3'), (200, '1. Cozinha'), (230, '1.1 Teto'), (250, 'Laje com pintura branca, em bom estado.'), (290, '1.2 Piso'), (310, 'Porcelanato bege, sem trincas.')],
        [(90, '2. Sala'), (130, '2.1 Teto'), (150, 'Laje com pintura branca, nova.'), (420, '2.2 Paredes'), (440, 'Alvenaria com pintura branca, nova.'), (460, 'Duas tomadas e um interruptor funcionando.'), (520, '2.3 Piso'), (540, 'Laminado em madeira, com desgastes de uso.')],
      ]));
      final banco = await Banco.abrir(caminho: inMemoryDatabasePath);
      servicos = Servicos(banco, CofreFotos(raiz: tmp, registro: banco),
          ModelosPainel.deJson(File('assets/modelos_painel.json').readAsStringSync()),
          Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync()));
      v = await banco.criarVistoria(
          endereco: 'Av. dos Ipês, 1500 · Casa 3', tipo: TipoVistoria.saida, agendadaPara: DateTime.now(), agendaId: 'ag-1');
      a = await banco.adicionarAmbiente(
          vistoriaId: v.id, tipo: 'Sala', itens: const [ItemModelo('Teto'), ItemModelo('Paredes'), ItemModelo('Piso')]);
      item = (await banco.itens(a.id))[1];
      await banco.salvarItem(item.copyWith(situacao: 'alterado', descricao: 'Com furos de bucha, fazer pintura.'));
    });
    tester.view.physicalSize = const Size(720, 1480);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    addTearDown(VisorPdf.fechar);
    final chave = GlobalKey();
    await tester.runAsync(() async {
      await tester.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(
          navigatorKey: navegadorRenova,
          debugShowCheckedModeBanner: false,
          theme: temaRenova(Brightness.light),
          builder: (_, f) => ComPdfDaVistoria(child: f!),
          home: AmbienteItemPage(servicos: servicos, vistoria: v, ambiente: a, itemIdInicial: item.id),
        ),
      ));
      Future<void> print(String nome) async {
        for (var i = 0; i < 25; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          await tester.pump(const Duration(milliseconds: 100));
        }
        final ro = chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final png = await (await ro.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
        File('$juntos/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
      }

      await tester.pump(const Duration(milliseconds: 300));
      abrirPdfInicial(agendaId: 'ag-1', revistoria: false, endereco: v.endereco, ambiente: 'Sala', item: 'Paredes');
      await print('7_pdf_meia_tela_no_item');
      // Foi sozinho à página e ao item certos.
      expect(find.textContaining('página 2 de 2'), findsOneWidget);
      VisorPdf.trocar(ModoPdf.cheia);
      await print('8_pdf_tela_cheia');
      VisorPdf.trocar(ModoPdf.min);
      await print('9_pdf_minimizado');
      expect(find.textContaining('PDF · pág. 2'), findsOneWidget);
    });
    expect(tester.takeException(), isNull);
  });
}
