import 'fichas.dart';
import 'redator.dart' show porExtenso;

/// Itens na composição do item (tomadas, interruptores, luminárias, ralo…),
/// cada um com quantidade, material e até três estados (conservação, completo?
/// e funcionamento) — "duas tomadas de plástico em bom estado, completas,
/// funcionando". Ficam guardados nas respostas da ficha, na chave [chaveComponentes].
const chaveComponentes = '_componentes';

/// Defeitos guardados no item (vindos da IA), para a Sugestão de reparos.
const chaveDefeitos = '_defeitos';

/// Ajustes do vistoriador na Sugestão de reparos: reparo trocado ou removido
/// (`{chave: {reparo, removido}}`) e reparos acrescentados à mão.
const chaveAjustesReparo = '_reparos';
const chaveReparosManuais = '_reparos_manuais';

/// Parte do componente com um problema próprio: "2 gavetas encostando nos
/// trilhos" (de 10 gavetas em bom estado). Sai na frase como "…, sendo duas
/// encostando nos trilhos" e vira reparo.
class ExcecaoComponente {
  final int quantidade;
  final String problema;

  const ExcecaoComponente({this.quantidade = 1, required this.problema});

  factory ExcecaoComponente.deJson(Map<String, Object?> j) => ExcecaoComponente(
    quantidade: ((j['quantidade'] as num?)?.toInt() ?? 1).clamp(1, 9999).toInt(),
    problema: '${j['problema'] ?? ''}'.trim(),
  );

  Map<String, Object?> paraJson() => {'quantidade': quantidade, 'problema': problema};

  String get chave => '$quantidade|${problema.toLowerCase()}';
}

class Componente {
  final String nome;
  final int quantidade;
  final String material;

  /// Conservação: '' | novo | em bom estado | com desgastes | danificado.
  /// (Dados antigos podiam trazer aqui o funcionamento — ver [conservacao].)
  final String estado;

  /// '' | completo | incompleto | faltando peça.
  final String completude;

  /// '' | funcionando | não funciona | sem teste.
  final String funcionamento;

  /// Só em peça de iluminação ([ehIluminacao]): '' | LED | incandescente | fluorescente compacta |
  /// fluorescente tubular | dicroica | sem lâmpada (Tiago, 02/11/2026: todo ponto de luz diz a lâmpada).
  final String lampada;
  final String obs;

  /// Problemas particulares de parte das unidades (ver [ExcecaoComponente]).
  final List<ExcecaoComponente> excecoes;

  const Componente({
    required this.nome,
    this.quantidade = 1,
    this.material = '',
    this.estado = '',
    this.completude = '',
    this.funcionamento = '',
    this.lampada = '',
    this.obs = '',
    this.excecoes = const [],
  });

  factory Componente.deJson(Map<String, Object?> j) => Componente(
    nome: '${j['nome'] ?? ''}'.trim(),
    quantidade: (j['quantidade'] as num?)?.toInt() ?? 1,
    material: '${j['material'] ?? ''}'.trim(),
    estado: '${j['estado'] ?? ''}'.trim(),
    completude: '${j['completude'] ?? ''}'.trim(),
    funcionamento: '${j['funcionamento'] ?? ''}'.trim(),
    lampada: '${j['lampada'] ?? ''}'.trim(),
    obs: '${j['obs'] ?? ''}'.trim(),
    excecoes: [
      for (final e in (j['excecoes'] as List?) ?? const [])
        if (e is Map && '${e['problema'] ?? ''}'.trim().isNotEmpty) ExcecaoComponente.deJson(e.cast<String, Object?>()),
    ],
  ).normalizado;

  /// Conservação de fato: o [estado] sem os valores de funcionamento que os
  /// dados antigos (e a contagem da IA) guardavam no mesmo campo.
  String get conservacao => funcionamentoComponente.contains(estado) ? '' : estado;

  /// Funcionamento de fato: o campo próprio ou, em dado antigo, o que veio no [estado].
  String get funcionamentoEfetivo =>
      funcionamento.isNotEmpty ? funcionamento : (funcionamentoComponente.contains(estado) ? estado : '');

