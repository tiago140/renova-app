/// Dicionário de marcas por categoria (docs/DICIONARIO_MARCAS.json, versão enxuta
/// em `assets/marcas.json`). Serve só para SUGERIR a marca ao digitar: o
/// vistoriador confirma. Regra do dicionário: nunca presumir marca pelo tipo
/// do aparelho; só escrever a que está visível na etiqueta ou no produto.
library;

import 'dart:convert';

const caminhoMarcas = 'assets/marcas.json';

class MarcaDicionario {
  final String nome;
  final List<String> categorias;
  final List<String> aliases;

  /// Nome comum: só vale com etiqueta ou texto visível.
  final bool soComEvidencia;

  const MarcaDicionario(this.nome, this.categorias, this.aliases, this.soComEvidencia);
}

/// Categorias do dicionário que cada ficha usa na sugestão de marca.
const categoriasDaFicha = <String, List<String>>{
  'eletrodomestico': ['Eletrodomésticos e linha branca', 'Eletroportáteis e cozinha', 'Ar-condicionado e ventilação'],
  'equipamento': ['Eletrodomésticos e linha branca', 'Ar-condicionado e ventilação', 'Elétrica e iluminação técnica'],
  'ar_condicionado': ['Ar-condicionado e ventilação'],
  'chuveiro': ['Chuveiros e aquecedores'],
  'aquecedor': ['Chuveiros e aquecedores'],
  'luminaria': ['Iluminação e lâmpadas', 'Elétrica e iluminação técnica'],
  'pia_gabinete': ['Louças e cubas', 'Torneiras e metais sanitários', 'Móveis e planejados'],
  'vaso': ['Louças e cubas'],
  'tanque': ['Louças e cubas', 'Torneiras e metais sanitários'],
  'acessorios_banheiro': ['Torneiras e metais sanitários', 'Louças e cubas'],
  'box': ['Portas, janelas e vidros'],
  'porta': ['Fechaduras e ferragens', 'Portas, janelas e vidros'],
  'portao': ['Fechaduras e ferragens', 'Portas, janelas e vidros'],
  'janela': ['Portas, janelas e vidros'],
  'planejado': ['Móveis e planejados'],
  'moveis': ['Móveis e planejados', 'Colchões e estofados'],
  'utensilios': ['Utensílios e louças de mesa', 'Eletroportáteis e cozinha'],
  'enxoval': ['Cama, mesa e banho'],
  'cortina_persiana': ['Cortinas e persianas'],
  'seguranca': ['Segurança e comunicação'],
  'piso': ['Pisos e revestimentos'],
  'teto': ['Tintas e vernizes'],
  'piscina': ['Piscinas e banheiras', 'Tubos e conexões'],
  'banheira': ['Piscinas e banheiras', 'Louças e cubas'],
  'caixa_dagua': ['Tubos e conexões'],
  'lareira': ['Chuveiros e aquecedores'],
  'parede': ['Tintas e vernizes'],
};

/// Categorias de marca para o item com este nome: o ventilador não puxa marca
/// de geladeira, a TV puxa as de TV e eletrônicos. Sem nome reconhecido, as da ficha.
List<String>? categoriasDoItem(String fichaId, String nomeItem) {
  final base = categoriasDaFicha[fichaId];
  if (fichaId != 'eletrodomestico' && fichaId != 'equipamento') return base;
  final n = _norm(nomeItem);
  bool tem(List<String> ps) => ps.any((p) => RegExp('(^|[^a-z0-9])${RegExp.escape(p)}').hasMatch(n));
  if (tem(['ventilador', 'climatizador', 'umidificador', 'exaustor'])) return ['Ar-condicionado e ventilação'];
  if (tem(['televisao', 'tv', 'monitor', 'projetor', 'soundbar', 'caixa de som', 'aparelho de som'])) {
    return ['TVs e eletrônicos'];
  }
  if (tem(['ar condicionado', 'ar-condicionado', 'split'])) return ['Ar-condicionado e ventilação'];
  if (tem(['geladeira', 'refrigerador', 'freezer', 'frigobar', 'fogao', 'cooktop', 'forno', 'micro-ondas', 'microondas',
      'lava', 'maquina de lavar', 'secadora', 'lava-loucas', 'coifa', 'depurador', 'adega', 'bebedouro'])) {
    return ['Eletrodomésticos e linha branca'];
  }
  if (tem(['liquidificador', 'batedeira', 'air fryer', 'airfryer', 'fritadeira', 'cafeteira', 'sanduicheira', 'mixer',
      'ferro de passar', 'aspirador', 'processador', 'espremedor', 'chaleira eletrica', 'torradeira', 'grill', 'panela eletrica',
      'panela de pressao eletrica', 'multicooker', 'secador', 'umidificador de ar'])) {
    return ['Eletroportáteis e cozinha'];
  }
  if (tem(['roteador', 'impressora', 'computador'])) return ['TVs e eletrônicos'];
  if (tem(['interfone', 'motor de portao', 'motor do portao'])) return ['Segurança e comunicação'];
  return base;
}

