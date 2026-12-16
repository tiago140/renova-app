// A saída segue a estrutura da entrada (16/12/2026). Mesmos casos do iPhone (iphone-ios/src/estruturaEntrada.ts)
// e do laudo (snapshot_para_laudo.py). Escrito sem poder rodar o Flutter: rode `flutter test` antes do apk.
import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/estrutura_entrada.dart';

void main() {
  test('sinônimos e normalização do nome', () {
    expect(fichasDaEstrutura('Cobertura'), fichasDaEstrutura('Teto'));
    expect(fichasDaEstrutura('Fachada'), fichasDaEstrutura('Frente'));
    expect(fichasDaEstrutura('Dormitório suite 01'), fichasDaEstrutura('DORMITORIO SUITE 1'));
    expect(fichasDaEstrutura('Guarda-roupa'), fichasDaEstrutura('Armário'));
  });

  test('ambientes casam um a um, sem repetir', () {
    final zamb = <Map>[
      {'numero': 1, 'nome': 'FACHADA', 'itens': []},
      {'numero': 2, 'nome': 'COZINHA', 'itens': []},
      {'numero': 3, 'nome': 'CHAVES', 'itens': []},
    ];
    final pares = casarAmbientesDoIndice([
      (nome: 'Frente', itens: <String>[]),
      (nome: 'Cozinha', itens: <String>[]),
    ], zamb);
    expect(pares[0]?['nome'], 'FACHADA');
    expect(pares[1]?['nome'], 'COZINHA');
  });

  test('itens casam um a um e o que sobra fica sem par', () {
    final z = <Map>[
      {'numero': '2.1', 'nome': 'TETO'},
      {'numero': '2.2', 'nome': 'PIA'},
    ];
    final pares = casarItensDoIndice(['Cobertura', 'Pia', 'Armário'], z);
    expect(pares[0]?['numero'], '2.1');
    expect(pares[1]?['numero'], '2.2');
    expect(pares[2], isNull);
  });
}