  /// Cópia com o funcionamento antigo tirado do [estado] e posto no lugar certo.
  Componente get normalizado => conservacao == estado && funcionamentoEfetivo == funcionamento
      ? this
      : Componente(
          nome: nome,
          quantidade: quantidade,
          material: material,
          estado: conservacao,
          completude: completude,
          funcionamento: funcionamentoEfetivo,
          lampada: lampada,
          obs: obs,
          excecoes: excecoes,
        );

  Map<String, Object?> paraJson() {
    final n = normalizado;
    return {
      'nome': n.nome,
      'quantidade': n.quantidade,
      if (n.material.isNotEmpty) 'material': n.material,
      if (n.estado.isNotEmpty) 'estado': n.estado,
      if (n.completude.isNotEmpty) 'completude': n.completude,
      if (n.funcionamento.isNotEmpty) 'funcionamento': n.funcionamento,
      if (n.lampada.isNotEmpty) 'lampada': n.lampada,
      if (n.obs.isNotEmpty) 'obs': n.obs,
      if (n.excecoes.isNotEmpty) 'excecoes': [for (final e in n.excecoes) e.paraJson()],
    };
  }

  Componente copiar({
    String? nome,
    int? quantidade,
    String? material,
    String? estado,
    String? completude,
    String? funcionamento,
    String? lampada,
    String? obs,
    List<ExcecaoComponente>? excecoes,
  }) {
    final n = normalizado;
    return Componente(
      nome: nome ?? n.nome,
      quantidade: quantidade ?? n.quantidade,
      material: material ?? n.material,
      estado: estado ?? n.estado,
      completude: completude ?? n.completude,
      funcionamento: funcionamento ?? n.funcionamento,
      lampada: lampada ?? n.lampada,
      obs: obs ?? n.obs,
      excecoes: excecoes ?? n.excecoes,
    ).normalizado;
  }

  bool get temDefeito =>
      excecoes.isNotEmpty ||
      estadosComDefeito.contains(conservacao) ||
      estadosComDefeito.contains(completude) ||
      estadosComDefeito.contains(funcionamentoEfetivo);

  /// Qualificadores já concordados, na ordem conservação, completude,
  /// funcionamento: ["em bom estado", "completas", "funcionando"].
  /// Com [soDefeitos], só os que indicam problema.
  List<String> qualificadores({bool soDefeitos = false}) => [
    for (final v in [conservacao, completude])
      if (v.isNotEmpty && (!soDefeitos || estadosComDefeito.contains(v))) _concordarEstado(v, nome, quantidade),
    if (!soDefeitos && lampada.isNotEmpty) textoLampada(lampada, quantidade),
    if (funcionamentoNaFrase.isNotEmpty && (!soDefeitos || estadosComDefeito.contains(funcionamentoNaFrase)))
      _concordarEstado(funcionamentoNaFrase, nome, quantidade),
  ];

  /// Sem lâmpada não dá para testar: o funcionamento não sai.
  String get funcionamentoNaFrase => lampada == semLampada ? '' : funcionamentoEfetivo;

  /// "2 tomadas · plástico · em bom estado · completas · funcionando"
  String get resumo => [
    '$quantidade ${quantidade > 1 ? pluralizar(nome) : nome}',
    if (material.isNotEmpty) material,
    ...qualificadores(),
    if (excecoes.isNotEmpty) (quantidade == 1 ? concordarProblema(excecoes.first.problema, nome, 1) : 'sendo ${fraseExcecoes(this)}'),
    if (obs.isNotEmpty) obs,
  ].join(' · ');
}

const materiaisComponente = [
  'plástico',
  'acrílico',
  'louça',
  'metal',
  'alumínio',
  'inox',
  'cromado',
  'vidro',
  'madeira',
  'MDF',
  'gesso',
  'cerâmica',
  'granito',
  'PVC',
];

/// Conservação (um só).
const conservacaoComponente = ['novo', 'em bom estado', 'com desgastes', 'danificado'];

/// Completo? (opcional, um só).
const completudeComponente = ['completo', 'incompleto', 'faltando peça'];

