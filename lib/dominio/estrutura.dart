// Saída: dano estrutural (trinca de estrutura, infiltração, umidade, telhado,
// laje, vazamento embutido, recalque…) não é cobrado do locatário — o reparo
// fica a cargo do LOCADOR (Lei 8.245/91, art. 22). O app sugere a
// classificação "Estrutura · locador" pelo texto; o vistoriador confirma ou troca.

/// Sinais que sozinhos já apontam problema da construção.
const _sinaisFortes = <String>[
  r'infiltra[cç](ão|ões|ao|oes)',
  r'umidade',
  r'goteiras?',
  r'vazamentos?\s+(embutid[oa]s?|intern[oa]s?|n[oa]s?\s+(parede|teto|forro|laje|tubula[cç][aã]o|alvenaria)|hidr[aá]ulic[oa]s?)',
  r'recalques?',
  r'estrutura(l|is)',
  r'desplacamentos?',
  r'ferragens?\s+expostas?',
  r'salitre',
  r'eflorescências?',
  r'telhas?\s+(quebrad|desloc|solt|trincad|rachad)[a-zà-ú]*',
  r'telhad[oa]s?\s+(danificad|quebrad|com\s+(goteira|infiltra|vazamento|falha))[a-zà-ú]*',
  r'lajes?\s+(trincad|rachad|com\s+(trinca|rachadura|fissura|infiltra|goteira|umidade))[a-zà-ú]*',
  // piso oco / solto (Tiago, 26/11/2026): defeito de assentamento, da construção.
  r'(pisos?|porcelanatos?|cer[aâ]micas?|lajotas?|revestimentos?|azulejos?)\s+(oc[oa]s?|solt[oa]s?|descolad[oa]s?|estufad[oa]s?|levantad[oa]s?)',
  r'som\s+(cavo|oco)',
  r'oc[oa]s?\s+ao\s+(toque|bater|pisar)',
];

/// Defeitos que só contam como estrutura em parede, teto, piso, laje… (uma
/// porta rachada ou um vidro trincado continuam sendo do locatário).
const _sinaisDeParede = <String>[
  r'trincas?',
  r'rachaduras?',
  r'fissuras?',
  r'mofo',
  r'bolor',
];

final _lugarDeEstrutura = RegExp(
    r'(parede|teto|forro|laje|piso|contrapiso|alvenaria|muro|fachada|reboco|viga|pilar|telhado|sacada|varanda)',
    caseSensitive: false,
    unicode: true);

/// Negação logo antes ("sem infiltração", "não há umidade", "nenhuma trinca",
/// "sem trincas, infiltração ou umidade") — vale até uma afirmação ("com", "há",
/// "apresenta", "mas"…) ou o fim da frase.
final _negacao = RegExp(
    r'(?<![a-zà-ú])(sem|nenhum[a]?|aus[eê]ncia\s+de|isent[oa]s?\s+de|livre\s+de|não|nao)(?![a-zà-ú])',
    caseSensitive: false,
    unicode: true);
final _afirmacao = RegExp(
    r'(?<![a-zà-ú])(?<!não\s)(?<!nao\s)(com|há|ha|apresenta|apresentando|possui|tem|mas|porém|porem|contudo|entretanto|exceto|apenas|só)(?![a-zà-ú])',
    caseSensitive: false,
    unicode: true);

bool _negado(String frase, int inicio) {
  final antes = frase.substring(0, inicio);
  final neg = _negacao.allMatches(antes).lastOrNull;
  if (neg == null) return false;
  final afirma = _afirmacao.allMatches(antes).lastOrNull;
  return afirma == null || afirma.start < neg.start;
}

bool _cita(String frase, String padrao) => RegExp('(?<![a-zà-ú])($padrao)(?![a-zà-ú])', caseSensitive: false, unicode: true)
    .allMatches(frase)
    .any((m) => !_negado(frase, m.start));

/// O texto da saída aponta problema de estrutura (reparo a cargo do locador)?
/// [item] = nome do item (Paredes, Teto…): trinca/rachadura/mofo só contam
/// quando o item ou a frase é de parede, teto, piso, laje…
bool sugereEstrutura(String texto, {String item = ''}) {
  final itemDeEstrutura = _lugarDeEstrutura.hasMatch(item);
  for (final frase in texto.toLowerCase().split(RegExp(r'[.;!?\n]+'))) {
    if (frase.trim().isEmpty) continue;
    if (_sinaisFortes.any((p) => _cita(frase, p))) return true;
    if ((itemDeEstrutura || _lugarDeEstrutura.hasMatch(frase)) && _sinaisDeParede.any((p) => _cita(frase, p))) {
      return true;
    }
  }
  return false;
}

