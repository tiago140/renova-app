import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/telas/abertura.dart';

/// Uma tela que se abre sozinha logo no começo (como "Preparar o celular").
class _AbreSozinha extends StatefulWidget {
  const _AbreSozinha();

  @override
  State<_AbreSozinha> createState() => _AbreSozinhaState();
}

class _AbreSozinhaState extends State<_AbreSozinha> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('PREPARAR'))));
    });
  }

  @override
  Widget build(BuildContext context) => const Text('AGENDA');
}

void main() {
  testWidgets('a abertura fica por cima de tela que abre sozinha e só depois libera quem espera', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    var loginAberto = false;
    var concluiu = false;
    Abertura.concluida.then((_) => concluiu = true);

    await tester.pumpWidget(MaterialApp(
      navigatorKey: nav,
      builder: (context, filho) => Abertura(
        duracao: const Duration(milliseconds: 400),
        aoPassar: (_) async {
          loginAberto = true;
          await nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('LOGIN'))));
        },
        child: filho!,
      ),
      home: const _AbreSozinha(),
    ));
    // A rota nova passa um quadro "fora do palco" (medição dos Heroes) antes de aparecer.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 300));
    // A tela que abriu sozinha está por baixo; o logo e as palavras continuam visíveis.
    expect(find.text('PREPARAR'), findsOneWidget);
    expect(find.text('Para servir'), findsOneWidget);
    expect(loginAberto, isFalse);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Para servir'), findsNothing);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(concluiu, isFalse, reason: 'espera o login fechar');

    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(concluiu, isTrue);
    expect(find.text('PREPARAR'), findsOneWidget);
  });
}
