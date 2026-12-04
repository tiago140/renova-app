import 'catalogo.dart';
import 'genero.dart';
import 'modelos.dart';

/// Resultado do assistente de texto: o texto proposto, o que mudou e o que
/// o vistoriador precisa conferir.
class RevisaoTexto {
  final String texto;
  final List<String> alteracoes;
  final List<String> avisos;

  const RevisaoTexto(this.texto, {this.alteracoes = const [], this.avisos = const []});
}

/// "Escrever com IA" — versão que roda no celular, sem internet.
///
/// Monta a descrição no padrão Renova (elemento → material → pintura → cor →
/// estado → observações) e corrige português e termos não oficiais
/// (docs/PADRAO_IA_v1.md). Quando o servidor estiver ligado, a revisão completa
/// passa a ser feita lá, e esta continua valendo como reserva offline.
class Redator {
  const Redator();

  RevisaoTexto escrever(Item item) {
    final base = compor(item);
    final livre = item.descricao.trim();
    String texto;
    if (livre.isEmpty) {
      texto = base;
    } else if (base.isEmpty || _normal(livre).startsWith(_normal(base))) {
      texto = livre;
    } else {
      texto = '$base, ${_minusculaInicial(livre)}';
    }
    return corrigir(texto);
  }

  /// Frase a partir dos campos Material, Pintura, Cor e Estado.
  String compor(Item item) {
    final feminino = _feminino(item.nome);
    final plural = item.quantidade > 1;
    final partes = <String>[];
    var cabeca = item.material.trim();
    if (plural && !_incontavel(item.nome)) {
      final nome = _pluralizar(item.nome.toLowerCase());
      cabeca = '${porExtenso(item.quantidade, feminino: feminino)} $nome${cabeca.isEmpty ? '' : ' $cabeca'}';
    }
    if (cabeca.isNotEmpty) partes.add(cabeca);
    if (item.pintura.isNotEmpty) partes.add('com pintura ${item.pintura}');
    if (item.cor.isNotEmpty) partes.add('na cor ${item.cor}');
    var frase = partes.join(' ');
    if (item.estado.isNotEmpty && item.estado != item.pintura) {
      final estado = _concordar(item.estado, feminino: feminino, plural: plural);
      frase = frase.isEmpty ? estado : '$frase, $estado';
    }
    return frase;
  }

  static const _trocas = <(String, String)>[
    (r'pintura usada', 'pintura em bom estado'),
    (r'em (perfeito|ótimo|otimo|excelente) estado( de uso)?( e (de )?funcionamento)?', 'em bom estado'),
    (r'em ordem', 'em bom estado'),
    // "não está ok" é o contrário: fica como foi dito (o revisor decide o termo).
    (r'(?<!não )(?<!não está )(está )?ok', 'em bom estado'),
    (r'funcionando (perfeitamente|bem|normalmente|corretamente)( suas funções)?', 'funcionando'),
    (r'não há vazamento', 'sem vazamento'),
    // "na cor branco" › "na cor branca" (a cor concorda com "cor"); "branco gelo" é nome.
    (r'na cor (branc|pret|amarel|vermelh)o(?! (gelo|neve))', r'na cor $1a'),
    (r'eletroest[aá]tic([oa])', r'eletrostátic$1'),
    (r'machas', 'manchas'),
    (r'led(s?)', r'LED$1'),
    (r'mdf', 'MDF'),
    (r'mdp', 'MDP'),
    (r'pvc', 'PVC'),
    (r'não funcionando', 'não funciona'),
    (r'(sem testar|não testad[oa])', 'sem teste'),
    (r'lugad([oa])', r'ligad$1'),
    (r'levez', 'leves'),
    (r'fazer limpeza', 'fazer faxina'),
    (r'nao', 'não'),
    (r'tambem', 'também'),
    (r'agua', 'água'),
    (r'eletric([oa]s?)', r'elétric$1'),
    (r'ceramica', 'cerâmica'),
    (r'aluminio', 'alumínio'),
    (r'lampada(s?)', r'lâmpada$1'),
    (r'luminaria(s?)', r'luminária$1'),
    (r'marmore', 'mármore'),
    (r'macaneta(s?)', r'maçaneta$1'),
    (r'sanitario', 'sanitário'),
    (r'armario(s?)', r'armário$1'),
    (r'rodape(s?)', r'rodapé$1'),
    (r'latex', 'látex'),
    (r'acrilic([oa])', r'acrílic$1'),
    (r'eletrostatica', 'eletrostática'),
    (r'plastic([oa]s?)', r'plástic$1'),
    (r'infiltracao', 'infiltração'),
    (r'vazamento(s?)', r'vazamento$1'),
    (r'porcelanto', 'porcelanato'),
    (r'tomda(s?)', r'tomada$1'),
    (r'interru?o?tor(es)?', r'interruptor$1'),
    (r'disjuntor(es)?', r'disjuntor$1'),
    (r'otimo', 'em bom estado'),
  ];

