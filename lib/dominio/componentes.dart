import 'fichas.dart';
import 'genero.dart';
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

  /// Lâmpadas em cada peça (0 = não informado) e quantas estão queimadas, no total (Tiago, 02/11/2026).
  final int lampadas;
  final int queimadas;

  /// Tipo próprio da peça ("jateado" no vidro, "monocomando" na torneira, "sanfonado" no sifão).
  final String tipo;

  /// Marca, só a que está visível na peça ("Deca", "Docol").
  final String marca;

  /// Vários tipos na mesma peça, cada um com a sua quantidade (Tiago, 02/11/2026: "três
  /// porta-toalhas: um de barra, um de argola e um de gancho"). Vazio = um tipo só ([tipo]).
  final Map<String, int> porTipo;

  /// Segunda característica da peça, junto do tipo (Tiago, 03/11/2026): amperagem ou padrão da
  /// tomada ("20 A"), teclas do interruptor ("de duas teclas") — "duas tomadas duplas de 20 A".
  final String variante;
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
    this.lampadas = 0,
    this.queimadas = 0,
    this.tipo = '',
    this.marca = '',
    this.porTipo = const {},
    this.variante = '',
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
    lampadas: ((j['lampadas'] as num?)?.toInt() ?? 0).clamp(0, 99).toInt(),
    queimadas: ((j['queimadas'] as num?)?.toInt() ?? 0).clamp(0, 999).toInt(),
    tipo: '${j['tipo'] ?? ''}'.trim(),
    marca: '${j['marca'] ?? ''}'.trim(),
    porTipo: {
      for (final e in ((j['por_tipo'] as Map?) ?? const {}).entries)
        if ('${e.key}'.trim().isNotEmpty && ((e.value as num?)?.toInt() ?? 0) > 0) '${e.key}'.trim(): (e.value as num).toInt(),
    },
    variante: '${j['variante'] ?? ''}'.trim(),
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
          lampadas: lampadas,
          queimadas: queimadas,
          tipo: tipo,
          marca: marca,
          porTipo: porTipo,
          variante: variante,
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
      if (n.lampadas > 0) 'lampadas': n.lampadas,
      if (n.queimadas > 0) 'queimadas': n.queimadas,
      if (n.tipo.isNotEmpty) 'tipo': n.tipo,
      if (n.marca.isNotEmpty) 'marca': n.marca,
      if (n.porTipo.isNotEmpty) 'por_tipo': n.porTipo,
      if (n.variante.isNotEmpty) 'variante': n.variante,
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
    int? lampadas,
    int? queimadas,
    String? tipo,
    String? marca,
    Map<String, int>? porTipo,
    String? variante,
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
      lampadas: lampadas ?? n.lampadas,
      queimadas: queimadas ?? n.queimadas,
      tipo: tipo ?? n.tipo,
      marca: marca ?? n.marca,
      porTipo: porTipo ?? n.porTipo,
      variante: variante ?? n.variante,
      obs: obs ?? n.obs,
      excecoes: excecoes ?? n.excecoes,
    ).normalizado;
  }

  String get chaveTipos => [for (final e in porTipo.entries) '${e.key}=${e.value}'].join(',') + (variante.isEmpty ? '' : '|$variante');

  /// Igual em tudo a [outro], menos a quantidade: dá para somar numa linha só.
  bool igualA(Componente outro) {
    final a = normalizado, b = outro.normalizado;
    return a.nome.toLowerCase() == b.nome.toLowerCase() &&
        a.material == b.material &&
        a.estado == b.estado &&
        a.completude == b.completude &&
        a.funcionamento == b.funcionamento &&
        a.lampada == b.lampada &&
        a.lampadas == b.lampadas &&
        a.tipo == b.tipo &&
        a.chaveTipos == b.chaveTipos &&
        a.marca == b.marca &&
        a.obs == b.obs &&
        a.excecoes.isEmpty &&
        b.excecoes.isEmpty &&
        a.queimadas == 0 &&
        b.queimadas == 0;
  }

  bool get temDefeito =>
      excecoes.isNotEmpty ||
      queimadas > 0 ||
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
    if (tipo.isNotEmpty) tipo,
    if (variante.isNotEmpty) variante,
    if (porTipo.isNotEmpty) [for (final e in porTipo.entries) '${e.value} ${e.key}'].join(' + '),
    if (material.isNotEmpty) material,
    if (marca.isNotEmpty) marca,
    if (lampadas > 0) '$lampadas lâmp./peça',
    if (queimadas > 0) '$queimadas queimada${queimadas > 1 ? 's' : ''}',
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
  'saindo do trilho', 'desalinhada', 'emperrada', 'emperrado', 'sem trancar', 'travando', 'com cordão arrebentado',
  'pingando', 'descarga fraca', 'disparando', 'não aciona', 'não acende', 'piscando', 'com barulho', 'balançando',
  'não abre', 'sem pilhas',
};

/// Funcionamento de peça que corre ou abre (gaveta, trilho, porta de armário…):
/// não é "funcionando", é se corre/abre sem dificuldade.
const funcionamentoCorrendo = ['correndo bem nos trilhos', 'enroscando', 'saindo do trilho', 'com dificuldade de uso'];
const funcionamentoAbrindo = ['abrindo e fechando bem', 'arrastando', 'desalinhada', 'com dificuldade de uso'];