/// Funcionamento (opcional, um só).
const funcionamentoComponente = ['funcionando', 'não funciona', 'sem teste'];

/// Todos os valores possíveis, nos três grupos (mantido para quem já usava).
const estadosComponente = [...conservacaoComponente, ...completudeComponente, ...funcionamentoComponente];

const estadosComDefeito = {
  'danificado', 'incompleto', 'faltando peça', 'não funciona', //
  'enroscando', 'arrastando', 'com dificuldade de uso', 'vazando', 'entupido', 'não gela',
};

/// Funcionamento de peça que corre ou abre (gaveta, trilho, porta de armário…):
/// não é "funcionando", é se corre/abre sem dificuldade.
const funcionamentoCorrendo = ['correndo bem', 'enroscando', 'com dificuldade de uso'];
const funcionamentoAbrindo = ['abrindo e fechando bem', 'arrastando', 'com dificuldade de uso'];

/// Lâmpada da peça de iluminação (apostila: LED, incandescente, fluorescente compacta e tubular, dicroica).
const semLampada = 'sem lâmpada';
const tiposLampada = ['LED', 'incandescente', 'fluorescente compacta', 'fluorescente tubular', 'dicroica', semLampada];

/// Ponto de luz que leva lâmpada: luminária, spot, plafon, lustre, pendente, arandela, ventilador de teto…
bool ehIluminacao(String nome) {
  final n = nome.toLowerCase();
  if (n.startsWith('lâmpada') || n.startsWith('lampada') || n.startsWith('bocal')) return false;
  return const [
    'luminária', 'luminaria', 'spot', 'plafon', 'plafom', 'lustre', 'pendente', 'arandela', 'ventilador de teto',
    'refletor', 'balizador', 'abajur', 'luz de', 'calha de luz', 'trilho eletrificado', 'painel de led', 'globo',
  ].any(n.contains);
}

/// "com lâmpada de LED" / "com lâmpadas incandescentes" / "sem lâmpada" (concorda com a quantidade).
String textoLampada(String tipo, int quantidade) {
  final plural = quantidade > 1;
  if (tipo == semLampada) return plural ? 'sem lâmpadas' : semLampada;
  final l = plural ? 'lâmpadas' : 'lâmpada';
  final t = switch (tipo) {
    'LED' => 'de LED',
    'incandescente' => plural ? 'incandescentes' : 'incandescente',
    'fluorescente compacta' => plural ? 'fluorescentes compactas' : 'fluorescente compacta',
    'fluorescente tubular' => plural ? 'fluorescentes tubulares' : 'fluorescente tubular',
    'dicroica' => plural ? 'dicroicas' : 'dicroica',
    _ => tipo,
  };
  return 'com $l $t';
}

/// Batente e guarnição são estrutura fixa: não "funcionam" nem "estão completos";
/// descrevem-se por material e conservação, e podem seguir o padrão da porta.
const padraoDaPorta = 'no mesmo padrão da porta';

bool ehEstruturaFixa(String nome) {
  final n = nome.toLowerCase();
  return ['batente', 'guarnição', 'guarnicao', 'alizar', 'marco'].any(n.startsWith);
}

const materiaisEstrutura = ['madeira', 'MDF', 'metal', 'alumínio', 'PVC'];

List<String> conservacoesPara(String nome) =>
    ehEstruturaFixa(nome) ? [padraoDaPorta, ...conservacaoComponente] : conservacaoComponente;

List<String> materiaisDaPeca(String nome) => ehEstruturaFixa(nome) ? materiaisEstrutura : materiaisComponente;

/// Dreno, ralo e sifão: o que importa é se vaza ou entope.
const funcionamentoEscoando = ['sem vazamento', 'vazando', 'entupido'];

/// Geladeira e afins: o que importa é se gela.
const funcionamentoGelando = ['gelando', 'não gela', 'sem teste'];

