import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/ia_remota.dart';
import 'package:renova_vistoria/telas/fala_ambiente_sheet.dart';

void main() {
  test('resposta da Nova: índice de fora e texto vazio não entram', () {
    final r = lerSeparado('{"itens":[{"item":1,"texto":"Riscada."},{"item":7,"texto":"x"},{"item":0,"texto":" "}],"novos":[{"nome":"Mesa","texto":"Boa."},{"nome":"piso","texto":"Novo."}],"sobra":"oi"}', ['Porta', 'Piso']);
    expect(r.porItem, {1: 'Riscada. Novo.', 2: 'Boa.'});
    expect(r.novos, ['Mesa']);
    expect(r.sobra, 'oi');
    expect(() => lerSeparado('<html>', ['Porta']), throwsA(isA<ErroIa>()));
  });

  testWidgets('a Nova separa; se falhar, vale a do celular', (t) async {
    var falhar = false;
    Widget tela(Key k) => MaterialApp(
          home: Scaffold(
            body: FalaAmbienteSheet(
              key: k,
              ambiente: 'Sala',
              itens: const ['Porta', 'Piso'],
              inicial: 'está tudo duro',
              separar: ({required tipoVistoria, required ambiente, required itens, required fala}) async {
                if (falhar) throw const ErroIa('Sem internet.');
                return (porItem: {0: 'Fechadura dura.'}, sobra: '', novos: <String>[]);
              },
            ),
          ),
        );
    await t.pumpWidget(tela(const Key('a')));
    expect(find.text('Porta'), findsNothing);
    await t.tap(find.text('Separar com a Nova'));
    await t.pumpAndSettle();
    expect(find.text('Fechadura dura.'), findsOneWidget);
    expect(find.text('Aplicar em 1 item'), findsOneWidget);

    falhar = true;
    await t.pumpWidget(tela(const Key('b')));
    await t.tap(find.text('Separar com a Nova'));
    await t.pumpAndSettle();
    expect(find.textContaining('Valendo a separação do celular'), findsOneWidget);
  });
}
