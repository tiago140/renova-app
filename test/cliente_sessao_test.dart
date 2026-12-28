import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:renova_vistoria/dados/cliente_sessao.dart';

void main() {
  final renovar = Uri.parse('https://x.supabase.co/auth/v1/token?grant_type=refresh_token');
  Future<http.Response> com(int status, String corpo, [Uri? uri]) =>
      ClienteSessao(MockClient((_) async => http.Response(corpo, status))).post(uri ?? renovar);

  test('renovação: só a recusa definitiva chega ao pacote de login; o resto é falta de rede', () async {
    for (final (s, c) in [(429, '{"code":"over_request_rate_limit"}'), (403, '<html>portal</html>'), (400, ''), (200, '<html>portal</html>')]) {
      await expectLater(com(s, c), throwsA(isA<http.ClientException>()), reason: '$s $c');
    }
    expect((await com(400, '{"code":"refresh_token_not_found"}')).statusCode, 400);
    expect((await com(400, '{"error":"invalid_grant","error_description":"Invalid Refresh Token"}')).statusCode, 400);
    expect((await com(200, '{"access_token":"a"}')).body, '{"access_token":"a"}');
    expect((await com(503, '')).statusCode, 503);
  });

  test('os outros pedidos passam como vieram', () async {
    final senha = Uri.parse('https://x.supabase.co/auth/v1/token?grant_type=password');
    expect((await com(400, '', senha)).statusCode, 400);
  });
}
