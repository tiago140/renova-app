import 'dart:convert';

/// Item que um ambiente novo já traz, definido pelo painel master.
class ItemModelo {
  final String nome;

  /// Pede as 4 fotos dos cantos (fotos em X).
  final bool cantos;
  final bool subitem;

  const ItemModelo(this.nome, {this.cantos = false, this.subitem = false});
}

enum ModeloAmbiente { painel, vazio }

String rotuloModelo(ModeloAmbiente m) => switch (m) {
      ModeloAmbiente.painel => 'Padrão do painel (Up to Down)',
      ModeloAmbiente.vazio => 'Vazio',
    };

/// Itens e subitens por tipo de ambiente, direcionados pelo painel master.
///
/// O app vem com `assets/modelos_painel.json`; quando o servidor estiver
/// ligado, o painel envia o mesmo formato e substitui este.
class ModelosPainel {
  final List<ItemModelo> _itensPadrao;
  final List<String> _opcionaisPadrao;
  final Map<String,
      ({
        List<ItemModelo>? itens,
        List<String> subitens,
        List<String> opcionais,
        Map<String, List<String>> porItem,
        Map<String, List<String>> checklist,
      })> _ambientes;

  ModelosPainel._(this._itensPadrao, this._opcionaisPadrao, this._ambientes);

  /// Modelo vindo do painel por cima do que o app já tem ([base], o do asset): ambiente
  /// sem `subitens_por_item`/`checklist_por_item` herda os do app, para um painel com
  /// formato antigo não apagar os atalhos e o checklist de cada ambiente.
  factory ModelosPainel.doPainel(String texto, ModelosPainel base) {
    final m = ModelosPainel.deJson(texto);
    final ambientes = {
      for (final e in m._ambientes.entries)
        e.key: (
          itens: e.value.itens,
          subitens: e.value.subitens,
          opcionais: e.value.opcionais,
          porItem: e.value.porItem.isNotEmpty ? e.value.porItem : (base._ambientes[e.key]?.porItem ?? const {}),
          checklist: e.value.checklist.isNotEmpty ? e.value.checklist : (base._ambientes[e.key]?.checklist ?? const {}),
        ),
      // Ambiente que o painel não mandou continua valendo.
      for (final e in base._ambientes.entries)
        if (!m._ambientes.containsKey(e.key)) e.key: e.value,
    };
    return ModelosPainel._(m._itensPadrao, m._opcionaisPadrao, ambientes);
  }

  factory ModelosPainel.deJson(String texto) {
    final j = jsonDecode(texto) as Map<String, dynamic>;
    List<ItemModelo> itens(List<dynamic> l) => [
          for (final i in l.cast<Map<String, dynamic>>())
            ItemModelo(i['nome'] as String, cantos: (i['cantos'] as bool?) ?? false),
        ];
    List<String> textos(Object? l) => l == null ? const [] : (l as List<dynamic>).cast<String>();
    Map<String, List<String>> porGrupo(Object? m) =>
        m == null ? const {} : (m as Map<String, dynamic>).map((k, v) => MapEntry(k, textos(v)));
    final ambientes = (j['ambientes'] as Map<String, dynamic>).map((tipo, v) {
      final a = v as Map<String, dynamic>;
      return MapEntry(tipo, (
        itens: a['itens'] == null ? null : itens(a['itens'] as List<dynamic>),
        subitens: textos(a['subitens']),
        opcionais: textos(a['subitens_opcionais']),
        porItem: porGrupo(a['subitens_por_item']),
        checklist: porGrupo(a['checklist_por_item']),
      ));
    });
    return ModelosPainel._(itens(j['itens_padrao'] as List<dynamic>), textos(j['subitens_opcionais_padrao']), ambientes);
  }

  List<String> get tiposDeAmbiente => _ambientes.keys.toList()..sort();

  /// Itens principais (ordem Up to Down) do tipo de ambiente. Os subitens não
  /// nascem prontos: o vistoriador pendura cada um no item certo
  /// (Paredes → Planejados; Piso → Vaso sanitário, Sofá).
  List<ItemModelo> itensIniciais(String tipo, ModeloAmbiente modelo) {
    if (modelo == ModeloAmbiente.vazio) return const [];
    return _ambientes[tipo]?.itens ?? _ambientes[tipoParecido(tipo)]?.itens ?? _itensPadrao;
  }