  static const _naoOficiais = ['regular', 'ruim', 'péssimo', 'pessimo', 'razoável', 'mais ou menos'];

  // Montadas uma vez só (antes eram montadas a cada toque e deixavam a tela lenta).
  static final _trocasRe = [
    for (final (de, para) in _trocas) (RegExp('\\b$de\\b', caseSensitive: false, unicode: true), para),
  ];
  static final _espacos = RegExp(r'\s+');
  static final _pinturaNovaBomEstado =
      RegExp(r'(pintura\s[^,;.]*\bnov[ao]s?)\s*,?\s*em bom estado\b', caseSensitive: false, unicode: true);
  static final _numeroPalavra = RegExp(r'(?<![\d,.])\b(10|[1-9]) ([a-zà-ú]{3,})', caseSensitive: false, unicode: true);
  static final _espacoAntesPontuacao = RegExp(r'\s+([,.;:])');
  static final _pontuacaoSemEspaco = RegExp(r'([,;:])(?=[^\s\d])');
  static final _pontos = RegExp(r'\.{2,}');
  static final _inicioFrase = RegExp(r'([.!?] )([a-zà-ú])', unicode: true);
  static final _fimFrase = RegExp(r'[.!?]$');
  // "interruptor e tomada completo" › "completos": nomes diferentes juntos vão para o plural
  // (masculino se houver um masculino). Só com nomes de peça, para não mexer em "branca e piso novo".
  static const _pecasMasc = ['interruptor', 'puxador', 'espelho', 'registro', 'ralo', 'sifão', 'trinco', 'spot', 'plafon', 'batente', 'assento', 'vidro'];
  static const _pecasFem = ['tomada', 'maçaneta', 'fechadura', 'dobradiça', 'torneira', 'porta', 'gaveta', 'luminária', 'tampa', 'tela', 'grade'];
  static final _parDePecas = RegExp(
    '\\b(${[..._pecasMasc, ..._pecasFem].join('|')}) e (${[..._pecasMasc, ..._pecasFem].join('|')}) '
    '(complet|nov|danificad|quebrad|solt|instalad|limp|encardid)[oa]\\b',
    caseSensitive: false,
    unicode: true,
  );
  static final _naoOficiaisRe = [
    for (final t in _naoOficiais) (t, RegExp('\\b$t\\b', caseSensitive: false, unicode: true)),
  ];

  /// Sem internet (04/12/2026): antes do corretor comum, aplica as trocas de escrita que a equipe já
  /// aprovou ([TrocasAprendidas], baixadas do servidor).
  RevisaoTexto corrigirSemInternet(String original) {
    final a = TrocasAprendidas.aplicar(original);
    final r = corrigir(a.texto);
    return RevisaoTexto(r.texto, alteracoes: [...a.alteracoes, ...r.alteracoes], avisos: r.avisos);
  }

  /// Corrige português e termos, sem inventar conteúdo.
  RevisaoTexto corrigir(String original) {
    final alteracoes = <String>[];
    var t = original.replaceAll(_espacos, ' ').trim();

    for (final (re, para) in _trocasRe) {
      t = t.replaceAllMapped(re, (m) {
        var novo = para;
        for (var g = 1; g <= m.groupCount; g++) {
          novo = novo.replaceAll('\$$g', m.group(g) ?? '');
        }
        final velho = m.group(0)!;
        if (velho.isNotEmpty && velho[0] != velho[0].toLowerCase() && novo != novo.toUpperCase()) {
          novo = _maiusculaInicial(novo);
        }
        if (velho != novo) alteracoes.add('"$velho" › "$novo"');
        return novo;
      });
    }

    // "pintura esmalte nova, em bom estado": pintura nova já diz o estado; o "em bom estado" sobra.
    t = t.replaceAllMapped(_pinturaNovaBomEstado, (m) {
      alteracoes.add('"${m.group(0)}" › "${m.group(1)}"');
      return m.group(1)!;
    });

    t = t.replaceAllMapped(_parDePecas, (m) {
      final fem = _pecasFem.contains(m.group(1)!.toLowerCase()) && _pecasFem.contains(m.group(2)!.toLowerCase());
      final novo = '${m.group(1)} e ${m.group(2)} ${m.group(3)}${fem ? 'as' : 'os'}';
      alteracoes.add('"${m.group(0)}" › "$novo"');
      return novo;
    });

    // Quantidade por extenso até dez: "2 tomadas" › "duas tomadas".
    t = t.replaceAllMapped(_numeroPalavra, (m) {
      final n = int.parse(m.group(1)!);
      final palavra = m.group(2)!;
      final novo = '${porExtenso(n, feminino: _feminino(palavra))} $palavra';
      alteracoes.add('"${m.group(0)}" › "$novo"');
      return novo;
    });

    // Pontuação e espaços.
    t = t
        .replaceAllMapped(_espacoAntesPontuacao, (m) => m.group(1)!)
        .replaceAllMapped(_pontuacaoSemEspaco, (m) => '${m.group(1)} ')
        .replaceAll(_pontos, '.')
        .replaceAll(_espacos, ' ')
        .trim();
    t = t.replaceAllMapped(_inicioFrase, (m) => '${m.group(1)}${m.group(2)!.toUpperCase()}');
    if (t.isNotEmpty) {
      t = _maiusculaInicial(t);
      if (!_fimFrase.hasMatch(t)) t = '$t.';
    }

    return RevisaoTexto(t, alteracoes: alteracoes, avisos: avisos(t));
  }