/// As opções de funcionamento que fazem sentido para a peça.
List<String> funcionamentosPara(String nome) {
  final n = nome.toLowerCase();
  bool tem(List<String> ps) => ps.any(n.contains);
  if (tem(['geladeira', 'freezer', 'frigobar', 'refrigerador', 'ar condicionado', 'ar-condicionado', 'split', 'evaporadora', 'condensadora', 'bebedouro'])) {
    return funcionamentoGelando;
  }
  if (tem(['dreno', 'ralo', 'sifão', 'calha'])) return funcionamentoEscoando;
  if (tem(['gaveta', 'corrediça', 'trilho', 'roldana', 'correr'])) return funcionamentoCorrendo;
  if (tem(['porta', 'folha', 'dobradiça', 'janela'])) return funcionamentoAbrindo;
  return funcionamentoComponente;
}

/// Problemas mais comuns por tipo de peça, para o vistoriador tocar em vez de digitar.
List<String> problemasComuns(String nome) {
  final n = nome.toLowerCase();
  bool tem(List<String> ps) => ps.any(n.contains);
  if (tem(['gaveta'])) return ['encostando nos trilhos', 'emperrada', 'sem puxador', 'com corrediça quebrada', 'com fundo solto'];
  if (tem(['porta', 'folha'])) return ['empenada', 'arrastando', 'sem puxador', 'com dobradiça solta', 'com marca de batida'];
  if (tem(['trilho', 'roldana'])) return ['emperrado', 'com roldana quebrada', 'empenado', 'com sujeira'];
  if (tem(['tomada', 'interruptor'])) return ['sem energia', 'solta', 'quebrada', 'sem espelho', 'com marca de queimado'];
  if (tem(['lâmpada', 'spot', 'plafon', 'luminária'])) return ['não acende', 'piscando', 'sem lâmpada', 'com sujeira'];
  if (tem(['torneira', 'registro', 'sifão', 'válvula'])) return ['vazando', 'solto', 'com ferrugem', 'sem acabamento'];
  if (tem(['fechadura', 'maçaneta', 'trinco', 'tranca'])) return ['solta', 'emperrada', 'sem chave', 'com ferrugem'];
  if (tem(['puxador', 'dobradiça', 'corrediça'])) return ['solto', 'quebrado', 'com ferrugem', 'faltando'];
  if (tem(['prateleira', 'nicho'])) return ['empenada', 'sem suporte', 'com marca de umidade', 'lascada'];
  if (tem(['vidro'])) return ['trincado', 'riscado', 'quebrado', 'com mancha'];
  return ['quebrado', 'solto', 'faltando', 'com mancha', 'com ferrugem', 'sem funcionar'];
}

/// Ids dos campos de contagem da ficha que viram a lista de componentes.
///
/// `compartimentos` (portas, gavetas e prateleiras do planejado) e `pecas` (sofá,
/// cama, mesa…) entram aqui para cada peça ter o seu estado e o defeito ligado a ela.
const _camposDeComponentes = {'componentes', 'acessorios', 'luminarias', 'lampadas', 'compartimentos', 'pecas'};

bool ehCampoDeComponentes(Ficha ficha, Campo c) =>
    c.tipo == TipoCampo.contagem && (_camposDeComponentes.contains(c.id) || ficha.id == 'acessorios_banheiro');

/// Contagem antiga (feita antes de as peças terem estado) continua visível e editável.
bool temContagemAntiga(Campo c, Map<String, Object?> respostas) {
  final v = respostas[c.id];
  return v is Map && v.isNotEmpty;
}

/// Sugestões de componentes do item: as da ficha + as mais comuns.
List<String> sugestoesComponentes(Ficha ficha, Ficha generica, {String nomeItem = ''}) {
  final lista = <String>[
    ...ficha.checklist,
    for (final c in ficha.campos)
      if (ehCampoDeComponentes(ficha, c)) ...ficha.opcoesPara(c, nomeItem).map((o) => o.valor),
  ];
  if (lista.isEmpty) {
    for (final c in generica.campos) {
      if (ehCampoDeComponentes(generica, c)) lista.addAll(c.opcoes.map((o) => o.valor));
    }
  }
  return [
    ...{...lista},
  ];
}

