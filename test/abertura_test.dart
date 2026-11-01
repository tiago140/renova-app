import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/telas/abertura.dart';

void main() {
  testWidgets('abertura mostra as três palavras e depois entrega a tela do app', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Abertura(duracao: Duration(milliseconds: 400), child: Text('AGENDA')),
    ));
    await tester.pump(const Duration(milliseconds: 380));
    expect(find.text('Entender'), findsOneWidget);
    expect(find.text('Inovar'), findsOneWidget);
    expect(find.text('Para servir'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Para servir'), findsNothing);
    expect(find.text('AGENDA'), findsOneWidget);
  });
}
