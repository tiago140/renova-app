import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/relatorio_erros.dart';

void main() {
  test('registro corta textos nos limites do servidor', () {
    final r = montarRegistro(
      erro: 'x' * 5000,
      pilha: StackTrace.fromString('y' * 20000),
      origem: 'flutter',
      email: 'a@b.com',
      contexto: 'Item › Paredes',
      quando: DateTime.utc(2026, 10, 26),
    );
    expect((r['erro'] as String).length, 4000);
    expect((r['pilha'] as String).length, 12000);
    expect(r['ocorrido_em'], '2026-10-26T00:00:00.000Z');
    expect(r['contexto'], {'origem': 'flutter', 'tela': 'Item › Paredes'});
  });
}
