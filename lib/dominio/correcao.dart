// Correção sem mudar o sentido (Tiago, 02/11/2026): a ortografia entra sempre; o que
// muda o fato ("nova" × "não") vira dúvida para o vistoriador decidir com um toque.

/// Uma troca proposta: [de] → [para]. [fato] = muda o sentido (não entra sozinha).
typedef Troca = ({String de, String para, bool fato});

/// Aplica só as trocas de escrita ao [original], uma a uma, onde o trecho aparece
/// como palavra inteira. As de fato ficam de fora.
String aplicarSoEscrita(String original, Iterable<Troca> trocas) {
  var t = original;
  for (final x in trocas) {
    if (x.fato || x.de.trim().isEmpty || x.de == x.para) continue;
    final re = RegExp('(?<![\\p{L}\\p{N}])${RegExp.escape(x.de)}(?![\\p{L}\\p{N}])', unicode: true);
    final m = re.firstMatch(t);
    if (m == null) continue;
    t = t.replaceRange(m.start, m.end, x.para);
  }
  return t;
}

/// Trechos em que o ditado provavelmente escreveu "nova" no lugar de "não":
/// "nova acende", "nova funciona", "nova tem"… (verbo logo depois do "nova").
final _novaNaoRe = RegExp(
  r'\b[Nn]ova (funciona|funcionam|acende|acendem|liga|ligam|tem|têm|está|estão|esta|apresenta|apresentam|possui|possuem|'
  r'gela|gelam|aquece|aquecem|abre|abrem|fecha|fecham|tranca|trancam|escoa|escoam|vaza|vazam|aciona|acionam|encaixa|encaixam)\b',
  unicode: true,
);

/// Dúvidas de ditado no [texto] (cada uma com a troca sugerida, sempre como fato).
List<Troca> duvidasDeDitado(String texto) => [
      for (final m in _novaNaoRe.allMatches(texto))
        (de: m.group(0)!, para: '${m.group(0)!.startsWith('N') ? 'Não' : 'não'} ${m.group(1)}', fato: true),
    ];

/// Guarda as dúvidas como texto (uma por linha: de⇒para).
String duvidasParaTexto(Iterable<Troca> l) => [for (final x in l) '${x.de}⇒${x.para}'].join('\n');

List<Troca> duvidasDeTexto(String? s) => [
      for (final linha in (s ?? '').split('\n'))
        if (linha.contains('⇒')) (de: linha.split('⇒').first, para: linha.split('⇒').last, fato: true),
    ];
