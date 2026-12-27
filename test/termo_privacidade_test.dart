import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/termo_privacidade.dart';
import 'package:renova_vistoria/telas/termo_privacidade_page.dart';

void main() {
  test('resposta do servidor: vazia ou incompleta não abre nada', () {
    expect(TermoPrivacidade.ler(null), isNull);
    expect(TermoPrivacidade.ler({'versao': '1'}), isNull);
    expect(TermoPrivacidade.ler({'versao': '1', 'titulo': 'T', 'texto': 'x'})!.titulo, 'T');
  });

  testWidgets('só continua depois de marcar; falhou, avisa e deixa tentar de novo; "Ler depois" fecha', (t) async {
    var vezes = 0;
    Future<void> abrir() async {
      await t.pumpWidget(MaterialApp(
          home: Builder(
              builder: (c) => TextButton(
                  onPressed: () => Navigator.push(
                      c,
                      MaterialPageRoute<void>(
                          builder: (_) => TermoPrivacidadePage(
                              termo: const TermoPrivacidade('1', 'Termo', 'Texto do termo'),
                              aoAceitar: () async {
                                if (vezes++ == 0) throw Exception('sem rede');
                              }))),
                  child: const Text('abrir')))));
      await t.tap(find.text('abrir'));
      await t.pumpAndSettle();
    }

    await abrir();
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(vezes, 0);
    await t.tap(find.text('Li e aceito'));
    await t.pump();
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(find.textContaining('Não consegui registrar'), findsOneWidget);
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(vezes, 2);
    expect(find.text('Texto do termo'), findsNothing);
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ler depois'));
    await t.pumpAndSettle();
    expect(find.text('Texto do termo'), findsNothing);
    expect(vezes, 2);
  });
}
