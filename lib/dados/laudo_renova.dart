import 'dart:convert';

/// O que identifica um laudo da própria Renova dentro do PDF (Tiago 05/11/2026): os links do laudo
/// (`/painel/l/<token>`, que vão nos QR codes) e o código `REVIST-AAAA-NNNNN` (título do PDF ou nome do
/// arquivo). Com isso o app acha a vistoria original no servidor e baixa todas as fotos em resolução cheia,
/// em vez de ler o texto do PDF (onde as fotos são miniaturas).
class ReferenciaLaudo {
  final List<String> tokens;
  final String codigo;

  const ReferenciaLaudo({this.tokens = const [], this.codigo = ''});

  bool get vazia => tokens.isEmpty && codigo.isEmpty;
}

final _token = RegExp(r'/painel/l/([A-Za-z0-9_-]{16,64})');
final _codigo = RegExp(r'REVIST-\d{4}-\d{3,6}', caseSensitive: false);

/// Lê os links e o código direto dos bytes do PDF (as anotações de link e o título ficam em texto puro
/// no arquivo gerado pelo laudo) e, na falta, do nome do arquivo.
ReferenciaLaudo referenciaLaudoRenova(List<int> pdf, String nomeArquivo) {
  final texto = latin1.decode(pdf, allowInvalid: true);
  final tokens = <String>{for (final m in _token.allMatches(texto)) m.group(1)!}.toList();
  final c = _codigo.firstMatch(texto) ?? _codigo.firstMatch(nomeArquivo);
  return ReferenciaLaudo(tokens: tokens.take(10).toList(), codigo: c?.group(0)?.toUpperCase() ?? '');
}