  /// O que a IA não corrige sozinha, mas o vistoriador precisa ver.
  List<String> avisos(String texto) {
    final avisos = <String>[];
    final palavras = RegExp(r'[a-zà-ú]+', caseSensitive: false, unicode: true)
        .allMatches(texto)
        .map((m) => m.group(0)!.toLowerCase());
    for (final p in palavras) {
      final semVogal = p.length >= 4 && !RegExp(r'[aeiouyáéíóúâêôãõà]').hasMatch(p);
      final repetida = RegExp(r'(..)\1\1').hasMatch(p);
      if (semVogal || repetida) {
        avisos.add('Palavra sem sentido: "$p"');
      }
    }
    for (final (termo, re) in _naoOficiaisRe) {
      if (re.hasMatch(texto)) {
        avisos.add('"$termo" não é termo oficial — use novo, em bom estado, com desgastes ou danificado');
      }
    }
    return avisos;
  }
}

String porExtenso(int n, {bool feminino = false}) {
  const m = ['zero', 'um', 'dois', 'três', 'quatro', 'cinco', 'seis', 'sete', 'oito', 'nove', 'dez'];
  if (n < 0 || n > 10) return '$n';
  if (feminino && n == 1) return 'uma';
  if (feminino && n == 2) return 'duas';
  return m[n];
}

bool _feminino(String palavra) => palavraFeminina(palavra);

bool _incontavel(String item) {
  final n = item.toLowerCase();
  return const ['teto', 'parede', 'piso', 'cobertura', 'muro', 'calçada', 'gramado', 'piscina']
          .any(n.startsWith) ||
      n.contains(' e ');
}

String _pluralizar(String s) => pluralNome(s);

String _concordar(String estado, {required bool feminino, required bool plural}) {
  if (!estadosConservacao.contains(estado) && !estadosFuncionamento.contains(estado)) return estado;
  if (estado == 'novo' || estado == 'danificado') {
    var e = feminino ? '${estado.substring(0, estado.length - 1)}a' : estado;
    if (plural) e = '${e}s';
    return e;
  }
  return estado;
}

String _normal(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-zà-ú0-9]', unicode: true), '');

String _maiusculaInicial(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _minusculaInicial(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);


/// Trocas de escrita aprendidas da equipe (servidor rv_app_trocas), para o corretor sem internet.
/// O servidor só manda troca aprovada como escrita (nada com número; nas do revisor, nada com negação).
class TrocasAprendidas {
  static List<(RegExp, String, String)> _regras = const [];

  static int get quantas => _regras.length;

  /// Monta as regras (as frases mais longas primeiro, para "trinco funcionando" ganhar de "funcionando").
  static void usar(List<(String, String)> pares) {
    final ordenados = [...pares]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
    _regras = [
      for (final (de, para) in ordenados)
        (
          RegExp('(?<![\\p{L}\\p{N}])${RegExp.escape(de)}(?![\\p{L}\\p{N}])', caseSensitive: false, unicode: true),
          de.toLowerCase(),
          para,
        ),
    ];
  }

  static bool _sigla(String palavra) => palavra.length > 1 && palavra == palavra.toUpperCase() && palavra != palavra.toLowerCase();

  static ({String texto, List<String> alteracoes}) aplicar(String original) {
    var t = original;
    final alteracoes = <String>[];
    for (final (re, de, para) in _regras) {
      final atual = t;
      final paraMin = para.toLowerCase();
      final pos = paraMin.indexOf(de);
      final primeira = para.split(' ').first;
      // "para" com maiúscula ("De madeira") é começo de texto: só vale no início.
      final soNoInicio = para[0] != para[0].toLowerCase() && !_sigla(primeira);
      t = atual.replaceAllMapped(re, (m) {
        final velho = m.group(0)!;
        // "sanitário com" → "vaso sanitário com": se o texto já está como o "para", não repete.
        if (pos > 0 && m.start >= pos &&
            atual.substring(m.start - pos, m.start + velho.length).toLowerCase() == paraMin.substring(0, pos + de.length)) {
          return velho;
        }
        if (soNoInicio && m.start > 0) return velho;
        var novo = para;
        if (velho[0] != velho[0].toLowerCase()) {
          novo = _maiusculaInicial(novo);
        } else if (!_sigla(primeira) && !soNoInicio) {
          novo = _minusculaInicial(novo);
        }
        if (novo != velho) alteracoes.add('"$velho" › "$novo"');
        return novo;
      });
    }
    return (texto: t, alteracoes: alteracoes);
  }
}
