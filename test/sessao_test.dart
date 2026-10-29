import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dados/sessao.dart';

void main() {
  test('usuário sem @ vira o e-mail provisório do escritório', () {
    expect(emailDoUsuario(' Reginaldo '), 'reginaldo@pendente.local');
    expect(emailDoUsuario('tiago@renovavistoria.com.br'), 'tiago@renovavistoria.com.br');
  });
}
