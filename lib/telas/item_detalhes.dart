part of 'ambiente_item_page.dart';

// Folha Detalhes do item: campos da ficha, componentes e dicas.

/// Cores com bolinha para tocar (nome oficial → amostra).
const _amostras = <String, Color>{
  'branca': Color(0xFFFFFFFF),
  'branco gelo': Color(0xFFF2F4F3),
  'off-white': Color(0xFFF4EFE6),
  'bege': Color(0xFFD9C3A5),
  'palha': Color(0xFFE8DCB5),
  'cinza': Color(0xFF9CA3AF),
  'cinza claro': Color(0xFFD1D5DB),
  'grafite': Color(0xFF4B5563),
  'preta': Color(0xFF111827),
  'marrom': Color(0xFF7C4A2D),
  'amadeirada': Color(0xFFB07B4F),
  'azul': Color(0xFF3B6FD8),
  'verde': Color(0xFF4F9D69),
  'amarela': Color(0xFFF2C94C),
};

extension _ItemDetalhes on _AmbienteItemPageState {
  List<Componente> get _componentes => componentesDe(_respostas);

  /// Checklist do item: o do ambiente, quando existe, é o que vale (Tiago, 02/11/2026: no
  /// banheiro as paredes não sugerem ponto de TV nem interfone); senão o da ficha, com as
  /// peças próprias do item (Sofá: almofada, braço; Geladeira: porta-ovos, prateleira).
  List<String> get _listaDoChecklist {
    final doAmbiente = widget.servicos.modelos.checklistPara(widget.ambiente.nome, _item?.paiId == null ? _item?.nome : null);
    if (doAmbiente.isNotEmpty) return doAmbiente;
    return sugestoesComponentes(_ficha, _ficha, nomeItem: _item?.nome ?? '');
  }

  List<String> get _sugestoesComponentes {
    final l = _listaDoChecklist;
    return l.isNotEmpty ? l : sugestoesComponentes(_ficha, widget.servicos.fichas.generica, nomeItem: _item?.nome ?? '');
  }