/// Marcas mais comuns por categoria: aparecem primeiro quando ainda não se digitou nada
/// (senão a lista começa pela ordem alfabética, "AOC, ASUS, Acer…").
const destaquesPorCategoria = <String, List<String>>{
  'Eletrodomésticos e linha branca': [
    'Brastemp', 'Consul', 'Electrolux', 'Continental', 'Esmaltec', 'Midea', 'Samsung', 'LG',
    'Panasonic', 'Philco', 'Britânia', 'Fischer', 'Atlas', 'Dako', 'Mueller', 'Cadence', 'Mondial',
  ],
  'Eletroportáteis e cozinha': [
    'Britânia', 'Mondial', 'Philco', 'Oster', 'Arno', 'Cadence', 'Philips Walita', 'Black+Decker', 'Electrolux',
    'Tramontina', 'Suggar', 'Mallory', 'Wap', 'Midea',
  ],
  'Utensílios e louças de mesa': [
    'Tramontina', 'Tefal', 'Rochedo', 'Panelux', 'Brinox', 'Euro Home', 'Mimo Style', 'Oxford', 'Schmidt', 'Pyrex', 'Marinex',
  ],
  'Cama, mesa e banho': ['Buddemeyer', 'Karsten', 'Santista', 'Teka', 'Altenburg', 'Trussardi', 'Döhler', 'Artex'],
  'Colchões e estofados': ['Ortobom', 'Castor', 'Herval', 'Probel', 'Simmons', 'Anjos', 'Americanflex'],
  'Cortinas e persianas': ['Hunter Douglas', 'Luxaflex', 'Sunflex', 'Bandalux', 'Somfy'],
  'Ar-condicionado e ventilação': [
    'Midea', 'Samsung', 'LG', 'Gree', 'Elgin', 'Daikin', 'Springer', 'Consul', 'Electrolux',
    'Carrier', 'Philco', 'Fujitsu', 'Hisense', 'TCL',
  ],
  // Tiago, 02/11/2026: as mais vistas em vistoria primeiro; o resto em "Mais marcas".
  'Chuveiros e aquecedores': [
    'Lorenzetti', 'Hydra', 'Fame', 'Zagonel', 'Corona', 'Cardal', 'Enerbras', 'Sintex', 'Deca', 'Docol', 'Fabrimar',
  ],
  'Louças e cubas': [
    'Deca', 'Celite', 'Incepa', 'Roca', 'Icasa', 'Docol', 'Fabrimar', 'Logasa', 'Tramontina', 'Franke', 'Eternit', 'Fiori',
  ],
  'Torneiras e metais sanitários': [
    'Deca', 'Docol', 'Lorenzetti', 'Fabrimar', 'Meber', 'Hydra', 'Tramontina', 'Perflex', 'Celite', 'Roca', 'Blukit', 'Astra',
  ],
  'Fechaduras e ferragens': ['Papaiz', 'Pado', 'Stam', 'La Fonte', 'Soprano', 'Yale', 'Arouca', 'Udinese', 'Haga', 'Assa Abloy'],
  'Tintas e vernizes': [
    'Suvinil', 'Coral', 'Sherwin-Williams', 'Lukscolor', 'Eucatex', 'Renner', 'Iquine', 'Montana', 'Sayerlack', 'Sparlack',
  ],
  'Pisos e revestimentos': [
    'Portobello', 'Eliane', 'Cecrisa', 'Biancogres', 'Portinari', 'Incepa', 'Deca', 'Durafloor', 'Eucafloor', 'Tarkett',
    'Ceusa', 'Delta', 'Embramaco', 'Elizabeth',
  ],
  'Iluminação e lâmpadas': [
    'Philips', 'Osram', 'LEDVANCE', 'Avant', 'Taschibra', 'Ourolux', 'Elgin', 'Brilia', 'Blumenau', 'Stella', 'Kian', 'Sylvania',
  ],
  'Portas, janelas e vidros': [
    'Blindex', 'Cebrace', 'Saint-Gobain', 'Guardian', 'Vivix', 'Pormade', 'Eucadoor', 'Alcoa', 'Hydro', 'Weiku',
  ],
  'Móveis e planejados': [
    'Todeschini', 'Florense', 'Dell Anno', 'Italínea', 'Kappesberg', 'Itatiaia', 'Cozimax', 'Madesa', 'Bartira', 'Politorno', 'Tok&Stok',
    'Etna', 'SCA',
  ],
  'Elétrica e iluminação técnica': [
    'Tramontina', 'Pial Legrand', 'Legrand', 'Schneider Electric', 'Margirius', 'Fame', 'Alumbra', 'Steck', 'Siemens', 'WEG',
    'Soprano', 'Ilumi',
  ],
  'TVs e eletrônicos': ['Samsung', 'LG', 'TCL', 'Philco', 'Sony', 'Philips', 'AOC', 'Semp', 'Hisense', 'Multilaser', 'Britânia'],
  'Segurança e comunicação': ['Intelbras', 'HDL', 'Amelco', 'Hikvision', 'Ipec', 'PPA', 'Garen', 'Nice', 'Rossi', 'Peccinin'],
  'Tubos e conexões': ['Tigre', 'Amanco Wavin', 'Fortlev', 'Acqualimp', 'Bakof', 'Krona', 'Astra', 'Blukit', 'Plastilit', 'Herc', 'Perflex'],
  'Piscinas e banheiras': ['Jacuzzi', 'Sodramar', 'Dancor', 'Nautilus', 'Hayward', 'Pentair', 'Ouro Fino', 'Albacete', 'Igui', 'Fibratec'],
};