/// Palavra certa de cada peça (Tiago, 02/11/2026: "gaveta correndo bem nos trilhos").
const funcionamentoTrancando = ['trancando e destrancando bem', 'emperrada', 'sem trancar', 'sem teste'];
const funcionamentoSubindo = ['subindo e descendo bem', 'travando', 'com cordão arrebentado', 'sem teste'];
const funcionamentoCortina = ['correndo bem no trilho', 'travando', 'saindo do trilho', 'sem teste'];
const funcionamentoAbrindoAgua = ['abrindo e fechando, sem vazamento', 'vazando', 'pingando', 'emperrado', 'sem teste'];
const funcionamentoDescarga = ['acionando bem', 'descarga fraca', 'disparando', 'não aciona', 'sem teste'];
const funcionamentoAcendendo = ['acendendo', 'não acende', 'piscando', 'sem teste'];
const funcionamentoVentilador = ['funcionando nas três velocidades', 'com barulho', 'balançando', 'não funciona', 'sem teste'];
const funcionamentoChave = ['abrindo a fechadura', 'não abre', 'sem teste'];
const funcionamentoControle = ['funcionando', 'sem pilhas', 'não funciona', 'sem teste'];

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

/// Com a quantidade por peça: "com quatro lâmpadas de LED"; várias peças: "com duas lâmpadas de LED cada".
String textoLampadas(String tipo, int pecas, int porPeca) {
  if (porPeca <= 0 || tipo == semLampada) return textoLampada(tipo, pecas);
  final base = textoLampada(tipo, porPeca); // "com lâmpadas de LED"
  final n = porExtenso(porPeca, feminino: true);
  return '${base.replaceFirst('com ', 'com $n ')}${pecas > 1 ? ' cada' : ''}';
}

/// Funcionamento com lâmpadas queimadas: "três funcionando e uma queimada" (contando as lâmpadas).
List<String> _funcionamentoComQueimadas(Componente c, int total, String Function(String) q) {
  final f = c.funcionamentoNaFrase;
  if (c.queimadas <= 0 || c.lampada == semLampada) return [if (f.isNotEmpty) q(f)];
  final lampadas = c.lampadas > 0 ? c.lampadas * total : 0;
  final queimadas = lampadas > 0 ? c.queimadas.clamp(0, lampadas).toInt() : c.queimadas;
  final boas = lampadas - queimadas;
  final txtQ = '${porExtenso(queimadas, feminino: true)} ${queimadas > 1 ? 'queimadas' : 'queimada'}';
  if (lampadas > 0 && boas <= 0) return [queimadas > 1 ? 'todas queimadas' : 'queimada'];
  if (lampadas > 0) return ['${porExtenso(boas, feminino: true)} funcionando e $txtQ'];
  return [if (f.isNotEmpty) q(f), 'com $txtQ'];
}

/// Tipo concordado com a peça: "vidros jateados", "fechadura tetra"; expressões ficam como estão.
String tipoConcordado(String tipo, String nome, int quantidade) {
  final t = tipo.trim();
  if (t.contains(' ') || t.isEmpty) return t;
  var r = t;
  if (_feminino(nome) && r.endsWith('o')) r = '${r.substring(0, r.length - 1)}a';
  if (quantidade > 1) {
    if (RegExp(r'[aeiouáéíóú]$').hasMatch(r)) {
      r = '${r}s';
    } else if (r.endsWith('r')) {
      r = '${r}es';
    }
  }
  return r;
}

/// Batente e guarnição são estrutura fixa: não "funcionam" nem "estão completos";
/// descrevem-se por material e conservação, e podem seguir o padrão da porta.
const padraoDaPorta = 'no mesmo padrão da porta';

/// Peça que costuma seguir o padrão do item (Tiago, 03/11/2026): o batente segue a porta, o rodapé e a
/// soleira seguem o piso, a moldura e a sanca seguem o teto. `null` = peça comum.
String? padraoDoItem(String nome) {
  final n = nome.toLowerCase().trim();
  bool c(List<String> l) => l.any(n.startsWith);
  if (c(['batente', 'guarnição', 'guarnicao', 'alizar', 'marco'])) return padraoDaPorta;
  if (c(['rodapé', 'rodape', 'soleira', 'filete'])) return 'no mesmo padrão do piso';
  if (c(['peitoril'])) return 'no mesmo padrão da soleira';
  if (c(['moldura de gesso', 'moldura do teto', 'sanca', 'roda-teto', 'rodateto', 'cimalha', 'tabica'])) return 'no mesmo padrão do teto';
  if (c(['rodabanca', 'frontão', 'frontao'])) return 'no mesmo padrão da bancada';
  return null;
}

/// Estrutura fixa (batente, rodapé, soleira, moldura…): não "funciona" nem está "completa";
/// descreve-se por material e conservação, e pode seguir o padrão do item.
bool ehEstruturaFixa(String nome) => padraoDoItem(nome) != null;

const materiaisEstrutura = ['madeira', 'MDF', 'metal', 'alumínio', 'PVC'];

List<String> _materiaisDaEstrutura(String nome) {
  final p = padraoDoItem(nome);
  if (p == 'no mesmo padrão do piso' || p == 'no mesmo padrão da soleira') {
    final n = nome.toLowerCase();
    if (n.startsWith('rodap')) return ['madeira', 'MDF', 'poliestireno', 'PVC', 'porcelanato', 'cerâmica', 'granito', 'mármore'];
    return ['granito', 'mármore', 'quartzo', 'porcelanato', 'madeira', 'alumínio'];
  }
  if (p == 'no mesmo padrão do teto') return ['gesso', 'drywall', 'poliestireno', 'madeira', 'PU'];
  if (p == 'no mesmo padrão da bancada') return ['granito', 'mármore', 'quartzo', 'porcelanato', 'inox'];
  return materiaisEstrutura;
}

/// O que cada peça pede na folha (Tiago, 02/11/2026: "cada item com a sua especificidade" —
/// vidro tem tipo de vidro, não "plástico/louça"; vidro não "funciona" nem está "completo").
class PerfilPeca {
  final String rotuloTipo;
  final List<String> tipos;

