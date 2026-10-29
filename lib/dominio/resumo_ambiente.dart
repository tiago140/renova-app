import 'modelos.dart';

/// Começo do texto numa linha só (espaços juntados), cortado na palavra.
String trechoDoTexto(String texto, {int max = 60}) {
  final t = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length <= max) return t;
  final corte = t.lastIndexOf(' ', max);
  return '${t.substring(0, corte > max ~/ 2 ? corte : max).replaceFirst(RegExp(r'[\s,;:.]+$'), '')}…';
}

/// Linha de cada item no resumo do ambiente (pé da tela do item).
/// [pendente] = falta fazer (destacado na tela).
({String texto, bool pendente}) resumoDoItem(Item item, {required bool saida, String? texto}) {
  final t = trechoDoTexto(texto ?? item.descricao);
  if (!saida) return t.isEmpty ? (texto: 'sem texto', pendente: true) : (texto: t, pendente: false);
  return switch (item.situacao) {
    'igual' => (texto: 'Sem alteração', pendente: false),
    'aprovado' => (texto: 'Aprovado', pendente: false),
    'reprovado' => (texto: t.isEmpty ? 'Reprovado: descreva' : 'Reprovado: $t', pendente: t.isEmpty),
    'alterado' || 'novo' =>
      (texto: t.isEmpty ? 'Com alteração: descreva' : 'Com alteração: $t', pendente: t.isEmpty),
    _ => (texto: 'a verificar', pendente: true),
  };
}