  /// Ambiente com nome livre → o tipo conhecido mais parecido, para montar os itens (Tiago 06/11/2026):
  /// "Copa" → Cozinha, "Lavabo social" → Banheiro, "Sala de TV" → Sala, "Quarto do casal" → Dormitório.
  /// Primeiro o próprio nome (e sem o número do fim); depois os sinônimos; depois um tipo conhecido escrito
  /// dentro do nome ("Cozinha americana" → Cozinha). Sem nada parecido, devolve o nome (itens gerais).
  String tipoParecido(String nome) {
    final t = _tipoDe(nome.trim());
    if (_ambientes.containsKey(t)) return t;
    final n = ' ${_normal(t)} ';
    for (final (tipo, palavras) in _semelhantes) {
      if (!_ambientes.containsKey(tipo)) continue;
      if (palavras.any((p) => n.contains(' $p '))) return tipo;
    }
    String? achado;
    for (final tipo in _ambientes.keys) {
      final k = _normal(tipo);
      if (k.length >= 4 && n.contains(' $k ') && (achado == null || k.length > _normal(achado).length)) achado = tipo;
    }
    return achado ?? t;
  }

  static String _normal(String s) {
    const de = 'áàâãäéèêëíìîïóòôõöúùûüç', para = 'aaaaaeeeeiiiiooooouuuuc';
    final b = StringBuffer();
    for (final c in s.toLowerCase().split('')) {
      final i = de.indexOf(c);
      b.write(i < 0 ? c : para[i]);
    }
    return b.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  /// Sinônimos por tipo (na ordem: o primeiro que bater ganha). Palavras já sem acento e minúsculas.
  static const _semelhantes = <(String, List<String>)>[
    ('Lavabo', ['lavabo', 'toalete', 'toilette']),
    ('Banheiro', ['banheiro', 'wc', 'sanitario', 'banho', 'lavabo']),
    ('Cozinha', ['cozinha', 'copa', 'kitchenette', 'kitnet', 'quitinete']),
    ('Copa', ['copa']),
    ('Área de serviço', ['servico', 'tanque', 'lavanderia']),
    ('Lavanderia', ['lavanderia']),
    ('Suíte', ['suite']),
    ('Dormitório', ['dormitorio', 'quarto', 'dorm', 'estudio', 'hospedes']),
    ('Escritório', ['escritorio', 'office', 'biblioteca', 'estudo']),
    ('Sala', ['sala', 'living', 'estar', 'tv', 'home', 'jantar']),
    ('Área gourmet', ['gourmet', 'churrasqueira', 'churrasco', 'espaco gourmet']),
    ('Varanda', ['varanda', 'alpendre', 'balcao']),
    ('Sacada', ['sacada']),
    ('Terraço', ['terraco', 'cobertura']),
    ('Garagem', ['garagem', 'vaga', 'abrigo', 'estacionamento']),
    ('Corredor', ['corredor', 'circulacao', 'passagem']),
    ('Hall', ['hall', 'entrada', 'vestibulo']),
    ('Depósito', ['deposito', 'quartinho', 'dispensa', 'despensa']),
    ('Quintal', ['quintal', 'fundos', 'externa']),
    ('Jardim', ['jardim', 'gramado']),
    ('Escadaria', ['escada', 'escadaria']),
    ('Fachada', ['fachada', 'frente']),
  ];

  /// Sugestões de subitem para o ambiente: primeiro os mais comuns do tipo
  /// (definidos no painel), depois os opcionais. Com [principal], só as que
  /// fazem sentido naquele item (ventilador de teto no Teto, não no Piso).
  ///
  /// Cada ambiente tem os seus (Tiago, 02/11/2026: banheiro não sugere TV nem guarda-roupa);
  /// a lista geral só vale para ambiente que o painel não conhece. Com [principal], vêm
  /// primeiro os atalhos daquele item (Banheiro › Piso: Vaso sanitário, Banheira…).
  List<String> subitensPara(String nomeAmbiente, {String? principal}) {
    final a = _ambientes[tipoParecido(nomeAmbiente)];
    final todas = a == null ? {..._opcionaisPadrao} : {...a.subitens, ...a.opcionais};
    final g = grupoDoPrincipal(principal);
    // Porta tem checklist próprio, mas os subitens não se filtram por ela.
    if (g == null || g == 'porta') return todas.toList();
    final atalhos = a?.porItem[g];
    return {
      ...?(atalhos ?? _extras[g]),
      for (final n in todas)
        if (_cabe(n, g)) n,
    }.toList();
  }

  /// Checklist próprio do ambiente para o item (Banheiro › Paredes: registro, ducha higiênica,
  /// porta-papel…). Quando existe, é ele que vale, sem o da ficha (Tiago, 02/11/2026: no
  /// banheiro não aparece ponto de TV nem interfone).
  List<String> checklistPara(String nomeAmbiente, String? nomeItem) {
    final g = grupoDoPrincipal(nomeItem);
    if (g == null) return const [];
    return _ambientes[tipoParecido(nomeAmbiente)]?.checklist[g] ?? const [];
  }

  /// Onde cada sugestão pode ser pendurada. Sugestão fora da tabela vale em qualquer item.
  static final _onde = <String, Set<String>>{
    'Planejados': {'parede', 'piso'},
    'Móveis': {'piso'},
    'Mesas e cadeiras': {'piso'},
    'Utensílios domésticos': {'piso'},
    'Eletrodomésticos': {'piso'},
    'Geladeira': {'piso'},
    'Máquina de lavar': {'piso'},
    'Fogão': {'piso'},
    'Cooktop': {'piso', 'parede'},
    'Forno de embutir': {'piso', 'parede'},
    'Guarda-roupa': {'piso', 'parede'},
    'Vaso sanitário': {'piso'},
    'Tanque': {'piso'},
    'Churrasqueira': {'piso'},
    'Banheira': {'piso'},
    'Pia e gabinete': {'piso', 'parede'},
    'Box': {'piso', 'parede'},
    'Chuveiro': {'parede'},
    'Aquecedor': {'parede'},
    'Espelheira': {'parede'},
    'Painel de TV': {'parede'},
    'Ar-condicionado': {'parede', 'teto'},
    'Persiana': {'janela', 'parede'},
    'Cortinas': {'janela', 'parede'},
    'Tela de proteção': {'janela', 'parede'},
    'Cortina de vidro': {'parede', 'piso'},
    'Toldo': {'teto', 'parede'},
    'Guarda-corpo': {'piso', 'parede'},
    'Corrimão e guarda-corpo': {'piso', 'parede'},
    'Motor do portão': {'portão'},
    'Coifa': {'parede'},
    'Micro-ondas': {'piso', 'parede'},
    'Lava-louças': {'piso'},
    'Freezer': {'piso'},
    'Cafeteira': {'piso', 'parede'},
    'Bebedouro': {'piso', 'parede'},
    'Balcão': {'piso'},
    'Estante': {'piso', 'parede'},
    'Extintor': {'parede', 'piso'},
    'Quadro de energia': {'parede'},
    'Acessórios': {'parede'},
    'Interfone': {'parede'},
    'Projetor': {'teto', 'parede'},
    'Barra de apoio': {'parede'},
    'Varal': {'piso', 'teto', 'parede'},
    'Forno de pizza': {'piso'},
    'Iluminação': {'teto', 'parede', 'piso'},
    'Iluminação externa': {'parede', 'piso', 'teto'},
    'Bidê': {'piso'},
    'Hidromassagem/ofurô': {'piso'},
    'Nicho': {'parede'},
    'Exaustor': {'parede', 'teto'},
    'Bancada': {'parede', 'piso'},
    'Filtro de água': {'parede'},
    'Lareira': {'parede', 'piso'},
    "Caixa d'água": {'teto', 'piso'},
    'Calhas e rufos': {'teto', 'parede'},
    'Sauna': {'piso', 'parede'},
    'Chuveirão': {'piso', 'parede'},
    'Deck': {'piso'},
    'Secadora': {'piso'},
    'Casa de máquinas': {'piso'},
    'Motor e filtro': {'piso'},
    'Aquecimento': {'piso', 'parede'},
    'Iluminação da piscina': {'piso', 'parede'},
    'Interfone externo': {'parede', 'portão'},
    // Móveis e eletrodomésticos um a um (Tiago, 02/11/2026: sem "Móveis"/"Eletrodomésticos").
    for (final n in _noPiso) n: {'piso'},
    'TV': {'parede', 'piso'},
    'Ventilador': {'teto', 'parede', 'piso'},
    'Espelho': {'parede', 'piso'},
    'Depurador': {'parede'},
    'Purificador de água': {'parede', 'piso'},
    'Caixa de som': {'parede', 'piso'},
    'Soundbar': {'parede', 'piso'},
    'Climatizador': {'piso', 'parede'},
    'Computador': {'piso'},
    'Monitor': {'piso', 'parede'},
    'Impressora': {'piso'},
    'Roteador': {'parede', 'piso'},
    'Ferro de passar': {'piso'},
    'Liquidificador': {'piso'},
    'Air fryer': {'piso'},
    'Frigobar': {'piso'},
    'Adega': {'piso', 'parede'},
    // Planejados um a um: aéreo e paneleiro são de parede.
    'Armário aéreo': {'parede'},
    'Paneleiro': {'parede', 'piso'},
    'Torre quente': {'parede', 'piso'},
    'Armário inferior': {'parede', 'piso'},
    'Armário': {'parede', 'piso'},
    'Cabeceira': {'parede'},
    'Rack': {'piso', 'parede'},
    'Home theater': {'parede', 'piso'},
    'Sapateira': {'piso', 'parede'},
    'Lustre': {'teto'},
    'Pendente': {'teto'},
    'Luminária': {'teto', 'parede', 'piso'},
    'Arandela': {'parede'},
    'Fita de LED': {'teto', 'parede'},
    'Trilho de spots': {'teto'},
    'Refletor': {'parede', 'teto', 'piso'},
    'Poste de luz': {'piso'},
    'Balizador': {'piso', 'parede'},
    'Espeto de jardim': {'piso'},
    // Planejados, ventilação e alto padrão (Tiago, 03/11/2026).
    'Ilha': {'piso'},
    'Ilha de closet': {'piso'},
    'Nichos': {'parede'},
    'Bar': {'piso', 'parede'},
    'Armário de vassoura': {'parede', 'piso'},
    'Nicho de máquinas': {'parede', 'piso'},
    'Painel ripado': {'parede'},
    'Maleiro': {'parede'},
    'Cabideiro': {'parede'},
    'Bancada de trabalho': {'parede', 'piso'},
    'Closet': {'parede', 'piso'},
    'Ventilador de teto': {'teto'},
    'Toalheiro térmico': {'parede'},
    'Piso aquecido': {'piso'},
    'Fechadura digital': {'parede', 'porta'},
    'Vídeo porteiro': {'parede'},
    'Câmeras': {'parede', 'teto'},
    'Central de automação': {'parede'},
    'Som ambiente': {'teto', 'parede'},
    'Persiana motorizada': {'janela', 'parede'},
    'Aquecimento solar': {'teto', 'piso'},
    'Gerador': {'piso'},
  };

  static const _noPiso = [
    'Sofá', 'Poltrona', 'Mesa de centro', 'Mesa lateral', 'Mesa de jantar', 'Mesa externa', 'Mesa de escritório', 'Cadeira',
    'Banqueta', 'Cama', 'Colchão', 'Criado-mudo', 'Cômoda', 'Penteadeira', 'Escrivaninha', 'Gaveteiro', 'Aparador', 'Buffet',
    'Cristaleira', 'Tapete', 'Puff', 'Banco', 'Espreguiçadeira', 'Ombrelone', 'Berço', 'Arara de roupas', 'Enxoval',
    'Lava e seca', 'Esteira', 'Bicicleta ergométrica',
  ];

  /// Sugestões que só fazem sentido num tipo de item.
  static const _extras = <String, List<String>>{
    'teto': ['Ventilador de teto', 'Lustre', 'Pendente'],
    'parede': ['Ventilador de parede'],
    'piso': ['Ventilador de coluna'],
  };

  bool _cabe(String nome, String grupo) => _onde[nome]?.contains(grupo) ?? true;

  /// Teto/Cobertura/Forro → teto; Paredes/Muro → parede; Piso/Calçada → piso. Outro item: sem filtro.
  static String? grupoDoPrincipal(String? nome) {
    final n = (nome ?? '').toLowerCase();
    if (n.isEmpty) return null;
    if (n.contains('portão') || n.contains('portao')) return 'portão';
    if (n.contains('teto') || n.contains('cobertura') || n.contains('forro')) return 'teto';
    if (n.contains('parede') || n.contains('muro')) return 'parede';
    if (n.contains('piso') || n.contains('calçada')) return 'piso';
    if (n.contains('janela')) return 'janela';
    // Porta (só o item principal): checklist por ambiente, sem olho mágico no banheiro.
    if (n.startsWith('porta')) return 'porta';
    return null;
  }

  /// "Dormitório 2" → "Dormitório".
  String _tipoDe(String nome) {
    if (_ambientes.containsKey(nome)) return nome;
    final semNumero = nome.replaceFirst(RegExp(r' \d+$'), '');
    return semNumero;
  }
}
