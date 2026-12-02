/// Confere se as fotos do item batem com o texto, e vice-versa.
///
/// Cada foto pode ter uma marcação ("Canto 2", "Tomada", "Defeito: mancha"…).
/// - Tudo o que o texto cita (tomadas, interruptores, manchas…) precisa de pelo
///   menos uma foto marcada com aquilo.
/// - Foto marcada com algo que o texto não cita pede para completar o texto.
/// - Fotos sem marcação (detalhes, extras) são sempre permitidas.
library;

const cantosPorItem = 4;

String marcacaoCanto(int n) => 'Canto $n';

bool ehCanto(String? m) => m != null && m.startsWith('Canto ');

const _prefixoDefeito = 'Defeito: ';

bool ehDefeito(String m) => m.startsWith(_prefixoDefeito);

/// Para mostrar ao vistoriador: "Defeito: mancha" → "mancha".
String nomeCitado(String c) => ehDefeito(c) ? c.substring(_prefixoDefeito.length).trim() : c;

/// Elementos da composição que a apostila manda quantificar e fotografar.
const _componentes = <String, String>{
  'Tomada': r'tomadas?',
  'Interruptor': r'interruptor(es)?',
  'Luminária/lâmpada': r'(lumin[aá]rias?|l[aâ]mpadas?|spots?|plafons?|pendentes?|arandelas?)',
  'Ventilador': r'ventiladore?s?',
  'Ar-condicionado': r'ar[- ]condicionados?',
  'Torneira': r'torneiras?',
  'Registro': r'registros?',
  'Ralo': r'ralos?',
  'Rodapé': r'rodap[eé]s?',
  'Maçaneta/fechadura': r'(ma[cç]anetas?|fechaduras?|trincos?)',
  'Vidro': r'vidros?',
  'Quadro de disjuntores': r'(disjuntor(es)?|quadro de luz|quadro el[eé]trico)',
  'Chuveiro': r'chuveiros?',
  'Descarga': r'(descargas?|v[aá]lvulas? de descarga)',
};

/// Defeitos que, citados no texto, exigem foto (e, fotografados, exigem texto).
const _defeitos = <String, String>{
  'mancha': r'manchas?|manchad[oa]s?',
  'furo': r'furos?|furad[oa]s?|buracos?',
  'trinca': r'trincas?|trincad[oa]s?|rachaduras?|rachad[oa]s?|fissuras?',
  'descascado': r'descascad[oa]s?|descascando|bolhas?',
  'umidade': r'umidade|infiltra[cç](ão|ões)|mofo|bolor',
  'quebrado': r'quebrad[oa]s?|danificad[oa]s?|lascad[oa]s?',
  'risco': r'riscos?|riscad[oa]s?|arranh(ão|ões|ad[oa]s?)',
  'sujeira': r'sujeiras?|suj[oa]s?|encardid[oa]s?',
  'vazamento': r'vazamentos?|vazando|goteira',
  'desgaste': r'desgastes?|desgastad[oa]s?',
  'não funciona': r'não funciona|não acende|não aquece|queimad[oa]s?',
};

/// Opções de marcação oferecidas na câmera.
List<String> get marcacoesDeComponente => _componentes.keys.toList();
List<String> get marcacoesDeDefeito => [for (final d in _defeitos.keys) '$_prefixoDefeito$d'];

/// O que o texto cita e que precisa aparecer nas fotos.
Set<String> citadosNoTexto(String texto) {
  final t = texto.toLowerCase();
  bool cita(String padrao) => RegExp('(?<![a-zà-ú])($padrao)(?![a-zà-ú])', unicode: true).hasMatch(t);
  return {
    for (final e in _componentes.entries)
      if (cita(e.value)) e.key,
    for (final e in _defeitos.entries)
      if (cita(e.value) && !_negado(t, e.value)) '$_prefixoDefeito${e.key}',
  };
}

/// "sem manchas", "sem trincas", "sem riscos nem manchas": citação negativa não exige foto.
/// Voltando palavra a palavra, só valem ligações (nem, ou, e, nenhum) e outros defeitos até chegar em "sem".
/// Mesma regra de tools/snapshot_para_laudo.py (_negado_em).
const _ligaNegacao = {'nem', 'ou', 'e', 'nenhum', 'nenhuma', 'nenhuns', 'nenhumas', 'qualquer'};
final _todosDefeitos = RegExp('^(${_defeitos.values.join('|')})\$', unicode: true, caseSensitive: false);

