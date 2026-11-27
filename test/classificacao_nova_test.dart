import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/ia_remota.dart';
import 'package:renova_vistoria/telas/ambiente_item_page.dart';

PendenciaIa p(String c, [String certeza = 'alta']) => PendenciaIa(descricao: 'x', classificacao: c, certeza: certeza);

void main() {
  test('NOVA: estrutura ganha, só desgaste = desgaste, baixa não conta (26/11/2026)', () {
    expect(classificacaoDasPendencias([p('dano'), p('manutencao', 'media')]), 'manutencao');
    expect(classificacaoDasPendencias([p('desgaste'), p('desgaste', 'media')]), 'desgaste');
    expect(classificacaoDasPendencias([p('desgaste'), p('dano', 'media')]), 'dano');
    expect(classificacaoDasPendencias([p('manutencao', 'baixa')]), isNull);
    expect(classificacaoDasPendencias([]), isNull);
  });
}