  /// [copia]: ponto de partida de uma peça nova ("Duplicar", "mais uma separada").
  Future<void> _editarComponente([int? indice, String? nomeInicial, Componente? copia]) async {
    final lista = _componentes;
    final r = await showModalBottomSheet<RespostaComponente>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(top: false, child: ComponenteSheet(
        inicial: copia ?? (indice == null ? null : lista[indice]),
        comoNovo: copia != null,
        nomeInicial: nomeInicial,
        sugestoes: _sugestoesComponentes,
        fichaId: _ficha.id,
        nomeItem: _item?.nome ?? '',
      )),
    );
    if (r == null || !mounted) return;
    final nova = [...lista];
    if (r.excluir && indice != null) {
      nova.removeAt(indice);
    } else if (r.componente != null) {
      final c = r.componente!;
      if (indice != null) {
        nova[indice] = c;
      } else {
        // Igual a uma que já existe (Tiago, 03/11/2026): oferece somar na quantidade dela.
        final igual = nova.indexWhere((x) => x.igualA(c));
        if (igual >= 0 && await _perguntarSomar(nova[igual], c)) {
          nova[igual] = nova[igual].copiar(quantidade: nova[igual].quantidade + c.quantidade);
        } else {
          nova.add(c);
        }
      }
    }
    if (!mounted) return;
    _trocarComponentes(nova);
    _salvar();
    if (r.duplicar && r.componente != null) {
      await _editarComponente(null, null, r.componente!.copiar(quantidade: 1, excecoes: const [], obs: ''));
    }
  }

  Future<bool> _perguntarSomar(Componente existente, Componente nova) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Já existe uma igual'),
        content: Text('"${existente.resumo}" tem as mesmas características. Somar ${nova.quantidade} na quantidade dela?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Manter separada')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Somar')),
        ],
      ),
    );
    return r ?? true;
  }

  /// Peça já lançada no checklist: editar uma das que existem ou lançar mais uma, separada,
  /// com as características próprias (plafon e luminária de trilho; tomada de 10 A e de 20 A).
  Future<void> _tocarPecaDoChecklist(String n) async {
    final lista = _componentes;
    final iguais = [for (final (i, c) in lista.indexed) if (c.nome.toLowerCase() == n.toLowerCase()) i];
    if (iguais.isEmpty) return _editarComponente(null, n);
    final escolha = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(n[0].toUpperCase() + n.substring(1), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          for (final i in iguais)
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(lista[i].resumo),
              onTap: () => Navigator.pop(c, i),
            ),
          ListTile(
            leading: Icon(Icons.add_circle_outline_rounded, color: CoresRenova.azul),
            title: Text('Mais uma: $n', style: TextStyle(fontWeight: FontWeight.w700, color: CoresRenova.azul)),
            subtitle: const Text('Separada, com tipo, material e estado próprios'),
            onTap: () => Navigator.pop(c, -1),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (escolha == null || !mounted) return;
    escolha >= 0 ? await _editarComponente(escolha) : await _editarComponente(null, n);
  }

  /// Troca os componentes. Com o texto escrito à mão, atualiza só o trecho dos
  /// componentes (o resto fica); se não achar o trecho, oferece "Refazer".
  void _trocarComponentes(List<Componente> nova) {
    final antes = _componentes;
    _mudar(() => _respostas = comComponentes(_respostas, nova));
    if (_auto) return;
    final t = textoComComponentesTrocados(_descricao.text, antes, _componentes);
    if (t == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('O texto foi escrito à mão e não foi atualizado com os componentes.'),
        action: SnackBarAction(
          label: 'Refazer',
          onPressed: () => _atualizar(() {
            _auto = true;
            _trocarTexto(_fraseDosCampos(_doFormulario().copyWith(descricao: '')));
          }),
        ),
      ));
    } else if (t != _descricao.text.trim()) {
      _trocarTexto(t);
      _salvarEmInstantes();
    }
  }

  /// Itens do mesmo tipo nos outros ambientes da vistoria (o deste ambiente vem da memória).
  Future<void> _carregarModelos(Item item) async {
    if (_saida) return;
    try {
      var outros = _outrosAmbientes;
      if (outros == null) {
        final banco = widget.servicos.banco;
        final lidos = <(String, List<Item>)>[];
        for (final a in await banco.ambientes(widget.vistoria.id)) {
          if (a.id == widget.ambiente.id) continue;
          lidos.add((a.complemento.trim().isEmpty ? a.nome : '${a.nome} ${a.complemento.trim()}', await banco.itens(a.id)));
        }
        outros = _outrosAmbientes = lidos;
      }
      final titulo = widget.ambiente.complemento.trim().isEmpty
          ? widget.ambiente.nome
          : '${widget.ambiente.nome} ${widget.ambiente.complemento.trim()}';
      final modelos = modelosParaCopiar(
          fichas: widget.servicos.fichas, atual: item, ambientes: [(titulo, _itensDoAmbiente), ...outros]);
      // Só vale para o item que ainda está na tela.
      if (_item?.id == item.id) _modelos = modelos;
    } catch (_) {
      if (_item?.id == item.id) _modelos = const [];
    }
  }

  /// "Copiar de: Sala": traz a estrutura do mesmo item de outro ambiente; ficam as peças,
  /// os defeitos e a observação deste.
  void _copiarDe(ModeloDeItem m) {
    _mudar(() => _respostas = aplicarCopia(_respostas, m.respostas));
    _salvar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Copiado de ${m.ambiente}. Confira e ajuste o que for diferente.'),
    ));
  }

  /// Mudança nos campos da ficha, com as regras: garantia que pede pintura nova
  /// (pergunta antes de trocar), novo sem defeito e pedido da foto do defeito.
  Future<void> _mudarFicha(BuildContext folha, Map<String, Object?> r) async {
    var novo = r;
    final pinturaAntes = _respostas['pintura'];
    final pintura = novo['pintura'];
    final pedeNova = garantiaPedePinturaNova(_garantia) && fichasDaPinturaNova.contains(_ficha.id);
    if (pedeNova && pintura != pinturaAntes && pintura != null && pintura != 'nova') {
      final ok = await showDialog<bool>(
        context: folha,
        builder: (c) => AlertDialog(
          icon: Icon(Icons.warning_amber_rounded, color: CoresRenova.aviso),
          title: Text('Garantia ${nomeDaGarantia(_garantia)}'),
          content: const Text('Nesta garantia a pintura deve ser NOVA. Só altere se estiver realmente danificada. '
              'Tem certeza que deseja alterar?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Manter nova')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Alterar mesmo assim')),
          ],
        ),
      );
      if (ok != true || !mounted) {
        _versao.value++;
        return;
      }
      novo = {...novo, chavePinturaForaDaGarantia: true};
    } else if (pintura == 'nova') {
      novo = {...novo}..remove(chavePinturaForaDaGarantia);
    }
    // Novo não tem defeito: com defeito marcado, nova/novo vira "em bom estado".
    final regra = semNovoComDefeito(novo);
    novo = regra.respostas;
    if (pedeNova && novo['pintura'] != 'nova' && novo['pintura'] != null) novo = {...novo, chavePinturaForaDaGarantia: true};
    // Defeito novo marcado: pede a foto dele (a prova na saída).
    List<String> lista(Object? v) => v is List ? [for (final x in v) '$x'] : const [];
    final antes = lista(_respostas['defeitos']).toSet();
    final novos = lista(novo['defeitos']).where((d) => !antes.contains(d)).toList();
    _mudar(() {
      _respostas = novo;
      if (novos.isNotEmpty) _fotografarDefeito = novos.last;
      if (regra.aviso.isNotEmpty) _avisoFicha = regra.aviso;
    });
  }

  Widget _avisoDaFicha() => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(color: CoresRenova.azulSuave, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, size: 18, color: CoresRenova.azul),
          const SizedBox(width: 8),
          Expanded(child: Text(_avisoFicha, style: const TextStyle(fontWeight: FontWeight.w600))),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () {
              _atualizar(() => _avisoFicha = '');
              _versao.value++;
            },
          ),
        ]),
      );

  Widget _pedidoFotoDefeito(BuildContext folha) {
    void fechar() {
      _atualizar(() => _fotografarDefeito = '');
      _versao.value++;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(color: CoresRenova.avisoSuave, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(Icons.photo_camera_rounded, size: 18, color: CoresRenova.aviso),
        const SizedBox(width: 8),
        Expanded(
          child: Text('Fotografe o defeito: $_fotografarDefeito',
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        TextButton(onPressed: fechar, child: const Text('Depois')),
        FilledButton(
          onPressed: () {
            fechar();
            Navigator.pop(folha);
            _abrirFotos(camera: true);
          },
          child: const Text('Fotografar'),
        ),
      ]),
    );
  }

  Widget _linhaCopiar(Item item) {
    final vazio = estruturaDasRespostas(_respostas).isEmpty;
    final nomes = <String, int>{};
    for (final m in _modelos) {
      nomes[m.ambiente] = (nomes[m.ambiente] ?? 0) + 1;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: vazio ? CoresRenova.azulSuave : CoresRenova.fundo,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.content_copy_rounded, size: 16, color: CoresRenova.azul),
          const SizedBox(width: 6),
          Expanded(
            child: Text(vazio ? 'Igual a outro ambiente? Copie e ajuste' : 'Copiar de outro ambiente',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in _modelos)
            ActionChip(
              label: Text(m.rotulo(comItem: (nomes[m.ambiente] ?? 0) > 1)),
              onPressed: () => _copiarDe(m),
            ),
        ]),
      ]),
    );
  }

  /// Pintura no próprio item, a um toque (entrada): é o campo mais usado. Os outros ficam em Detalhes.
  Widget? _cartaoPintura() {
    if (_saida || _registro != null || !_usaFicha) return null;
    final f = _fichaCampos(context);
    final c = f.visiveis.where((c) => c.id == 'pintura' && c.tipo == TipoCampo.escolha).firstOrNull;
    if (c == null) return null;
    return Cartao(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(c.rotulo, style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
        const SizedBox(height: 8),
        f.campo(context, c),
      ]),
    );
  }

  FichaCampos _fichaCampos(BuildContext ctx) => FichaCampos(
        ficha: _ficha,
        paletas: widget.servicos.fichas.paletas,
        respostas: _respostas,
        nomeItem: _item?.nome ?? '',
        nomeAmbiente: widget.ambiente.nome,
        aoMudar: (r) => _mudarFicha(ctx, r),
        embutido: true,
        preferidas: escolhasMaisUsadas([for (final m in _modelos) m.respostas]),
      );

  /// Detalhes (Tiago, 24/12/2026, igual ao iPhone): uma lista só, sem abas. Em cima, o texto como fica; a pintura vem
  /// aberta; o resto é uma linha cada, com o que já foi escolhido. A explicação das opções abre no "?".
  Future<void> _abrirDetalhes() async {
    final item = _item;
    if (item == null) return;
    // Abre na hora; as sugestões de "Copiar de" chegam por trás e a folha se atualiza.
    _carregarModelos(item).then((_) {
      if (mounted) _versao.value++;
    });
    String? aberta = _contagemIa.isNotEmpty
        ? '@comp'
        : _usaFicha
            ? (_fichaCampos(context).visiveis.where((c) => c.id == 'pintura').firstOrNull ??
                    _fichaCampos(context).visiveis.firstOrNull)
                ?.id
            : 'pintura';
    String? ajuda;
    final acao = await showModalBottomSheet<VoidCallback>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, mudar) {
          Widget linha(String id, String rotulo, String valor, Widget corpo, {List<String> dicas = const []}) => LinhaDetalhe(
                key: ValueKey(id),
                rotulo: rotulo,
                valor: valor,
                aberta: aberta == id,
                dicas: dicas,
                ajudaAberta: ajuda == id,
                aoTocar: () => mudar(() => aberta = aberta == id ? null : id),
                aoAjudar: () => mudar(() => ajuda = ajuda == id ? null : id),
                corpo: corpo,
              );
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.8,
            maxChildSize: 0.95,
            builder: (_, rolagem) => ValueListenableBuilder(
              valueListenable: _versao,
              builder: (_, _, _) {
                final comps = _componentes;
                final f = _fichaCampos(ctx);
                final campos = _usaFicha ? f.visiveis : const <Campo>[];
                return Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(item.nome, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.2)),
                          Text('Detalhes', style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
                        ]),
                      ),
                      FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Pronto')),
                    ]),
                  ),
                  Expanded(
                    child: ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(16, 0, 16, 30), children: [
                      // Ouve o próprio texto: a frase é montada um quadro depois do toque, e aqui não pode ficar para trás.
                      ValueListenableBuilder(
                        valueListenable: _descricao,
                        builder: (_, _, _) => TextoComoFica(_descricao.text.trim()),
                      ),
                      if (_avisoFicha.isNotEmpty) _avisoDaFicha(),
                      if (_fotografarDefeito.isNotEmpty) _pedidoFotoDefeito(ctx),
                      if (_usaFicha && _modelos.isNotEmpty) _linhaCopiar(item),
                      for (final c in [...campos.where((c) => c.id == 'pintura'), ...campos.where((c) => c.id != 'pintura')])
                        linha(c.id, c.rotulo, valorCurto(c, _respostas[c.id]), f.campo(ctx, c), dicas: dicasDoCampo(c)),
                      if (!_usaFicha) ..._linhasGenericas(item, linha),
                      linha('@comp', 'Componentes', comps.map((c) => '${c.quantidade} ${c.nome}').join(', '),
                          _conteudoComponentes(),
                          dicas: const ['Toque no que o item tem. O que não tem, deixe sem marcar.']),
                      linha('@qtd', 'Quantidade', '$_quantidade', Align(alignment: Alignment.centerLeft, child: _quantidadePilula())),
                      if (widget.ajustes == null)
                        linha(
                            '@sub',
                            'Subitens',
                            'adicionar',
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                  onPressed: () => Navigator.pop(ctx, _novoSubitem),
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Adicionar subitem')),
                            ),
                            dicas: const ['Um subitem é descrito e fotografado à parte, logo abaixo deste item.']),
                      if (_ficha.dicas.isNotEmpty)
                        linha(
                            '@dicas',
                            'Dicas',
                            'ver',
                            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              for (final d in _ficha.dicas)
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text('• $d', style: const TextStyle(fontSize: 14, height: 1.4))),
                            ])),
                    ]),
                  ),
                ]);
              },
            ),
          );
        },
      ),
    );
    if (acao != null && mounted) acao();
  }

  Widget _conteudoComponentes() {
    final lista = _componentes;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_contagemIa.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: CoresRenova.azulSuave, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.auto_awesome_rounded, size: 16, color: CoresRenova.azul),
              SizedBox(width: 6),
              Text('Contagem da Nova pelas fotos', style: TextStyle(fontWeight: FontWeight.w700, color: CoresRenova.azul)),
            ]),
            const SizedBox(height: 6),
            for (final c in _contagemIa)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                    '${Componente(nome: c.componente, quantidade: c.quantidade, material: c.material, estado: c.estado).resumo}'
                    '${c.certeza == 'alta' ? '' : ' (confira)'}',
                    style: const TextStyle(fontSize: 13)),
              ),
            const SizedBox(height: 6),
            Row(children: [
              TextButton(
                  onPressed: () => _atualizar(() {
                        _contagemIa = [];
                        _versao.value++;
                      }),
                  child: const Text('Ignorar')),
              const Spacer(),
              FilledButton.icon(
                onPressed: _usarContagem,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Usar contagem'),
              ),
            ]),
          ]),
        ),
      if (lista.isEmpty)
        Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('Tomadas, interruptores, luminárias, ralo… com quantidade, material e estado.',
              style: TextStyle(color: CoresRenova.apagado)),
        ),
      for (final (n, c) in lista.indexed)
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _editarComponente(n),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Icon(c.temDefeito ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
                  size: 20, color: c.temDefeito ? CoresRenova.pendente : CoresRenova.ok),
              const SizedBox(width: 10),
              Expanded(
                child: Text(c.resumo,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.temDefeito ? CoresRenova.pendente : CoresRenova.tinta)),
              ),
              Icon(Icons.edit_outlined, size: 18, color: CoresRenova.apagado),
            ]),
          ),
        ),
      ..._checklist(lista),
      const SizedBox(height: 6),
      OutlinedButton.icon(
        onPressed: () => _editarComponente(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Outro componente'),
      ),
    ]);
  }

  /// Checklist da ficha: toda peça que o item costuma ter, na mesma ordem sempre.
  /// Marcada = já informada; as outras, um toque informa quantidade e estado.
  /// O que não existe no imóvel simplesmente fica sem marcar.
  List<Widget> _checklist(List<Componente> lista) {
    // O do ambiente, quando existe, substitui o da ficha (ver [_listaDoChecklist]).
    final itens = _listaDoChecklist;
    if (itens.isEmpty) return const [];
    bool tem(String n) => lista.any((c) => c.nome.toLowerCase() == n.toLowerCase());
    return [
      const SizedBox(height: 10),
      Rotulo('Checklist · ${_ficha.nome}'),
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text('Toque no que o item tem. O que não tem, deixe sem marcar.',
            style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
      ),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in itens)
          FilterChip(
            label: Text(_qtdNoChecklist(lista, n) > 1 ? '$n ×${_qtdNoChecklist(lista, n)}' : n),
            selected: tem(n),
            showCheckmark: true,
            // Marcado: letra e ✓ brancos sobre o fundo escuro (antes ficava ilegível).
            labelStyle: tem(n) ? const TextStyle(color: Colors.white, fontWeight: FontWeight.w600) : null,
            checkmarkColor: Colors.white,
            onSelected: (_) => _tocarPecaDoChecklist(n),
          ),
      ]),
    ];
  }

  int _qtdNoChecklist(List<Componente> lista, String n) =>
      lista.where((c) => c.nome.toLowerCase() == n.toLowerCase()).fold(0, (s, c) => s + c.quantidade);

  /// Item sem ficha própria: os quatro campos de sempre, uma linha cada.
  List<Widget> _linhasGenericas(
          Item item, Widget Function(String id, String rotulo, String valor, Widget corpo, {List<String> dicas}) linha) =>
      [
        linha('pintura', 'Pintura', _pintura, _chipsQuebrando(estadosPintura, _pintura, (v) => _mudar(() => _pintura = v))),
        linha(
            'material',
            'Material',
            _material,
            _chipsQuebrando([...{...materiaisPara(item.nome), if (_material.isNotEmpty) _material}], _material,
                (v) => _mudar(() => _material = v),
                outro: true)),
        linha('cor', 'Cor', _cor, _amostrasCor()),
        linha(
            'estado',
            'Estado',
            _estado,
            _chipsQuebrando([...estadosConservacao, ...estadosFuncionamento.skip(1)], _estado, (v) => _mudar(() => _estado = v))),
      ];

  Widget _quantidadePilula() => Container(
        decoration: BoxDecoration(color: CoresRenova.fundo, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: _quantidade > 1 ? () => _mudar(() => _quantidade--) : null,
            icon: const Icon(Icons.remove_rounded, size: 18),
          ),
          Text('Qtd $_quantidade', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _mudar(() => _quantidade++),
            icon: const Icon(Icons.add_rounded, size: 18),
          ),
        ]),
      );

  /// Chips de toque único; tocar de novo no escolhido desmarca.
  Widget _chipsQuebrando(List<String> opcoes, String valor, ValueChanged<String> aoMudar, {bool outro = false}) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in opcoes)
            ChoiceChip(
              label: Text(o),
              selected: o == valor,
              showCheckmark: false,
              onSelected: (_) => aoMudar(o == valor ? '' : o),
            ),
          if (outro)
            ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: const Text('Outro'),
              onPressed: () async {
                final c = TextEditingController();
                final v = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Material'),
                    content: TextField(controller: c, autofocus: true),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Usar')),
                    ],
                  ),
                );
                c.dispose();
                if (v != null && v.isNotEmpty) aoMudar(v);
              },
            ),
      ]);

  Widget _amostrasCor() => SizedBox(
        height: 66,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final e in _amostras.entries)
            GestureDetector(
              onTap: () => _mudar(() => _cor = _cor == e.key ? '' : e.key),
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: e.value,
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: _cor == e.key ? CoresRenova.laranja : CoresRenova.linha, width: _cor == e.key ? 3 : 1),
                    ),
                    child: _cor == e.key
                        ? Icon(Icons.check_rounded,
                            size: 18, color: e.value.computeLuminance() > 0.5 ? CoresRenova.tinta : Colors.white)
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Text(e.key, style: TextStyle(fontSize: 10, color: CoresRenova.apagado)),
                ]),
              ),
            ),
        ]),
      );
}

