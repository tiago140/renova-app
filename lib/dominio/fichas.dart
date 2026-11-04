/// Fichas de vistoria por tipo de item (Teto, Porta, Piso, Planejados, Piscina…).
///
/// Cada ficha diz quais perguntas o vistoriador responde, em que ordem
/// aparecem na tela e em que ordem viram frase no laudo. Tudo vem de
/// `assets/fichas_itens.json` (o painel pode mandar o mesmo formato).
/// Formato e regras: docs/FICHAS.md.
library;

import 'dart:convert';

import 'genero.dart';
import 'redator.dart' show porExtenso;

/// Caminho do asset com as fichas padrão.
const caminhoFichas = 'assets/fichas_itens.json';

enum TipoCampo { escolha, multi, cor, contagem, simnao, texto, numero }

TipoCampo _tipo(String? s) => TipoCampo.values.firstWhere((t) => t.name == s, orElse: () => TipoCampo.texto);

/// Uma opção de resposta. [texto] substitui o valor na frase ('' = não escreve).
class Opcao {
  final String valor;
  final String? texto;
  final String? plural;

  /// 'f' ou 'm' — força o gênero da palavra (concordância).
  final String? genero;

  /// Resposta que indica problema (vai para a Sugestão de reparos se o campo tiver `alerta`).
  final bool negativo;
  final String? dica;

  /// Texto quando a opção entra dentro da frase de outro campo (ver [Campo.embute]):
  /// acabamento "esmalte" → "com pintura esmalte nova". Sem ele, a opção não embute.
  final String? embutido;

  /// Nomes de item a que a opção serve ("ventilador", "geladeira"). Vazio = serve a qualquer um.
  /// Ver [Ficha.opcoesPara].
  final List<String> itens;

  /// Ambientes em que a opção aparece ("banheiro", "cozinha"). Vazio = em todos. Lista com
  /// um nome que não existe ("-") esconde a opção em todos: fica só para dado antigo.
  final List<String> ambientes;

  /// Ambientes em que a opção NÃO aparece (taco e carpete fora do banheiro e da área externa).
  final List<String> foraDe;

  /// Nomes de item a que a opção NÃO serve ("funcionando" não serve à geladeira: lá é "gelando").
  final List<String> exceto;

  /// Troca a frase do campo quando esta é a resposta ("sem pintura" não vira "com pintura sem pintura").
  final String? frase;

  /// Some da lista quando outra resposta casa (ver [casaRegras]): "novo" some quando há defeito marcado.
  final Map<String, List<String>> escondeSe;

  const Opcao(
    this.valor, {
    this.texto,
    this.plural,
    this.genero,
    this.negativo = false,
    this.dica,
    this.embutido,
    this.itens = const [],
    this.ambientes = const [],
    this.foraDe = const [],
    this.exceto = const [],
    this.frase,
    this.escondeSe = const {},
  });

  factory Opcao.deJson(Object? j) {
    if (j is String) return Opcao(j);
    final m = j! as Map<String, dynamic>;
    return Opcao(
      m['valor'] as String,
      texto: m['texto'] as String?,
      plural: m['plural'] as String?,
      genero: m['genero'] as String?,
      negativo: (m['negativo'] as bool?) ?? false,
      dica: m['dica'] as String?,
      embutido: m['embutido'] as String?,
      itens: ((m['itens'] as List<dynamic>?) ?? const []).cast<String>(),
      ambientes: ((m['ambientes'] as List<dynamic>?) ?? const []).cast<String>(),
      foraDe: ((m['fora_de'] as List<dynamic>?) ?? const []).cast<String>(),
      exceto: ((m['exceto'] as List<dynamic>?) ?? const []).cast<String>(),
      frase: m['frase'] as String?,
      escondeSe: lerRegras(m['esconde_se']),
    );
  }

  /// A opção serve ao item com este nome? (sem `itens`, serve a todos)
  bool serveA(String nomeItem) {
    if (itens.isEmpty) return true;
    final n = _chave(nomeItem);
    return itens.any((f) => RegExp('(^|[^a-z0-9])${RegExp.escape(_chave(f))}').hasMatch(n));
  }

  /// A opção vale no ambiente com este nome? (sem `ambientes` ou sem ambiente: vale)
  bool valeNoAmbiente(String nomeAmbiente) {
    if (nomeAmbiente.trim().isEmpty) return true;
    final n = _chave(nomeAmbiente);
    bool casa(String f) => RegExp('(^|[^a-z0-9])${RegExp.escape(_chave(f))}').hasMatch(n);
    if (foraDe.any(casa)) return false;
    return ambientes.isEmpty || ambientes.any(casa);
  }

  /// A opção fica de fora para o item com este nome? (ver [exceto])
  bool excluidaPara(String nomeItem) {
    if (exceto.isEmpty) return false;
    final n = _chave(nomeItem);
    return exceto.any((f) => RegExp('(^|[^a-z0-9])${RegExp.escape(_chave(f))}').hasMatch(n));
  }
}

/// Regra de paleta do campo de cor: quando todas as respostas em [se] casam
/// (valor, lista de valores ou '*' = qualquer), usa [paleta].
class RegraPaleta {
  final Map<String, List<String>> se;
  final String paleta;

  const RegraPaleta(this.se, this.paleta);

  factory RegraPaleta.deJson(Map<String, dynamic> j) => RegraPaleta(lerRegras(j['se']), (j['paleta'] as String?) ?? paletaTinta);

  bool casa(Map<String, Object?> respostas) => se.entries.every((e) => respostaCasa(respostas[e.key], e.value));
}

