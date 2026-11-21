import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/versao_ia.dart';

void main() {
  test('versão da IA fica ao lado da foto no servidor', () {
    expect(versaoIaNoServidor('v1/abc.jpg'), 'v1/abc.ia.jpg');
    expect(versaoIaNoServidor('v1/equipe-2/abc.jpg'), 'v1/equipe-2/abc.ia.jpg');
  });
  test('mesmo tamanho do nível 3 da NOVA', () {
    expect(ladoVersaoIa, 1024);
  });
}
