/// Listas fixas do app: vocabulário oficial da apostila
/// (docs/vocabulario_materiais.json). Itens e subitens vêm do painel (modelos_painel.dart).
library;

/// Numeração automática: o segundo "Dormitório" vira "Dormitório 2", e assim por diante.
String nomeComNumeracao(String tipo, Iterable<String> existentes) {
  final usados = existentes.toSet();
  if (!usados.contains(tipo)) return tipo;
  var n = 2;
  while (usados.contains('$tipo $n')) {
    n++;
  }
  return '$tipo $n';
}

/// Nomes oficiais dos ambientes, na ordem em que aparecem para escolher.
/// Nome livre só pelo "Outro" (e sempre normalizado).
const ambientesOficiais = [
  'Sala', 'Sala de jantar', 'Cozinha', 'Área de serviço', 'Lavanderia', 'Banheiro', 'Lavabo',
  'Dormitório', 'Suíte', 'Closet', 'Escritório', 'Corredor', 'Hall de entrada', 'Varanda', 'Sacada',
  'Área gourmet', 'Garagem', 'Fachada', 'Quintal', 'Jardim', 'Piscina', 'Edícula', 'Depósito', 'Escada',
  'Área externa', 'Telhado/Cobertura', 'Copa', 'Despensa', 'Home office', 'Quarto de serviço', 'Terraço',
  'Salão de festas', 'Academia', 'Playground',
  // Comerciais e galpões
  'Sala comercial', 'Loja', 'Recepção', 'Sala de reunião', 'Estoque', 'Área de produção', 'Doca', 'Mezanino',
  'Pátio', 'Guarita', 'Vestiário', 'Refeitório', 'Banheiro PCD',
];

/// Nome oficial → tipo do painel que dá os itens (quando o nome é diferente).
const _modeloDoAmbiente = {
  'Hall de entrada': 'Hall',
  'Escada': 'Escadaria',
};

/// Tipos do painel que não aparecem na lista (já cobertos por um nome oficial ou fora de ambiente).
const _foraDaLista = {'Hall', 'Escadaria', 'Chaves'};

/// Lista para escolher: os oficiais primeiro, depois os tipos extras do painel
/// (Banheiro suíte, Sacada gourmet…), sem repetir.
List<String> listaDeAmbientes(Iterable<String> tiposDoPainel) {
  final oficiais = {for (final a in ambientesOficiais) semAcento(a)};
  return [
    ...ambientesOficiais,
    for (final t in tiposDoPainel)
      if (!_foraDaLista.contains(t) && !ehAmbienteChaves(t) && !oficiais.contains(semAcento(t))) t,
  ];
}

/// Puro: nome de ambiente que é das chaves ("Chave", "Chaves", "Chaves da
/// casa", "Chaves e controles", "Chaves/controles"…), sem ligar para acento e
/// maiúsculas. Mesma regra do laudo. As chaves não viram ambiente: ficam num
/// lugar só, em Geral › Chaves (pedidas também ao concluir).
bool ehAmbienteChaves(String nome) {
  final n = semAcento(nome.trim().replaceAll(RegExp(r'\s+'), ' '));
  return n == 'chave' || n == 'chaves' || const ['chaves ', 'chave ', 'chaves/', 'chaves e '].any(n.startsWith);
}

/// Aviso quando tentam criar um ambiente para as chaves.
const avisoAmbienteChaves = 'As chaves ficam num lugar só: Geral › Chaves (quantidade, foto e onde estão).';

/// Tipo do painel que monta os itens de um ambiente com nome oficial.
String tipoDoModelo(String nome) => _modeloDoAmbiente[nome] ?? nome;

/// "  cozinha  americana " → "Cozinha americana"; nome igual a um oficial vira o oficial.
String normalizarNomeAmbiente(String texto, {Iterable<String> oficiais = ambientesOficiais}) {
  final t = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (t.isEmpty) return '';
  for (final o in oficiais) {
    if (semAcento(o) == semAcento(t)) return o;
  }
  // Tudo em maiúsculas ("SALA TV") vira minúsculas antes de subir a inicial.
  final base = t == t.toUpperCase() ? t.toLowerCase() : t;
  return base[0].toUpperCase() + base.substring(1);
}

/// Minúsculas e sem acento (para buscar "area" e achar "Área").
String semAcento(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : para[i]);
  }
  return b.toString();
}

const estadosPintura =['nova', 'em bom estado', 'velha'];
const estadosConservacao = ['novo', 'em bom estado', 'com desgastes', 'danificado'];
const estadosFuncionamento = ['funcionando', 'não funciona', 'danificado', 'sem teste'];

const coresComuns = [
  'branca', 'branco gelo', 'off-white', 'bege', 'cinza', 'cinza claro', 'grafite', 'preta',
  'marrom', 'amadeirada', 'azul', 'verde', 'amarela', 'palha', 'creme',
];

const _materiaisPorItem = <String, List<String>>{
  'teto': ['laje', 'alvenaria', 'drywall/gesso acartonado', 'gesso', 'telha exposta',
      'forro de isopor (EPS)', 'forro de PVC', 'forro de madeira'],
  'parede': ['alvenaria', 'massa corrida', 'gesso', 'bloco à vista', 'gesso decorativo',
      'azulejo', 'cerâmica', 'porcelanato'],
  'porta': ['madeira maciça', 'madeira compensada', 'aço', 'alumínio', 'vidro temperado',
      'vidro laminado', 'de giro em madeira', 'de correr em alumínio', 'camarão', 'pivotante',
      'sanfonada', 'de enrolar'],
  'janela': ['alumínio', 'aço', 'madeira', 'vidro', 'de correr em alumínio', 'basculante em alumínio',
      'veneziana em alumínio', 'veneziana em madeira'],
  'piso': ['cerâmica', 'porcelanato', 'laminado de madeira', 'taco', 'vinílico', 'cimento queimado',
      'granito', 'mármore'],
  'pia': ['granito', 'mármore', 'resinada/quartzo', 'inox', 'gabinete em MDF', 'gabinete em MDP',
      'gabinete em aço'],
  'vaso': ['comum', 'com caixa acoplada', 'monobloco'],
  'box': ['blindex', 'acrílico', 'vidro temperado'],
  'chuveiro': ['elétrico comum', 'elétrico eletrônico', 'pressurizado', 'gourmet'],
  'armário': ['embutido', 'planejado', 'modulado', 'MDF', 'MDP'],
  'guarda-roupa': ['embutido', 'planejado', 'modulado', 'MDF', 'MDP'],
  'luminária': ['spot de embutir (LED)', 'spot de sobrepor', 'plafon', 'pendente', 'arandela'],
};

/// Sugestões de material para o campo "Material" do item.
List<String> materiaisPara(String item) {
  final n = item.toLowerCase();
  for (final e in _materiaisPorItem.entries) {
    if (n.contains(e.key)) return e.value;
  }
  if (n.contains('portão')) return _materiaisPorItem['porta']!;
  if (n.contains('cobertura')) return _materiaisPorItem['teto']!;
  if (n.contains('muro')) return _materiaisPorItem['parede']!;
  if (n.contains('calçada')) return _materiaisPorItem['piso']!;
  return {for (final l in _materiaisPorItem.values) ...l}.toList()..sort();
}

/// Itens cujo "estado" é de pintura (teto/paredes) não pedem estado de conservação à parte.
bool usaPintura(String item) {
  final n = item.toLowerCase();
  return n.contains('teto') || n.contains('parede') || n.contains('porta') || n.contains('janela') ||
      n.contains('portão');
}