  /// Materiais próprios; null = a lista geral; vazia = sem campo de material.
  final List<String>? materiais;

  /// Categorias do dicionário de marcas (vazia = sem marca).
  final List<String> marcas;
  final bool completo;
  final bool funciona;

  /// Segunda característica (ver [Componente.variante]); vazia = não pergunta.
  final String rotuloVariante;
  final List<String> variantes;

  const PerfilPeca({
    this.rotuloTipo = 'Tipo',
    this.tipos = const [],
    this.rotuloVariante = '',
    this.variantes = const [],
    this.materiais,
    this.marcas = const [],
    this.completo = true,
    this.funciona = true,
  });
}

const _metais = ['Torneiras e metais sanitários'];
const _loucas = ['Louças e cubas'];
const _eletrica = ['Elétrica e iluminação técnica'];
const _ferragens = ['Fechaduras e ferragens'];
const _materiaisMetal = ['metal cromado', 'inox', 'latão', 'alumínio', 'plástico'];
const _materiaisMovel = ['MDF', 'MDP', 'madeira maciça', 'laca', 'fórmica', 'vidro', 'espelho', 'alumínio'];
const _ferragensMovel = ['Fechaduras e ferragens', 'Móveis e planejados'];

const _textil = PerfilPeca(
    materiais: ['algodão', 'percal', 'microfibra', 'malha', 'poliéster', 'linho', 'felpudo', 'plush'],
    marcas: ['Cama, mesa e banho'], completo: false, funciona: false);
const _talher = PerfilPeca(
    materiais: ['inox', 'prata', 'plástico', 'madeira', 'silicone'], marcas: ['Utensílios e louças de mesa'], completo: false, funciona: false);
const _louca = PerfilPeca(
    materiais: ['porcelana', 'vidro', 'cerâmica', 'cristal', 'louça', 'plástico', 'melamina', 'inox'],
    marcas: ['Utensílios e louças de mesa'], completo: false, funciona: false);
const _panela = PerfilPeca(
    materiais: ['inox', 'alumínio', 'antiaderente', 'ferro fundido', 'cerâmica', 'vidro'],
    marcas: ['Utensílios e louças de mesa', 'Eletroportáteis e cozinha'], completo: false, funciona: false);

/// Peças de dentro do eletrodoméstico (Tiago, 02/11/2026: porta-ovos não "funciona").
const pecasInternas = [
  'porta-ovos', 'gaveta de legumes', 'borracha de vedação', 'bandeja', 'prato giratório', 'cesto', 'grelha', 'gaveta de sabão',
  'prateleira de vidro', 'prateleira da porta',
];

