import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/trava_app.dart';
import 'package:renova_vistoria/telas/trava_tela.dart';

void main() {
  final trava = TravaApp.instancia;
  tearDown(() => trava.estado.value = EstadoTrava.livre);

  Future<void> montar(WidgetTester t) => t.pumpWidget(
      MaterialApp(home: TravaTela(trava: trava, child: const Scaffold(body: Text('vistorias')))));

  testWidgets('livre: mostra o app', (t) async {
    await montar(t);
    expect(find.text('vistorias'), findsOneWidget);
    expect(find.text('Desbloquear'), findsNothing);
  });

  testWidgets('sem bloqueio de tela: pede para criar um e cobre o app', (t) async {
    trava.estado.value = EstadoTrava.semBloqueioTela;
    await montar(t);
    expect(find.text('Coloque um bloqueio de tela no celular'), findsOneWidget);
    expect(find.text('Abrir configurações de bloqueio'), findsOneWidget);
  });

  testWidgets('travado: fora do Android libera sozinho', (t) async {
    await montar(t);
    trava.estado.value = EstadoTrava.bloqueada;
    await t.pump();
    expect(find.text('App protegido'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(trava.estado.value, EstadoTrava.livre);
    expect(find.text('App protegido'), findsNothing);
  });
}
