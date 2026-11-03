// Gênero e plural das palavras do laudo (Tiago, 02/11/2026: "dois chaves", "duas duchas
// higiênica" e "Laje, novo" não podem sair). Um lugar só, usado pela ficha, pelas peças e
// pelo corretor, para os três concordarem igual.

/// Femininas que não terminam em "a" (a regra da última letra erra nelas).
const _femininas = {
  'chave', 'parede', 'estante', 'base', 'rede', 'ponte', 'haste', 'hélice', 'helice', 'chaminé', 'chamine', 'pá', 'pa',
  'central', 'luz', 'cruz', 'tag', 'árvore', 'arvore', 'torre', 'lente', 'fonte', 'laje', 'tv', 'cor', 'flor', 'superfície',
  'superficie', 'série', 'serie', 'pele', 'neve', 'grade', 'tomada', 'mesa', 'vez', 'foz', 'voz', 'nuvem', 'garagem',
  'vagem', 'imagem', 'abertura', 'lareira', 'cerca', 'trave', 'água', 'agua', 'boia', 'bóia', 'estrutura', 'calha',
  'colher', 'corrente', 'mulher', 'tampa', 'gaiola',
};

/// Masculinas que terminam em "a" (sofá, sistema, spa…).
const _masculinas = {
  'sofá', 'sofa', 'sistema', 'problema', 'dia', 'mapa', 'programa', 'clima', 'spa', 'pijama', 'cinema', 'tema', 'drama',
  'esquema', 'telefonema', 'diagrama', 'idioma',
};

/// Primeira palavra (o núcleo do nome), sem acento de caixa.
String _nucleo(String s) {
  final t = s.trim().toLowerCase();
  if (t.isEmpty) return t;
  return t.split(RegExp(r'\s+')).first;
}

/// Feminino? "chave" sim, "porta-toalha" não (composto verbo + nome é masculino),
/// "vedação" sim (-ção/-são), "sifão" não.
bool palavraFeminina(String s) {
  var p = _nucleo(s);
  if (p.isEmpty) return false;
  // Compostos com hífen: "porta-toalha", "guarda-roupa", "para-raios" → masculinos;
  // "luminária-pendente" segue a primeira.
  if (p.contains('-')) {
    final primeira = p.split('-').first;
    // "lava-louças" é a máquina (feminino); os outros compostos verbo + nome são masculinos.
    if (p.startsWith('lava-lou')) return true;
    if (const {'porta', 'guarda', 'para', 'quebra', 'corta', 'limpa', 'lava', 'beija', 'conta'}.contains(primeira)) {
      return false;
    }
    p = primeira;
  }
  if (_femininas.contains(p)) return true;
  if (_masculinas.contains(p)) return false;
  if (p.endsWith('ção') || p.endsWith('são') || p.endsWith('ções') || p.endsWith('sões')) return true;
  if (p.endsWith('ão') || p.endsWith('ões')) return false;
  if (p.endsWith('dade') || p.endsWith('agem')) return true;
  return p.endsWith('a') || p.endsWith('as');
}

/// Não variam no plural: siglas, cores-substantivo e palavras estrangeiras/técnicas.
const _invariaveis = {
  'led', 'tetra', 'inox', 'hdmi', 'usb', 'bivolt', 'fumê', 'fume', 'bege', 'cinza', 'rosa', 'laranja', 'vinho', 'creme',
  'gelo', 'areia', 'grafite', 'tv', 'pvc', 'mdf', 'mdp', 'abs', 'ok', 'hi-wall', 'split', 'blackout', 'rolô', 'rolo',
  'smart', 'wi-fi', 'wifi', 'gourmet', 'standard', 'premium', 'off-white', 'pet', 'a', 'v',
};

