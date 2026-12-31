// Print do protótipo da fala livre.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/telas/fala_ambiente_sheet.dart';
import 'package:renova_vistoria/tema.dart';

const pasta = String.fromEnvironment('PRINTS', defaultValue: '/tmp/prints_cartoes');

Future<void> _fonte(String familia, List<String> arquivos) async {
  final l = FontLoader(familia);
  for (final a in arquivos) {
    l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _fonte('Inter', [for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Inter-$p.ttf']);
    await _fonte('MaterialIcons', ['${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    Directory(pasta).createSync(recursive: true);
  });
  testWidgets('fala livre', (t) async {
    t.view.physicalSize = const Size(780, 1560);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    CoresRenova.usar(Brightness.light);
    final chave = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: chave,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaRenova(),
        home: const Scaffold(
          body: FalaAmbienteSheet(
            ambiente: 'Sala',
            itens: ['Porta', 'Parede', 'Piso', 'Teto', 'Janela', 'Tomada'],
            inicial: 'Começando pela sala. A porta de madeira pintada de branco com a fechadura funcionando, '
                'as paredes com pintura nova na cor palha, o piso de porcelanato com um canto lascado, '
                'na janela falta o trinco e a tomada da parede está solta.',
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.takeException(), isNull);
    await t.runAsync(() async {
      final img = await (chave.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$pasta/fala_livre.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
