// Print do contador de desempenho do envio (fora de test/, não roda no CI).
// Uso: flutter test test_prints/desempenho_prints_test.dart --dart-define=PRINTS=<pasta>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/medida_envio.dart';
import 'package:renova_vistoria/dados/relatorio_erros.dart';
import 'package:renova_vistoria/tema.dart';
import 'package:renova_vistoria/telas/nuvem_widgets.dart';

const pasta = String.fromEnvironment('PRINTS', defaultValue: '/tmp/prints_desempenho');
const fonteIcones = String.fromEnvironment('ICONES', defaultValue: '');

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
    await _fonte('Poppins', [for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Poppins-$p.ttf']);
    if (fonteIcones.isNotEmpty) await _fonte('MaterialIcons', [fonteIcones]);
    Directory(pasta).createSync(recursive: true);
  });

  Future<void> printar(WidgetTester tester, String nome, {bool escuro = false}) async {
    tester.view.physicalSize = const Size(1170, 2200);
    tester.view.devicePixelRatio = 3;
    final brilho = escuro ? Brightness.dark : Brightness.light;
    tester.platformDispatcher.platformBrightnessTestValue = brilho;
    CoresRenova.usar(brilho);
    final chave = GlobalKey();
    debugDisableShadows = false; // sombra como no celular (o teste desenha dura por padrão)
    await tester.runAsync(() async {
      await tester.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: temaRenova(brilho),
          home: Scaffold(
            appBar: AppBar(title: const Text('Envio para a nuvem')),
            body: const SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 8, 16, 24), child: PainelNuvem()),
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
      }
      final ro = chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$pasta/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    debugDisableShadows = true;
  }

  testWidgets('desempenho', (tester) async {
    // Números de exemplo (não são de um celular real).
    final m = MedidaEnvio.instancia
      ..fotosTotal = 148
      ..bytesTotal = 212 * 1048576
      ..falhasTotal = 3
      ..kbpsMedio = 4800
      ..kbpsUltima = 5300
      ..ultimoSucessoEm = DateTime.now().subtract(const Duration(minutes: 2))
      ..ultimoErro = 'O servidor está ocupado; tentando de novo sozinho.'
      ..ultimoErroEm = DateTime.now().subtract(const Duration(minutes: 9));
    m.abrirRodada(DateTime.now().subtract(const Duration(seconds: 9)));
    m.registrarEnvio(4 * 1048576, fotos: 5);
    m.fecharRodada();
    final r = RelatorioErros.instancia;
    r.registrar(StateError('Falha ao abrir a câmera (exemplo)'), null, origem: 'flutter');
    r.registrar(StateError('Tempo esgotado ao baixar a entrada (exemplo)'), null, origem: 'nuvem');
    await printar(tester, 'desempenho_claro');
    await printar(tester, 'desempenho_escuro', escuro: true);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