const _perfis = <(List<String>, PerfilPeca)>[
  (pecasInternas, PerfilPeca(materiais: ['plástico', 'vidro', 'inox', 'aramado', 'borracha'], completo: false, funciona: false)),
  // Enxoval e utensílios (Tiago, 02/11/2026): tecido não "funciona"; xícara não está "completa".
  (['toalha', 'roupão', 'lençol', 'fronha', 'edredom', 'cobertor', 'manta', 'colcha', 'travesseiro', 'protetor de colchão',
    'saia de cama', 'jogo de cama', 'capa de almofada', 'pano de prato', 'guardanapo', 'jogo americano', 'tapete de banheiro',
    'cortina de tecido'], _textil),
  (['garfo', 'faca', 'colher', 'concha', 'escumadeira', 'espátula', 'pegador', 'abridor de latas', 'saca-rolhas', 'ralador',
    'peneira', 'porta-talheres', 'talher'], _talher),
  (['prato', 'pires', 'tigela', 'copo', 'taça', 'xícara', 'caneca', 'jarra', 'travessa', 'saladeira', 'açucareiro', 'pote',
    'fruteira'], _louca),
  (['panela', 'frigideira', 'leiteira', 'chaleira', 'forma', 'assadeira', 'garrafa térmica'], _panela),
  (['tábua de corte', 'escorredor de louça', 'escorredor de macarrão', 'balde', 'vassoura', 'rodo', 'pá de lixo'],
      PerfilPeca(materiais: ['plástico', 'madeira', 'inox', 'bambu', 'vidro'], completo: false, funciona: false)),
  (['espelho de tomada', 'espelho de interruptor'], PerfilPeca(tipos: ['4x2', '4x4', 'cego'], materiais: ['plástico', 'metal', 'vidro'],
      marcas: _eletrica, funciona: false)),
  (['vidro'], PerfilPeca(rotuloTipo: 'Tipo de vidro', tipos: [
    'incolor', 'liso', 'fosco', 'jateado', 'canelado', 'mini boreal', 'fumê', 'bronze', 'verde', 'espelhado', //
    'temperado', 'laminado', 'aramado', 'com película',
  ], materiais: [], marcas: ['Portas, janelas e vidros'], completo: false, funciona: false)),
  (['espelho', 'espelheira'], PerfilPeca(tipos: ['bisotado', 'lapidado', 'com moldura', 'sem moldura', 'com iluminação', 'com armário'],
      materiais: [], completo: false, funciona: false)),
  (['fechadura'], PerfilPeca(tipos: ['de cilindro', 'tetra', 'digital', 'eletrônica', 'de sobrepor', 'tipo bico de papagaio', 'tipo tranqueta', 'com trava auxiliar'],
      materiais: ['metal', 'inox', 'latão', 'cromado', 'alumínio'], marcas: _ferragens)),
  (['maçaneta', 'macaneta'], PerfilPeca(tipos: ['tipo alavanca', 'tipo bola', 'com roseta', 'com espelho'],
      materiais: ['metal', 'inox', 'latão', 'cromado', 'alumínio'], marcas: _ferragens)),
  (['trinco', 'tranca', 'ferrolho', 'fecho'], PerfilPeca(tipos: ['de embutir', 'de sobrepor', 'tipo fecho concha', 'tipo cremona'],
      materiais: ['metal', 'inox', 'alumínio', 'latão'], marcas: _ferragens)),
  (['torneira', 'misturador'], PerfilPeca(tipos: ['de mesa', 'de parede', 'monocomando', 'com misturador', 'gourmet', 'com arejador', 'de jardim', 'elétrica', 'com sensor', 'de bica alta'],
      materiais: _materiaisMetal, marcas: _metais)),
  (['registro'], PerfilPeca(tipos: ['de gaveta', 'de pressão', 'monocomando', 'de esfera'], materiais: _materiaisMetal, marcas: _metais)),
  (['ducha higiênica', 'ducha higienica'], PerfilPeca(tipos: ['com registro', 'com gatilho', 'com mangueira flexível'],
      materiais: ['metal cromado', 'plástico', 'inox'], marcas: _metais)),
  (['chuveiro', 'ducha'], PerfilPeca(tipos: ['elétrico', 'a gás', 'de teto', 'de parede', 'com desviador'], materiais: ['plástico', 'metal cromado', 'inox'],
      marcas: ['Chuveiros e aquecedores'])),
  (['sifão', 'sifao'], PerfilPeca(tipos: ['sanfonado', 'rígido', 'de copo', 'flexível', 'extensível'],
      materiais: ['PVC', 'metal cromado', 'inox', 'plástico'], marcas: ['Tubos e conexões', ..._metais], completo: false)),
  (['flexível', 'flexivel', 'engate'], PerfilPeca(tipos: ['trançado', 'de PVC', 'cromado'], materiais: [], marcas: _metais, completo: false)),
  (['válvula', 'valvula', 'acionamento', 'caixa acoplada'], PerfilPeca(tipos: ['de descarga (Hydra)', 'de escoamento', 'click', 'americana', 'de pia', 'de duplo acionamento'],
      materiais: _materiaisMetal, marcas: _metais)),
  (['assento'], PerfilPeca(tipos: ['comum', 'almofadado', 'com fechamento lento', 'de encaixe', 'infantil'],
      materiais: ['plástico', 'polipropileno', 'MDF', 'resina', 'madeira'], marcas: _loucas, funciona: false)),
  (['cuba', 'pia', 'lavatório', 'lavatorio'], PerfilPeca(tipos: ['de embutir', 'de sobrepor', 'de semiencaixe', 'de apoio', 'esculpida', 'dupla'],
      materiais: ['louça', 'inox', 'granito', 'mármore', 'vidro', 'resina', 'porcelanato'], marcas: _loucas, funciona: false)),
  (['vaso', 'bacia', 'bidê', 'bide', 'mictório'], PerfilPeca(tipos: ['com caixa acoplada', 'convencional', 'suspenso', 'com válvula'],
      materiais: ['louça'], marcas: _loucas)),
  (['tanque'], PerfilPeca(tipos: ['simples', 'duplo', 'com coluna', 'suspenso'], materiais: ['louça', 'inox', 'plástico', 'granito', 'mármore sintético'], marcas: _loucas, funciona: false)),
  (['puxador'], PerfilPeca(tipos: ['tipo alça', 'tipo concha', 'tipo botão', 'de perfil', 'cava', 'tipo ponto'],
      materiais: ['inox', 'alumínio', 'metal', 'cromado', 'madeira', 'plástico', 'latão'], marcas: [..._ferragens, 'Móveis e planejados'], funciona: false)),
  (['dobradiça', 'dobradica'], PerfilPeca(tipos: ['comum', 'com amortecedor', 'de pressão', 'invisível'], materiais: ['metal', 'inox', 'latão'], marcas: _ferragens)),
  (['corrediça', 'corredica'], PerfilPeca(tipos: ['telescópica', 'oculta', 'com amortecedor', 'comum'], materiais: ['metal', 'nylon'], marcas: _ferragens)),
  // Tomada e interruptor com duas características que se combinam (Tiago, 03/11/2026): "tomada dupla de 20 A",
  // "interruptor paralelo de duas teclas".
  (['tomada'], PerfilPeca(tipos: ['simples', 'dupla', 'tripla', 'com USB', 'de TV', 'de rede', 'de telefone', 'de piso'],
      rotuloVariante: 'Padrão / amperagem', variantes: ['10 A', '20 A', 'no padrão antigo', 'universal'],
      materiais: ['plástico', 'vidro', 'metal'], marcas: _eletrica)),
  (['interruptor'], PerfilPeca(tipos: ['simples', 'paralelo', 'intermediário', 'dimmer', 'touch', 'com tomada', 'com campainha', 'com sensor de presença'],
      rotuloVariante: 'Teclas', variantes: ['de uma tecla', 'de duas teclas', 'de três teclas', 'de quatro teclas'],
      materiais: ['plástico', 'vidro', 'metal'], marcas: _eletrica)),
  (['porta-toalha', 'porta toalha', 'toalheiro'], PerfilPeca(tipos: ['de barra', 'de argola', 'de gancho', 'aquecido', 'de bancada'],
      materiais: _materiaisMetal, marcas: _metais, completo: true, funciona: false)),
  (['porta-papel', 'porta papel', 'papeleira'], PerfilPeca(tipos: ['de parede', 'com tampa', 'de rolo', 'de chão'],
      materiais: [..._materiaisMetal, 'louça'], marcas: _metais, funciona: false)),
  (['saboneteira', 'porta-shampoo', 'porta shampoo', 'cabide', 'gancho', 'porta-escova', 'cesto', 'barra de apoio'],
      PerfilPeca(tipos: ['de parede', 'de canto', 'de embutir', 'de ventosa'], materiais: [..._materiaisMetal, 'louça', 'vidro'], marcas: _metais, funciona: false)),
  (['ralo'], PerfilPeca(tipos: ['comum', 'linear', 'oculto', 'sifonado', 'seco', 'com grelha de inox', 'abre e fecha'],
      materiais: ['PVC', 'inox', 'metal cromado', 'alumínio'], marcas: ['Tubos e conexões'], completo: false)),
  (['tela'], PerfilPeca(tipos: ['mosquiteira', 'de proteção', 'retrátil', 'fixa'], materiais: ['nylon', 'fibra de vidro', 'alumínio', 'metal'], funciona: false)),
  (['grade'], PerfilPeca(tipos: ['fixa', 'de abrir', 'de correr'], materiais: ['ferro', 'alumínio', 'metal'], funciona: false)),
  (['trilho', 'roldana'], PerfilPeca(materiais: ['alumínio', 'nylon', 'metal', 'inox'])),
  (['persiana', 'cortina'], PerfilPeca(tipos: ['horizontal', 'vertical', 'rolô', 'romana', 'double vision', 'blackout'],
      materiais: ['tecido', 'PVC', 'alumínio', 'madeira', 'bambu'], marcas: ['Cortinas e persianas'])),
  (['lâmpada', 'lampada'], PerfilPeca(tipos: ['LED', 'incandescente', 'fluorescente compacta', 'fluorescente tubular', 'dicroica', 'halógena'],
      materiais: [], marcas: ['Iluminação e lâmpadas'], completo: false)),
  (['campainha', 'interfone', 'porteiro'], PerfilPeca(tipos: ['com fio', 'sem fio', 'com vídeo'], materiais: ['plástico'], marcas: ['Segurança e comunicação'])),
  (['quadro de disjuntores', 'quadro de luz', 'disjuntor'], PerfilPeca(tipos: ['de embutir', 'de sobrepor'], materiais: ['metal', 'plástico'], marcas: _eletrica)),
  (['controle'], PerfilPeca(tipos: ['do ar-condicionado', 'da TV', 'do portão', 'do ventilador', 'universal'],
      materiais: [], marcas: ['Ar-condicionado e ventilação', 'TVs e eletrônicos', 'Segurança e comunicação'], completo: false)),
  // Peças de móvel planejado (Tiago, 02/11/2026: a abertura das portas fica na peça, não na ficha).
  (['gaveta'], PerfilPeca(tipos: ['comum', 'com corrediça telescópica', 'com amortecedor', 'interna', 'basculante'],
      materiais: _materiaisMovel, marcas: _ferragensMovel)),
  (['prateleira'], PerfilPeca(tipos: ['fixa', 'regulável', 'de vidro', 'aramada'], materiais: _materiaisMovel, funciona: false)),
  (['cabideiro'], PerfilPeca(tipos: ['tubo oval', 'tubo redondo', 'basculante'], materiais: ['alumínio', 'aço cromado', 'inox', 'madeira'],
      funciona: false)),
  (['nicho'], PerfilPeca(tipos: ['aberto', 'com iluminação', 'de canto'], materiais: _materiaisMovel, funciona: false)),
  (['maleiro', 'sapateira'], PerfilPeca(tipos: ['com porta', 'aberto', 'basculante'], materiais: _materiaisMovel, funciona: false)),
  (['porta de armário', 'porta do armário', 'porta'], PerfilPeca(rotuloTipo: 'Abertura',
      tipos: ['de giro', 'de correr', 'basculante', 'de abrir para cima'],
      materiais: [..._materiaisMovel, 'madeira', 'aço', 'alumínio'], marcas: _ferragensMovel)),
  (['chave'], PerfilPeca(tipos: ['tetra', 'simples', 'de cilindro', 'tag', 'cartão', 'controle de portão'], materiais: [], marcas: _ferragens, completo: false)),
];