List<Componente> componentesDe(Map<String, Object?> respostas) {
  final v = respostas[chaveComponentes];
  if (v is! List) return [];
  return [
    for (final e in v)
      if (e is Map) Componente.deJson(e.cast<String, Object?>()),
  ].where((c) => c.nome.isNotEmpty && c.quantidade > 0).toList();
}

Map<String, Object?> comComponentes(Map<String, Object?> respostas, List<Componente> lista) => {
  ...respostas,
  chaveComponentes: [for (final c in lista) c.paraJson()],
}..removeWhere((k, v) => k == chaveComponentes && (v as List).isEmpty);

bool _feminino(String palavra) {
  final p = palavra.trim().toLowerCase().split(RegExp(r'[\s-]')).first;
  if (p.endsWith('ão') || p == 'sofá') return false;
  return p.endsWith('a') || p.endsWith('ade') || p.endsWith('agem');
}

String _concordarEstado(String estado, String nome, int quantidade) {
  final plural = quantidade > 1;
  if (estado == 'não funciona') {
    if (nome.toLowerCase().startsWith('lâmpada')) return plural ? 'que não acendem' : 'que não acende';
    return plural ? 'que não funcionam' : 'que não funciona';
  }
  if (estado == 'não gela') return plural ? 'que não gelam' : 'que não gela';
  // Gerúndio não varia: "funcionando".
  if (estado.endsWith('ndo')) return estado;
  return concordar(estado, feminino: _feminino(nome), plural: plural);
}

/// Junta linhas iguais em tudo (nome, material, conservação, completude,
/// funcionamento e observação) somando a quantidade.
List<Componente> agrupar(List<Componente> lista) {
  final mapa = <String, Componente>{};
  for (final bruto in lista) {
    final c = bruto.normalizado;
    final k = '${c.nome.toLowerCase()}|${c.material}|${c.estado}|${c.completude}|${c.funcionamento}|${c.lampada}|${c.obs}|'
        '${c.excecoes.map((e) => e.chave).join(',')}';
    final atual = mapa[k];
    mapa[k] = atual == null ? c : atual.copiar(quantidade: atual.quantidade + c.quantidade);
  }
  return mapa.values.toList();
}

/// Frase dos componentes no padrão Renova: quantidade, nome, "completo",
/// material, conservação e, depois da vírgula, funcionamento —
/// "duas tomadas completas de plástico em bom estado, funcionando".
///
/// Nomes diferentes com tudo igual saem juntos, como nos laudos ("cinco
/// interruptores e duas tomadas de plástico em bom estado, funcionando").
/// Grupos diferentes: "a, b e c"; se algum grupo já tem vírgula, separados
/// por ponto e vírgula, para não misturar os estados.
String fraseComponentes(List<Componente> lista) {
  // Mesmo componente que só muda no funcionamento sai numa frase só:
  // "seis tomadas em bom estado, quatro funcionando e duas que não funcionam".
  final mesmos = <String, List<Componente>>{};
  for (final c in _ordenar(agrupar(lista))) {
    mesmos
        .putIfAbsent(
            '${c.nome.toLowerCase()}|${c.material}|${c.estado}|${c.completude}|${c.lampada}|${c.obs}|'
            '${c.excecoes.map((e) => e.chave).join(',')}',
            () => [])
        .add(c);
  }
  final partes = <List<String>>[];
  final grupos = <String, List<Componente>>{};
  final posGrupo = <String, int>{};
  var temIsolada = false;
  for (final m in mesmos.values) {
    if (m.length > 1 && m.every((c) => c.funcionamentoNaFrase.isNotEmpty && c.excecoes.isEmpty)) {
      partes.add([_frasePorFuncionamento(m)]);
      continue;
    }
    for (final c in m) {
      // Com exceções o componente sai sozinho: a(s) peça(s) ruim(ns) viram frase própria.
      final k = '${_familia(c.nome)}|${c.material}|${c.estado}|${c.completude}|${c.funcionamento}|${c.lampada}|${c.obs}|'
          '${c.excecoes.isEmpty ? '' : '${c.nome}|${c.excecoes.map((e) => e.chave).join(',')}'}';
      if (!grupos.containsKey(k)) {
        posGrupo[k] = partes.length;
        partes.add(const []);
      }
      grupos.putIfAbsent(k, () => []).add(c);
    }
  }
  for (final e in grupos.entries) {
    final c = e.value.first;
    if (c.excecoes.isEmpty) {
      partes[posGrupo[e.key]!] = [_fraseGrupo(e.value)];
    } else {
      temIsolada = true;
      partes[posGrupo[e.key]!] = _fraseIsolando(c);
    }
  }
  final todas = [for (final p in partes) ...p];
  if (todas.isEmpty) return '';
  // Com peça isolada, ou vírgulas dentro das partes, separa por ponto e vírgula e
  // fecha com "e": "a, b; c; e d" lê como uma frase só, em vez de itens soltos.
  if (temIsolada || todas.any((p) => p.contains(','))) {
    if (todas.length < 2) return todas.single;
    return '${todas.sublist(0, todas.length - 1).join('; ')}; e ${todas.last}';
  }
  return juntarLista(todas);
}

