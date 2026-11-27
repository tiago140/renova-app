import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/entrada_zip.dart';

void main() {
  test('casa ambiente e item da saída com o ZIP da Guess pelo nome (26/11/2026)', () {
    final amb = [
      {'nome': 'FRENTE DO IMOVEL', 'numero': 1},
      {'nome': 'BANHEIRO 1 ESQUERDA', 'numero': 4},
      {'nome': 'BANHEIRO 2 DIREITA', 'numero': 5},
    ];
    String n(Map m) => '${m['nome']}';
    expect(casarPeloNome<Map>('Frente do Imóvel', amb, n), amb[0]);
    expect(casarPeloNome<Map>('Banheiro 1 - Esquerda', amb, n), amb[1]);
    final itens = [
      {'nome': 'PISO RODAPES', 'numero': '3.4'},
      {'nome': 'PAREDES', 'numero': '3.2'},
      {'nome': 'VASO SANITARIO', 'numero': '4.5.1'},
    ];
    expect(casarPeloNome<Map>('Piso / Rodapés', itens, n), itens[0]);
    expect(casarPeloNome<Map>('Vaso Sanitário', itens, n), itens[2]);
    expect(casarPeloNome<Map>('Janela', itens, n), isNull);
  });
}