/// Respostas que dizem "não tem" (o campo foi respondido, mas a coisa não existe):
/// "sem pintura" não conta como pintura em '*' (depende, paleta, esconde_se).
const respostasAusentes = {'sem pintura'};

bool _ausente(Object? v) => !_temValor(v) || respostasAusentes.contains(_chave('$v'));

/// Lê `{"pintura": "*"}` ou `{"material": ["vidro", "aço"]}`.
Map<String, List<String>> lerRegras(Object? j) => ((j as Map<String, dynamic>?) ?? const {}).map(
  (k, v) => MapEntry(k, v is List ? v.map((e) => '$e').toList() : ['$v']),
);

/// A resposta casa com algum dos valores? '*' = respondida (e não "sem pintura");
/// '!' = sem resposta ou "sem pintura"; o resto compara sem acento/maiúscula.
bool respostaCasa(Object? v, List<String> valores) {
  for (final x in valores) {
    if (x == '*' && !_ausente(v)) return true;
    if (x == '!' && _ausente(v)) return true;
    if (x != '*' && x != '!' && _temValor(v) && _chave(x) == _chave('$v')) return true;
  }
  return false;
}

/// Alguma das regras casa com as respostas? (vazio = nenhuma)
bool casaRegras(Map<String, List<String>> regras, Map<String, Object?> respostas) =>
    regras.entries.any((e) => respostaCasa(respostas[e.key], e.value));

/// Paleta com as marcas de tinta (Suvinil, Coral, Glasu, Sherwin-Williams) + genéricas.
const paletaTinta = 'tinta';

/// Paleta "o material já define a cor": o campo de cor não aparece.
const paletaNenhuma = 'nenhuma';

/// Escolha "Não se aplica" do campo de cor: guarda, mas não escreve nada na frase.
const corNaoSeAplica = 'não se aplica';

class Campo {
  final String id;
  final String rotulo;
  final TipoCampo tipo;
  final List<Opcao> opcoes;

  /// Aceita resposta digitada fora da lista.
  final bool outro;

  /// Modelo do trecho na frase; `{v}` vira o valor.
  final String frase;

  /// Usado em [TipoCampo.numero] quando o número é 1.
  final String? fraseSingular;

  /// Separador antes do trecho: ' ', ', ' ou '; '.
  final String sep;

  /// Separador quando a resposta é uma palavra só ("nova", "danificado"):
  /// "na cor branca em bom estado", mas "na cor branca, nova".
  final String? sepPalavra;

  /// Campos que entram dentro desta frase pelo marcador `{id}`
  /// ("com pintura {acabamento} {v}" → "com pintura esmalte nova"). O campo
  /// embutido não sai de novo sozinho.
  final List<String> embute;

  /// Campo irmão: se tiver a mesma resposta, sai junto usando [fraseJunta]
  /// ("maçaneta e fechadura em bom estado") e o irmão não sai sozinho.
  final String? juntaIgual;
  final String? fraseJunta;

  /// Grupo de campos (ex.: ferragens da porta): o primeiro que aparece usa
  /// [sepGrupo] antes; os demais, o próprio [sep].
  final String? grupo;
  final String? sepGrupo;

  /// Em [TipoCampo.multi]: 'lista' (a, b e c) ou 'espaco' (a b c).
  final String juntar;
  final bool concorda;

  /// Concorda com o gênero da resposta de outro campo ("cerâmica padronizada", "porcelanato padronizado").
  final String? concordaCom;
  final String? genero;
  final bool plural;
  final Map<String, String> textos;
  final bool semTeste;
  final String? unidade;
  final String? unidadePlural;
  final String sufixo;
  /// Só aparece quando a outra resposta casa (um valor, uma lista ou '*').
  final Map<String, List<String>> depende;

  /// O campo some (da tela e da frase) quando outra resposta casa: o estado do material
  /// some quando a pintura tem estado — o item tem um estado só (Tiago, 02/11/2026).
  final Map<String, List<String>> escondeSe;
  final List<String> omiteSe;
  final bool defeito;
  final String? alerta;
  final String? ajuda;
  final Object? padrao;

  /// Itens em que o campo aparece ("geladeira", "forno"). Vazio = em todos. Ver [Ficha.campoServe].
  final List<String> itens;

  /// Peça que agora é componente (fechadura, puxador, torneira…): o campo some
  /// da tela, mas a resposta que já existe continua valendo na frase.
  final bool legado;

  /// Só no tipo cor: tinta, piso, loucas, metais, madeira ou simples.
  final String paleta;

  /// Só no tipo cor: troca a paleta conforme outras respostas (a primeira que casa).
  final List<RegraPaleta> paletaSe;

  const Campo({
    required this.id,
    required this.rotulo,
    required this.tipo,
    this.opcoes = const [],
    this.outro = false,
    this.frase = '{v}',
    this.fraseSingular,
    this.sep = ' ',
    this.sepPalavra,
    this.embute = const [],
    this.juntaIgual,
    this.fraseJunta,
    this.grupo,
    this.sepGrupo,
    this.juntar = 'lista',
    this.concorda = false,
    this.concordaCom,
    this.genero,
    this.plural = false,
    this.textos = const {},
    this.semTeste = false,
    this.unidade,
    this.unidadePlural,
    this.sufixo = '',
    this.depende = const {},
    this.escondeSe = const {},
    this.omiteSe = const [],
    this.defeito = false,
    this.alerta,
    this.ajuda,
    this.padrao,
    this.legado = false,
    this.itens = const [],
    this.paleta = paletaTinta,
    this.paletaSe = const [],
  });

