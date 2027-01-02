// Fala livre (protótipo, 31/12/2026): o vistoriador fala o ambiente inteiro de uma vez e o texto é separado pelos
// nomes dos itens. Sem internet e sem IA: nada é inventado, só recortado; o que não tem item volta como sobra.
// shortcut: separa por nome de item citado; se o teste em campo errar muito, a separação passa para a Nova.

/// Estrutura do Tiago (02/01/2027): peça pequena fica no texto do item a que pertence.
const _partes = <String, (String, List<String>)>{
  'teto': ('Teto', ['plafon', 'lustre', 'luminaria', 'lampada', 'plafonier', 'spot', 'pendente', 'ventilador', 'claraboia', 'forro', 'sanca', 'moldura']),
  'parede': ('Paredes', ['registro', 'tomada', 'interruptor', 'quadro de luz', 'quadro de disjuntor', 'arandela', 'quadro de energia', 'interfone', 'campainha', 'azulejo', 'revestimento', 'suporte']),
  'porta': ('Porta', ['trinco', 'olho magico', 'chave', 'fechadura', 'macaneta', 'batente', 'dobradica', 'guarnicao']),
  'janela': ('Janela', ['persiana', 'cortina', 'trinco', 'vidro', 'trilho', 'veneziana', 'tela', 'varao']),
  'piso': ('Piso', ['ralo', 'soleira', 'rodape']),
};

/// Móveis, louças e aparelhos têm item próprio: se o ambiente não tiver, é criado como subitem de Paredes ou Piso,
/// como a equipe já monta (contagem no banco em 02/01/2027).
const _proprios = <(String, List<String>, String)>[
  ('Armário planejado', ['armario planejado', 'movel planejado', 'planejado'], 'parede'),
  ('Armário embutido', ['armario embutido'], 'parede'),
  ('Armário aéreo', ['armario aereo'], 'parede'),
  ('Armário inferior', ['armario inferior'], 'parede'),
  ('Armário', ['armario'], 'parede'),
  ('Guarda-roupa', ['guarda-roupa', 'guarda roupa'], 'parede'),
  ('Pia e gabinete', ['pia gabinete', 'pia', 'gabinete'], 'parede'),
  ('Tanque', ['tanque'], 'parede'),
  ('Chuveiro', ['chuveiro'], 'parede'),
  ('Ducha higiênica', ['ducha higienica', 'ducha'], 'parede'),
  ('Painel de TV', ['painel de tv', 'painel tv'], 'parede'),
  ('Ar-condicionado', ['ar condicionado', 'ar-condicionado'], 'parede'),
  ('Coifa', ['coifa', 'exaustor', 'depurador'], 'parede'),
  ('Cooktop', ['cooktop'], 'parede'),
  ('Forno', ['forno'], 'parede'),
  ('Fogão', ['fogao', 'fogoes'], 'parede'),
  ('Micro-ondas', ['micro-ondas', 'microondas'], 'parede'),
  ('Bancada', ['bancada'], 'parede'),
  ('Churrasqueira', ['churrasqueira'], 'parede'),
  ('Espelheira', ['espelheira'], 'parede'),
  ('Espelho', ['espelho'], 'parede'),
  ('Aquecedor', ['aquecedor'], 'parede'),
  ('Cabeceira', ['cabeceira'], 'parede'),
  ('Vaso sanitário', ['vaso sanitario', 'bacia sanitaria', 'vaso', 'privada'], 'piso'),
  ('Bidê', ['bide'], 'piso'),
  ('Box', ['box'], 'piso'),
  ('Banheira', ['banheira'], 'piso'),
  ('Mesa', ['mesa'], 'piso'),
  ('Cadeira', ['cadeira'], 'piso'),
  ('Cama', ['cama'], 'piso'),
  ('Sofá', ['sofa'], 'piso'),
  ('Geladeira', ['geladeira', 'refrigerador'], 'piso'),
  ('Máquina de lavar', ['maquina de lavar', 'lavadora'], 'piso'),
  ('Gaveteiro', ['gaveteiro'], 'piso'),
];

RegExp _palavra(String nome) {
  final p = nome.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).map((p) => '${RegExp.escape(p)}(?:es|s)?').join(r'\s+');
  return RegExp('(?<![a-z0-9])$p(?![a-z0-9])');
}

/// 'teto', 'parede'… pelo começo do nome do item ("Paredes", "Porta de entrada"); nulo = outro item.
String? _categoria(String nome) {
  final n = _semAcento(nome);
  for (final c in _partes.keys) {
    if (RegExp('^${c}s?(?![a-z0-9])').hasMatch(n)) return c;
  }
  return null;
}

