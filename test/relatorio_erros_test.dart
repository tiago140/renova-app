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

  test('resposta da rota de erros: só 200 apaga; rota ausente ou lote recusado cai no envio direto; limite e falha ficam na fila', () {
    expect(aposRotaErros(200), AcaoErros.apagar);
    for (final c in [404, 405, 400, 413]) {
      expect(aposRotaErros(c), AcaoErros.enviarDireto, reason: '$c');
    }
    for (final c in [429, 403, 500, 502, 503]) {
      expect(aposRotaErros(c), AcaoErros.manter, reason: '$c');
    }
  });
}