  factory Campo.deJson(Map<String, dynamic> j) => Campo(
    id: j['id'] as String,
    rotulo: j['rotulo'] as String,
    tipo: _tipo(j['tipo'] as String?),
    opcoes: [for (final o in (j['opcoes'] as List<dynamic>?) ?? const []) Opcao.deJson(o)],
    outro: (j['outro'] as bool?) ?? false,
    frase: (j['frase'] as String?) ?? '{v}',
    fraseSingular: j['frase_singular'] as String?,
    sep: (j['sep'] as String?) ?? ' ',
    sepPalavra: j['sep_palavra'] as String?,
    embute: ((j['embute'] as List<dynamic>?) ?? const []).cast<String>(),
    juntaIgual: j['junta_igual'] as String?,
    fraseJunta: j['frase_junta'] as String?,
    grupo: j['grupo'] as String?,
    sepGrupo: j['sep_grupo'] as String?,
    juntar: (j['juntar'] as String?) ?? 'lista',
    concorda: (j['concorda'] as bool?) ?? false,
    concordaCom: j['concorda_com'] as String?,
    genero: j['genero'] as String?,
    plural: (j['plural'] as bool?) ?? false,
    textos: ((j['textos'] as Map<String, dynamic>?) ?? const {}).cast<String, String>(),
    semTeste: (j['sem_teste'] as bool?) ?? false,
    unidade: j['unidade'] as String?,
    unidadePlural: j['plural_unidade'] as String?,
    sufixo: (j['sufixo'] as String?) ?? '',
    depende: lerRegras(j['depende']),
    escondeSe: lerRegras(j['esconde_se']),
    omiteSe: ((j['omite_se'] as List<dynamic>?) ?? const []).cast<String>(),
    defeito: (j['defeito'] as bool?) ?? false,
    alerta: j['alerta'] as String?,
    ajuda: j['ajuda'] as String?,
    padrao: j['padrao'],
    legado: (j['legado'] as bool?) ?? false,
    itens: ((j['itens'] as List<dynamic>?) ?? const []).cast<String>(),
    paleta: (j['paleta'] as String?) ?? paletaTinta,
    paletaSe: [
      for (final r in ((j['paleta_se'] as List<dynamic>?) ?? const []).cast<Map<String, dynamic>>())
        RegraPaleta.deJson(r),
    ],
  );

  Opcao? opcao(String valor) {
    final n = _chave(valor);
    for (final o in opcoes) {
      if (_chave(o.valor) == n) return o;
    }
    return null;
  }
}

class Ficha {
  final String id;
  final String nome;
  final String? icone;

  /// Nome do item no singular (ex.: "Porta"): dá o gênero e nomeia os reparos.
  /// A frase não repete o nome, como nos laudos ("Porta: de madeira…").
  final String? sujeito;

  /// Gênero fixo da ficha para concordância ('f'/'m').
  final String? genero;

  /// Campo cujo valor define o gênero (ex.: piso "cerâmica" → nova).
  final String? concordaCom;
  final List<String> aplica;
  final List<String> palavras;
  final List<Campo> campos;
  final List<String> ordemFrase;
  final List<String> dicas;

  /// Lista fixa dos componentes do item (o checklist da ficha), na ordem da tela.
  final List<String> checklist;

  /// Paletas sem marca por tipo de item (piso, loucas, metais, madeira, simples),
  /// vindas de `paletas_item` do arquivo.
  final Map<String, List<CorPaleta>> paletasItem;

  const Ficha({
    required this.id,
    required this.nome,
    this.icone,
    this.sujeito,
    this.genero,
    this.concordaCom,
    this.aplica = const [],
    this.palavras = const [],
    required this.campos,
    this.ordemFrase = const [],
    this.dicas = const [],
    this.checklist = const [],
    this.paletasItem = const {},
  });

  factory Ficha.deJson(String id, Map<String, dynamic> j, {Map<String, List<CorPaleta>> paletasItem = const {}}) {
    List<String> textos(Object? l) => ((l as List<dynamic>?) ?? const []).cast<String>();
    return Ficha(
      id: id,
      nome: j['nome'] as String,
      icone: j['icone'] as String?,
      sujeito: j['sujeito'] as String?,
      genero: j['genero'] as String?,
      concordaCom: j['concorda_com'] as String?,
      aplica: textos(j['aplica']),
      palavras: textos(j['palavras']),
      campos: [for (final c in (j['campos'] as List<dynamic>).cast<Map<String, dynamic>>()) Campo.deJson(c)],
      ordemFrase: textos(j['ordem_frase']),
      dicas: textos(j['dicas']),
      checklist: textos(j['checklist']),
      paletasItem: paletasItem,
    );
  }