bool _negadoEm(String t, int pos) {
  final palavras = RegExp(r'[a-zà-ú]+|[,;.]', unicode: true).allMatches(t.substring(0, pos)).map((m) => m.group(0)!).toList();
  for (final w in palavras.reversed) {
    if (w == 'sem') return true;
    if (_ligaNegacao.contains(w) || _todosDefeitos.hasMatch(w)) continue;
    return false;
  }
  return false;
}

bool _negado(String t, String padrao) {
  final todas = RegExp('(?<![a-zà-ú])($padrao)(?![a-zà-ú])', unicode: true).allMatches(t);
  return todas.every((m) => _negadoEm(t, m.start));
}

class Conferencia {
  /// Citado no texto e sem foto marcada.
  final List<String> faltamFotos;

  /// Fotografado (marcado) e não citado no texto.
  final List<String> faltaNoTexto;

  /// Quantos dos 4 cantos já têm foto (só para itens com fotos em X).
  final int cantosFeitos;
  final bool exigeCantos;
  final int totalFotos;

  const Conferencia({
    required this.faltamFotos,
    required this.faltaNoTexto,
    required this.cantosFeitos,
    required this.exigeCantos,
    required this.totalFotos,
  });

  bool get cantosCompletos => !exigeCantos || cantosFeitos >= cantosPorItem;

  /// Fotos e texto batem (os cantos são orientação, não bloqueiam).
  bool get bate => faltamFotos.isEmpty && faltaNoTexto.isEmpty;

  /// Próximo canto que falta (1–4), ou nulo.
  int? proximoCanto(Iterable<String?> marcacoes) {
    if (!exigeCantos) return null;
    final feitos = marcacoes.where(ehCanto).toSet();
    for (var n = 1; n <= cantosPorItem; n++) {
      if (!feitos.contains(marcacaoCanto(n))) return n;
    }
    return null;
  }
}

Conferencia conferir({required String texto, required List<String?> marcacoes, required bool exigeCantos}) {
  final citados = citadosNoTexto(texto);
  final marcadas = marcacoes.whereType<String>().where((m) => !ehCanto(m)).toSet();
  final cantos = marcacoes.where(ehCanto).toSet().length;
  return Conferencia(
    faltamFotos: [for (final c in citados) if (!marcadas.contains(c)) c],
    faltaNoTexto: [for (final m in marcadas) if (!citados.contains(m)) m],
    cantosFeitos: cantos > cantosPorItem ? cantosPorItem : cantos,
    exigeCantos: exigeCantos,
    totalFotos: marcacoes.length,
  );
}

/// Sugestão de marcação para a próxima foto: canto que falta → algo citado
/// sem foto → sem marcação (detalhe livre). Nunca troca de item.
String? proximaMarcacao(Conferencia c, List<String?> marcacoes) {
  final canto = c.proximoCanto(marcacoes);
  if (canto != null) return marcacaoCanto(canto);
  if (c.faltamFotos.isNotEmpty) return c.faltamFotos.first;
  return null;
}

/// Defeitos (sem o prefixo) que o texto cita de forma afirmativa: "mancha", "trinca"…
List<String> defeitosNoTexto(String texto) => [
      for (final c in citadosNoTexto(texto))
        if (ehDefeito(c)) c.substring(_prefixoDefeito.length),
    ];

/// Trecho do texto em volta do defeito, para descrever o reparo ("mancha próxima ao rodapé").
String trechoDoDefeito(String texto, String defeito) {
  final padrao = _defeitos[defeito];
  if (padrao == null) return defeito;
  final m = RegExp('(?<![a-zà-ú])($padrao)(?![a-zà-ú])', caseSensitive: false, unicode: true).firstMatch(texto);
  if (m == null) return defeito;
  // Do início da oração (vírgula/ponto-e-vírgula/ponto) até o fim dela.
  var ini = texto.lastIndexOf(RegExp(r'[,;.]'), m.start);
  ini = ini < 0 ? 0 : ini + 1;
  var fim = texto.indexOf(RegExp(r'[,;.]'), m.end);
  if (fim < 0) fim = texto.length;
  final t = texto.substring(ini, fim).trim();
  return t.isEmpty ? defeito : t;
}