/// Estrangeiras que fazem o plural só com "s" (skimmers, sprinklers, freezers).
const _soS = {
  'skimmer', 'sprinkler', 'freezer', 'cooler', 'boiler', 'timer', 'dimmer', 'router', 'roteador', 'puff', 'cooktop',
  'spot', 'plafon', 'tag', 'kit', 'deck', 'box', 'display', 'mouse', 'notebook', 'tablet', 'rack', 'closet', 'split',
};

const _preposicoes = {'de', 'do', 'da', 'dos', 'das', 'com', 'sem', 'em', 'para', 'tipo', 'no', 'na', 'a', 'e', 'ou', '(', 'até'};

/// Plural de uma palavra só ("papel" → "papéis", "sifão" → "sifões", "skimmer" → "skimmers").
String pluralPalavra(String p) {
  if (p.isEmpty) return p;
  final l = p.toLowerCase();
  if (_invariaveis.contains(l) || RegExp(r'^[A-Z0-9]{2,}$').hasMatch(p) || RegExp(r'\d').hasMatch(p)) return p;
  if (_soS.contains(l)) return l.endsWith('x') ? p : '${p}s';
  if (l.endsWith('s') || l.endsWith('x')) return p;
  if (l == 'mão') return '${p}s';
  if (l.endsWith('ão')) return '${p.substring(0, p.length - 2)}ões';
  if (l.endsWith('m')) return '${p.substring(0, p.length - 1)}ns';
  if (l.endsWith('el')) return '${p.substring(0, p.length - 2)}éis';
  if (l.endsWith('ol')) return '${p.substring(0, p.length - 2)}óis';
  if (l.endsWith('al') || l.endsWith('ul')) return '${p.substring(0, p.length - 1)}is';
  // Paroxítona com acento faz -eis ("retrátil" → "retráteis", "portátil" → "portáteis");
  // oxítona faz -is ("funil" → "funis").
  if (l.endsWith('il') && RegExp('[áéíóúâêô]').hasMatch(l.substring(0, l.length - 2))) return '${p.substring(0, p.length - 2)}eis';
  if (l.endsWith('il')) return '${p.substring(0, p.length - 1)}s';
  if (l.endsWith('r') || l.endsWith('z')) return '${p}es';
  return '${p}s';
}

/// Plural do nome com os adjetivos que vêm logo depois ("ducha higiênica" → "duchas
/// higiênicas", "spot de embutir" → "spots de embutir", "porta-papel" → "porta-papéis").
String pluralNome(String s) {
  final palavras = s.trim().split(RegExp(r'\s+'));
  if (palavras.isEmpty || palavras.first.isEmpty) return s;
  if (palavras.first.toLowerCase() == 'ar-condicionado') {
    return ['ares-condicionados', ...palavras.skip(1)].join(' ');
  }
  String nucleo(String w) {
    if (!w.contains('-')) return pluralPalavra(w);
    final partes = w.split('-');
    // verbo + nome ("porta-toalha", "guarda-roupa"): só o nome vai ao plural.
    if (const {'porta', 'guarda', 'para', 'quebra', 'corta', 'limpa', 'lava'}.contains(partes.first.toLowerCase())) {
      return [...partes.sublist(0, partes.length - 1), pluralPalavra(partes.last)].join('-');
    }
    // "ar-condicionado", "piso-teto": o primeiro vai ao plural.
    return [pluralPalavra(partes.first), ...partes.skip(1)].join('-');
  }

  final saida = <String>[nucleo(palavras.first)];
  var adjetivos = true;
  final resto = palavras.skip(1).toList();
  for (var i = 0; i < resto.length; i++) {
    final w = resto[i];
    final l = w.toLowerCase();
    if (_preposicoes.contains(l) || w.startsWith('(')) adjetivos = false;
    // Particípio no fim concorda com o núcleo mesmo depois de "de": "caixas de som embutidas".
    final participioFinal = i == resto.length - 1 && RegExp(r'(ad|id)[oa]$').hasMatch(l) && !adjetivos;
    saida.add(adjetivos || participioFinal ? pluralPalavra(w) : w);
  }
  return saida.join(' ');
}