  Campo? campo(String id) {
    for (final c in campos) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Ids na ordem em que viram frase (cai na ordem da tela se não houver).
  List<String> get ordem => ordemFrase.isEmpty ? [for (final c in campos) c.id] : ordemFrase;

  /// O campo deve aparecer/valer com estas respostas? (regra `depende`).
  /// Também esconde o campo de cor quando o material já define a cor.
  bool visivel(Campo c, Map<String, Object?> respostas) {
    if (c.tipo == TipoCampo.cor && paletaDe(c, respostas) == null) return false;
    for (final e in c.depende.entries) {
      if (!respostaCasa(respostas[e.key], e.value)) return false;
    }
    if (casaRegras(c.escondeSe, respostas)) return false;
    return true;
  }

  /// Opções do campo que fazem sentido para o item com este nome: ventilador
  /// não mostra geladeira. Só filtra quando o nome é reconhecido por alguma
  /// opção do campo `aparelho`; nome genérico ("Eletrodomésticos") mostra tudo.
  ///
  /// Com [respostas], tira também as opções cuja regra `esconde_se` casa
  /// ("novo" com defeito marcado; acabamento de tinta numa porta sem pintura).
  List<Opcao> opcoesPara(Campo c, String nomeItem,
      {String aparelhoEscolhido = '', Map<String, Object?> respostas = const {}, String ambiente = ''}) {
    List<Opcao> semEscondidas(List<Opcao> l) => [
      for (final o in l)
        if (!casaRegras(o.escondeSe, respostas) && o.valeNoAmbiente(ambiente)) o,
    ];
    // Com o aparelho já escolhido, as opções dos outros campos (funcionamento…) seguem ele.
    if (aparelhoEscolhido.trim().isNotEmpty && c.id != 'aparelho') {
      return semEscondidas([
        for (final o in c.opcoes)
          if (o.serveA(aparelhoEscolhido) && !o.excluidaPara(aparelhoEscolhido)) o,
      ]);
    }
    if (nomeItem.trim().isEmpty || !campos.any((x) => x.opcoes.any((o) => o.itens.isNotEmpty))) {
      return semEscondidas(c.opcoes);
    }
    if (!reconhece(nomeItem)) return semEscondidas(c.opcoes);
    return semEscondidas([
      for (final o in c.opcoes)
        if (o.serveA(nomeItem) && !o.excluidaPara(nomeItem)) o,
    ]);
  }

  /// O nome do item casa com alguma opção que tem `itens` (Tiago, 03/11/2026: vale em toda ficha, não só
  /// no aparelho): "Persiana" reconhece as persianas, "Extintor" os extintores. Nome genérico não reconhece.
  bool reconhece(String nomeItem) {
    if (nomeItem.trim().isEmpty) return false;
    return campos.any((x) => x.opcoes.any((o) => o.itens.isNotEmpty && o.serveA(nomeItem)));
  }

  /// O campo vale para este item? Campo com `itens` (capacidade, gás) só aparece quando o aparelho escolhido
  /// ou o nome do item casa com eles.
  bool campoServe(Campo c, String nomeItem, {String aparelhoEscolhido = ''}) {
    if (c.itens.isEmpty) return true;
    final teste = Opcao('', itens: c.itens);
    if (aparelhoEscolhido.trim().isNotEmpty) return teste.serveA(aparelhoEscolhido);
    // Nome genérico ("Eletrodomésticos"): o campo aparece depois de escolher o aparelho.
    return teste.serveA(nomeItem);
  }

  /// Aparece na tela? Vale [visivel], e campo legado só com resposta já dada.
  bool mostrar(Campo c, Map<String, Object?> respostas) =>
      visivel(c, respostas) && (!c.legado || _temValor(respostas[c.id]));

  /// Paleta do campo de cor com estas respostas: a primeira regra `paleta_se`
  /// que casa, senão `paleta`. `null` = o material já define a cor (vidro,
  /// inox, alumínio natural…) e o campo não aparece.
  String? paletaDe(Campo c, Map<String, Object?> respostas) {
    var p = c.paleta;
    for (final r in c.paletaSe) {
      if (r.casa(respostas)) {
        p = r.paleta;
        break;
      }
    }
    return p == paletaNenhuma ? null : p;
  }

  /// Cores de uma paleta sem marca ([paletaTinta] fica com as marcas: vazio aqui).
  List<CorPaleta> coresDaPaleta(String paleta) => paletasItem[paleta] ?? paletasItem['simples'] ?? const [];
}

/// Cores que não existem em certos itens (Tiago, 30/10/2026): "bege" não existe em parede, teto, porta e janela — a
/// mais parecida é "areia" (mesmo tom nas cartelas). A IA troca do mesmo jeito (functions/_compartilhado/padrao.ts).
const coresForaDoItem = <String, Set<String>>{
  'parede': {'bege'},
  'teto': {'bege'},
  'porta': {'bege'},
  'janela': {'bege'},
};

/// Puro: as [cores] que o item [fichaId] pode usar (tira as de [coresForaDoItem]).
List<CorPaleta> coresDaFicha(String fichaId, List<CorPaleta> cores) {
  final fora = coresForaDoItem[fichaId];
  if (fora == null) return cores;
  return [for (final c in cores) if (!fora.contains(c.nome.trim().toLowerCase())) c];
}

class CorPaleta {
  final String nome;
  final String hex;
  const CorPaleta(this.nome, this.hex);
}

/// Conjunto de fichas, paletas de cores e termos oficiais.
class Fichas {
  final int versao;
  final Map<String, List<CorPaleta>> paletas;

  /// Paletas sem marca por tipo de item (piso, loucas, metais, madeira, simples).
  final Map<String, List<CorPaleta>> paletasItem;
  final Map<String, Ficha> fichas;
  final Map<String, List<String>> estadosOficiais;
  final Map<String, String> sinonimos;
  late final List<(String, Ficha)> _palavras = [
    for (final f in fichas.values)
      for (final p in f.palavras) (_chave(p), f),
  ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));

  Fichas._(this.versao, this.paletas, this.paletasItem, this.fichas, this.estadosOficiais, this.sinonimos);

