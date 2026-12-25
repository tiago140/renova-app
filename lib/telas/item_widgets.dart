part of 'ambiente_item_page.dart';

// Peças da tela do item: cabeçalho com bolinhas, caixa de texto que cresce,
// fotos, confira, subitens e renomear.

extension _ItemWidgets on _AmbienteItemPageState {
  /// Item principal do item na tela (ele mesmo, se já for o principal).
  Item _principalDe(Item i) {
    if (i.paiId == null) return i;
    for (final x in _itensDoAmbiente) {
      if (x.id == i.paiId) return x;
    }
    return i;
  }

  /// Item que veio da entrada, com a estrutura travada.
  bool _itemDaEntrada(Item i) => _estruturaTravada && i.entradaItemId != null;

  /// Novo subitem: mesmo estando num subitem, ele vai sempre para o item principal
  /// (no Box, "+ Subitem" cria "Paredes › Chuveiro").
  Future<void> _novoSubitem() async {
    final pai = _principalDe(_item!);
    final existentes = _itens.where((i) => i.paiId == pai.id).map((i) => i.nome).toSet();
    final escolha = await escolherSubitens(
      context,
      titulo: 'Subitem de ${pai.nome}',
      subtitulo: 'Ex.: Piso › Geladeira, Fogão, Sofá',
      opcoes: widget.servicos.modelos.subitensPara(widget.ambiente.nome, principal: pai.nome),
      existentes: existentes,
    );
    if (escolha == null || escolha.isEmpty || !mounted) return;
    var nomes = escolha;
    if (nomes.length == 1 && nomes.first.isEmpty) {
      final c = TextEditingController();
      final nome =
          await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text('Subitem de ${pai.nome}'),
              content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Adicionar')),
              ],
            ),
          ) ??
          '';
      c.dispose();
      nomes = [if (nome.isNotEmpty) nome];
    }
    if (nomes.isEmpty) return;
    await _salvar();
    // Um subitem para cada escolhido; abre o primeiro.
    String? primeiro;
    for (final n in nomes) {
      final novo = await widget.servicos.banco.adicionarItem(widget.ambiente.id, n, paiId: pai.id);
      primeiro ??= novo.id;
    }
    await _carregar(primeiro!);
  }

  Future<void> _renomear() async {
    final c = TextEditingController(text: _item!.nome);
    final nome = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nome do item'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Salvar')),
        ],
      ),
    );
    c.dispose();
    if (nome == null || nome.isEmpty) return;
    final nomeFinal = nomeSemCaixaAlta(nome);
    // Nome novo na memória e gravado na fila (sem reler o ambiente do banco).
    _atualizar(() => _guardarNaMemoria(_doFormulario().copyWith(nome: nomeFinal)));
    await _salvar();
  }

  /// Exclui o item aberto (com os subitens e as fotos, se for principal) e vai para o vizinho.
  /// Subitens do mesmo item principal (a partir do principal ou de um subitem).
  List<Item> _irmaosDe(Item? item) {
    if (item == null) return const [];
    final pai = item.paiId ?? item.id;
    return [for (final i in _itensDoAmbiente) if (i.paiId == pai) i];
  }

  /// Itens principais do ambiente (Teto, Paredes, Porta…), na ordem de agora.
  List<Item> get _principais => [for (final i in _itensDoAmbiente) if (i.paiId == null) i];

  /// Arrasta os subitens (Tiago, 02/11/2026) ou os itens principais (03/11/2026) para a ordem que quiser;
  /// a numeração acompanha e cada subitem vai junto com o seu item.
  Future<void> _reordenarSubitens({bool principais = false}) async {
    final item = _item;
    final ordem = principais ? [..._principais] : [..._irmaosDe(item)];
    if (item == null || ordem.length < 2) return;
    final pai = _itensDoAmbiente.where((i) => i.id == (item.paiId ?? item.id)).firstOrNull;
    final titulo = principais ? 'Itens de ${widget.ambiente.titulo}' : 'Subitens de ${pai?.nome ?? ''}';
    final salvar = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(titulo, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(principais ? 'Segure e arraste. Os subitens vão junto com o seu item.' : 'Segure e arraste. A numeração acompanha.', style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
            const SizedBox(height: 8),
            Flexible(
              child: ReorderableListView(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                onReorderItem: (de, para) => setLocal(() => ordem.insert(para, ordem.removeAt(de))),
                children: [
                  for (final (n, s) in ordem.indexed)
                    ReorderableDelayedDragStartListener(
                      key: ValueKey(s.id),
                      index: n,
                      child: ListTile(
                        leading: CircleAvatar(radius: 14, child: Text('${n + 1}', style: const TextStyle(fontSize: 12))),
                        title: Text(s.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                        trailing: ReorderableDragStartListener(
                            index: n, child: Icon(Icons.drag_handle_rounded, color: CoresRenova.apagado)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar ordem')),
          ]),
        ),
      ),
    );
    if (salvar != true || !mounted) return;
    _salvar();
    await _filaGravacao;
    await widget.servicos.banco.reordenarItens([for (final s in ordem) s.id]);
    if (mounted) await _carregar(item.id);
  }

  Future<void> _excluirItem() async {
    final item = _item;
    if (item == null) return;
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Excluir ${item.nome}${item.paiId == null ? ', os subitens' : ''} e as fotos?'),
            content: const Text('Dá para desfazer pelo botão Desfazer da vistoria (últimas 3 ações).'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: CoresRenova.pendente),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Excluir'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok || !mounted) return;
    await _pararDitado();
    // Espera as gravações pendentes: nada pode regravar o item depois de excluído.
    await _filaGravacao;
    await Desfazer.excluirItem(widget.servicos.banco, item.id, item.nome);
    if (!mounted) return;
    final restantes = _itens.where((i) => i.id != item.id && i.paiId != item.id).toList();
    if (restantes.isEmpty) {
      Navigator.pop(context);
      return;
    }
    // Segue para o item que ocupa o lugar do excluído (ou o último, se era o final).
    final alvo = restantes[_indice < restantes.length ? _indice : restantes.length - 1];
    await _carregar(alvo.id);
  }

  /// [camera] = "Fotografar": abre a câmera direto e volta para o item.
  /// Sem [camera] (toque nas miniaturas): abre a grade para ver, editar e marcar.
  Future<void> _abrirFotos({bool camera = false}) async {
    // O ditado continua aberto na câmera (mesmo item): só grava o que já está no texto.
    // Teclado fechado antes de cobrir a tela: o campo focado por baixo da câmera tentava se mostrar na tela
    // ("Null check" em getOffsetToReveal, app_erros).
    FocusManager.instance.primaryFocus?.unfocus();
    await _salvar();
    if (!mounted) return;
    final item = _item!;
    final temProximo = _indice < _itens.length - 1;
    final alvo = AlvoFotos(
      vistoriaId: widget.vistoria.id,
      ambienteNome: widget.ambiente.titulo,
      itemId: item.id,
      itemNome: item.nome,
      texto: item.descricao,
      exigeCantos: item.cantos,
      referencias: _saida && !_revistoria
          ? [for (final f in _fotosEntrada) if (!f.ehVideo && File(f.caminho).existsSync()) f.caminho]
          : const [],
    );
    // "Fotografar": a câmera abre numa rota só, sem animação, e volta direto ao item.
    final r = camera
        ? await abrirCameraDireto(context,
            servicos: widget.servicos,
            alvo: alvo,
            temProximo: temProximo,
            // Fotos que ainda estavam sendo gravadas quando a câmera fechou: atualiza as miniaturas.
            aoGuardarPendentes: () {
              if (mounted) _preencher();
            })
        : await Navigator.push<String>(context,
            MaterialPageRoute(builder: (_) => FotosItemPage(servicos: widget.servicos, temProximo: temProximo, alvo: alvo)));
    if (!mounted) return;
    if (r == 'proximo' && temProximo) {
      _irPara(_indice + 1);
    } else {
      _preencher();
    }
  }

  // ---------- Tela ----------

  /// Topo: item, ambiente, posição, setas e bolinhas de progresso (tocar vai ao item).
  Widget _cabecalho(Item item, Color cor) {
    final pai = item.paiId == null ? null : _itensDoAmbiente.where((i) => i.id == item.paiId).firstOrNull;
    bool pronto(Item i) => _saida ? i.verificado : i.temTexto;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Column(
        children: [
          Row(
            children: [
              BotaoRedondo(Icons.arrow_back_rounded, 'Voltar', () => Navigator.maybePop(context)),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onLongPress: _renomear,
                  // Divide a linha com os botões: a letra grande não cresce aqui (igual ao iPhone).
                  child: MediaQuery.withNoTextScaling(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pai != null ? '${pai.nome} › ${item.nome}' : item.nome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: CoresRenova.tinta, height: 1.3),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_numeroAmbiente > 0 ? '${numeracaoDoAmbiente(_numeroAmbiente, _itensDoAmbiente)[item.id]} · ' : ''}'
                          '${widget.ambiente.titulo} · ${widget.ajustes != null ? 'ajuste ' : ''}${_indice + 1} de ${_itens.length}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13,
                              color: CoresRenova.escuroAtivo ? CoresRenova.apagado : CoresRenova.azul,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              for (final (icone, rotulo, alvo) in [
                (Icons.chevron_left_rounded, 'Item anterior', _indice > 0 ? _indice - 1 : null),
                (Icons.chevron_right_rounded, 'Próximo item', _indice < _itens.length - 1 ? _indice + 1 : null),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: rotulo,
                    child: Material(
                      color: CoresRenova.escuroAtivo ? CoresRenova.campo : CoresRenova.azulSuave,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: alvo == null ? null : () => _irPara(alvo),
                        child: SizedBox(
                          width: 42,
                          height: 40,
                          child: Icon(icone,
                              size: 24, color: alvo == null ? CoresRenova.tinta.withValues(alpha: 0.35) : CoresRenova.tinta),
                        ),
                      ),
                    ),
                  ),
                ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                onSelected: (v) {
                  if (v == 'renomear') _renomear();
                  if (v == 'favoritas') _favoritas();
                  if (v == 'excluir') _excluirItem();
                  if (v == 'reordenar') _reordenarSubitens();
                  if (v == 'reordenar_itens') _reordenarSubitens(principais: true);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'favoritas', child: Text('Frases favoritas')),
                  // Item que vem da entrada não se renomeia nem se apaga (Tiago, 16/12/2026).
                  if (!_itemDaEntrada(_item!)) const PopupMenuItem(value: 'renomear', child: Text('Renomear item')),
                  if (widget.ajustes == null && !_estruturaTravada && _irmaosDe(_item).length > 1)
                    const PopupMenuItem(value: 'reordenar', child: Text('Reordenar subitens')),
                  if (widget.ajustes == null && !_estruturaTravada && _principais.length > 1)
                    const PopupMenuItem(value: 'reordenar_itens', child: Text('Reordenar itens do ambiente')),
                  // Em ajuste pedido pelo escritório a lista de itens é fixa: não exclui.
                  if (widget.ajustes == null && !_itemDaEntrada(_item!))
                    PopupMenuItem(value: 'excluir', child: Text('Excluir item', style: TextStyle(color: CoresRenova.pendente))),
                ],
              ),
            ],
          ),
          SizedBox(
            height: 14,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 1),
              children: [
                for (var i = 0; i < _itens.length; i++)
                  GestureDetector(
                    onTap: () => _irPara(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 3.5),
                      width: i == _indice ? 22 : (_itens[i].paiId != null ? 7 : 10),
                      decoration: BoxDecoration(
                        color: i == _indice ? CoresRenova.azul : (pronto(_itens[i]) ? CoresRenova.ok : CoresRenova.linha),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Vistoria em ajuste: o que o escritório pediu para refazer neste item.
  Widget _faixaAjuste(String motivo) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: CoresRenova.pendenteSuave,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CoresRenova.pendente.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.replay_rounded, size: 20, color: CoresRenova.pendente),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'REFAZER · PEDIDO DO ESCRITÓRIO',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w800,
                    color: CoresRenova.pendente,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  motivo.isEmpty ? 'Refaça o texto e as fotos deste item.' : motivo,
                  style: TextStyle(fontSize: 13.5, height: 1.3, color: CoresRenova.tinta),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// Caixa de texto que cresce com o texto até ~55% da tela (cabe texto
  /// grande; na saída ~30%, porque a entrada fica à vista em cima); passou
  /// disso, rola dentro e aparece o botão de tela cheia.
  Widget _caixaTexto(Item item, {required String dica, required bool escuro}) {
    final alturaMax = _alturaUtil * (_saida ? 0.3 : 0.55);
    final corTexto = escuro ? Colors.white : CoresRenova.tinta;
    final estilo = TextStyle(color: corTexto, fontSize: 14, height: 1.4, fontWeight: FontWeight.w500);
    const estiloPrefixo = TextStyle(color: Color(0xFFFFB27F), fontWeight: FontWeight.w700, fontSize: 14, height: 1.4);
    // Tela cheia sempre à mão (Tiago, 02/11/2026), não só com texto longo.
    final campo = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: alturaMax),
      child: TextField(
        controller: _descricao,
        focusNode: _focoDescricao,
        minLines: 2,
        maxLines: null,
        textCapitalization: TextCapitalization.sentences,
        style: estilo,
        cursorColor: CoresRenova.laranja,
        decoration: InputDecoration(
          filled: false,
          isDense: true,
          contentPadding: const EdgeInsets.fromLTRB(0, 4, 32, 4),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          hintText: dica,
          hintStyle: TextStyle(color: escuro ? const Color(0x99FFFFFF) : CoresRenova.apagado),
          prefixText: _descricao.text.isEmpty || _saida ? null : '${item.nome}: ',
          prefixStyle: estiloPrefixo,
        ),
      ),
    );
    return Stack(
      children: [
        // Fora de edição, texto longo mostra só 3 linhas com reticências (o cartão não toma a tela);
        // tocar edita e o ícone de expandir abre tudo.
        ListenableBuilder(
          listenable: Listenable.merge([_focoDescricao, _descricao]),
          builder: (ctx, _) => LayoutBuilder(
            builder: (ctx, c) {
              final texto = _descricao.text;
              if (texto.isEmpty || _focoDescricao.hasFocus || _ouvindo) return campo;
              final prefixo = _saida ? '' : '${item.nome}: ';
              final span = TextSpan(children: [
                TextSpan(text: prefixo, style: estiloPrefixo),
                TextSpan(text: texto, style: estilo),
              ]);
              final largura = (c.maxWidth - 32).clamp(40.0, double.infinity);
              final medida = TextPainter(
                text: span,
                textDirection: TextDirection.ltr,
                textScaler: MediaQuery.textScalerOf(ctx),
                maxLines: 3,
              )..layout(maxWidth: largura);
              final cortado = medida.didExceedMaxLines;
              medida.dispose();
              if (!cortado) return campo;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _focoDescricao.requestFocus,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 4, 32, 4),
                  child: Text.rich(span, maxLines: 3, overflow: TextOverflow.ellipsis),
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: 'Tela cheia',
            visualDensity: VisualDensity.compact,
            onPressed: () => _telaCheia(item),
            icon: Icon(Icons.open_in_full_rounded, size: 18, color: escuro ? Colors.white70 : CoresRenova.apagado),
          ),
        ),
      ],
    );
  }

  /// Altura que sobra para a tela (sem teclado, barra de status e navegação).
  double get _alturaUtil {
    final mq = MediaQuery.of(context);
    return mq.size.height - mq.viewInsets.bottom - mq.padding.vertical;
  }

  Future<void> _telaCheia(Item item) => Navigator.push(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (ctx) => Scaffold(
        appBar: AppBar(
          title: Text(item.nome),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Pronto'))],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _descricao,
            expands: true,
            maxLines: null,
            autofocus: true,
            textAlignVertical: TextAlignVertical.top,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 17, height: 1.5),
            decoration: const InputDecoration(border: InputBorder.none, filled: false),
          ),
        ),
      ),
    ),
  );

  /// Microfone: toque liga, toque desliga. Ouvindo = vermelho pulsando e o aviso claro.
  /// Filho de um Wrap (a linha de ações quebra em vez de cortar o rótulo).
  Widget _botaoDitar({bool escuro = true}) =>
      _BotaoDitar(ouvindo: _ouvindo, escuro: escuro, aoTocar: _alternarDitado);

  BoxDecoration get _fundoEscuro => BoxDecoration(
    color: CoresRenova.marca,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: _ouvindo ? _vermelhoDitado : CoresRenova.bordaMarca, width: 2),
    boxShadow: const [BoxShadow(color: Color(0x1F0B1650), blurRadius: 8, offset: Offset(0, 3))],
  );

  /// Botão pequeno (ícone + rótulo) da linha de ações do cartão escuro.
  /// Filho de um Wrap: o rótulo nunca é cortado (sem reticências); se faltar espaço a pílula desce de linha.
  Widget _pilula(IconData icone, String rotulo, VoidCallback? aoTocar,
          {Color? corIcone, String? dica, VoidCallback? aoSegurar}) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Tooltip(
          message: dica ?? rotulo,
          child: Material(
            color: const Color(0x1FFFFFFF),
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: aoTocar,
              onLongPress: aoSegurar,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icone, color: corIcone ?? Colors.white, size: 16),
                  const SizedBox(width: 5),
                  Text(rotulo,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5)),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _pilulaMais(Item item) =>
      _pilula(Icons.more_horiz_rounded, 'Mais', () => _maisDoItem(item), dica: 'Mais opções do item');

  /// O que não é de todo item fica aqui (igual ao iPhone, 24/12/2026): a tela mostra só Ditar, Corrigir e Detalhes.
  Future<void> _maisDoItem(Item item) async {
    final favoritas = _prefs.lerLista('favoritas.${_ficha.id}').length;
    final escolha = await showModalBottomSheet<VoidCallback>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        Widget linha(IconData icone, String texto, VoidCallback acao) =>
            ListTile(leading: Icon(icone, color: CoresRenova.azul), title: Text(texto), onTap: () => Navigator.pop(ctx, acao));
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(item.nome, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              if (!_saida) linha(Icons.auto_awesome_rounded, 'Descrever pelas fotos', () => _chamarIa(corrigir: false)),
              if (_temConferencia(item)) linha(Icons.fact_check_rounded, 'Conferir peças', () => _conferirPecas(item)),
              linha(Icons.star_border_rounded, 'Frases favoritas${favoritas > 0 ? ' · $favoritas' : ''}', _favoritas),
              // Texto mexido à mão: volta a frase montada pelos campos.
              if (!_saida && !_auto && _registro == null)
                linha(Icons.refresh_rounded, 'Voltar ao texto dos detalhes', () => _atualizar(() {
                      _auto = true;
                      _trocarTexto(_fraseDosCampos(_doFormulario().copyWith(descricao: '')));
                    })),
              if (widget.ajustes == null && _registro == null)
                linha(Icons.add_rounded, 'Adicionar subitem', _novoSubitem),
            ]),
          ),
        );
      },
    );
    if (escolha != null && mounted) escolha();
  }

  /// Entrada: a frase no padrão Renova e, numa linha só, Ditar · Corrigir · Detalhes · Mais.
  Widget _cartaoFrase(Item item) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    decoration: _fundoEscuro,
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _caixaTexto(item, dica: 'Dite, escreva ou toque em Detalhes', escuro: true),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _botaoDitar(),
            _botaoIa(rotulo: 'Corrigir', aoTocar: _corrigirUmToque, aoSegurar: _menuIa),
            // Contagem da Nova esperando: o ícone fica laranja e ganha o ponto.
            if (_registro == null)
              _pilula(Icons.tune_rounded, _contagemIa.isNotEmpty ? 'Detalhes •' : 'Detalhes', _abrirDetalhes,
                  corIcone: _contagemIa.isNotEmpty ? const Color(0xFFFFB27F) : null,
                  dica: 'Detalhes: campos, componentes e dicas'),
            _pilulaMais(item),
          ],
        ),
      ],
    ),
  );

  /// Avisos (fotos × texto, cantos, IA), dentro do cartão das fotos, e só quando há o que conferir.
  List<Widget> _linhaConfira(Item item) {
    final c = conferir(
      texto: _descricao.text,
      marcacoes: [for (final f in _fotos.where((f) => !f.ehVideo)) f.marcacao],
      exigeCantos: item.cantos && !_saida,
    );
    final linhas = <(IconData, Color, String)>[
      if (c.exigeCantos && !c.cantosCompletos)
        (Icons.crop_free_rounded, CoresRenova.aviso, 'Fotos em X: ${c.cantosFeitos} de $cantosPorItem cantos'),
      if (!_saida)
        for (final f in c.faltamFotos)
          (Icons.photo_camera_rounded, CoresRenova.pendente, 'O texto cita "${nomeCitado(f)}": falta foto'),
      if (!_saida)
        for (final f in c.faltaNoTexto)
          (Icons.edit_note_rounded, CoresRenova.pendente, 'Foto de "${nomeCitado(f)}": descreva no texto'),
      if (_saida && item.alterado && _fotos.isEmpty)
        (Icons.photo_camera_rounded, CoresRenova.pendente, 'Alteração sem foto: fotografe o que mudou'),
      for (final a in _avisosIa) (Icons.auto_awesome_rounded, CoresRenova.aviso, a),
    ];
    if (linhas.isEmpty) return const [];
    // Até 3 à vista, junto das fotos; o resto abre num toque.
    const vistas = 3;
    return [
      const SizedBox(height: 8),
      for (final (icone, cor, texto) in linhas.take(vistas))
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icone, size: 16, color: cor)),
            const SizedBox(width: 6),
            Expanded(child: Text(texto, style: TextStyle(fontSize: 13, height: 1.3, color: CoresRenova.aviso))),
          ]),
        ),
      if (linhas.length > vistas)
        InkWell(
          onTap: () => _todosOsAvisos(linhas),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Mais ${linhas.length - vistas} para conferir ›',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CoresRenova.azul)),
          ),
        ),
    ];
  }

  Future<void> _todosOsAvisos(List<(IconData, Color, String)> linhas) => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            children: [
              const Text('Confira', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final (icone, cor, texto) in linhas)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icone, size: 20, color: cor),
                      const SizedBox(width: 10),
                      Expanded(child: Text(texto, style: const TextStyle(fontSize: 14))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );

  /// Fotos do item numa linha só e, embaixo, o que falta conferir. Fotografar é o botão do rodapé.
  Widget _cartaoFotos(Item item) {
    final visiveis = _fotos.where((f) => !f.repetidaEscondida).toList();
    return Cartao(
      aoTocar: _abrirFotos,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            visiveis.isEmpty
                ? Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: CoresRenova.laranjaSuave,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(Icons.photo_camera_rounded, size: 17, color: CoresRenova.laranja),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _saida ? 'Fotos da saída · 0' : 'Fotos · nenhuma ainda',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                      ),
                    ],
                  )
                : SizedBox(
                    height: 52,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: visiveis.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (_, i) {
                        final f = visiveis[i];
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: f.ehVideo
                              ? Container(
                                  width: 52,
                                  color: CoresRenova.marinho,
                                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                                )
                              : Image.file(
                                  File(f.miniatura),
                                  width: 52,
                                  height: 52,
                                  fit: BoxFit.cover,
                                  cacheWidth: 160,
                                  gaplessPlayback: true,
                                  errorBuilder: (_, _, _) => ImagemFoto(f, miniatura: true, width: 52, height: 52),
                                ),
                        );
                      },
                    ),
                  ),
          if (_registro == null) ..._linhaConfira(item),
        ],
      ),
    );
  }

  /// Resumo do ambiente no pé da tela: cada item numa linha (número, nome,
  /// começo do texto, fotos), o atual destacado; tocar vai direto ao item.
  /// Leve: só texto, nenhuma imagem.
  Widget _resumoAmbiente(Item atual, Color cor) {
    final numeros = _numeroAmbiente > 0 ? numeracaoDoAmbiente(_numeroAmbiente, _itensDoAmbiente) : const {};
    final navegaveis = {for (var i = 0; i < _itens.length; i++) _itens[i].id: i};
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Cartao(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 4, 6),
            child: Text('Ambiente: ${widget.ambiente.titulo}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: cor)),
          ),
          for (var n = 0; n < _itensDoAmbiente.length; n++)
            _linhaResumo(_itensDoAmbiente[n], numeros[_itensDoAmbiente[n].id] ?? '${n + 1}',
                atual: _itensDoAmbiente[n].id == atual.id, indice: navegaveis[_itensDoAmbiente[n].id], cor: cor),
        ]),
      ),
    );
  }

  Widget _linhaResumo(Item i, String numero, {required bool atual, required int? indice, required Color cor}) {
    // O item na tela mostra o que está escrito agora (mesmo antes de gravar).
    final r = resumoDoItem(atual ? _doFormulario() : i, saida: _saida);
    final fotos = atual ? _fotos.length : (_contagemFotos[i.id] ?? 0);
    final apagado = indice == null; // ajuste: item que não foi pedido para refazer
    return Material(
      color: atual ? cor.withValues(alpha: 0.10) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: indice == null || atual ? null : () => _irPara(indice),
        child: Padding(
          padding: EdgeInsets.fromLTRB(i.paiId == null ? 6 : 18, 10, 6, 10),
          child: Row(children: [
            // Pronto = verde; faltando = cinza.
            Container(
              width: 9,
              height: 9,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(shape: BoxShape.circle, color: r.pendente ? CoresRenova.linha : CoresRenova.ok),
            ),
            // Largura pelo tamanho do número: "2.2.1" não quebra em duas linhas.
            SizedBox(
              width: numero.length <= 3 ? 34 : 14.0 + numero.length * 7,
              child: Text(numero,
                  textScaler: TextScaler.noScaling,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 11, color: CoresRenova.apagado, fontFamily: fonteMono, height: 1.5)),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '${i.nome}  ',
                      style: TextStyle(fontWeight: atual ? FontWeight.w800 : FontWeight.w600, color: CoresRenova.tinta)),
                  TextSpan(
                      text: r.texto,
                      style: TextStyle(
                        color: r.pendente ? CoresRenova.pendente : CoresRenova.apagado,
                        fontWeight: r.pendente ? FontWeight.w600 : FontWeight.w400,
                        fontStyle: r.pendente ? FontStyle.italic : FontStyle.normal,
                      )),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, color: apagado ? CoresRenova.apagado : null),
              ),
            ),
            if (fotos > 0) ...[
              const SizedBox(width: 6),
              Icon(Icons.photo_camera_outlined, size: 13, color: CoresRenova.apagado),
              const SizedBox(width: 2),
              Text('$fotos', style: TextStyle(fontSize: 11, color: CoresRenova.apagado)),
            ],
          ]),
        ),
      ),
    );
  }

  /// Frases favoritas do vistoriador para este tipo de item (ficha): um toque
  /// coloca a frase; "Guardar" salva o texto atual para usar de novo.
  Future<void> _favoritas() async {
    final chave = 'favoritas.${_ficha.id}';
    var lista = Preferencias.instancia.lerLista(chave);
    final escolha = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            children: [
              Text(
                'Frases favoritas · ${_ficha.nome}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Toque para usar. Segure para apagar.',
                style: TextStyle(fontSize: 12, color: CoresRenova.apagado),
              ),
              const SizedBox(height: 10),
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Nenhuma ainda. Escreva ou dite a frase e toque em "Guardar texto atual".'),
                ),
              for (final f in lista)
                Card(
                  elevation: 0,
                  color: CoresRenova.fundo,
                  child: ListTile(
                    title: Text(f, style: const TextStyle(fontSize: 14, height: 1.35)),
                    onTap: () => Navigator.pop(ctx, f),
                    onLongPress: () {
                      lista = [...lista]..remove(f);
                      Preferencias.instancia.gravarLista(chave, lista);
                      set(() {});
                    },
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _descricao.text.trim().length < 5
                    ? null
                    : () {
                        final t = _descricao.text.trim();
                        lista = [t, ...lista.where((x) => x != t)].take(12).toList();
                        Preferencias.instancia.gravarLista(chave, lista);
                        set(() {});
                      },
                icon: const Icon(Icons.star_border_rounded),
                label: const Text('Guardar texto atual'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (escolha == null) return _atualizar(() {}); // pode ter guardado a primeira: mostra a estrela
    final atual = _descricao.text.trim();
    _atualizar(() {
      _auto = false;
      _trocarTexto(atual.isEmpty ? escolha : '${atual.replaceFirst(RegExp(r'[.\s]+$'), '')}; $escolha');
    });
    _salvar();
  }
}

const _vermelhoDitado = Color(0xFFE5322D);

class _BotaoDitar extends StatefulWidget {
  final bool ouvindo;
  final bool escuro;
  final VoidCallback aoTocar;

  const _BotaoDitar({required this.ouvindo, required this.escuro, required this.aoTocar});

  @override
  State<_BotaoDitar> createState() => _BotaoDitarState();
}

class _BotaoDitarState extends State<_BotaoDitar> with SingleTickerProviderStateMixin {
  late final _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// Lembrete do ditado (A2, 03/12/2026): enquanto ouve, a segunda linha alterna entre "toque para parar" e a
  /// ordem de falar do padrão Renova (tipo, forma, material, cor, estado). Só lembra; nada trava.
  int _ciclos = 0;
  static const _dicas = ['toque para parar', 'tipo, forma, material', 'cor e estado'];

  @override
  void initState() {
    super.initState();
    _pulso.addStatusListener((s) {
      if (s == AnimationStatus.reverse && mounted) setState(() => _ciclos++);
    });
    if (widget.ouvindo) _pulso.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_BotaoDitar antigo) {
    super.didUpdateWidget(antigo);
    if (widget.ouvindo && !_pulso.isAnimating) {
      _ciclos = 0;
      _pulso.repeat(reverse: true);
    } else if (!widget.ouvindo && _pulso.isAnimating) {
      _pulso
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ouvindo = widget.ouvindo;
    final corTexto = widget.escuro || ouvindo ? Colors.white : CoresRenova.realce;
    return Semantics(
      button: true,
      label: ouvindo ? 'Parar o ditado' : 'Ditar por voz',
      child: Material(
        color: ouvindo ? _vermelhoDitado : (widget.escuro ? const Color(0x1FFFFFFF) : CoresRenova.azulSuave),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: widget.aoTocar,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: ouvindo ? 2 : 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ouvindo)
                  AnimatedBuilder(
                    animation: _pulso,
                    // Tamanho fixo: o círculo pulsa por trás sem empurrar o resto da linha.
                    builder: (_, filho) => SizedBox.square(
                      dimension: 26,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 18 + 8 * _pulso.value,
                            height: 18 + 8 * _pulso.value,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.35 - 0.2 * _pulso.value),
                            ),
                          ),
                          filho!,
                        ],
                      ),
                    ),
                    child: const Icon(Icons.mic_rounded, color: Colors.white, size: 17),
                  )
                else
                  Icon(Icons.mic_rounded, color: corTexto, size: 16),
                const SizedBox(width: 5),
                if (ouvindo)
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Ouvindo…',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5, height: 1.1),
                        ),
                        Text(
                          _dicas[(_ciclos ~/ 2) % _dicas.length],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 10.5, height: 1.1),
                        ),
                      ],
                    ),
                  )
                else
                  Text(
                    'Ditar',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(color: corTexto, fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
