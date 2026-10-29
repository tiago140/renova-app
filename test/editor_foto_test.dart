import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:renova_vistoria/telas/editor_foto_page.dart';

File _fotoTeste(int largura, int altura) {
  final arquivo =
      File('${Directory.systemTemp.path}/editor_foto_teste_${DateTime.now().microsecondsSinceEpoch}.jpg');
  final foto = img.Image(width: largura, height: altura);
  img.fill(foto, color: img.ColorRgb8(120, 160, 200));
  arquivo.writeAsBytesSync(img.encodeJpg(foto));
  addTearDown(() => arquivo.existsSync() ? arquivo.deleteSync() : null);
  return arquivo;
}

void main() {
  testWidgets('editor abre a foto, desenha, usa atalho de defeito e devolve a edição na hora', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final arquivo = _fotoTeste(640, 480);

    Edicao? resultado;
    var fechou = false;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                resultado = await Navigator.push<Edicao>(
                    context, MaterialPageRoute(builder: (_) => EditorFotoPage(caminho: arquivo.path)));
                fechou = true;
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ));
    // Leitura do arquivo e do cabeçalho da imagem são assíncronas de verdade.
    await tester.runAsync(() async {
      await tester.tap(find.text('abrir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400)); // transição da tela
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('Salvar'), findsOneWidget);
    for (final dica in ['Cancelar', 'Desfazer', 'Girar 90°', 'Caneta', 'Círculo', 'Seta', 'Retângulo', 'Texto']) {
      expect(find.byTooltip(dica), findsOneWidget, reason: dica);
    }
    for (final (nome, _) in atalhosDefeito) {
      expect(find.text(nome), findsOneWidget, reason: nome);
    }
    expect(find.byType(RepaintBoundary), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // Círculo que cresce enquanto arrasta.
    final centro = tester.getCenter(find.byType(Image));
    await tester.tap(find.byTooltip('Círculo'));
    await tester.pump();
    await tester.dragFrom(centro - const Offset(100, 0), const Offset(60, 60));
    await tester.pump();

    // Atalho: toque no chip e toque na foto = círculo com etiqueta, já selecionado.
    await tester.tap(find.text('Trinca'));
    await tester.pump();
    expect(find.textContaining('Toque na foto onde está: trinca'), findsOneWidget);
    await tester.tapAt(centro + const Offset(80, 40));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byTooltip('Apagar marca'), findsOneWidget);

    // Arrastar a marca selecionada move (não cria outra).
    await tester.dragFrom(centro + const Offset(80, 40), const Offset(-30, -30));
    await tester.pump();

    // Lixeira apaga a selecionada; desfazer traz de volta.
    await tester.tap(find.byTooltip('Apagar marca'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Apagar marca'), findsNothing);
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pump();

    await tester.tap(find.byTooltip('Girar 90°'));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // ✓ fecha na hora, sem tela de "Salvando…".
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(fechou, isTrue);
    expect(find.byType(EditorFotoPage), findsNothing);
    final e = resultado!;
    expect(e.giro, 1);
    expect(e.marcas.where((m) => m.tipo == Ferramenta.circulo), hasLength(1));
    expect(e.defeitos, ['trinca']);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('desenha a foto final no tamanho de laudo com as marcações', (tester) async {
    final arquivo = _fotoTeste(300, 200);
    await tester.runAsync(() async {
      final edicao = Edicao(
        bytes: arquivo.readAsBytesSync(),
        tamanhoOriginal: const Size(300, 200),
        giro: 1,
        marcas: const [
          Marca(
            tipo: Ferramenta.defeito,
            cor: Color(0xFFE53935),
            espessura: 3,
            pontos: [Offset(100, 150), Offset(130, 150)],
            texto: 'Mancha',
          ),
        ],
      );
      final (jpeg, _) = await renderizarEdicao(edicao);
      final foto = img.decodeJpg(jpeg)!;
      // Girada: 200 × 300, sem aumentar nem reduzir.
      expect((foto.width, foto.height), (200, 300));
      // Na borda do círculo de defeito o vermelho aparece.
      final p = foto.getPixel(130, 150);
      expect(p.r, greaterThan(180));
      expect(p.b, lessThan(140));
    });
  }, timeout: const Timeout(Duration(seconds: 60)));
}