  factory Fichas.deJson(String texto) {
    final j = jsonDecode(texto) as Map<String, dynamic>;
    Map<String, List<CorPaleta>> lerPaletas(Object? m) => ((m as Map<String, dynamic>?) ?? const {}).map(
      (nome, l) => MapEntry(nome, [
        for (final c in (l as List<dynamic>).cast<Map<String, dynamic>>())
          CorPaleta(c['nome'] as String, c['hex'] as String),
      ]),
    );
    final paletas = lerPaletas(j['paletas']);
    final paletasItem = lerPaletas(j['paletas_item']);
    final fichas = (j['fichas'] as Map<String, dynamic>).map(
      (id, f) => MapEntry(id, Ficha.deJson(id, f as Map<String, dynamic>, paletasItem: paletasItem)),
    );
    final estados = ((j['estados_oficiais'] as Map<String, dynamic>?) ?? const {}).map(
      (k, v) => MapEntry(k, (v as List<dynamic>).cast<String>()),
    );
    final sinonimos = ((j['sinonimos'] as Map<String, dynamic>?) ?? const {}).cast<String, String>();
    return Fichas._((j['versao'] as num?)?.toInt() ?? 1, paletas, paletasItem, fichas, estados, sinonimos);
  }

  /// Marcas na ordem do arquivo (a tela mostra "Outra" no fim para digitar).
  List<String> get marcas => paletas.keys.toList();

  Ficha get generica => fichas['generica'] ?? const Ficha(id: 'generica', nome: 'Item', campos: []);

  /// Ficha de um item pelo nome: primeiro pela lista "aplica" (nome exato,
  /// sem acento/maiúscula e sem número no fim), depois por palavra-chave
  /// contida no nome (a mais longa vence: "Portão" antes de "Porta"),
  /// e por fim a genérica.
  Ficha fichaPara(String nomeItem) => _fichaPorNome[nomeItem] ??= _acharFicha(nomeItem);

  /// A tela pergunta a ficha do item muitas vezes por toque: guarda a resposta por nome.
  final Map<String, Ficha> _fichaPorNome = {};

  Ficha _acharFicha(String nomeItem) {
    final n = _chave(nomeItem.replaceAll(RegExp(r'\s+\d+$'), ''));
    if (n.isEmpty) return generica;
    for (final f in fichas.values) {
      if (f.aplica.any((a) => _chave(a) == n)) return f;
    }
    for (final (p, f) in _palavras) {
      if (n.contains(p)) return f;
    }
    return generica;
  }

  /// Frase usando os sinônimos deste arquivo ("usado" → "em bom estado").
  String comporFrase(Ficha ficha, Map<String, Object?> respostas) => _compor(ficha, respostas, sinonimos);
}

/// Item novo já começa com o tipo/aparelho do próprio nome (Tiago, 03/11/2026): "Armário aéreo" vem com
/// "armário aéreo" marcado, "Geladeira" com "geladeira". Só preenche o que está vazio.
Map<String, Object?> comTipoPeloNome(Ficha f, String nomeItem, Map<String, Object?> r) {
  final n = _chave(nomeItem.replaceAll(RegExp(r'\s+\d+$'), ''));
  if (n.isEmpty) return r;
  for (final id in const ['aparelho', 'tipo']) {
    final c = f.campo(id);
    if (c == null || c.tipo != TipoCampo.escolha || _temValor(r[id])) continue;
    for (final o in c.opcoes) {
      if (_chave(o.valor) == n) return {...r, id: o.valor};
    }
  }
  return r;
}

/// Trocou o acabamento para verniz, laca, natural… (Tiago, 03/11/2026): a pintura e o tipo de tinta
/// que estavam marcados deixam de valer e saem, senão escondem o estado do material.
Map<String, Object?> limparAoTrocarAcabamento(Map<String, Object?> r, String mudou) {
  final v = '${r[mudou] ?? ''}'.trim();
  if (v.isEmpty) return r;
  if (mudou == 'acabamento_base' && v != 'pintura') {
    return {...r}..remove('pintura')..remove('acabamento')..remove('tinta')..remove('linha');
  }
  if (mudou == 'acabamento_madeira' && v != 'pintado' && !const ['sinteco', 'verniz', 'cera', 'óleo'].contains(v)) {
    return {...r}..remove('pintura')..remove('tinta')..remove('linha')..remove('acabamento');
  }
  return r;
}

// ---------------------------------------------------------------- frase

/// Monta a descrição do item no padrão Renova, na ordem da ficha.
///
/// Respostas por tipo de campo: escolha/texto → String; multi → lista de String;
/// cor → {'marca','nome','hex'} (ou String); contagem → {'tomada': 2};
/// simnao → 'sim'/'não'/'sem teste' (ou bool); numero → num.
String comporFrase(Ficha ficha, Map<String, Object?> respostas, {Map<String, String> sinonimos = sinonimosPadrao}) =>
    _compor(ficha, respostas, sinonimos);

/// Sinônimos usados quando não há arquivo carregado (mesmos do JSON).
const sinonimosPadrao = <String, String>{
  'usado': 'em bom estado',
  'usada': 'em bom estado',
  'usados': 'em bom estado',
  'bom': 'em bom estado',
  'ok': 'em bom estado',
  'em ordem': 'em bom estado',
  'desgastado': 'com desgastes',
  'desgastada': 'com desgastes',
  'quebrado': 'danificado',
  'quebrada': 'danificado',
  'sem testar': 'sem teste',
};