/// Conjunto bom + cada grupo de peças com problema em frase própria:
/// "oito gavetas em bom estado, correndo bem; duas gavetas encostando nos trilhos; gaveta sem puxador".
List<String> _fraseIsolando(Componente c) {
  final ruins = c.excecoes.fold<int>(0, (s, e) => s + e.quantidade);
  final boas = c.quantidade - ruins;
  // Com o conjunto bom antes, a parte com problema não repete o nome: "e uma solta", "e duas encostando nos trilhos".
  final fem = _feminino(c.nome);
  return [
    if (boas > 0) _fraseGrupo([c.copiar(quantidade: boas, excecoes: const [])]),
    for (final e in c.excecoes)
      boas > 0
          ? '${porExtenso(e.quantidade, feminino: fem)} ${concordarProblema(e.problema, c.nome, e.quantidade)}'
          : '${_qtdNome(e.quantidade, c.nome)} ${concordarProblema(e.problema, c.nome, e.quantidade)}',
  ];
}

/// Uma peça só vai sem numeral ("gaveta"); do segundo em diante conta e pluraliza ("duas gavetas").
String _qtdNome(int n, String nome) => n == 1 ? nome : quantificar(n, nome);

/// Ordem lógica de leitura nos móveis: portas, gavetas, ferragens, depois
/// compartimentos. Nomes fora da lista mantêm a ordem de entrada (rank 100).
const _ordemNomes = [
  'porta', 'gaveta', 'dobradiça', 'corrediça', 'trilho', 'puxador', 'fechadura',
  'prateleira', 'nicho', 'cabideiro', 'maleiro', 'sapateira', 'espelho',
];

int _rank(String nome) {
  final n = nome.toLowerCase();
  for (var i = 0; i < _ordemNomes.length; i++) {
    if (n.startsWith(_ordemNomes[i])) return i;
  }
  return 100;
}

/// Só peças da mesma família saem juntas na frase ("sete portas e uma dobradiça
/// completas" não: porta é estrutura, dobradiça é ferragem).
String _familia(String nome) {
  final r = _rank(nome);
  if (r <= 1) return 'estrutura';
  if (r <= 6) return 'ferragem';
  if (r < 100) return 'compartimento';
  final n = nome.toLowerCase();
  if (n.startsWith('lâmpada') || ehIluminacao(n)) return 'iluminação';
  return 'outros';
}

/// Ordem estável por rank; linhas do mesmo componente ficam coladas.
List<Componente> _ordenar(List<Componente> l) {
  final primeiro = <String, int>{};
  for (var i = 0; i < l.length; i++) {
    primeiro.putIfAbsent(l[i].nome.toLowerCase(), () => i);
  }
  final idx = [for (var i = 0; i < l.length; i++) i];
  idx.sort((a, b) {
    final c = _rank(l[a].nome).compareTo(_rank(l[b].nome));
    if (c != 0) return c;
    final d = primeiro[l[a].nome.toLowerCase()]!.compareTo(primeiro[l[b].nome.toLowerCase()]!);
    return d != 0 ? d : a.compareTo(b);
  });
  return [for (final i in idx) l[i]];
}