/// Reparos da saída quando o problema é de estrutura: a cargo do locador.
/// rotulo = chip; texto = o que fica gravado (e sai na sugestão de reparos).
const reparosLocador = <({String rotulo, String texto})>[
  (rotulo: 'Locador: reparar trinca/rachadura', texto: 'A cargo do locador: reparar trinca/rachadura e refazer o acabamento'),
  (rotulo: 'Locador: eliminar infiltração e refazer acabamento', texto: 'A cargo do locador: eliminar a infiltração/umidade e refazer o acabamento'),
  (rotulo: 'Locador: revisar telhado/laje', texto: 'A cargo do locador: revisar o telhado/laje'),
  (rotulo: 'Locador: reparar vazamento embutido', texto: 'A cargo do locador: reparar o vazamento embutido e refazer o acabamento'),
  (rotulo: 'Locador: avaliar com profissional', texto: 'A cargo do locador: avaliar com profissional habilitado'),
  (rotulo: 'Locador: refazer o assentamento do piso', texto: 'A cargo do locador: refazer o assentamento do piso oco/solto'),
];

/// Reparo escrito como responsabilidade do locador (não repete se já diz).
String reparoACargoDoLocador(String reparo) {
  final r = reparo.trim();
  if (r.isEmpty) return 'A cargo do locador: avaliar e reparar';
  if (RegExp(r'locador', caseSensitive: false).hasMatch(r)) return r;
  return 'A cargo do locador: ${r[0].toLowerCase()}${r.substring(1)}';
}

/// O reparo do locador que melhor combina com o texto (nulo = nenhum claro).
String? reparoLocadorPara(String texto) {
  final t = texto.toLowerCase();
  if (RegExp(r'vazamento').hasMatch(t)) return reparosLocador[3].texto;
  if (RegExp(r'infiltra|umidade|mofo|bolor|salitre|eflorescên').hasMatch(t)) return reparosLocador[1].texto;
  if (RegExp(r'telhad|telha|goteira|laje').hasMatch(t)) return reparosLocador[2].texto;
  if (RegExp(r'trinca|rachadura|fissura').hasMatch(t)) return reparosLocador[0].texto;
  if (RegExp(r'\boc[oa]s?\b|som\s+cavo|solt[oa]|descolad|estufad|levantad').hasMatch(t)) return reparosLocador[5].texto;
  if (RegExp(r'recalque|estrutura|ferragem|desplacamento').hasMatch(t)) return reparosLocador[4].texto;
  return null;
}


// ---------------------------------------------------------------- desgaste natural e exceções (Tiago, 26/11/2026)

/// Sinais de desgaste do uso normal (art. 23, III): não é cobrado do locatário.
const _sinaisDesgaste = <String>[
  r'desgastes?\s+(natural|naturais|de\s+uso|normal|normais|pelo\s+uso|pelo\s+tempo|do\s+tempo)',
  r'desgastad[oa]s?\s+pelo\s+(uso|tempo)',
  r'(marcas?|riscos?|sinais?)\s+(leves?\s+)?(de|do)\s+uso(\s+normal)?',
  r'desbotad[oa]s?',
  r'amarelad[oa]s?\s+pelo\s+tempo',
  r'a[cç][aã]o\s+do\s+tempo',
  r'uso\s+normal',
];

/// Causa do locatário: mesmo com infiltração, trinca ou piso solto, o reparo fica com ele (art. 23, V).
const _sinaisCausaLocatario = <String>[
  r'ralos?\s+entupid[oa]s?',
  r'rejuntes?\s+(sem\s+manuten|deteriorad|faltando|com\s+falha|danificad)[a-zà-ú]*',
  r'(falta|aus[eê]ncia)\s+de\s+(limpeza|manuten[cç][aã]o|rejunte|silicone|veda[cç][aã]o)',
  r'calhas?\s+(sujas?|entupid[oa]s?|sem\s+limpeza)',
  r'batid[ao]s?',
  r'impactos?',
  r'mau\s+uso',
  r'(causad|provocad|quebrad|danificad)[oa]s?\s+pel[oa]\s+(uso\s+indevido|locat[aá]ri|inquilin|morador)[a-zà-ú]*',
  r'(furos?|furad[oa]s?)\s+(de|para)\s+(bucha|prego|parafuso|quadro|suporte)',
];

bool _citaAlgum(String texto, List<String> padroes) {
  for (final frase in texto.toLowerCase().split(RegExp(r'[.;!?\n]+'))) {
    if (frase.trim().isEmpty) continue;
    if (padroes.any((p) => _cita(frase, p))) return true;
  }
  return false;
}

/// O texto aponta uma causa do locatário (ralo entupido, batida, mau uso…)?
bool sugereCausaDoLocatario(String texto) => _citaAlgum(texto, _sinaisCausaLocatario);

/// O texto descreve desgaste do uso normal?
bool sugereDesgaste(String texto) => _citaAlgum(texto, _sinaisDesgaste);

/// Classificação que o app sugere pelo texto da saída: "manutencao" (estrutura, a cargo do locador),
/// "desgaste" (não cobrável) ou nulo (fica o reparo do locatário). A causa do locatário vence as outras.
/// O vistoriador (ou a NOVA) pode trocar.
String? classificacaoSugerida(String texto, {String item = ''}) {
  if (sugereCausaDoLocatario(texto)) return null;
  if (sugereEstrutura(texto, item: item)) return 'manutencao';
  if (sugereDesgaste(texto)) return 'desgaste';
  return null;
}
