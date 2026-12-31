// Fala livre (protótipo, 31/12/2026): o vistoriador fala o ambiente inteiro de uma vez e o texto é separado pelos
// nomes dos itens. Sem internet e sem IA: nada é inventado, só recortado; o que não tem item volta como sobra.
// shortcut: separa por nome de item citado; se o teste em campo errar muito, a separação passa para a Nova.

/// Texto de cada item (índice em [itens]) e o que veio antes do primeiro item citado.
({Map<int, String> porItem, String sobra}) distribuirFala(String fala, List<String> itens) {
  final plano = _semAcento(fala);
  final achados = <({int ini, int fim, int item})>[];
  // Nome mais comprido primeiro: "porta de entrada" ganha de "porta".
  final ordem = [for (var i = 0; i < itens.length; i++) i]..sort((a, b) => itens[b].length - itens[a].length);
  for (final i in ordem) {
    final palavras = _semAcento(itens[i]).split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (palavras.isEmpty) continue;
    final nome = palavras.map((p) => '${RegExp.escape(p)}(?:es|s)?').join(r'\s+');
    for (final m in RegExp('(?<![a-z0-9])$nome(?![a-z0-9])').allMatches(plano)) {
      if (achados.any((a) => m.start < a.fim && m.end > a.ini)) continue;
      if (_dentroDeOutro(plano.substring(0, m.start))) continue;
      achados.add((ini: _comArtigo(plano, m.start), fim: m.end, item: i));
    }
  }
  achados.sort((a, b) => a.ini - b.ini);
  final porItem = <int, String>{};
  for (var n = 0; n < achados.length; n++) {
    final ate = n + 1 < achados.length ? achados[n + 1].ini : fala.length;
    final trecho = _frase(fala.substring(achados[n].ini, ate));
    final ja = porItem[achados[n].item];
    porItem[achados[n].item] = ja == null ? trecho : '$ja $trecho';
  }
  return (porItem: porItem, sobra: _frase(fala.substring(0, achados.isEmpty ? fala.length : achados.first.ini)));
}

/// "tomada da parede": a parede ali é parte da frase da tomada, não começa outro item. "Na parede, …" no começo
/// de uma frase começa.
bool _dentroDeOutro(String antes) {
  if (RegExp(r'(?:^|\s)(?:de|da|do|das|dos|com)\s+$').hasMatch(antes)) return true;
  final em = RegExp(r'(?:^|\s)(?:na|no|nas|nos)\s+$').firstMatch(antes);
  return em != null && !RegExp(r'(?:^|[.,;!?]|(?:^|\s)e)\s*$').hasMatch(antes.substring(0, em.start));
}

/// O "a", "o", "na"… antes do nome vai junto com o item dele.
int _comArtigo(String plano, int ini) {
  final m = RegExp(r'(?<![a-z0-9])(?:e\s+)?(?:a|o|as|os|na|no|nas|nos)\s+$').firstMatch(plano.substring(0, ini));
  return m?.start ?? ini;
}

String _frase(String t) {
  var s = t.trim().replaceFirst(RegExp(r'^(?:[.,;]\s*|e\s+)+', caseSensitive: false), '');
  s = s.replaceFirst(RegExp(r'[\s,;]+(?:e)?$'), '').trim();
  if (s.isEmpty) return '';
  s = s[0].toUpperCase() + s.substring(1);
  return RegExp(r'[.!?]$').hasMatch(s) ? s : '$s.';
}

/// Minúsculas e sem acento, com o MESMO número de caracteres (as posições valem no texto original).
String _semAcento(String t) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç', para = 'aaaaaeeeeiiiiooooouuuuc';
  return [
    for (final c in t.split(''))
      () {
        final m = c.toLowerCase();
        final i = de.indexOf(m);
        return i >= 0 ? para[i] : (m.length == 1 ? m : c);
      }()
  ].join();
}