String _frasePorFuncionamento(List<Componente> m) {
  final c = m.first;
  final total = m.fold<int>(0, (s, x) => s + x.quantidade);
  final fem = _feminino(c.nome);
  final base = _fraseGrupo([c.copiar(quantidade: total, funcionamento: '')]);
  final cada = [
    for (final x in m)
      '${porExtenso(x.quantidade, feminino: fem)} ${_concordarEstado(x.funcionamentoEfetivo, c.nome, x.quantidade)}',
  ];
  return '$base, ${juntarLista(cada)}';
}


String _fraseGrupo(List<Componente> g) {
  final c = g.first;
  final total = g.fold<int>(0, (s, x) => s + x.quantidade);
  // Mistura de gêneros concorda no masculino ("interruptores e tomadas completos").
  final nomeConcorda = g.every((x) => _feminino(x.nome)) ? g.first.nome : 'item';
  final soLampadas = g.every((x) => x.nome.toLowerCase().startsWith('lâmpada'));
  String q(String v) => _concordarEstado(v, soLampadas ? 'lâmpada' : nomeConcorda, total);
  // Material logo depois do nome: "puxador de inox completo", "duas tomadas de plástico completas".
  final antes = <String>[
    juntarLista([for (final x in g) g.length == 1 ? _qtdNome(x.quantidade, x.nome) : quantificar(x.quantidade, x.nome)]),
    if (c.material.isNotEmpty) _material(c.material, nomeConcorda, total),
    if (c.completude == 'completo') q('completo'),
    if (c.conservacao.isNotEmpty) q(c.conservacao),
  ];
  final depois = <String>[
    if (c.completude.isNotEmpty && c.completude != 'completo') q(c.completude),
    if (c.lampada.isNotEmpty) textoLampada(c.lampada, total),
    if (c.funcionamentoNaFrase.isNotEmpty) q(c.funcionamentoNaFrase),
  ];
  // Sem nenhum qualificador antes, o primeiro vem sem vírgula: "uma lâmpada que não acende".
  final inicio = antes.length == 1 && depois.isNotEmpty ? '${antes.first} ${depois.removeAt(0)}' : antes.join(' ');
  final base = [inicio, ...depois].join(', ');
  final exc = c.excecoes.isEmpty
      ? ''
      : (c.quantidade == 1 ? ', ${concordarProblema(c.excecoes.first.problema, c.nome, 1)}' : ', sendo ${fraseExcecoes(c)}');
  return base + exc + (c.obs.isEmpty ? '' : ' (${c.obs})');
}

/// "duas encostando nos trilhos e uma sem puxador".
String fraseExcecoes(Componente c) => juntarLista([
  for (final e in c.excecoes)
    '${porExtenso(e.quantidade, feminino: _feminino(c.nome))} ${concordarProblema(e.problema, c.nome, e.quantidade)}',
]);

final _participio = RegExp(r'^[a-zà-ú]+(ad|id)[oa]s?$|^(solt|abert|tort|part)[oa]s?$', caseSensitive: false);

/// Faz a primeira palavra do problema concordar com a peça: "quebrada" em dois
/// interruptores → "quebrados"; "emperrado" em uma gaveta → "emperrada". Só mexe
/// em adjetivo/particípio logo no começo ("com…", "sem…", "não…" e gerúndio ficam).
String concordarProblema(String problema, String nome, int quantidade) {
  final t = problema.trim();
  if (t.isEmpty) return t;
  final fem = _feminino(nome);
  final plural = quantidade > 1;
  String um(String trecho) {
    final partes = trecho.trim().split(RegExp(r'\s+'));
    final p = partes.first;
    if (!_participio.hasMatch(p)) return trecho.trim();
    final masc = p.replaceFirst(RegExp(r'[oa]s?$', caseSensitive: false), 'o');
    return [concordar(masc, feminino: fem, plural: plural), ...partes.skip(1)].join(' ');
  }

  // "emperrada e solta" / "quebrada, solta": cada trecho começa por um adjetivo que concorda.
  final sep = RegExp(r'(\s+e\s+|,\s*)');
  final out = StringBuffer();
  var i = 0;
  for (final m in sep.allMatches(t)) {
    out..write(um(t.substring(i, m.start)))..write(m.group(0));
    i = m.end;
  }
  out.write(um(t.substring(i)));
  return out.toString();
}