const _materiaisGabinete = ['MDF', 'MDP', 'madeira maciça', 'laca', 'fórmica', 'aço', 'PVC'];
const _marcasGabinete = ['Móveis e planejados', 'Fechaduras e ferragens'];
const _materiaisEstofado = ['tecido', 'couro', 'couro sintético', 'veludo', 'linho', 'suede', 'madeira', 'palhinha', 'plástico'];

/// A mesma peça muda conforme o item em que está (Tiago, 02/11/2026: o puxador do box não é o do
/// armário; a porta do gabinete é de giro ou de correr; "com espelho" só em armário e espelheira).
PerfilPeca? _perfilNoItem(String n, String ficha, String item) {
  bool eh(List<String> l) => l.any((c) => n == c || n.startsWith('$c '));
  final it = item.toLowerCase();
  switch (ficha) {
    case 'box':
      if (eh(['puxador'])) {
        return const PerfilPeca(tipos: ['tubular (barra)', 'em H', 'tipo bola', 'tipo alça'],
            materiais: ['inox', 'alumínio', 'alumínio cromado', 'acrílico'], marcas: ['Portas, janelas e vidros'], funciona: false);
      }
      if (eh(['folha'])) {
        return const PerfilPeca(tipos: ['de correr', 'fixa', 'de abrir', 'pivotante'],
            materiais: ['vidro temperado incolor', 'vidro temperado fumê', 'vidro jateado', 'vidro canelado', 'acrílico', 'policarbonato'],
            marcas: ['Portas, janelas e vidros']);
      }
      if (eh(['roldana'])) {
        return const PerfilPeca(tipos: ['simples', 'dupla', 'com rolamento'], materiais: ['nylon', 'inox', 'alumínio'], marcas: ['Portas, janelas e vidros']);
      }
      if (eh(['trilho', 'perfil'])) {
        return const PerfilPeca(tipos: ['superior', 'inferior', 'lateral', 'de parede'],
            materiais: ['alumínio', 'alumínio cromado', 'alumínio branco', 'alumínio preto', 'inox'], marcas: ['Portas, janelas e vidros'], completo: false);
      }
      if (eh(['vedação', 'vedacao'])) {
        return const PerfilPeca(tipos: ['de silicone', 'de borracha', 'escova', 'perfil de vedação'], materiais: [], completo: false, funciona: false);
      }
      if (eh(['trinco'])) {
        return const PerfilPeca(tipos: ['tipo bola', 'tipo fecho', 'magnético'], materiais: ['inox', 'alumínio', 'acrílico'], marcas: ['Portas, janelas e vidros']);
      }
    case 'pia_gabinete' || 'planejado' || 'bancada' || 'tanque':
      if (eh(['porta'])) {
        final armario = RegExp('armário|armario|roupeiro|guarda-roupa|espelheira|closet').hasMatch(it);
        return PerfilPeca(rotuloTipo: 'Abertura', tipos: [
          'de giro', 'de correr',
          if (ficha == 'planejado') ...['basculante', 'de abrir para cima'],
          if (armario) ...['com espelho', 'de vidro'],
        ], materiais: _materiaisGabinete, marcas: _marcasGabinete);
      }
      if (eh(['lixeira'])) {
        return const PerfilPeca(tipos: ['embutida', 'deslizante', 'basculante'], materiais: ['inox', 'plástico'], marcas: _marcasGabinete);
      }
    case 'eletrodomestico':
      if (eh(['prateleira'])) return const PerfilPeca(materiais: ['vidro', 'plástico', 'aramado'], completo: false, funciona: false);
      if (eh(['gaveta'])) return const PerfilPeca(materiais: ['plástico', 'vidro', 'aramado'], completo: false, funciona: false);
    case 'janela':
      if (eh(['puxador'])) {
        return const PerfilPeca(tipos: ['tipo concha', 'tipo alça', 'fecho'], materiais: ['alumínio', 'plástico', 'inox'], marcas: ['Portas, janelas e vidros'], funciona: false);
      }
    case 'portao':
      if (eh(['motor', 'central', 'sensor', 'cremalheira'])) {
        return const PerfilPeca(tipos: ['deslizante', 'basculante', 'pivotante', 'de enrolar', 'de garagem'], materiais: [],
            marcas: ['Segurança e comunicação']);
      }
    case 'piscina' || 'banheira':
      if (eh(['motor', 'bomba', 'motobomba', 'filtro', 'aquecedor'])) {
        return const PerfilPeca(tipos: ['de filtragem', 'de hidromassagem', 'de calor'], materiais: [],
            marcas: ['Piscinas e banheiras', 'Chuveiros e aquecedores']);
      }
    case 'sauna':
      if (eh(['gerador', 'painel', 'termostato'])) {
        return const PerfilPeca(tipos: ['elétrico', 'a vapor', 'a gás'], materiais: [], marcas: ['Piscinas e banheiras', 'Chuveiros e aquecedores']);
      }
    case 'moveis':
      if (eh(['assento', 'encosto', 'braço', 'almofada', 'capa'])) {
        return const PerfilPeca(materiais: _materiaisEstofado, marcas: ['Colchões e estofados', 'Móveis e planejados'], completo: false, funciona: false);
      }
      if (eh(['pé', 'tampo', 'cabeceira', 'estrado', 'base', 'haste', 'tecido', 'extensor', 'escada', 'grade de proteção'])) {
        return const PerfilPeca(materiais: ['madeira', 'MDF', 'MDP', 'metal', 'inox', 'alumínio', 'vidro', 'mármore', 'granito', 'plástico', 'tecido'],
            marcas: ['Móveis e planejados'], completo: false, funciona: false);
      }
  }
  return null;
}