/// Destaques próprios da ficha, quando a categoria é dividida (chuveiro × aquecedor).
const destaquesDaFicha = <String, List<String>>{
  'aquecedor': ['Rinnai', 'Komeco', 'Lorenzetti', 'Bosch', 'Rheem', 'Orbis', 'Heliotek', 'Soletrol', 'Cumulus'],
};

class Marcas {
  /// Carregada na abertura do app; nula nos testes (sem sugestão).
  static Marcas? instancia;

  final List<MarcaDicionario> marcas;

  const Marcas(this.marcas);

  factory Marcas.deJson(String texto) {
    final j = jsonDecode(texto) as Map<String, dynamic>;
    return Marcas([
      for (final m in (j['marcas'] as List<dynamic>).cast<Map<String, dynamic>>())
        MarcaDicionario(
          m['n'] as String,
          ((m['c'] as List<dynamic>?) ?? const []).cast<String>(),
          ((m['a'] as List<dynamic>?) ?? const []).cast<String>(),
          (m['e'] as bool?) ?? false,
        ),
    ]);
  }

  /// Marcas das [categorias] cujo nome (ou apelido) começa com [digitado] ou o
  /// contém; sem texto, as primeiras da lista. Marcas de nome comum ficam por último.
  List<String> sugerir(List<String> categorias, String digitado, {int limite = 8, List<String> destaques = const []}) {
    final q = _norm(digitado);
    final achadas = <(int, MarcaDicionario)>[];
    final destaque = <String, int>{};
    if (q.isEmpty) {
      for (var i = 0; i < destaques.length; i++) {
        destaque.putIfAbsent(destaques[i], () => -500 + i);
      }
      // A categoria que vem primeiro na ficha manda: utensílios antes de eletroportáteis.
      for (var ci = 0; ci < categorias.length; ci++) {
        final l = destaquesPorCategoria[categorias[ci]] ?? const <String>[];
        for (var i = 0; i < l.length; i++) {
          destaque.putIfAbsent(l[i], () => ci * 100 + i);
        }
      }
    }
    for (final m in marcas) {
      if (!m.categorias.any(categorias.contains)) continue;
      final d = destaque[m.nome];
      if (d != null) {
        achadas.add((d - 1000, m));
        continue;
      }
      var peso = 2;
      if (q.isNotEmpty) {
        final nomes = [m.nome, ...m.aliases].map(_norm);
        if (nomes.any((n) => n.startsWith(q))) {
          peso = 0;
        } else if (nomes.any((n) => n.contains(q))) {
          peso = 1;
        } else {
          continue;
        }
      }
      achadas.add((peso * 2 + (m.soComEvidencia ? 1 : 0), m));
    }
    achadas.sort((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.nome.compareTo(b.$2.nome);
    });
    return [for (final a in achadas.take(limite)) a.$2.nome];
  }

  /// Marca do dicionário que bate exatamente com o texto (nome ou apelido).
  MarcaDicionario? reconhecer(String texto) {
    final q = _norm(texto);
    if (q.isEmpty) return null;
    for (final m in marcas) {
      if ([m.nome, ...m.aliases].any((n) => _norm(n) == q)) return m;
    }
    return null;
  }
}

String _norm(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final r in s.toLowerCase().trim().runes) {
    final ch = String.fromCharCode(r);
    final i = de.indexOf(ch);
    b.write(i >= 0 ? para[i] : ch);
  }
  return b.toString();
}