/// O que já foi escolhido num campo, em poucas palavras (a linha fechada dos Detalhes).
String valorCurto(Campo c, Object? v) {
  if (v == null || v == '' || (v is List && v.isEmpty) || (v is Map && v.isEmpty)) return '';
  if (v is bool) return v ? 'sim' : 'não';
  if (v is List) return v.join(', ');
  if (v is Map) {
    if (c.tipo == TipoCampo.cor) return [v['marca'], v['nome']].where((x) => x != null && '$x'.isNotEmpty).join(' ');
    return v.entries.map((e) => '${e.value} ${e.key}').join(', ');
  }
  return '$v${c.unidade == null ? '' : ' ${c.unidade}'}';
}

List<String> dicasDoCampo(Campo c) => [
      ?c.ajuda,
      for (final o in c.opcoes)
        if (o.dica case final d?) '${o.valor}: $d',
    ];

/// Uma linha dos Detalhes: fechada, mostra o nome e o que foi escolhido; aberta, as opções.
class LinhaDetalhe extends StatelessWidget {
  final String rotulo;
  final String valor;
  final bool aberta;
  final List<String> dicas;
  final bool ajudaAberta;
  final VoidCallback aoTocar;
  final VoidCallback aoAjudar;
  final Widget corpo;

  const LinhaDetalhe(
      {super.key,
      required this.rotulo,
      required this.valor,
      required this.aberta,
      required this.aoTocar,
      required this.aoAjudar,
      required this.corpo,
      this.dicas = const [],
      this.ajudaAberta = false});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: CoresRenova.linha))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Semantics(
                button: true,
                expanded: aberta,
                child: InkWell(
                  onTap: aoTocar,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Row(children: [
                      Flexible(
                          child: Text(rotulo,
                              style: TextStyle(
                                  fontSize: 14.5,
                                  color: aberta ? CoresRenova.tinta : CoresRenova.apagado,
                                  fontWeight: aberta ? FontWeight.w700 : FontWeight.w500))),
                      if (!aberta) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(valor.isEmpty ? 'escolher' : valor,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: valor.isEmpty ? FontWeight.w400 : FontWeight.w700,
                                  color: valor.isEmpty ? CoresRenova.apagado : CoresRenova.tinta)),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 20, color: CoresRenova.apagado),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
            if (aberta && dicas.isNotEmpty)
              Semantics(
                button: true,
                label: 'Ajuda sobre $rotulo',
                child: InkResponse(
                  onTap: aoAjudar,
                  child: SizedBox.square(
                    dimension: 44,
                    child: Center(
                      child: CircleAvatar(
                          radius: 15,
                          backgroundColor: CoresRenova.azulSuave,
                          child: Text('?', style: TextStyle(fontWeight: FontWeight.w700, color: CoresRenova.azul))),
                    ),
                  ),
                ),
              ),
          ]),
          if (aberta && ajudaAberta)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(color: CoresRenova.fundo, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final d in dicas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(d, style: TextStyle(fontSize: 13, height: 1.35, color: CoresRenova.apagado)),
                  ),
              ]),
            ),
          if (aberta) Padding(padding: const EdgeInsets.only(bottom: 14), child: corpo),
        ]),
      );
}

/// "O texto fica assim": a frase do item, em cima dos Detalhes.
class TextoComoFica extends StatelessWidget {
  final String texto;
  const TextoComoFica(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => texto.isEmpty
      ? const SizedBox.shrink()
      : Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(border: Border.all(color: CoresRenova.linha), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('O texto fica assim', style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
            Text(texto, style: const TextStyle(fontSize: 14.5, height: 1.4)),
          ]),
        );
}