/// Material que é adjetivo concorda ("torneiras cromadas"); os outros levam "de".
String _material(String m, String nome, int quantidade) {
  final l = m.toLowerCase();
  if (l == 'cromado' || l == 'cromada') return concordar('cromado', feminino: _feminino(nome), plural: quantidade > 1);
  return 'de $m';
}

/// ["danificada", "que não funciona"] → "danificada, que não funciona".
String _juntarQualificadores(List<String> q) => q.join(', ');

/// Acrescenta os componentes à frase do item, depois de ponto e vírgula e sem
/// "com", como nos laudos: "Alvenaria com pintura nova na cor branca; duas
/// tomadas em bom estado, funcionando."
String juntarFraseEComponentes(String frase, List<Componente> lista) {
  if (lista.isEmpty) return frase;
  final comp = fraseComponentes(lista);
  final base = frase.trim().replaceFirst(RegExp(r'[.;,\s]+$'), '');
  if (base.isEmpty) return '${comp[0].toUpperCase()}${comp.substring(1)}.';
  return '$base; $comp.';
}

/// Defeitos dos componentes (só o que é problema): "tomada danificada",
/// "lâmpada que não acende", "2 tomadas incompletas, que não funcionam".
List<String> defeitosDosComponentes(List<Componente> lista) => [
  for (final c in agrupar(lista)) ...[
    if (c.qualificadores(soDefeitos: true).isNotEmpty)
      '${c.quantidade > 1 ? '${c.quantidade} ' : ''}${c.quantidade > 1 ? pluralizar(c.nome) : c.nome} '
          '${_juntarQualificadores(c.qualificadores(soDefeitos: true))}${c.obs.isEmpty ? '' : ' (${c.obs})'}',
    for (final e in c.excecoes)
      '${e.quantidade > 1 ? '${e.quantidade} ' : ''}${e.quantidade > 1 ? pluralizar(c.nome) : c.nome} '
          '${concordarProblema(e.problema, c.nome, e.quantidade)}',
  ],
];

/// Texto que termina em ";" ou "," solto ganha ponto final ("rejunte novo;" → "rejunte novo.").
String textoSemPontuacaoSolta(String t) {
  final s = t.trimRight();
  if (s.isEmpty) return t;
  final m = RegExp(r'[\s;,]+$').firstMatch(s);
  if (m == null) return t;
  final base = s.substring(0, m.start).trimRight();
  return base.isEmpty ? '' : (RegExp(r'[.!?]$').hasMatch(base) ? base : '$base.');
}

/// Componentes mudaram com o texto escrito à mão: troca só o trecho dos componentes
/// (depois do ";") e mantém o que o vistoriador escreveu. `null` = não deu para achar o
/// trecho (a tela oferece "Refazer").
String? textoComComponentesTrocados(String texto, List<Componente> antes, List<Componente> depois) {
  final t = texto.trim();
  final velho = antes.isEmpty ? '' : fraseComponentes(antes);
  final novo = depois.isEmpty ? '' : fraseComponentes(depois);
  if (velho == novo) return t;
  if (velho.isEmpty) {
    // Ainda não havia componentes no texto: entram no fim, depois de ";".
    return juntarFraseEComponentes(t.isEmpty ? '' : textoSemPontuacaoSolta(t), depois);
  }
  final i = t.toLowerCase().indexOf(velho.toLowerCase());
  if (i < 0) return null;
  var r = t.substring(0, i) + novo + t.substring(i + velho.length);
  // Sem componentes agora: tira o ";" que ficou sobrando.
  r = r.replaceAll(RegExp(r';\s*\.'), '.').replaceAll(RegExp(r';\s*$'), '').trim();
  if (r.isNotEmpty && !RegExp(r'[.!?]$').hasMatch(r)) r = '$r.';
  if (r.isNotEmpty) r = r[0].toUpperCase() + r.substring(1);
  return r;
}
