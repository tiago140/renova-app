import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/assinatura.dart';
import 'package:renova_vistoria/telas/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

/// Armazenamento do celular que não responde ("No instance with no name has been registered", 22/12/2026).
class _ArmazenamentoFora extends SharedPreferencesStorePlatform {
  Never _erro() => throw ArgumentError('No instance with no name has been registered.');
  @override
  Future<bool> clear() async => _erro();
  @override
  Future<Map<String, Object>> getAll() async => _erro();
  @override
  Future<bool> remove(String key) async => _erro();
  @override
  Future<bool> setValue(String valueType, String key, Object value) async => _erro();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = _ArmazenamentoFora();
  });

  test('sem armazenamento, a assinatura não impede de concluir', () async {
    expect(await Assinatura.tenho(), isTrue);
    await Assinatura.registrar('v1', metodo: 'toque'); // não lança
  });

  testWidgets('erro ao concluir aparece na tela, nunca em silêncio', (t) async {
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: SizedBox(
                    width: 320,
                    child: DeslizarParaConfirmar(
                        texto: 'Concluir', cor: Colors.orange, aoConfirmar: () async => throw StateError('x')))))));
    await t.drag(find.byType(GestureDetector).last, const Offset(400, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Não deu para concluir agora'), findsOneWidget);
    // O registro do erro agenda o envio para 5 s depois (a rede do teste é falsa): deixa os
    // temporizadores vencerem para o teste não terminar com um deles aberto.
    for (var n = 0; n < 4; n++) {
      await t.pump(const Duration(seconds: 30));
    }
  });
}