String _compor(Ficha ficha, Map<String, Object?> respostas, Map<String, String> sinonimos) {
  final fem = _femininoDaFicha(ficha, respostas);
  final sb = StringBuffer();
  final usados = <String>{};
  final grupos = <String>{};
  bool valendo(String id) {
    final c = ficha.campo(id);
    return c != null && ficha.visivel(c, respostas) && _temValor(respostas[id]);
  }

  for (final id in ficha.ordem) {
    if (usados.contains(id)) continue;
    final campo = ficha.campo(id);
    if (campo == null || !ficha.visivel(campo, respostas)) continue;
    if (campo.omiteSe.any((o) {
      final outro = ficha.campo(o);
      return _temValor(respostas[o]) && (outro == null || ficha.visivel(outro, respostas));
    })) {
      continue;
    }
    final outro = campo.concordaCom;
    final femCampo = outro != null && _temValor(respostas[outro]) ? _palavraFeminina('${respostas[outro]}') : fem;
    var t = _valorNaFrase(campo, respostas[id], femCampo, sinonimos);
    if (t.isEmpty) continue;
    var modelo = campo.frase;
    if (campo.fraseSingular != null && _numero(respostas[id]) == 1) modelo = campo.fraseSingular!;
    if (campo.tipo == TipoCampo.escolha) {
      final s = '${respostas[id]}'.trim();
      final propria = campo.opcao(sinonimos[s.toLowerCase()] ?? s)?.frase;
      if (propria != null) modelo = propria;
    }
    // Irmão com a mesma resposta sai junto, no plural: "maçaneta e fechadura novas".
    final irmao = campo.juntaIgual;
    if (irmao != null && campo.fraseJunta != null && valendo(irmao) &&
        _chave('${respostas[irmao]}') == _chave('${respostas[id]}')) {
      modelo = campo.fraseJunta!;
      usados.add(irmao);
      if (campo.concorda) t = concordar(t, feminino: campo.genero != null ? campo.genero == 'f' : fem, plural: true);
    }
    // Campos embutidos: "com pintura {acabamento} {v}".
    for (final e in campo.embute) {
      final outro = ficha.campo(e);
      var dentro = '';
      if (outro != null && valendo(e)) {
        dentro = _textoEmbutido(outro, respostas[e], fem, sinonimos);
        if (dentro.isNotEmpty) usados.add(e);
      }
      // "{,id}": entra depois de vírgula, só se tiver resposta ("com manchas, próximo à janela").
      // "{e id}": entra com "e", só se tiver resposta ("com vidro incolor e perfis de alumínio").
      modelo = modelo
          .replaceAll('{,$e}', dentro.isEmpty ? '' : ', $dentro')
          .replaceAll('{e $e}', dentro.isEmpty ? '' : ' e $dentro')
          .replaceAll('{$e}', dentro);
    }
    final trecho = modelo.replaceAll('{v}', t).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (trecho.isEmpty) continue;
    if (sb.isNotEmpty) {
      var sep = campo.sep;
      if (campo.sepPalavra != null && !t.trim().contains(' ')) sep = campo.sepPalavra!;
      final g = campo.grupo;
      if (g != null && !grupos.contains(g)) sep = campo.sepGrupo ?? sep;
      sb.write(sep);
    }
    if (campo.grupo != null) grupos.add(campo.grupo!);
    sb.write(trecho);
  }
  if (sb.isEmpty) return '';
  var frase = sb
      .toString()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(RegExp(r'\s+([,;.])'), (m) => m.group(1)!)
      // (replaceAll com r'\$1' escrevia "\$1" no texto: a troca precisa de replaceAllMapped.)
      .replaceAllMapped(RegExp(r'([,;])\s*[,;]'), (m) => m.group(1)!)
      // "Alvenaria com massa corrida e pintura nova", não "com massa corrida com pintura nova".
      .replaceAllMapped(RegExp(r'\bcom (massa corrida|textura projetada|textura|grafiato|reboco|chapisco) com pintura\b'),
          (m) => 'com ${m.group(1)} e pintura')
      // Inox é material, não cor (Tiago, 02/11/2026: "geladeira em inox", não "na cor inox").
      .replaceAllMapped(RegExp(r'\bna cor (inox|aço inox|inox escovado|aço escovado)\b', caseSensitive: false), (m) => 'em ${m.group(1)}')
      .trim();
  frase = frase.replaceAll(RegExp(r'^[,;]\s*'), '').replaceAll(RegExp(r'\s*[,;]+$'), '');
  if (frase.isEmpty) return '';
  frase = frase[0].toUpperCase() + frase.substring(1);
  if (!RegExp(r'[.!?]$').hasMatch(frase)) frase = '$frase.';
  return frase;
}

/// Texto de um campo dentro da frase de outro: opção com `embutido`
/// (escolha) ou as respostas juntas (multi). Sem isso, não embute ('').
String _textoEmbutido(Campo c, Object? v, bool fem, Map<String, String> sinonimos) {
  if (c.tipo == TipoCampo.multi) return _valorNaFrase(c, v, fem, sinonimos);
  if (c.tipo != TipoCampo.escolha) return '';
  final s = '$v'.trim();
  return c.opcao(sinonimos[s.toLowerCase()] ?? s)?.embutido ?? '';
}