/// Perfil da peça pelo nome (o mais específico primeiro); peça desconhecida usa o geral.
/// Com [ficha] e [item], vale primeiro o perfil daquela peça naquele item ([_perfilNoItem]).
PerfilPeca perfilDaPeca(String nome, {String ficha = '', String item = ''}) {
  final n = nome.trim().toLowerCase();
  if (n.isEmpty) return const PerfilPeca();
  final noItem = _perfilNoItem(n, ficha, item);
  if (noItem != null) return noItem;
  if (ehIluminacao(n)) {
    return const PerfilPeca(
      tipos: ['de embutir', 'de sobrepor', 'pendente', 'de trilho', 'de parede'],
      materiais: ['plástico', 'acrílico', 'vidro', 'metal', 'alumínio', 'madeira', 'cristal', 'gesso', 'tecido'],
      marcas: ['Iluminação e lâmpadas'],
      completo: false,
    );
  }
  // Palavra inteira: "porta" não pega "porta-ovos"; "vidro" pega "vidro temperado".
  bool casa(String c) => n == c || n.startsWith('$c ') || n.startsWith('$c(');
  for (final (chaves, perfil) in _perfis) {
    if (chaves.any(casa)) return perfil;
  }
  for (final (chaves, perfil) in _perfis) {
    if (chaves.any((c) => RegExp('(^|\\s)${RegExp.escape(c)}(\$|\\s)').hasMatch(n))) return perfil;
  }
  return const PerfilPeca();
}

List<String> conservacoesPara(String nome) {
  final p = padraoDoItem(nome);
  return p == null ? conservacaoComponente : [p, ...conservacaoComponente];
}

