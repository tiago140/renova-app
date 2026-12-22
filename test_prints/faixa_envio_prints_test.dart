// Print da faixa de envio nos seis estados (22/12/2026), claro e escuro, em celular pequeno.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/sincronizacao.dart';
import 'package:renova_vistoria/telas/nuvem_widgets.dart';
import 'package:renova_vistoria/tema.dart';

const pasta = String.fromEnvironment('PRINTS', defaultValue: '/tmp/prints_cartoes');

Future<void> _fonte(String familia, List<String> arquivos) async {
  final l = FontLoader(familia);
  for (final a in arquivos) {
    l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
  }
  await l.load();
}

const _estados = [
  EstadoNuvem(),
  EstadoNuvem(logado: true, registrada: true, total: 442, confirmadas: 318, pendentes: 124, enviando: 6),
  EstadoNuvem(logado: true, registrada: true, total: 442, confirmadas: 442, pendentes: 1, enviando: 1),
  EstadoNuvem(logado: true, registrada: true, total: 442, confirmadas: 120, pendentes: 322, semRede: true),
  EstadoNuvem(logado: true, registrada: true, total: 442, confirmadas: 120, pendentes: 322, dadosConfirmados: true, esperandoWifi: true),
  EstadoNuvem(logado: true, registrada: true, total: 442, confirmadas: 442, dadosConfirmados: true),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _fonte('Poppins', [for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Poppins-$p.ttf']);
    await _fonte('MaterialIcons', [
      '${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ]);
    Directory(pasta).createSync(recursive: true);
  });
  for (final brilho in Brightness.values) {
    testWidgets('faixa de envio ${brilho.name}', (t) async {
      t.view.physicalSize = const Size(720, 1100);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      CoresRenova.usar(brilho);
      final chave = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Poppins', brightness: brilho),
          home: Scaffold(
            backgroundColor: CoresRenova.fundo,
            body: Column(children: [const SizedBox(height: 12), for (final e in _estados) FaixaDeEnvioVisual(e)]),
          ),
        ),
      ));
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull);
      final img = await t.runAsync(() => (chave.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2));
      final png = await t.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
      File('$pasta/faixa_envio_${brilho.name}.png').writeAsBytesSync(png!.buffer.asUint8List());
      CoresRenova.usar(Brightness.light);
    });
  }
}