String _valorNaFrase(Campo c, Object? v, bool femFicha, Map<String, String> sinonimos) {
  if (!_temValor(v)) return '';
  switch (c.tipo) {
    case TipoCampo.escolha:
    case TipoCampo.texto:
      // Resposta antiga em lista (o campo era de várias escolhas): junta com espaço.
      var s = v is List ? _listaAntiga(c, v) : '$v'.trim();
      if (_ehPadrao(s)) return '';
      s = sinonimos[s.toLowerCase()] ?? s;
      final o = c.opcao(s);
      if (o?.texto != null) {
        // Texto de uma palavra também concorda: "laqueado" → porta "laqueada".
        if (!c.concorda) return o!.texto!;
        s = o!.texto!;
      }
      if (c.concorda) {
        final fem = c.genero != null ? c.genero == 'f' : femFicha;
        s = concordar(s, feminino: fem, plural: c.plural);
      }
      return s;
    case TipoCampo.multi:
      final lista = [
        for (final x in (v is List ? v : [v]))
          if (_temValor(x) && !_ehPadrao('$x')) '$x'.trim(),
      ];
      int pos(String s) {
        final i = c.opcoes.indexWhere((o) => _chave(o.valor) == _chave(s));
        return i < 0 ? c.opcoes.length : i;
      }

      final ordenada = [...lista]..sort((a, b) => pos(a).compareTo(pos(b)));
      final textos = [for (final s in ordenada) c.opcao(s)?.texto ?? s].where((s) => s.isNotEmpty).toList();
      return c.juntar == 'espaco' ? textos.join(' ') : juntarLista(textos);
    case TipoCampo.cor:
      return corNaFrase(v);
    case TipoCampo.contagem:
      if (v is! Map) return '';
      final entradas = [
        for (final e in v.entries)
          if (_numero(e.value) != null && _numero(e.value)! > 0) ('${e.key}', _numero(e.value)!.round()),
      ];
      int pos(String s) {
        final i = c.opcoes.indexWhere((o) => _chave(o.valor) == _chave(s));
        return i < 0 ? c.opcoes.length : i;
      }

      entradas.sort((a, b) => pos(a.$1).compareTo(pos(b.$1)));
      return juntarLista([
        for (final (nome, n) in entradas)
          quantificar(n, nome, plural: c.opcao(nome)?.plural, genero: c.opcao(nome)?.genero),
      ]);
    case TipoCampo.simnao:
      final r = _simNao(v);
      if (r == null) return '';
      return c.textos[r] ??
          (r == 'sim'
              ? 'sim'
              : r == 'nao'
              ? 'não'
              : 'sem teste');
    case TipoCampo.numero:
      final n = _numero(v);
      if (n == null) return '';
      if (c.unidade != null && n == n.roundToDouble()) {
        return quantificar(n.round(), c.unidade!, plural: c.unidadePlural, genero: c.genero);
      }
      final s = n == n.roundToDouble() ? '${n.round()}' : '$n'.replaceAll('.', ',');
      return '$s${c.sufixo}';
  }
}

/// Resposta antiga em lista num campo de uma escolha só: na ordem das opções, separada por espaço
/// (["premium", "látex"] → "látex premium").
String _listaAntiga(Campo c, List<dynamic> v) {
  int pos(String s) {
    final i = c.opcoes.indexWhere((o) => _chave(o.valor) == _chave(s));
    return i < 0 ? c.opcoes.length : i;
  }

  final l = [for (final x in v) if (_temValor(x)) '$x'.trim()]..sort((a, b) => pos(a).compareTo(pos(b)));
  return l.join(' ');
}

/// "a", "a e b", "a, b e c".
String juntarLista(List<String> itens) {
  final l = itens.where((s) => s.trim().isNotEmpty).toList();
  if (l.isEmpty) return '';
  if (l.length == 1) return l.first;
  return '${l.sublist(0, l.length - 1).join(', ')} e ${l.last}';
}

/// 2, "tomada" → "duas tomadas"; 1, "interruptor" → "um interruptor"; 12 → "12 tomadas".
String quantificar(int n, String palavra, {String? plural, String? genero}) {
  final fem = genero != null ? genero == 'f' : _palavraFeminina(palavra);
  final nome = n == 1 ? palavra : (plural ?? pluralizar(palavra));
  return '${porExtenso(n, feminino: fem)} $nome';
}

/// Plural simples da primeira palavra ("spot de embutir" → "spots de embutir").
String pluralizar(String s) => pluralNome(s);

/// Concordância simples de estado/adjetivo de uma palavra: novo → nova(s),
/// danificado → danificada(s), polido → polida. Expressões ("em bom estado",
/// "com desgastes") ficam como estão.
String concordar(String valor, {required bool feminino, bool plural = false}) {
  final s = valor.trim();
  if (s.contains(' ')) return s;
  var r = s;
  if (feminino && r.endsWith('o')) r = '${r.substring(0, r.length - 1)}a';
  if (plural && !r.endsWith('s')) r = '${r}s';
  return r;
}

/// Texto da cor: marca de tinta → "Papel Picado (Suvinil)"; genérica ou
/// digitada → só o nome ("branca", "Verde Musgo"); "Não se aplica" → nada.
String descreverCor(Object? v) {
  if (v == null) return '';
  if (v is String) return _chave(v) == _chave(corNaoSeAplica) ? '' : v.trim();
  if (v is Map) {
    final nome = '${v['nome'] ?? ''}'.trim();
    final marca = '${v['marca'] ?? ''}'.trim();
    if (nome.isEmpty || _chave(nome) == _chave(corNaoSeAplica)) return '';
    if (marca.isEmpty || const ['genericas', 'generica', 'outra', 'outras', 'manual'].contains(_chave(marca))) {
      return nome;
    }
    return '$nome ($marca)';
  }
  return '$v';
}

/// Cor como a Renova escreve no laudo: nome em minúsculas e a marca depois
/// ("na cor papel picado da Suvinil", "na cor algodão egípcio", "na cor
/// verde musgo"). Códigos ("SW 7005") e siglas ficam como estão.
String corNaFrase(Object? v) {
  final nome = v is Map ? '${v['nome'] ?? ''}'.trim() : '${v ?? ''}'.trim();
  final marca = v is Map ? '${v['marca'] ?? ''}'.trim() : '';
  if (nome.isEmpty || _chave(nome) == _chave(corNaoSeAplica)) return '';
  final minusculo = nome
      .split(' ')
      .map((p) => p.length > 1 && p == p.toUpperCase() || RegExp(r'\d').hasMatch(p) ? p : p.toLowerCase())
      .join(' ');
  if (marca.isEmpty || const ['genericas', 'generica', 'outra', 'outras', 'manual'].contains(_chave(marca))) {
    return minusculo;
  }
  return '$minusculo da $marca';
}