List<String> materiaisDaPeca(String nome, {String ficha = '', String item = ''}) =>
    ehEstruturaFixa(nome) ? _materiaisDaEstrutura(nome) : (perfilDaPeca(nome, ficha: ficha, item: item).materiais ?? materiaisComponente);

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
  if (tem(['controle'])) return funcionamentoControle;
  if (n.startsWith('chave')) return funcionamentoChave;
  if (tem(['fechadura', 'trinco', 'tranca', 'ferrolho', 'tranqueta'])) return funcionamentoTrancando;
  if (tem(['persiana', 'toldo'])) return funcionamentoSubindo;
  if (tem(['cortina', 'varão'])) return funcionamentoCortina;
  if (tem(['válvula de descarga', 'acionamento', 'descarga', 'caixa acoplada', 'caixa de descarga'])) return funcionamentoDescarga;
  if (tem(['torneira', 'registro', 'misturador', 'ducha higiênica'])) return funcionamentoAbrindoAgua;
  if (tem(['ventilador'])) return funcionamentoVentilador;
  if (n.startsWith('lâmpada') || n.startsWith('lampada') || n.startsWith('interruptor')) return funcionamentoAcendendo;
  if (tem(['gaveta', 'corrediça', 'trilho', 'roldana', 'correr'])) return funcionamentoCorrendo;
  if (tem(['porta', 'folha', 'dobradiça', 'janela'])) return funcionamentoAbrindo;
  return funcionamentoComponente;
}

/// Observação que aponta problema ("solta", "com mancha", "não acende"…): peça assim não é "nova".
bool problemaNaObservacao(String obs) => RegExp(
      r'solt|quebrad|trincad|rachad|riscad|manch|amassad|ferrug|oxid|vaz|entup|emperr|faltand|sem (puxador|espelho|tampa|energia)|'
      r'n[aã]o (funciona|acende|liga)|queimad|lascad|descascad|danific|desgast|encostand|empenad|furad|suj',
      caseSensitive: false,
    ).hasMatch(obs);

/// Problemas mais comuns por tipo de peça, para o vistoriador tocar em vez de digitar.
List<String> problemasComuns(String nome) {
  final n = nome.toLowerCase();
  bool tem(List<String> ps) => ps.any(n.contains);
  bool comeca(List<String> ps) => ps.any((p) => n == p || n.startsWith('$p '));
  // "porta-toalha" e "porta-ovos" não são porta: vêm antes.
  if (tem(['porta-toalha', 'toalheiro', 'porta-papel', 'saboneteira', 'cabide', 'porta-shampoo'])) return ['solto', 'torto', 'com ferrugem', 'faltando'];
  if (pecasInternas.any((p) => n.startsWith(p)) || comeca(['prateleira de vidro'])) return ['quebrada', 'trincada', 'faltando', 'ressecada', 'com sujeira'];
  if (perfilDaPeca(n) == _textil) return ['manchado', 'rasgado', 'desfiado', 'puído', 'desbotado', 'com mofo', 'faltando'];
  if (const [_talher, _louca, _panela].contains(perfilDaPeca(n))) return ['lascado', 'trincado', 'quebrado', 'amassado', 'riscado', 'faltando'];
  if (comeca(['almofada', 'assento', 'encosto', 'braço'])) return ['rasgado', 'manchado', 'afundado', 'descosturado', 'com pelos de animais'];
  if (comeca(['tampo'])) return ['riscado', 'manchado', 'lascado', 'trincado', 'descascando'];
  if (tem(['gaveta'])) return ['encostando nos trilhos', 'emperrada', 'sem puxador', 'com corrediça quebrada', 'com fundo solto'];
  if (tem(['porta', 'folha'])) return ['empenada', 'arrastando', 'sem puxador', 'com dobradiça solta', 'com marca de batida'];
  if (tem(['trilho', 'roldana'])) return ['emperrado', 'com roldana quebrada', 'empenado', 'com sujeira'];
  if (tem(['tomada', 'interruptor'])) return ['sem energia', 'solta', 'quebrada', 'sem espelho', 'com marca de queimado'];
  if (tem(['lâmpada', 'spot', 'plafon', 'luminária'])) return ['não acende', 'piscando', 'sem lâmpada', 'com sujeira'];
  if (tem(['torneira', 'registro', 'sifão', 'válvula'])) return ['vazando', 'solto', 'com ferrugem', 'sem acabamento'];
  if (tem(['fechadura', 'maçaneta', 'trinco', 'tranca'])) return ['solta', 'emperrada', 'sem chave', 'com ferrugem'];
  if (tem(['puxador', 'dobradiça', 'corrediça'])) return ['solto', 'quebrado', 'com ferrugem', 'faltando'];
  if (tem(['prateleira', 'nicho'])) return ['empenada', 'sem suporte', 'com marca de umidade', 'lascada'];
  if (tem(['vidro', 'espelho'])) return ['trincado', 'riscado', 'quebrado', 'com mancha', 'com película descolando'];
  if (tem(['controle'])) return ['sem pilhas', 'sem a tampa das pilhas', 'visor apagado', 'botões gastos', 'carcaça trincada'];
  if (tem(['assento'])) return ['solto', 'quebrado', 'com dobradiça quebrada', 'manchado'];
  if (tem(['cuba', 'vaso', 'bacia', 'tanque'])) return ['trincado', 'lascado', 'manchado', 'solto', 'com rejunte faltando'];
  if (tem(['ralo'])) return ['entupido', 'sem grelha', 'com mau cheiro', 'com ferrugem'];
  if (tem(['porta-toalha', 'toalheiro', 'porta-papel', 'saboneteira', 'cabide'])) return ['solto', 'torto', 'com ferrugem', 'faltando'];
  // "com ferrugem" só em peça de metal (não em xícara, travesseiro, tapete…).
  final metal = tem(['grade', 'portão', 'portao', 'varão', 'varao', 'tranca', 'ferrolho', 'suporte', 'trilho', 'gancho', 'barra', 'corrimão', 'motor']);
  return ['quebrado', 'solto', 'faltando', 'com mancha', if (metal) 'com ferrugem', 'sem funcionar'];
}

