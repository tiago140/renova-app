import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/preferencias.dart';
import 'package:renova_vistoria/telas/perfil_camera_espaco.dart';

void main() {
  final a = Aparencia.instancia;
  tearDown(() => a.tema = TemaApp.aparelho);

  test('sem escolha segue o celular; claro e escuro valem sobre ele', () {
    expect(a.tema, TemaApp.aparelho);
    expect([a.escuroAgora(celularEscuro: true), a.escuroAgora(celularEscuro: false)], [true, false]);
    a.tema = TemaApp.claro;
    expect(a.escuroAgora(celularEscuro: true), false);
    a.tema = TemaApp.escuro;
    expect(a.escuroAgora(celularEscuro: false), true);
  });

  testWidgets('Perfil: as três opções cabem em tela pequena com a letra maior e trocam no toque', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(1.25)),
            child: const Scaffold(body: OpcaoTemaPerfil()))));
    for (final (t, tema) in [('Claro', TemaApp.claro), ('Escuro', TemaApp.escuro), ('Auto', TemaApp.aparelho)]) {
      await tester.tap(find.text(t));
      await tester.pumpAndSettle();
      expect(a.tema, tema);
    }
    expect(tester.takeException(), isNull);
  });
}
