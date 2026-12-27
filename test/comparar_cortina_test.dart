import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/cofre_fotos.dart';
import 'package:renova_vistoria/telas/comparar_fotos_page.dart';

// Três usos reais da tela entrada × saída: datas nos selos e alternar a cortina; arrastar a linha; trocar de foto pelo selo.
FotoSalva _f(String id, int ano, {String? marcacao}) => FotoSalva(
    id: id, vistoriaId: 'v', ambiente: 'Banheiro', item: 'Parede', itemId: 'i', caminho: '/nao/existe/$id.jpg',
    sha256: id, bytes: 1, capturadaEm: DateTime(ano, 5, 9, 14), lente: '1', marcacao: marcacao);

Future<void> _abrir(WidgetTester t, List<FotoSalva> e, List<FotoSalva> s) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: CompararFotosPage(titulo: 'Banheiro › Parede', entrada: e, saida: s)));
  await t.pump();
}

Rect _recorte(WidgetTester t) {
  final c = t.widget<ClipRect>(find.byType(ClipRect).first).clipper!;
  return c.getClip(const Size(390, 700));
}

void main() {
  testWidgets('1: selos com a data e alternar entre lado a lado e cortina', (t) async {
    await _abrir(t, [_f('e1', 2025), _f('e2', 2025)], [_f('s1', 2026), _f('s2', 2026)]);
    expect(find.text('ENTRADA'), findsOneWidget);
    expect(find.text('09/05/2025'), findsOneWidget);
    expect(find.text('09/05/2026'), findsOneWidget);
    expect(find.text('1/2'), findsNWidgets(2));
    await t.tap(find.byTooltip('Cortina'));
    await t.pump();
    expect(find.byTooltip('Lado a lado'), findsOneWidget);
    expect(find.text('ENTRADA'), findsOneWidget);
    expect(find.text('09/05/2025'), findsOneWidget);
    expect(find.text('09/05/2026'), findsOneWidget);
    // Os dois selos têm a mesma largura e começam no mesmo ponto (alinhados).
    final e = t.getRect(find.ancestor(of: find.text('ENTRADA'), matching: find.byType(Container)).first);
    final s = t.getRect(find.ancestor(of: find.text('SAÍDA'), matching: find.byType(Container)).first);
    expect(e.left, s.left);
    expect(e.width, s.width);
    expect(s.top, greaterThan(e.bottom - 1));
    await t.tap(find.byTooltip('Lado a lado'));
    await t.pump();
    expect(find.byTooltip('Cortina'), findsOneWidget);
  });

  testWidgets('2: arrastar a linha move o recorte e para nas bordas', (t) async {
    await _abrir(t, [_f('e1', 2025)], [_f('s1', 2026)]);
    await t.tap(find.byTooltip('Cortina'));
    await t.pump();
    expect(_recorte(t).left, closeTo(195, 1)); // começa no meio
    await t.dragFrom(const Offset(195, 300), const Offset(100, 0));
    await t.pump();
    expect(_recorte(t).left, greaterThan(250));
    await t.dragFrom(const Offset(300, 300), const Offset(-1000, 0));
    await t.pump();
    expect(_recorte(t).left, 0); // não passa da borda esquerda
    await t.dragFrom(const Offset(10, 300), const Offset(1000, 0));
    await t.pump();
    expect(_recorte(t).left, 390); // nem da direita
  });

  testWidgets('3: o selo passa para a próxima foto; uma foto só não troca; sem saída não há cortina', (t) async {
    await _abrir(t, [_f('e1', 2025, marcacao: 'Canto 1'), _f('e2', 2025)], [_f('s1', 2026)]);
    await t.tap(find.byTooltip('Cortina'));
    await t.pump();
    expect(find.text('1/2'), findsOneWidget);
    await t.tap(find.text('ENTRADA'));
    await t.pump();
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('1/1'), findsNothing); // saída com uma foto só: sem contador
    await t.tap(find.text('SAÍDA'));
    await t.pump();
    expect(find.text('2/2'), findsOneWidget); // não trocou, não quebrou
    expect(find.text('09/05/2026'), findsOneWidget);

    await t.pumpWidget(const SizedBox()); // tela nova (a página sempre abre do zero no app)
    await _abrir(t, [_f('e1', 2025)], const []);
    expect(find.byTooltip('Cortina'), findsNothing);
    expect(find.text('Sem fotos da saída ainda'), findsOneWidget);
  });
}
