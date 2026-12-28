import 'dart:convert';

import 'package:http/http.dart' as http;

import '../dominio/sessao_motivo.dart';

/// O pacote de login apaga a sessão salva em qualquer resposta que não entende na renovação do token. Este
/// cliente transforma em "sem rede" tudo o que não for recusa definitiva: aí ele guarda a sessão e tenta depois.
class ClienteSessao extends http.BaseClient {
  ClienteSessao([http.Client? cliente]) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final r = await _cliente.send(request);
    final renovacao = request.url.path.endsWith('/auth/v1/token') &&
        request.url.queryParameters['grant_type'] == 'refresh_token';
    if (!renovacao || r.statusCode >= 500) return r;
    final bytes = await r.stream.toBytes();
    final corpo = utf8.decode(bytes, allowMalformed: true);
    final boa = r.statusCode < 300 && corpo.trimLeft().startsWith('{');
    if (!boa && !recusaDefinitiva(r.statusCode, corpo)) {
      throw http.ClientException('Renovação do acesso sem resposta válida (${r.statusCode}).', request.url);
    }
    return http.StreamedResponse(Stream.value(bytes), r.statusCode,
        contentLength: bytes.length, request: r.request, headers: r.headers, reasonPhrase: r.reasonPhrase);
  }

  @override
  void close() => _cliente.close();
}