/// Resposta de cor pronta para guardar.
Map<String, String> corEscolhida({required String marca, required String nome, String? hex}) => {
  'marca': marca,
  'nome': nome,
  'hex': ?hex,
};

// ---------------------------------------------------------------- reparos

/// Quanto tem e onde fica o defeito: detalham o defeito na frase, não são defeitos.
const detalhesDoDefeito = {'defeitos_quanto', 'defeitos_local'};

/// Defeitos marcados, para a seção "Sugestão de reparos".
///
/// Sem [ficha]: lê as respostas cujo id é `defeitos` (ou começa com
/// `defeitos`/termina com `_defeitos`). Com [ficha]: usa os campos marcados
/// como defeito e acrescenta os alertas dos campos com resposta negativa
/// (não funciona, danificado, com vazamento…).
List<String> defeitosDe(Map<String, Object?> respostas, {Ficha? ficha}) {
  final saida = <String>[];
  void add(Object? v) {
    for (final x in (v is List ? v : [v])) {
      final s = '${x ?? ''}'.trim();
      if (s.isNotEmpty && !saida.contains(s)) saida.add(s);
    }
  }

  if (ficha == null) {
    for (final e in respostas.entries) {
      if (detalhesDoDefeito.contains(e.key)) continue;
      if (e.key == 'defeitos' || e.key.startsWith('defeitos') || e.key.endsWith('_defeitos')) add(e.value);
    }
    return saida;
  }
  for (final c in ficha.campos) {
    final v = respostas[c.id];
    if (!_temValor(v) || !ficha.visivel(c, respostas)) continue;
    if (c.defeito) {
      add(v);
    } else if (c.alerta != null && _negativo(c, v)) {
      add(c.alerta);
    } else if (c.tipo == TipoCampo.escolha && _chave('$v') == 'danificado') {
      // Sem alerta próprio: "fechadura danificada", "porta danificada".
      final doItem = c.id.startsWith('estado');
      final quem = doItem
          ? (ficha.sujeito ?? ficha.nome)
          : c.rotulo.replaceFirst(RegExp(r'^Estado d[aoe]s? ', caseSensitive: false), '');
      final fem = c.genero != null
          ? c.genero == 'f'
          : (doItem ? _femininoDaFicha(ficha, respostas) : _palavraFeminina(quem));
      add('${quem.toLowerCase()} ${concordar('danificado', feminino: fem, plural: c.plural)}');
    }
  }
  return saida;
}

bool _negativo(Campo c, Object? v) {
  if (c.tipo == TipoCampo.simnao) return _simNao(v) == 'nao';
  final s = _chave('$v');
  if (c.opcao('$v')?.negativo ?? false) return true;
  return s == _chave('não funciona') || s == _chave('danificado') || s == _chave('danificada');
}

// ---------------------------------------------------------------- JSON

/// Respostas → texto JSON para guardar no banco (vazios são descartados).
String respostasParaJson(Map<String, Object?> respostas) => jsonEncode({
  for (final e in respostas.entries)
    if (_temValor(e.value)) e.key: e.value,
});

/// Texto JSON do banco → respostas ('' ou inválido → mapa vazio).
Map<String, Object?> respostasDeJson(String? texto) {
  if (texto == null || texto.trim().isEmpty) return {};
  try {
    final j = jsonDecode(texto);
    return j is Map ? j.cast<String, Object?>() : {};
  } on FormatException {
    return {};
  }
}

// ---------------------------------------------------------------- apoio

bool _temValor(Object? v) {
  if (v == null) return false;
  if (v is String) return v.trim().isNotEmpty;
  if (v is List) return v.any(_temValor);
  if (v is Map) return v.values.any((x) => x is num ? x > 0 : _temValor(x));
  return true;
}

bool _ehPadrao(String s) => _chave(s) == 'padrao';

num? _numero(Object? v) => v is num ? v : num.tryParse('${v ?? ''}'.replaceAll(',', '.'));

String? _simNao(Object? v) {
  if (v is bool) return v ? 'sim' : 'nao';
  final s = _chave('${v ?? ''}');
  if (s == 'sim' || s == 'true') return 'sim';
  if (s == 'nao' || s == 'false') return 'nao';
  if (s == 'semteste') return 'sem_teste';
  return null;
}

bool _femininoDaFicha(Ficha f, Map<String, Object?> respostas) {
  if (f.genero != null) return f.genero == 'f';
  final cc = f.concordaCom;
  if (cc != null) {
    final v = respostas[cc];
    if (_temValor(v) && !_ehPadrao('$v')) {
      final o = f.campo(cc)?.opcao('$v');
      if (o?.genero != null) return o!.genero == 'f';
      return _palavraFeminina('$v');
    }
  }
  if (f.sujeito != null) return _palavraFeminina(f.sujeito!);
  return false;
}

bool _palavraFeminina(String s) => palavraFeminina(s);

const _acentos = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'é': 'e',
  'ê': 'e',
  'í': 'i',
  'ó': 'o',
  'ô': 'o',
  'õ': 'o',
  'ú': 'u',
  'ü': 'u',
  'ç': 'c',
};

/// Minúsculas, sem acento e espaços normalizados — para comparar nomes.
String _chave(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().trim().split('')) {
    b.write(_acentos[ch] ?? ch);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ');
}
