import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/ia_remota.dart';
import 'package:renova_vistoria/dados/registro_copiloto.dart';

void main() {
  const furo = PendenciaIa(descricao: 'furo novo na parede', reparo: 'Fazer reparo', certeza: 'alta');
  const mancha = PendenciaIa(descricao: 'mancha no rodapé', classificacao: 'desgaste');
  const resposta = RespostaComparacao(texto: 'Parede com furo.', pendencias: [furo, mancha]);

  test('marca cada pendência como aplicada ou ignorada', () {
    final r = registroCopiloto(
      resposta: resposta,
      resultado: 'aplicado',
      textoSaida: 'Parede com furo.',
      situacao: 'alterado',
      fotosSaida: const ['f1'],
      fotosEntrada: const ['e1'],
      aplicadas: const {furo},
      em: DateTime.utc(2026, 10, 26, 12),
    );
    expect(r['versao'], 2);
    expect(r['em'], '2026-10-26T12:00:00.000Z');
    expect(r['fotos_saida'], ['f1']);
    expect(r['fotos_ia'], ['f1']); // sem fotosIa: a IA olhou todas as fotos (registro antigo)
    expect(r['reaproveitado'], '');
    final p = r['pendencias'] as List;
    expect((p[0] as Map)['decisao'], 'aplicada');
    expect((p[1] as Map)['decisao'], 'ignorada');
  });

  test('revisão final só aponta', () {
    final r = registroCopiloto(
      resposta: resposta,
      resultado: 'revisao_final',
      textoSaida: '',
      situacao: '',
      fotosSaida: const [],
      fotosEntrada: const [],
    );
    expect([for (final p in r['pendencias'] as List) (p as Map)['decisao']], ['apontada', 'apontada']);
  });
}