/// Ids dos campos de contagem da ficha que viram a lista de componentes.
///
/// `compartimentos` (portas, gavetas e prateleiras do planejado) e `pecas` (sofá,
/// cama, mesa…) entram aqui para cada peça ter o seu estado e o defeito ligado a ela.
const _camposDeComponentes = {'componentes', 'acessorios', 'luminarias', 'lampadas', 'compartimentos', 'pecas'};

bool ehCampoDeComponentes(Ficha ficha, Campo c) =>
    c.tipo == TipoCampo.contagem && (_camposDeComponentes.contains(c.id) || const {'acessorios_banheiro', 'chaves', 'utensilios', 'enxoval'}.contains(ficha.id));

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
      // Campo antigo (lâmpadas da luminária: agora vão na peça) não sugere mais.
      if (ehCampoDeComponentes(ficha, c) && !c.legado) ...ficha.opcoesPara(c, nomeItem).map((o) => o.valor),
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

bool _feminino(String palavra) => palavraFeminina(palavra);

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
    final k = '${c.nome.toLowerCase()}|${c.material}|${c.estado}|${c.completude}|${c.funcionamento}|${c.lampada}|${c.lampadas}|${c.queimadas}|${c.tipo}|${c.chaveTipos}|${c.marca}|${c.obs}|'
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
            '${c.nome.toLowerCase()}|${c.material}|${c.estado}|${c.completude}|${c.lampada}|${c.lampadas}|${c.queimadas}|${c.tipo}|${c.chaveTipos}|${c.marca}|${c.obs}|'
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
      final k = '${_familia(c.nome)}|${c.material}|${c.estado}|${c.completude}|${c.funcionamento}|${c.lampada}|${c.lampadas}|${c.queimadas}|${c.tipo}|${c.chaveTipos}|${c.marca}|${c.obs}|'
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
  // Porta-ovos, prateleira e borracha da geladeira saem numa frase só.
  final l = nome.toLowerCase();
  if (pecasInternas.any(l.startsWith) || l.startsWith('prateleira')) return 'compartimento';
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
  // Tipo colado ao nome ("vidro jateado", "torneira monocomando"), marca depois do material ("cuba de louça Deca").
  final antes = <String>[
    juntarLista([for (final x in g) g.length == 1 ? _qtdNome(x.quantidade, x.nome) : quantificar(x.quantidade, x.nome)]),
    if (c.tipo.isNotEmpty) tipoConcordado(c.tipo, nomeConcorda, total),
    if (c.variante.isNotEmpty) textoVariante(c.variante),
    if (c.material.isNotEmpty) _material(c.material, nomeConcorda, total),
    if (c.marca.isNotEmpty) c.marca,
    if (c.completude == 'completo') q('completo'),
    if (c.conservacao.isNotEmpty) q(c.conservacao),
  ];
  final depois = <String>[
    if (c.completude.isNotEmpty && c.completude != 'completo') q(c.completude),
    if (c.lampada.isNotEmpty) textoLampadas(c.lampada, total, c.lampadas),
    ..._funcionamentoComQueimadas(c, total, q),
  ];
  // Vários tipos na mesma peça: "três porta-toalhas … em bom estado: um de barra, um de argola e um de gancho".
  final tiposTxt = g.length == 1 && c.porTipo.length > 1 ? textoPorTipo(c) : '';
  final noFim = tiposTxt.isNotEmpty && depois.isEmpty && c.excecoes.isEmpty && c.obs.isEmpty;
  // Sem nenhum qualificador antes, o primeiro vem sem vírgula: "uma lâmpada que não acende".
  var inicio = antes.length == 1 && depois.isNotEmpty && tiposTxt.isEmpty ? '${antes.first} ${depois.removeAt(0)}' : antes.join(' ');
  if (tiposTxt.isNotEmpty && !noFim) inicio = '$inicio ($tiposTxt)';
  final base = [inicio, ...depois].join(', ') + (noFim ? ': $tiposTxt' : '');
  final exc = c.excecoes.isEmpty
      ? ''
      : (c.quantidade == 1 ? ', ${concordarProblema(c.excecoes.first.problema, c.nome, 1)}' : ', sendo ${fraseExcecoes(c)}');
  return base + exc + (c.obs.isEmpty ? '' : ' (${c.obs})');
}

/// Variante na frase: número ganha "de" ("de 20 A"); o resto já vem pronto ("de duas teclas", "no padrão antigo").
String textoVariante(String v) {
  final t = v.trim();
  if (RegExp(r'^\d').hasMatch(t)) return 'de $t';
  return t;
}

/// "um de barra, um de argola e um de gancho"; "duas de 10 A e uma dupla".
String textoPorTipo(Componente c) {
  final fem = _feminino(c.nome);
  return juntarLista([
    for (final e in c.porTipo.entries)
      '${porExtenso(e.value, feminino: fem)} ${_tipoSolto(e.key, c.nome, e.value)}',
  ]);
}

/// Tipo sem o nome da peça: "de barra" fica; "10 A" e "LED" ganham "de"; adjetivo concorda ("duplas").
String _tipoSolto(String tipo, String nome, int q) {
  final t = tipo.trim();
  if (RegExp(r'^(\d|[A-Z]{2,}\b)').hasMatch(t)) return 'de $t';
  return tipoConcordado(t, nome, q);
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
    if (c.queimadas > 0)
      '${c.queimadas > 1 ? '${c.queimadas} lâmpadas queimadas' : 'lâmpada queimada'} (${c.quantidade > 1 ? pluralizar(c.nome) : c.nome})',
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