/// Texto de cada item e o que veio antes do primeiro citado. Índice a partir de `itens.length` é item que o
/// ambiente ainda não tem: o nome está em `novos`.
({Map<int, String> porItem, String sobra, List<String> novos}) distribuirFala(String fala, List<String> itens) {
  final plano = _semAcento(fala);
  final nomes = [...itens];
  final achados = <({int ini, int fim, int item})>[];
  int indiceDe(String nome) {
    final i = nomes.indexOf(nome);
    if (i >= 0) return i;
    nomes.add(nome);
    return nomes.length - 1;
  }

  void procurar(String termo, int Function() item) {
    for (final m in _palavra(termo).allMatches(plano)) {
      if (achados.any((a) => m.start < a.fim && m.end > a.ini)) continue;
      if (_dentroDeOutro(plano.substring(0, m.start), plano.substring(m.end))) continue;
      achados.add((ini: _comArtigo(plano, m.start), fim: m.end, item: item()));
    }
  }

  // Nome mais comprido primeiro: "porta de entrada" ganha de "porta".
  final ordem = [for (var i = 0; i < itens.length; i++) i]..sort((a, b) => itens[b].length - itens[a].length);
  for (final i in ordem) {
    if (itens[i].trim().isNotEmpty) procurar(_semAcento(itens[i]), () => i);
  }
  for (final (nome, termos, _) in _proprios) {
    // "Gabinete" ou "Armários" que já existem no ambiente recebem o texto.
    final ja = itens.indexWhere((x) => termos.any((t) => _palavra(t).hasMatch(_semAcento(x))));
    for (final t in termos) {
      procurar(t, () => ja >= 0 ? ja : indiceDe(nome));
    }
  }
  // Peças, na ordem em que foram faladas.
  final pecas = <({int ini, int fim, List<String> donos})>[];
  for (final t in {for (final c in _partes.values) ...c.$2}) {
    final donos = [for (final c in _partes.entries) if (c.value.$2.contains(t)) c.key];
    for (final m in _palavra(t).allMatches(plano)) {
      pecas.add((ini: m.start, fim: m.end, donos: donos));
    }
  }
  pecas.sort((a, b) => a.ini - b.ini);
  for (final p in pecas) {
    if (achados.any((a) => p.ini < a.fim && p.fim > a.ini) || _dentroDeOutro(plano.substring(0, p.ini))) continue;
    final ini = _comArtigo(plano, p.ini);
    final antes = achados.where((a) => a.ini <= ini).fold<({int ini, int fim, int item})?>(
        null, (m, a) => m == null || a.ini > m.ini ? a : m);
    if (antes != null) {
      final cat = _categoria(nomes[antes.item]);
      if (p.donos.contains(cat)) continue;
      // Dentro da frase de um móvel ou aparelho, a peça é dele ("o armário tem a dobradiça solta").
      if (cat == null && !_comecaFrase(plano.substring(0, ini))) continue;
    }
    final ja = nomes.indexWhere((n) => _categoria(n) == p.donos.first);
    achados.add((ini: ini, fim: p.fim, item: ja >= 0 ? ja : indiceDe(_partes[p.donos.first]!.$1)));
  }

  achados.sort((a, b) => a.ini - b.ini);
  final porItem = <int, String>{};
  final novos = <String>[];
  final novoIndice = <int, int>{};
  for (var n = 0; n < achados.length; n++) {
    final ate = n + 1 < achados.length ? achados[n + 1].ini : fala.length;
    final trecho = _frase(fala.substring(achados[n].ini, ate));
    var k = achados[n].item;
    if (k >= itens.length) {
      k = novoIndice.putIfAbsent(k, () {
        novos.add(nomes[achados[n].item]);
        return itens.length + novos.length - 1;
      });
    }
    final ja = porItem[k];
    porItem[k] = ja == null ? trecho : '$ja $trecho';
  }
  return (porItem: porItem, sobra: _frase(fala.substring(0, achados.isEmpty ? fala.length : achados.first.ini)), novos: novos);
}

/// Item criado pela fala: em qual item de [nomes] ele entra como subitem (nulo = item solto).
int? paiDoNovo(String nome, List<String> nomes) {
  final pai = _proprios.where((p) => p.$1 == nome).firstOrNull?.$3 ?? _proprios.where((p) => p.$2.any((t) => _palavra(t).hasMatch(_semAcento(nome)))).firstOrNull?.$3;
  if (pai == null) return null;
  final i = nomes.indexWhere((n) => _categoria(n) == pai);
  return i < 0 ? null : i;
}

bool _comecaFrase(String antes) => RegExp(r'(?:^|[.,;!?]|(?:^|\s)e)\s*$').hasMatch(antes);

/// "tomada da parede": a parede ali é parte da frase da tomada, não começa outro item. "Na parede, …" no começo
/// de uma frase começa.
bool _dentroDeOutro(String antes, [String depois = '']) {
  if (RegExp(r'(?:^|\s)(?:de|da|do|das|dos|com)(?:\s+(?:o|a|os|as|um|uma|\d+|dois|duas|tres|quatro|cinco|seis|sete|oito|nove|dez))?\s+$').hasMatch(antes)) return true;
  final em = RegExp(r'(?:^|\s)(?:na|no|nas|nos)\s+$').firstMatch(antes);
  // Ditado sem pontuação: "na janela a persiana…" abre a frase da janela.
  return em != null && !_comecaFrase(antes.substring(0, em.start)) && !RegExp(r'^\s+(?:a|o|as|os|um|uma)\s').hasMatch(depois);
}

/// O "a", "o", "na"… antes do nome vai junto com o item dele.
int _comArtigo(String plano, int ini) {
  final m = RegExp(r'(?<![a-z0-9])(?:e\s+)?(?:(?:tem|a|o|as|os|um|uma|na|no|nas|nos|\d+|dois|duas|tres|quatro|cinco|seis|sete|oito|nove|dez|onze|doze)\s+)+$').firstMatch(plano.substring(0, ini));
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
