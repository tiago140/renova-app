import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/comparacao_saida.dart';
import 'package:renova_vistoria/dominio/componentes.dart';

void main() {
  const lustre = Componente(nome: 'lustre', estado: 'em bom estado', lampada: 'LED', lampadas: 4, queimadas: 0);
  const torneira = Componente(nome: 'torneira', estado: 'em bom estado', marca: 'Deca');
  const tomada = Componente(nome: 'tomada', quantidade: 3, estado: 'em bom estado');

  test('tudo igual à entrada: nenhum apontamento', () {
    expect(apontamentosDasPecas([PecaNaSaida.igual(lustre), PecaNaSaida.igual(torneira), PecaNaSaida.igual(tomada)]), isEmpty);
  });

  test('lâmpadas queimadas a mais viram "trocar a lâmpada"', () {
    final a = apontamentosDasPecas([PecaNaSaida.igual(lustre).com(queimadas: 2)]);
    expect(a.single, 'Lustre com duas lâmpadas queimadas a mais que na entrada, trocar a lâmpada.');
  });

  test('peça faltando, estado pior e marca trocada', () {
    final a = apontamentosDasPecas([
      PecaNaSaida.igual(tomada).com(presentes: 2),
      PecaNaSaida.igual(torneira).com(estado: 'danificado', marca: 'Docol'),
    ], nomeItem: 'Paredes');
    expect(a[0], 'Tomada faltando (na entrada: três tomadas), fazer substituição.');
    expect(a[1], contains('torneira danificada (na entrada: em bom estado)'.substring(1)));
    expect(a[2], contains('na entrada Deca, agora Docol'));
  });

  test('melhorar não é apontamento', () {
    const velha = Componente(nome: 'tomada', estado: 'com desgastes');
    expect(apontamentosDasPecas([PecaNaSaida.igual(velha).com(estado: 'em bom estado')]), isEmpty);
  });

  test('área revestida: estado e rejunte piores que na entrada', () {
    final entrada = {'rev_onde': 'área de banho', 'rev_material': 'cerâmica', 'rev_estado': 'em bom estado', 'rev_rejunte': 'em bom estado'};
    expect(apontamentosDoRevestimento(entrada, estado: 'em bom estado', rejunte: 'em bom estado'), isEmpty);
    final a = apontamentosDoRevestimento(entrada, estado: 'danificado', rejunte: 'escurecido');
    expect(a, hasLength(2));
    expect(a[0], startsWith('Cerâmica (área de banho) danificada (na entrada: em bom estado), '));
    expect(a[1], 'Rejunte da cerâmica (área de banho) escurecido (na entrada: em bom estado), refazer o rejunte.');
    expect(apontamentosDoRevestimento(const {}), isEmpty);
  });
}
