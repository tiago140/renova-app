part of 'vistoria_page.dart';

// Aba Ambientes: lista, cartão do ambiente, prévia, linha do item, faxina
// e montar a saída (pela entrada) ou a revistoria (pela saída).

/// Última identificação do Lens, para o aviso de item novo saber de onde veio o nome.
ItemIdentificado? _ultimoLens;

extension _VistoriaAmbientes on _VistoriaPageState {
  /// Avisa o escritório quando o item não existe no catálogo (ficha genérica) ou veio do Lens.
  void _avisarItemNovo(String nome, {String ambiente = '', String itemPai = ''}) {
    final lens = _ultimoLens != null && _ultimoLens!.nome == nome ? _ultimoLens : null;
    _ultimoLens = null;
    final ficha = lens != null && lens.familia != 'generica' ? lens.familia : widget.servicos.fichas.fichaPara(nome).id;
    if (lens == null && ficha != 'generica') return;
    unawaited(ItensNovos.registrar(
      nome: nome,
      ficha: ficha,
      origem: lens != null ? 'lens' : 'digitado',
      confianca: lens?.confianca ?? '',
      marca: lens?.marca ?? '',
      modelo: lens?.modelo ?? '',
      ambiente: ambiente,
      itemPai: itemPai,
      vistoriaId: widget.vistoriaId,
    ));
  }

  Future<void> _adicionarAmbiente() async {
    if (_travadoNoAjuste()) return;
    // Medidores primeiro (etapa obrigatória ao abrir a vistoria).
    if (_etapaMedidores) return _irParaAmbientes();
    final novo = await showModalBottomSheet<NovoAmbiente>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(top: false, child: AdicionarAmbienteSheet(tipos: widget.servicos.modelos.tiposDeAmbiente)),
    );
    if (novo == null || !mounted) return;
    // As chaves não viram ambiente: ficam num lugar só (Geral › Chaves).
    if (novo.chaves || ehAmbienteChaves(novo.tipo)) {
      if (novo.chaves && _podeEditarChaves) {
        await _abrirChaves();
      } else {
        _avisarAmbienteChaves();
      }
      return;
    }
    // Nome com menos de 3 letras quase sempre é nome pela metade ("Ha" em vez de "Hall"): confirma antes de criar.
    if (nomeDeAmbienteCurto(novo.tipo)) {
      final usar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.edit_note_rounded, color: CoresRenova.aviso, size: 40),
          title: const Text('Nome do ambiente muito curto'),
          content: Text('"${novo.tipo}" tem menos de 3 letras. O nome sai assim na vistoria. Está completo?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar e corrigir')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Usar assim mesmo')),
          ],
        ),
      );
      if (usar != true || !mounted) return;
    }
    final a = await widget.servicos.banco.adicionarAmbiente(
      vistoriaId: widget.vistoriaId,
      tipo: novo.tipo,
      itens: widget.servicos.modelos.itensIniciais(tipoDoModelo(novo.tipo), novo.modelo),
      complemento: novo.complemento,
      observacao: novo.observacao,
    );
    _irParaAmbientes(() => _abertos.add(a.id));
    _carregar();
    // Nome livre: diz de qual tipo vieram os itens (Copa → itens de Cozinha), para o vistoriador conferir.
    final base = tipoDoModelo(novo.tipo);
    final parecido = widget.servicos.modelos.tipoParecido(base);
    if (novo.modelo != ModeloAmbiente.vazio && parecido != base && semAcento(parecido) != semAcento(base)) {
      _avisar('"${novo.tipo}": itens montados como $parecido. Ajuste o que precisar.');
    }
    // Equipe: quem cria o ambiente já fica com ele.
    unawaited(_aoCriarAmbienteEquipe(a.id));
  }

  /// Pede o nome do item. Com a Nova ligada, "Identificar por foto" (Lens) tira uma foto
  /// e preenche o nome; o vistoriador confere e corrige antes de adicionar.
  Future<String?> _pedirNome(String titulo, {String ambiente = '', String itemPai = ''}) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        var identificando = false;
        String? aviso;
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text(titulo),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences),
                if (IaRemota.configurada) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: identificando
                        ? null
                        : () async {
                            setLocal(() {
                              identificando = true;
                              aviso = null;
                            });
                            try {
                              final foto = await CameraSistema.tirar();
                              if (foto == null) {
                                setLocal(() => identificando = false);
                                return;
                              }
                              final r = await IaRemota.identificar(fotos: [foto], ambiente: ambiente, itemPai: itemPai);
                              c.text = r.nome;
                              _ultimoLens = r;
                              setLocal(() {
                                identificando = false;
                                aviso = [
                                  if (r.marca.isNotEmpty) 'Marca lida na foto: ${r.marca}${r.modelo.isEmpty ? '' : ' ${r.modelo}'}.',
                                  if (r.confianca == 'baixa') 'A Nova não tem certeza: confira o nome.',
                                  if (r.observacao.isNotEmpty) r.observacao,
                                ].join(' ');
                              });
                            } on CameraSistemaIndisponivel catch (e) {
                              setLocal(() {
                                identificando = false;
                                aviso = e.toString();
                              });
                            } on ErroIa catch (e) {
                              setLocal(() {
                                identificando = false;
                                aviso = e.toString();
                              });
                            }
                          },
                    icon: identificando
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.center_focus_strong_rounded),
                    label: Text(identificando ? 'A Nova está olhando…' : 'Identificar por foto'),
                  ),
                  if (aviso != null && aviso!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(aviso!, style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                    ),
                ],
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Adicionar')),
            ],
          ),
        );
      },
    ).whenComplete(c.dispose);
  }

  Future<void> _adicionarItem(Ambiente a) async {
    if (_travadoNoAjuste() || _bloqueioEquipe(a)) return;
    final nome = await _pedirNome('Novo item em ${a.titulo}', ambiente: a.titulo);
    if (nome == null || nome.isEmpty) return;
    await widget.servicos.banco.adicionarItem(a.id, nome);
    _avisarItemNovo(nome, ambiente: a.titulo);
    _carregar();
  }

  /// Item novo ou subitem de um dos itens do ambiente, no mesmo botão (igual ao iPhone).
  Future<void> _adicionarItemOuSubitem(Ambiente a) async {
    if (_travadoNoAjuste() || _bloqueioEquipe(a)) return;
    final principais = [
      for (final i in _itens[a.id] ?? const <Item>[])
        if (i.paiId == null && registroDoItem(a.nome, i.nome, i.situacao) == null) i,
    ];
    if (principais.isEmpty) return _adicionarItem(a);
    final escolha = await showModalBottomSheet<(Item?,)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: Text(a.titulo, style: const TextStyle(fontWeight: FontWeight.w700))),
            ListTile(
                leading: Icon(Icons.add_rounded, color: CoresRenova.azul),
                title: const Text('Item novo'),
                onTap: () => Navigator.pop(ctx, (null,))),
            for (final i in principais)
              ListTile(
                  leading: const Icon(Icons.subdirectory_arrow_right_rounded),
                  title: Text('Subitem de ${i.nome}'),
                  onTap: () => Navigator.pop(ctx, (i,))),
          ]),
        ),
      ),
    );
    if (escolha == null || !mounted) return;
    final pai = escolha.$1;
    await (pai == null ? _adicionarItem(a) : _adicionarSubitem(a, pai));
  }

  /// Subitem pendurado no item principal (o vistoriador escolhe onde).
  Future<void> _adicionarSubitem(Ambiente a, Item principal) async {
    final existentes = (_itens[a.id] ?? const <Item>[]).where((i) => i.paiId == principal.id).map((i) => i.nome).toSet();
    final escolha = await escolherSubitens(
      context,
      titulo: 'Subitem de ${principal.nome}',
      subtitulo: a.titulo,
      opcoes: widget.servicos.modelos.subitensPara(a.nome, principal: principal.nome),
      existentes: existentes,
    );
    if (escolha == null || escolha.isEmpty) return;
    var nomes = escolha;
    if (nomes.length == 1 && nomes.first.isEmpty) {
      final nome = await _pedirNome('Subitem de ${principal.nome}', ambiente: a.titulo, itemPai: principal.nome);
      nomes = [if (nome != null && nome.isNotEmpty) nome];
    }
    for (final nome in nomes) {
      await widget.servicos.banco.adicionarItem(a.id, nome, paiId: principal.id);
      _avisarItemNovo(nome, ambiente: a.titulo, itemPai: principal.nome);
    }
    _carregar();
  }

  Future<void> _abrirItem(Ambiente a, Item i) async {
    if (_travadoNoAjuste(i) || _bloqueioEquipe(a)) return;
    await Navigator.push(context, MaterialPageRoute(
        builder: (_) => AmbienteItemPage(
            servicos: widget.servicos,
            vistoria: _vistoria!,
            ambiente: a,
            itemIdInicial: i.id,
            // Em ajuste o item abre sozinho (com os outros liberados do ambiente), sem acrescentar subitens.
            ajustes: _emAjuste ? _liberados : null)));
    _carregar();
  }

  Future<void> _abrirFotos(Ambiente a, Item i) async {
    if (_bloqueioEquipe(a)) return;
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => FotosItemPage(
        servicos: widget.servicos,
        alvo: AlvoFotos(
          vistoriaId: widget.vistoriaId,
          ambienteNome: a.titulo,
          itemId: i.id,
          itemNome: i.nome,
          texto: i.descricao,
          exigeCantos: i.cantos,
        ),
      ),
    ));
    _carregar();
  }

  Future<void> _opcoesItem(Ambiente a, Item i) async {
    if (_travadoNoAjuste() || _bloqueioEquipe(a)) return;
    final principal = i.paiId == null ? i : (_itens[a.id] ?? const <Item>[]).where((x) => x.id == i.paiId).firstOrNull ?? i;
    // Item da entrada não sai nem muda de nome; ganhar subitem pode (Tiago, 24/12/2026).
    final travadoEntrada = await widget.servicos.banco.itemDaEntrada(i.id);
    if (!mounted) return;
    final acao = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(i.nome, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(a.titulo)),
          ListTile(leading: const Icon(Icons.subdirectory_arrow_right_rounded), title: Text('Subitem de ${principal.nome}'),
                onTap: () => Navigator.pop(ctx, 'subitem')),
          if (i.temTexto)
            ListTile(leading: const Icon(Icons.notes_rounded), title: const Text('Ver o texto'),
                onTap: () => Navigator.pop(ctx, 'texto')),
          ListTile(leading: const Icon(Icons.photo_camera_rounded), title: const Text('Fotos'),
              onTap: () => Navigator.pop(ctx, 'foto')),
          if (!travadoEntrada)
            ListTile(leading: Icon(Icons.delete_outline_rounded, color: CoresRenova.pendente),
                title: Text('Excluir', style: TextStyle(color: CoresRenova.pendente)),
                onTap: () => Navigator.pop(ctx, 'excluir')),
        ]),
      ),
    );
    switch (acao) {
      case 'subitem':
        _adicionarSubitem(a, principal);
      case 'texto':
        _verTexto(a, i);
      case 'foto':
        _abrirFotos(a, i);
      case 'excluir':
        if (await _confirmar('Excluir ${i.nome}${i.paiId == null ? ', os subitens' : ''} e as fotos?')) {
          await Desfazer.excluirItem(widget.servicos.banco, i.id, i.nome);
          _carregar();
          _avisarDesfazer('${i.nome} excluído.');
        }
    }
  }

  /// Editar o ambiente depois de criado (Tiago, 26/11/2026): nome, complemento e observação. Dá para desfazer.
  Future<void> _editarAmbiente(Ambiente a) async {
    final nome = TextEditingController(text: a.nome);
    final comp = TextEditingController(text: a.complemento);
    final obs = TextEditingController(text: a.observacao);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar ambiente'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nome, autofocus: true, textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nome')),
            const SizedBox(height: 10),
            TextField(controller: comp, textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Complemento (ex.: suíte, piso superior)')),
            const SizedBox(height: 10),
            TextField(controller: obs, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Observação')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    final n = nome.text.trim(), c = comp.text.trim(), o = obs.text.trim();
    nome.dispose();
    comp.dispose();
    obs.dispose();
    if (ok != true || !mounted) return;
    if (n.isEmpty) return _avisar('O nome do ambiente não pode ficar vazio.');
    if (n != a.nome && await widget.servicos.banco.ambienteDaEntrada(a.id)) {
      return _avisar('Este ambiente vem da entrada: o nome não muda. Use o complemento e a observação.');
    }
    if (!mounted) return;
    if (ehAmbienteChaves(n) && !ehAmbienteChaves(a.nome)) return _avisarAmbienteChaves();
    if (n == a.nome && c == a.complemento && o == a.observacao) return;
    await Desfazer.editarAmbiente(widget.servicos.banco, a, nome: n, complemento: c, observacao: o);
    _carregar();
    _avisarDesfazer('Ambiente atualizado.');
  }

  /// Aviso com o atalho DESFAZER (a mesma lista do botão Desfazer do topo).
  void _avisarDesfazer(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'DESFAZER', onPressed: () => _desfazer(1)),
      ));
  }

  /// Desfaz as [quantas] últimas ações (a mais recente primeiro).
  Future<void> _desfazer(int quantas) async {
    final feitos = await Desfazer.desfazer(widget.servicos.banco, widget.vistoriaId, quantas: quantas);
    if (!mounted || feitos.isEmpty) return;
    await _carregar();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Desfeito: ${feitos.join(' · ')}')));
  }

  /// Botão Desfazer do topo: lista as últimas 3 ações; tocar numa desfaz ela e as mais novas que ela.
  Future<void> _menuDesfazer() async {
    final l = Desfazer.lista(widget.vistoriaId);
    if (l.isEmpty) return;
    final k = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(
            title: Text('Desfazer', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Últimas ações, da mais nova para a mais antiga. Desfazer uma desfaz também as de cima.'),
          ),
          for (var i = 0; i < l.length; i++)
            ListTile(
              leading: const Icon(Icons.undo_rounded),
              title: Text(l[i].rotulo),
              subtitle: i == 0 ? const Text('Última ação') : Text('Desfaz ${i + 1} ações'),
              onTap: () => Navigator.pop(ctx, i + 1),
            ),
        ]),
      ),
    );
    if (k != null) await _desfazer(k);
  }

  /// Saída montada pelo PDF: liga e baixa as fotos da entrada do ZIP da Guess (por trás; a tela recarrega quando há).
  void _ligarEntradaZip() {
    final v = _vistoria;
    if (v == null || v.tipo != TipoVistoria.saida || v.agendaId == null || _ligandoZip) return;
    _ligandoZip = true;
    // 16/12/2026: primeiro a estrutura (a saída nasce igual à entrada enviada em arquivo, ou é ligada a ela sem apagar
    // nada); depois as fotos da entrada.
    () async {
      final est = await EstruturaEntrada.aplicar(widget.servicos.banco, v);
      if (est != null && mounted) {
        await _carregar();
        if (est.ligados > 0 || est.semPar > 0) {
          _avisar('Ligamos ${est.ligados} item(ns) à entrada.${est.semPar > 0 ? ' ${est.semPar} ficaram sem correspondência: o revisor decide.' : ''}');
        }
      }
      return EntradaZip.ligar(banco: widget.servicos.banco, cofre: widget.servicos.cofre, saida: v);
    }()
        .then((n) {
      _ligandoZip = false;
      if (n > 0 && mounted) _carregar();
    }, onError: (Object _) {
      _ligandoZip = false;
    });
  }

  void _verEntradaDoAmbiente(Ambiente a) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => EntradaAmbientePage(servicos: widget.servicos, ambiente: a)));

  /// A Nova escreve, pelas fotos, os itens sem texto (do ambiente [so] ou da vistoria toda).
  Future<void> _descreverLote({Ambiente? so}) async {
    final v = _vistoria;
    if (v == null || _travadoNoAjuste()) return;
    final ambientes = so == null ? _ambientes : [so];
    final alvos = <(String, Item)>[];
    for (final a in ambientes) {
      if (_equipe != null && !_equipe!.podeEditar(a.id)) continue;
      for (final i in await itensParaDescrever(widget.servicos, v.id, _itens[a.id] ?? const <Item>[])) {
        alvos.add((a.titulo, i));
      }
    }
    if (!mounted) return;
    if (alvos.isEmpty) {
      _avisar('Nenhum item com foto e sem texto${so == null ? '' : ' em ${so.titulo}'}.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.auto_awesome_rounded, color: CoresRenova.azul, size: 36),
        title: Text('Nova descreve ${alvos.length} ${alvos.length == 1 ? 'item' : 'itens'}?'),
        content: const Text('A Nova lê as fotos e escreve o texto dos itens que estão em branco. '
            'O que você já escreveu não muda. Depois confira cada item.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Descrever')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await descreverEmLote(context, widget.servicos, vistoria: v, alvos: alvos);
    if (mounted) _carregar();
  }

  Future<void> _opcoesAmbiente(Ambiente a) async {
    if (_travadoNoAjuste() || _bloqueioEquipe(a)) return;
    // Ambiente da entrada não duplica e não sai; ganhar item pode (Tiago, 24/12/2026).
    final travado = await widget.servicos.banco.ambienteDaEntrada(a.id);
    if (!mounted) return;
    final temEntrada = _vistoria?.tipo == TipoVistoria.saida &&
        (_itens[a.id] ?? const <Item>[]).any((i) => i.entradaItemId != null);
    final acao = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(a.titulo, style: const TextStyle(fontWeight: FontWeight.w700))),
          ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('Editar ambiente'),
              subtitle: const Text('Nome, complemento e observação'),
              onTap: () => Navigator.pop(ctx, 'editar')),
          ListTile(leading: const Icon(Icons.add_rounded), title: const Text('Adicionar item ou subitem'),
                onTap: () => Navigator.pop(ctx, 'item')),
          // Saída com fotos da entrada: ver todas do ambiente para comparar e repetir o ângulo.
          if (temEntrada)
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Fotos da entrada'),
                onTap: () => Navigator.pop(ctx, 'entrada')),
          if (_saidaRaw && !_soRegistro(a)) ...[
            ListTile(
                leading: Icon(a.faxina == true ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                    color: a.faxina == true ? CoresRenova.laranjaEscuro : null),
                title: const Text('Faxina necessária'),
                onTap: () => Navigator.pop(ctx, 'faxina')),
            if (a.faxina == true)
              ListTile(leading: const Icon(Icons.edit_note_rounded), title: const Text('Texto da faxina'),
                  subtitle: Text(a.faxinaTexto.isEmpty ? textoFaxinaPadrao : a.faxinaTexto),
                  onTap: () => Navigator.pop(ctx, 'faxina_texto')),
          ],
          // Fala livre (31/12/2026): só onde o item é descrito (na saída com entrada, vale a marcação).
          if (!_saida && !_soRegistro(a) && (_itens[a.id]?.isNotEmpty ?? false))
            ListTile(leading: Icon(Icons.mic_rounded, color: CoresRenova.azul),
                title: const Text('Falar o ambiente'),
                onTap: () => Navigator.pop(ctx, 'falar')),
          if (_vistoria != null && loteDescreverVale(_vistoria!.tipo) && IaRemota.configurada)
            ListTile(leading: Icon(Icons.auto_awesome_rounded, color: CoresRenova.azul),
                title: const Text('Nova descreve os itens em branco'),
                subtitle: const Text('Itens com foto e sem texto. Você confere cada um.'),
                onTap: () => Navigator.pop(ctx, 'descrever')),
          // Atalhos para o vistoriador que escolhe a ordem no local (Tiago, 27/12/2026). Sempre com confirmação.
          if (_saida && !_soRegistro(a) && _vistoria?.tipo == TipoVistoria.saida &&
              (_itens[a.id] ?? const <Item>[]).any((i) => i.situacao.isEmpty))
            ListTile(leading: const Icon(Icons.done_all_rounded), title: const Text('Tudo sem alteração neste ambiente'),
                subtitle: const Text('Só os itens ainda sem marcação. Você fotografa cada um.'),
                onTap: () => Navigator.pop(ctx, 'tudo_igual')),
          if (!_soRegistro(a) && (_itens[a.id] ?? const <Item>[]).any((i) => !i.temTexto && (_marcacoes[i.id]?.isEmpty ?? true)))
            ListTile(leading: const Icon(Icons.playlist_remove_rounded), title: const Text('Excluir itens em branco'),
                subtitle: const Text('Sem texto e sem foto. Item da entrada só se a entrada também veio em branco.'),
                onTap: () => Navigator.pop(ctx, 'excluir_brancos')),
          if (!travado)
            ListTile(leading: const Icon(Icons.copy_all_rounded), title: const Text('Duplicar ambiente'),
                subtitle: const Text('Para outro parecido (Dormitório 2…)'),
                onTap: () => Navigator.pop(ctx, 'duplicar')),
          if (_ambientes.length > 1)
            ListTile(leading: const Icon(Icons.swap_vert_rounded), title: const Text('Reordenar ambientes'),
                onTap: () => Navigator.pop(ctx, 'reordenar')),
          if (!travado)
            ListTile(leading: Icon(Icons.delete_outline_rounded, color: CoresRenova.pendente),
                title: Text('Excluir ambiente', style: TextStyle(color: CoresRenova.pendente)),
                onTap: () => Navigator.pop(ctx, 'excluir')),
        ])),
      ),
    );
    switch (acao) {
      case 'editar':
        _editarAmbiente(a);
      case 'item':
        _adicionarItemOuSubitem(a);
      case 'entrada':
        _verEntradaDoAmbiente(a);
      case 'faxina':
        await widget.servicos.banco.salvarFaxina(a.id, a.faxina != true, a.faxinaTexto);
        _carregar();
      case 'faxina_texto':
        _editarFaxina(a);
      case 'descrever':
        _descreverLote(so: a);
      case 'falar':
        _falarAmbiente(a);
      case 'tudo_igual':
        _tudoSemAlteracao(a);
      case 'excluir_brancos':
        _excluirBrancos(a);
      case 'duplicar':
        _duplicarAmbiente(a);
      case 'reordenar':
        _reordenarAmbientes();
      case 'excluir':
        if (await _confirmar('Excluir ${a.titulo} e todas as fotos?')) {
          await Desfazer.excluirAmbiente(widget.servicos.banco, a);
          _carregar();
          _avisarDesfazer('${a.titulo} excluído.');
        }
    }
  }

  /// Fala o ambiente inteiro; o texto conferido SOMA ao que o item já tinha (nunca apaga).
  Future<void> _falarAmbiente(Ambiente a) async {
    final itens = _itens[a.id] ?? const <Item>[];
    if (itens.isEmpty) return;
    final r = await showModalBottomSheet<Map<int, String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FalaAmbienteSheet(
          ambiente: a.titulo, itens: [for (final i in itens) i.nome], tipoVistoria: _vistoria?.tipo.name ?? 'entrada'),
    );
    if (r == null || r.isEmpty) return;
    // Como no iPhone: dá para desfazer a fala inteira.
    await Desfazer.editarItens(widget.servicos.banco, widget.vistoriaId, [for (final k in r.keys) itens[k].id], 'Fala em ${a.titulo}');
    for (final e in r.entries) {
      final ja = itens[e.key].descricao.trim();
      await widget.servicos.banco.gravarDescricao(itens[e.key].id, ja.isEmpty ? e.value : '$ja ${e.value}');
    }
    _carregar();
    _avisarDesfazer('Texto colocado em ${r.length} ${r.length == 1 ? 'item' : 'itens'}.');
  }

  /// Marca "sem alteração" nos itens do ambiente que ainda não têm marcação (a foto de cada um continua por conta do vistoriador).
  Future<void> _tudoSemAlteracao(Ambiente a) async {
    final alvos = [for (final i in _itens[a.id] ?? const <Item>[]) if (i.situacao.isEmpty) i];
    if (alvos.isEmpty) return;
    if (!await _confirmar('Marcar ${alvos.length} ${alvos.length == 1 ? 'item' : 'itens'} de ${a.titulo} como sem alteração? '
        'Os que já têm marcação não mudam.')) {
      return;
    }
    for (final i in alvos) {
      await widget.servicos.banco.salvarItem(i.copyWith(situacao: 'igual', reparo: '', classificacao: ''));
    }
    _carregar();
    _avisar('${alvos.length} ${alvos.length == 1 ? 'item marcado' : 'itens marcados'} sem alteração. Falta fotografar.');
  }

  /// Exclui os itens do ambiente sem texto e sem foto. Item da entrada só sai se a entrada também veio em branco.
  Future<void> _excluirBrancos(Ambiente a) async {
    if (_soRegistro(a)) return; // Observação e termo ficam em branco de propósito
    final banco = widget.servicos.banco;
    final alvos = <Item>[];
    for (final i in _itens[a.id] ?? const <Item>[]) {
      if (i.temTexto || (_marcacoes[i.id]?.isNotEmpty ?? false)) continue;
      if (await banco.itemDaEntrada(i.id)) {
        final fotosEntrada = (await banco.fotosDaEntrada(i)).where((f) => !f.ehVideo);
        if (i.entradaTexto.trim().isNotEmpty || fotosEntrada.isNotEmpty) continue;
      }
      alvos.add(i);
    }
    if (!mounted) return;
    if (alvos.isEmpty) {
      _avisar('Nenhum item em branco que possa sair.');
      return;
    }
    if (!await _confirmar('Excluir ${alvos.length} ${alvos.length == 1 ? 'item em branco' : 'itens em branco'} de ${a.titulo}? '
        '${alvos.map((i) => i.nome).take(6).join(', ')}${alvos.length > 6 ? '…' : ''}')) {
      return;
    }
    for (final i in alvos) {
      await Desfazer.excluirItem(banco, i.id, i.nome, entradaEmBranco: true);
    }
    _carregar();
    _avisarDesfazer('${alvos.length} ${alvos.length == 1 ? 'item excluído' : 'itens excluídos'}.');
  }

  /// Saída e revistoria com a vistoria inicial em PDF: fica à mão, e abre sem internet depois de baixado.
  List<Widget> _cartaoPdf() {
    final v = _vistoria;
    final id = v?.agendaId;
    if (v == null || id == null || !_saidaRaw) return const [];
    return [CartaoPdfInicial(agendaId: id, revistoria: v.tipo == TipoVistoria.revistoria, endereco: v.endereco)];
  }

  Widget _listaAmbientes() {
    if (_saida && _ambientes.isEmpty && _resumo == null) return _montarSaida();
    if (_ambientes.isEmpty) {
      // Entrada com uma entrada anterior indicada pelo painel (replicação, Tiago 26/11/2026).
      final v = _vistoria;
      final rep = v == null || v.tipo != TipoVistoria.entrada ? null : OrigemIndicada.ler(v.origemRemota);
      return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 120), children: [
        if (v != null) ..._cabecaSolta(v),
        if (v != null && _podeFrustrar(v)) ...[_cartaoFrustrada(v), const SizedBox(height: 8)],
        Cartao(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (rep != null && rep.tipo == 'entrada' && rep.id != v!.id) ...[_cartaoReplicar(rep), const SizedBox(height: 20)],
            const Text('Nenhum ambiente ainda', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Toque em Adicionar ambiente para começar pela Fachada.',
                textAlign: TextAlign.center, style: TextStyle(color: CoresRenova.apagado)),
          ]),
        ),
      ]);
    }
    final v = _vistoria;
    final aberta = v?.status == StatusVistoria.emAndamento && !_emAjuste;
    final desfaz = Desfazer.lista(widget.vistoriaId).length;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 120 + MediaQuery.viewPaddingOf(context).bottom),
      children: [
        if (v != null) ..._cabecaSolta(v),
        if (_busca.isEmpty) ...[
          if (aberta && desfaz > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ActionChip(
                    avatar: Icon(Icons.undo_rounded, size: 18, color: CoresRenova.tinta),
                    label: Text('Desfazer ($desfaz)'),
                    onPressed: _menuDesfazer),
              ),
            ),
          if (_emAjuste) _cartaoAjuste(),
          // Visita frustrada logo no começo: o cartão só some quando a vistoria já começou por dentro.
          if (v != null && _podeFrustrar(v)) ...[_cartaoFrustrada(v), const SizedBox(height: 8)],
          ..._cartaoPdf(),
          if (_equipe != null) _faixaEquipe(),
        ],
        for (final (n, a) in _ambientes.indexed) _cartaoAmbiente(a, n + 1),
        if (_busca.isEmpty) ...[
          if (aberta)
            Center(
              child: TextButton.icon(
                  onPressed: _adicionarAmbiente,
                  icon: const Icon(Icons.home_rounded, size: 18),
                  label: const Text('Adicionar ambiente', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            ),
          // Chaves: último passo dos ambientes, fora dos medidores (Tiago, 18/12/2026). Na equipe, só o líder.
          if (v != null && !(_equipe?.souAjudante ?? false)) ...[
            const SizedBox(height: 4),
            _cartaoChaves(v),
          ],
          if (v != null) ...[const SizedBox(height: 8), _finalizar(v)],
        ],
      ],
    );
  }

  /// Saída (ou revistoria) nova: escolher de onde vem a origem — a indicada pelo
  /// painel, deste celular, do servidor ou de um laudo em PDF.
  Widget _montarSaida() => FutureBuilder<List<Vistoria>>(
        future: widget.servicos.banco.vistorias(),
        builder: (_, snap) {
          final v = _vistoria!;
          // Revistoria nasce da saída (só o que foi apontado); a saída nasce da entrada.
          final rev = v.tipo == TipoVistoria.revistoria;
          final indicada = _origemIndicada(v);
          String chave(String e) => e.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
          final entradas = [
            for (final e in snap.data ?? const <Vistoria>[])
              if (e.id != v.id &&
                  (rev ? e.tipo == TipoVistoria.saida : e.tipo == TipoVistoria.entrada || e.tipo == TipoVistoria.constatacao))
                e,
          ]..sort((a, b) {
              // Mesmo endereço primeiro, depois as mais recentes.
              final ma = chave(a.endereco).contains(chave(v.endereco).substring(0, chave(v.endereco).length.clamp(0, 12)));
              final mb = chave(b.endereco).contains(chave(v.endereco).substring(0, chave(v.endereco).length.clamp(0, 12)));
              if (ma != mb) return ma ? -1 : 1;
              return b.agendadaPara.compareTo(a.agendadaPara);
            });
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 120), children: [
            ..._cabecaSolta(v),
            ..._cartaoPdf(),
            if (indicada != null) ...[_cartaoIndicada(indicada, rev), const SizedBox(height: 14)],
            Cartao(
              cor: Color.alphaBlend(CoresRenova.pendente.withValues(alpha: 0.07), CoresRenova.painel),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.compare_rounded, color: CoresRenova.pendente),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(rev ? 'Montar a revistoria pela saída' : 'Montar a saída pela entrada',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(
                    rev
                        ? 'A revistoria nasce só com os itens apontados na saída e as faxinas, para aprovar ou reprovar cada reparo.'
                        : 'A saída nasce com todos os ambientes e itens da entrada, com o texto e as fotos para comparar.',
                    style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
              ]),
            ),
            const SizedBox(height: 14),
            Rotulo(rev ? 'Saídas neste celular' : 'Entradas neste celular'),
            if (entradas.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(rev ? 'Nenhuma saída neste celular.' : 'Nenhuma entrada neste celular.',
                    style: TextStyle(color: CoresRenova.apagado)),
              ),
            for (final e in entradas.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Cartao(
                  aoTocar: () => rev ? _usarSaida(e) : _usarEntrada(e),
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Row(children: [
                    Selo(rotuloTipo(e.tipo).toUpperCase(), cor: corDoTipo(e.tipo)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.endereco, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(formatarData(e.inicio ?? e.agendadaPara),
                            style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
                  ]),
                ),
              ),
            const SizedBox(height: 10),
            const Rotulo('Outras origens'),
            for (final (icone, titulo, sub, acao) in [
              if (rev) ...[
                if (_entradaPdf != null)
                  (Icons.assignment_rounded, 'Saída enviada no agendamento', 'Montar pelo PDF ou abrir o PDF', _escolherEntradaPdf),
                (Icons.cloud_download_rounded, 'Buscar no servidor', 'Saída feita em outro celular', _buscarEntradaRemota),
                (Icons.picture_as_pdf_rounded, 'Ler vistoria de saída em PDF', 'A Nova lê os apontamentos e as faxinas', _lerLaudoPdf),
              ] else ...[
                if (_entradaPdf != null)
                  (Icons.assignment_rounded, 'Entrada enviada pela imobiliária', 'Montar pelo PDF ou abrir o PDF', _escolherEntradaPdf),
                (Icons.cloud_download_rounded, 'Buscar no servidor', 'Entrada feita em outro celular', _buscarEntradaRemota),
                (Icons.picture_as_pdf_rounded, 'Ler vistoria em PDF', 'Guess ou outra empresa: a Nova monta a entrada', _lerLaudoPdf),
              ],
              (Icons.edit_note_rounded, rev ? 'Começar sem saída' : 'Começar sem entrada', 'Descrever tudo do zero', _semEntrada),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Cartao(
                  aoTocar: acao,
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Row(children: [
                    Icon(icone, color: CoresRenova.azul),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(sub, style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
                  ]),
                ),
              ),
          ]);
        },
      );

  Future<void> _usarEntrada(Vistoria entrada) async {
    await widget.servicos.banco.montarSaidaDaEntrada(_vistoria!.id, entrada.id);
    _avisar('Saída montada com os ambientes e itens da entrada.');
    _carregar();
  }

  Future<void> _usarSaida(Vistoria saida) async {
    await widget.servicos.banco.montarRevistoriaDaSaida(_vistoria!.id, saida.id);
    _avisar('Revistoria montada com os itens apontados na saída.');
    _carregar();
  }

  Future<void> _semEntrada() async {
    await widget.servicos.banco.montarSaidaDeEstrutura(_vistoria!.id, const [], const ResumoEntrada(origem: 'nenhuma'));
    _carregar();
  }

  /// Origem que o painel indicou (agenda), se for do tipo certo: entrada ou
  /// constatação para a saída, saída para a revistoria.
  OrigemIndicada? _origemIndicada(Vistoria v) {
    final o = OrigemIndicada.ler(v.origemRemota);
    if (o == null || o.id == v.id) return null;
    final tipos = v.tipo == TipoVistoria.revistoria ? const ['saida'] : const ['entrada', 'constatacao'];
    return tipos.contains(o.tipo) ? o : null;
  }

  Widget _cartaoIndicada(OrigemIndicada o, bool rev) => Cartao(
        cor: CoresRenova.laranjaSuave,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.assistant_photo_rounded, color: CoresRenova.laranjaEscuro, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Indicada pelo painel',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CoresRenova.laranjaEscuro)),
            ),
            Selo(rotuloTipo(o.tipoVistoria).toUpperCase(), cor: corDoTipo(o.tipoVistoria)),
          ]),
          const SizedBox(height: 6),
          Text(o.rotulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (o.endereco.isNotEmpty)
            Text(o.endereco, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: () => rev ? _montarComSaidaRemota(o.id) : _montarComEntradaRemota(o.id),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Usar esta'),
            ),
          ),
        ]),
      );

  Widget _cartaoReplicar(OrigemIndicada o) => Cartao(
        cor: CoresRenova.laranjaSuave,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.content_copy_rounded, color: CoresRenova.laranjaEscuro, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Replicar a entrada anterior (indicada pelo painel)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CoresRenova.laranjaEscuro)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(o.rotulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (o.endereco.isNotEmpty)
            Text(o.endereco, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
          const SizedBox(height: 4),
          Text('Vêm os ambientes, os itens e os textos. As fotos não: fotografe tudo de novo e confira cada texto.',
              style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: () => _baixarEMontar(
                o.id,
                espera: 'Baixando a entrada anterior…',
                montar: (idLocal) => widget.servicos.banco.montarEntradaDaEntrada(_vistoria!.id, idLocal),
                pronto: 'Entrada montada com os ambientes, itens e textos da anterior. Agora fotografe e confira cada item.',
                falha: 'Não foi possível baixar a entrada anterior agora. Confira a internet e tente de novo.',
              ),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Replicar'),
            ),
          ),
        ]),
      );

  /// Feita em outro celular: busca no servidor pelo endereço, baixa e monta
  /// (saída ← entrada/constatação; revistoria ← saída).
  Future<void> _buscarEntradaRemota() async {
    final v = _vistoria!;
    final rev = v.tipo == TipoVistoria.revistoria;
    final escolhida = await showModalBottomSheet<EntradaRemota>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => rev
          ? _BuscaEntradas(
              enderecoInicial: v.endereco,
              tipos: const ['saida'],
              titulo: 'Saídas no servidor',
              nenhuma: 'Nenhuma saída encontrada com esse endereço.',
            )
          : _BuscaEntradas(enderecoInicial: v.endereco),
    );
    if (escolhida == null || !mounted) return;
    await (rev ? _montarComSaidaRemota(escolhida.id) : _montarComEntradaRemota(escolhida.id));
  }

  /// Baixa a entrada [idRemoto] do servidor e monta a saída com ela.
  Future<void> _montarComEntradaRemota(String idRemoto) => _baixarEMontar(
        idRemoto,
        espera: 'Baixando a entrada…',
        montar: (idLocal) => widget.servicos.banco.montarSaidaDaEntrada(_vistoria!.id, idLocal),
        pronto: 'Saída montada com a entrada do servidor. As fotos aparecem conforme baixam.',
        falha: 'Não foi possível baixar a entrada agora. Confira a internet e tente de novo.',
      );

  /// Baixa a saída [idRemoto] do servidor e monta a revistoria com ela.
  Future<void> _montarComSaidaRemota(String idRemoto) => _baixarEMontar(
        idRemoto,
        espera: 'Baixando a saída…',
        montar: (idLocal) => widget.servicos.banco.montarRevistoriaDaSaida(_vistoria!.id, idLocal),
        pronto: 'Revistoria montada com os itens apontados na saída do servidor.',
        falha: 'Não foi possível baixar a saída agora. Confira a internet e tente de novo.',
      );

  Future<void> _baixarEMontar(
    String idRemoto, {
    required String espera,
    required Future<void> Function(String idLocal) montar,
    required String pronto,
    required String falha,
  }) async {
    final aviso = _mostrarEspera(espera);
    String mensagem;
    try {
      final idLocal = await Sincronizacao.instancia.baixarVistoria(idRemoto);
      await montar(idLocal);
      mensagem = pronto;
    } on ErroEnvio catch (e) {
      mensagem = e.mensagem;
    } catch (e, pilha) {
      RelatorioErros.instancia.registrar(e, pilha, origem: 'baixar origem');
      mensagem = falha;
    }
    if (mounted) Navigator.of(context, rootNavigator: true).pop();
    unawaited(aviso);
    _avisar(mensagem);
    _carregar();
  }

  /// Janela de espera (sem fechar por toque) enquanto baixa ou a IA lê.
  Future<void> _mostrarEspera(String texto) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          content: Row(children: [
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: 16),
            Expanded(child: Text(texto)),
          ]),
        ),
      );

  /// true = o PDF é um laudo da Renova, a vistoria original foi achada no servidor e já foi baixada e montada
  /// (ou o vistoriador foi avisado de que o laudo é de outro tipo). false = segue lendo o PDF com a Nova.
  Future<bool> _usarLaudoDaRenova(List<int> bytes, String nome, bool rev) async {
    final ref = referenciaLaudoRenova(bytes, nome);
    if (ref.vazia) return false;
    final aviso = _mostrarEspera('Vistoria da Renova: buscando a vistoria original com as fotos…');
    final o = await AgendaRemota.origemDoLaudo(tokens: ref.tokens, codigo: ref.codigo);
    if (!mounted) return true;
    Navigator.of(context, rootNavigator: true).pop();
    unawaited(aviso);
    if (o == null) return false; // não achou (ou sem internet): lê o texto do PDF como antes
    final serve = rev ? o.tipo == 'saida' : (o.tipo == 'entrada' || o.tipo == 'constatacao');
    if (!serve) {
      _avisar('Essa vistoria é de ${o.tipo.isEmpty ? 'outro tipo' : o.tipo}. '
          '${rev ? 'A revistoria precisa da vistoria de saída.' : 'A saída precisa da vistoria de entrada (ou constatação).'}');
      return true;
    }
    await (rev ? _montarComSaidaRemota(o.id) : _montarComEntradaRemota(o.id));
    return true;
  }

  /// true = a vistoria do laudo lido (código do imóvel + imobiliária) já está no servidor, trazida pela
  /// integração com o parceiro (Guess etc.), e foi baixada e montada com as fotos originais. Tiago 06/11/2026.
  Future<bool> _usarVistoriaDoParceiro(LaudoLido laudo, bool rev) async {
    if (laudo.codigoImovel.trim().isEmpty || laudo.empresa.trim().isEmpty) return false;
    final o = await AgendaRemota.origemDoLaudo(
        tokens: const [], codigo: '', codigoImovel: laudo.codigoImovel, empresa: laudo.empresa, tipo: rev ? 'saida' : 'entrada');
    if (o == null || !mounted) return false;
    final serve = rev ? o.tipo == 'saida' : (o.tipo == 'entrada' || o.tipo == 'constatacao');
    if (!serve) return false;
    await (rev ? _montarComSaidaRemota(o.id) : _montarComEntradaRemota(o.id));
    return true;
  }

  /// Laudo em PDF: na saída, a entrada (Guess ou outra empresa) com todos os
  /// ambientes e itens; na revistoria, a saída, só com os apontamentos e as faxinas.
  /// Entrada em PDF da rescisão: "Montar pelo PDF" (a leitura que o servidor já fez monta ambientes, itens, medidores
  /// e chaves) ou "Abrir o PDF" (no próprio app, junto com a vistoria: visor_pdf.dart). Os dois sempre disponíveis. Tiago 06/11/2026.
  /// Revistoria (Tiago 08/11/2026): o PDF é o da SAÍDA e monta só os itens apontados e as faxinas; no app o
  /// vistoriador ainda pode incluir outros itens.
  ///
  /// [automatico] (Tiago, 30/11/2026: "a saída se monta AUTOMATICAMENTE, sem ele precisar clicar em nada"): com a
  /// leitura do PDF pronta, monta direto, sem perguntar, e já puxa as fotos da entrada do ZIP. Sem a leitura (só o
  /// link do PDF), continua perguntando.
  Future<void> _escolherEntradaPdf({bool automatico = false}) async {
    final e = _entradaPdf;
    if (e == null || !mounted) return;
    final rev = _vistoria?.tipo == TipoVistoria.revistoria;
    final nome = rev ? 'saída' : 'entrada';
    final String? escolha = automatico && e.laudo != null ? 'montar' : await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Veio a vistoria de $nome em PDF', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          if (e.laudo != null)
            ListTile(
              leading: Icon(Icons.auto_awesome_rounded, color: CoresRenova.azul),
              title: const Text('Montar pelo PDF'),
              subtitle: Text(rev
                  ? 'Só os itens apontados na saída e as faxinas, para aprovar ou reprovar cada reparo'
                  : 'Ambientes, itens, medidores e chaves da entrada, prontos para conferir'),
              onTap: () => Navigator.pop(ctx, 'montar'),
            ),
          if (e.url != null)
            ListTile(
              leading: Icon(Icons.picture_as_pdf_rounded, color: CoresRenova.azul),
              title: const Text('Abrir o PDF'),
              subtitle: Text('Ver a vistoria de $nome aqui no app, junto com a vistoria'),
              onTap: () => Navigator.pop(ctx, 'abrir'),
            ),
          ListTile(leading: const Icon(Icons.close_rounded), title: const Text('Agora não'), onTap: () => Navigator.pop(ctx)),
        ]),
      ),
    );
    if (!mounted || escolha == null) return;
    if (escolha == 'abrir') {
      final v = _vistoria;
      if (v?.agendaId case final id?) abrirPdfInicial(agendaId: id, revistoria: rev, endereco: v!.endereco);
      return;
    }
    try {
      final laudo = LaudoLido.fromJson(e.laudo!, id: e.laudoLidoId, salvo: true);
      final confira = laudo.avisos.isEmpty ? '' : ' Confira: ${laudo.avisos.first}';
      if (rev) {
        final estrutura = estruturaRevistoriaDoLaudo(laudo);
        final n = estrutura.fold<int>(0, (t, a) => t + a.itens.length);
        if (n == 0) {
          _avisar('O PDF não tem apontamentos nem faxinas para a revistoria. Confira se é a vistoria de saída.');
        } else {
          await widget.servicos.banco.montarSaidaDeEstrutura(_vistoria!.id, estrutura, resumoRevistoriaDoLaudo(laudo));
          _avisar('Revistoria montada pelo PDF da saída: $n ${n == 1 ? 'item' : 'itens'} em ${estrutura.length} '
              '${estrutura.length == 1 ? 'ambiente' : 'ambientes'}.$confira');
        }
      } else {
        await widget.servicos.banco.montarSaidaDeEstrutura(_vistoria!.id, estruturaDoLaudo(laudo), resumoDoLaudo(laudo));
        _avisar('Entrada montada pelo PDF: ${laudo.ambientes.length} ambientes, ${laudo.totalItens} itens.$confira');
      }
    } catch (err, pilha) {
      RelatorioErros.instancia.registrar(err, pilha, origem: rev ? 'saída pdf do agendamento' : 'entrada pdf da rescisão');
      _avisar(rev
          ? 'Não foi possível montar pelo PDF. Use "Abrir o PDF" ou "Ler vistoria de saída em PDF".'
          : 'Não foi possível montar pelo PDF. Use "Abrir o PDF" ou "Ler vistoria em PDF".');
    }
    await _carregar();
    // Montou agora: os itens passaram a existir, então as fotos da entrada do ZIP já podem ser ligadas.
    _ligarEntradaZip();
  }

  Future<void> _lerLaudoPdf() async {
    final rev = _vistoria!.tipo == TipoVistoria.revistoria;
    TravaApp.instancia.saindoParaOutroApp();
    final arquivo = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['pdf']);
    if (arquivo == null || !mounted) return;
    final bytes = await arquivo.xFile.readAsBytes();
    if (!mounted) return;
    // Laudo da própria Renova: busca a vistoria original no servidor (todas as fotos em resolução cheia,
    // ligadas a cada item) em vez de ler o texto do PDF. Tiago 05/11/2026.
    if (await _usarLaudoDaRenova(bytes, arquivo.name, rev)) return;
    if (!mounted) return;
    final aviso = _mostrarEspera('A Nova está lendo a vistoria… pode levar até 2 minutos.');
    try {
      final laudo = await LeitorLaudo.ler(pdf: bytes, nomeArquivo: arquivo.name);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      // Laudo de parceiro (ex.: Guess) que a integração já trouxe para o servidor com as fotos originais:
      // usa a vistoria do servidor em vez do texto do PDF. Sem integração (ou sem achar) segue lendo o PDF.
      if (await _usarVistoriaDoParceiro(laudo, rev)) {
        unawaited(aviso);
        _carregar();
        return;
      }
      if (!mounted) return;
      final confira = laudo.avisos.isEmpty ? '' : ' Confira: ${laudo.avisos.first}';
      if (rev) {
        final estrutura = estruturaRevistoriaDoLaudo(laudo);
        final n = estrutura.fold<int>(0, (t, a) => t + a.itens.length);
        if (n == 0) {
          _avisar('A vistoria não tem apontamentos nem faxinas para a revistoria. Confira se é a vistoria de saída.');
        } else {
          await widget.servicos.banco.montarSaidaDeEstrutura(_vistoria!.id, estrutura, resumoRevistoriaDoLaudo(laudo));
          final outroTipo = laudo.tipo != 'saida' && laudo.tipo != 'outro' ? ' Atenção: a vistoria parece ser de ${laudo.tipo}.' : '';
          _avisar('Saída lida: $n ${n == 1 ? 'item' : 'itens'} para conferir em ${estrutura.length} '
              '${estrutura.length == 1 ? 'ambiente' : 'ambientes'}.$outroTipo$confira');
        }
      } else {
        await widget.servicos.banco.montarSaidaDeEstrutura(_vistoria!.id, estruturaDoLaudo(laudo), resumoDoLaudo(laudo));
        _avisar('Entrada lida: ${laudo.ambientes.length} ambientes, ${laudo.totalItens} itens.$confira');
      }
    } on ErroLeitor catch (e) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      _avisar(e.mensagem);
    } catch (e, pilha) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      RelatorioErros.instancia.registrar(e, pilha, origem: 'ler laudo');
      _avisar('Não foi possível ler a vistoria agora. Tente de novo.');
    }
    unawaited(aviso);
    _carregar();
  }

  Future<void> _editarFaxina(Ambiente a) async {
    final c = TextEditingController(text: a.faxinaTexto.isEmpty ? textoFaxinaPadrao : a.faxinaTexto);
    final t = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Faxina · ${a.titulo}'),
        content: TextField(controller: c, maxLines: 4, minLines: 2, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Salvar')),
        ],
      ),
    );
    c.dispose();
    if (t == null) return;
    await widget.servicos.banco.salvarFaxina(a.id, true, t == textoFaxinaPadrao ? '' : t);
    _carregar();
  }

  /// Saída: marca faxina em todos os ambientes de uma vez.
  Future<void> _faxinaGeral() async {
    for (final a in _ambientes) {
      await widget.servicos.banco.salvarFaxina(a.id, true, a.faxinaTexto);
    }
    _avisar('Faxina marcada em todos os ambientes.');
    _carregar();
  }

  /// Ambiente que só tem registro (Observação, Termo): sem faxina e sem verificação.
  bool _soRegistro(Ambiente a) {
    final l = _itens[a.id] ?? const <Item>[];
    return l.isNotEmpty && l.every((i) => registroDoItem(a.nome, i.nome, i.situacao) != null);
  }

  String _noSistema(List<Item> itens) {
    var total = 0, ok = 0;
    for (final i in itens) {
      final f = _fotosSistema[i.id];
      total += f?.total ?? 0;
      ok += f?.ok ?? 0;
    }
    return fotosNoSistema(total, ok);
  }

  /// "pronto · 12 fotos no sistema", "não iniciado · 4 itens", "2 de 4 prontos" ou "falta: Teto, Paredes e mais 2".
  String _apoioDoAmbiente(List<Item> todos, bool aberto) {
    if (todos.isEmpty) return 'sem itens';
    final falta = [for (final i in todos) if (!_pronto(i)) i];
    final prontos = todos.length - falta.length;
    if (falta.isEmpty) return 'pronto · ${_noSistema(todos)}';
    if (prontos == 0 && todos.every((i) => (_marcacoes[i.id] ?? const []).isEmpty)) {
      return 'não iniciado · ${todos.length} ${todos.length == 1 ? 'item' : 'itens'}';
    }
    if (aberto) return '$prontos de ${todos.length} prontos';
    return 'falta: ${falta.take(3).map((i) => i.nome).join(', ')}${falta.length > 3 ? ' e mais ${falta.length - 3}' : ''}';
  }

  /// Cartão do ambiente com o desenho do iPhone: anel, "1. Sala", quanto falta e, aberto, um item por linha.
  Widget _cartaoAmbiente(Ambiente a, int numero) {
    final todos = _itens[a.id] ?? const <Item>[];
    final itens = _busca.isEmpty ? todos : todos.where((i) => i.nome.toLowerCase().contains(_busca)).toList();
    if (_busca.isNotEmpty && itens.isEmpty) return const SizedBox.shrink();
    final aberto = _abertos.contains(a.id) || _busca.isNotEmpty;
    final travado = _travadoPelaEquipe(a);
    final numeros = numeracaoDoAmbiente(numero, todos);
    final aviso = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: CoresRenova.laranjaEscuro);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: travado ? 0.7 : 1,
        child: Cartao(
          borda: aberto ? CoresRenova.linha : null,
          padding: EdgeInsets.fromLTRB(12, 2, 8, aberto ? 4 : 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Semantics(
                  button: true,
                  expanded: aberto,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _atualizar(() => aberto ? _abertos.remove(a.id) : _abertos.add(a.id)),
                    onLongPress: _emAjuste ? null : () => _opcoesAmbiente(a),
                    child: LinhaDoCartao(
                      inicio: AnelPronto(todos.where(_pronto).length, todos.length),
                      titulo: '$numero. ${a.titulo}',
                      apoio: _apoioDoAmbiente(todos, aberto),
                      fim: Icon(aberto ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                          size: 24, color: CoresRenova.apagado),
                    ),
                  ),
                ),
              ),
              if (aberto && !_emAjuste && !travado)
                IconButton(
                  tooltip: 'Opções do ambiente',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _opcoesAmbiente(a),
                  icon: Icon(Icons.more_vert_rounded, size: 22, color: CoresRenova.realce),
                ),
            ]),
            if (_equipe != null && !_emAjuste)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [Expanded(child: _legendaDono(a) ?? const SizedBox.shrink()), _donoAmbiente(a)]),
              ),
            if (_saidaRaw && a.faxina == true)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Faxina necessária', style: aviso)),
            // Vistoria antiga com ambiente "Chaves": o que vale agora é o cartão Chaves.
            if (ehAmbienteChaves(a.nome))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('As chaves ficam no fim da tela Vistoria', style: aviso),
              ),
            if (aberto) ...[
              for (final i in itens) _comTravaEquipe(a, _linhaItem(a, i, numeros[i.id] ?? '')),
              // Atalho da fala à vista (Tiago, 01/01/2027): soma ao menu ⋮, não substitui nada.
              if (!_emAjuste && !travado && !_saida && !_soRegistro(a) && todos.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _falarAmbiente(a),
                  style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  icon: const Icon(Icons.mic_rounded, size: 18),
                  label: const Text('Falar o ambiente',
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ),
              if (!_emAjuste && !travado && !todos.any((i) => registroDoItem(a.nome, i.nome, i.situacao) == TipoRegistro.termo))
                TextButton.icon(
                  onPressed: () => _adicionarItemOuSubitem(a),
                  style: TextButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Adicionar item ou subitem',
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ),
            ],
          ]),
        ),
      ),
    );
  }

  void _verTexto(Ambiente a, Item i) => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${a.titulo} › ${i.nome}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              if (_saida && i.entradaTexto.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('ENTRADA', style: TextStyle(fontSize: 11, letterSpacing: 1, color: CoresRenova.apagado)),
                Text(i.entradaTexto, style: const TextStyle(fontSize: 14, height: 1.4)),
              ],
              const SizedBox(height: 10),
              if (_saidaRaw) Text('SAÍDA', style: TextStyle(fontSize: 11, letterSpacing: 1, color: CoresRenova.pendente)),
              Text(i.descricao, style: const TextStyle(fontSize: 15, height: 1.45)),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _abrirItem(a, i);
                  },
                  child: const Text('Abrir o item'),
                ),
              ),
            ]),
          ),
        ),
      );

  /// Item com texto: um toque abre ou fecha na hora, um por vez, sem esperar para ver se vem o segundo.
  void _alternarItem(Ambiente a, Item i) {
    _ultimoToque = (ambiente: a, item: i, em: DateTime.now(), onde: _ondeTocou);
    _atualizar(() {
      final abrir = _itemAberto != i.id;
      _itemAberto = abrir ? i.id : null;
      _fotosDoAberto = abrir ? widget.servicos.banco.fotosDoItem(i.id) : null;
    });
  }

  /// Dois toques rápidos no mesmo lugar entram no item do PRIMEIRO toque. É visto na lista inteira porque ela pode andar
  /// entre um toque e outro (outro item se fechou), e o segundo não pode cair no vizinho.
  void _desceuNaLista(PointerDownEvent e) {
    _ondeTocou = e.position;
    final u = _ultimoToque;
    _ultimoToque = null;
    final segundo =
        u != null && DateTime.now().difference(u.em).inMilliseconds <= 350 && (e.position - u.onde).distance <= 32;
    _segundoToque = segundo ? u : null;
  }

  /// Só vale se o dedo subiu no mesmo lugar: arrastar logo depois de um toque continua sendo rolar a lista.
  void _subiuNaLista(PointerUpEvent e) {
    final u = _segundoToque;
    _segundoToque = null;
    if (u == null || (e.position - _ondeTocou).distance > 18) return;
    _entrouEm = DateTime.now();
    _entrarNoItem(u.ambiente, u.item);
  }

  /// O segundo toque já entrou no item: o que está embaixo do dedo não responde também.
  bool get _acabouDeEntrar => DateTime.now().difference(_entrouEm).inMilliseconds < 600;

  /// Sai do detalhe e entra no item; na volta a lista está minimizada e com os dados novos.
  void _entrarNoItem(Ambiente a, Item i) {
    _atualizar(() {
      _itemAberto = null;
      _fotosDoAberto = null;
    });
    _abrirItem(a, i);
  }

  /// O texto inteiro e as fotos, embaixo da linha do item. Tocar em qualquer um deles entra no item.
  Widget _detalheDoItem(Ambiente a, Item i) {
    return Padding(
      padding: EdgeInsets.fromLTRB(i.paiId != null ? 73 : 57, 0, 2, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          hint: 'Abrir ${i.nome}',
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _acabouDeEntrar ? null : _entrarNoItem(a, i),
            child: Row(children: [
              Expanded(
                  child: Text(i.descricao, style: TextStyle(fontSize: 14, height: 1.5, color: CoresRenova.tinta))),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, size: 20, color: CoresRenova.azul),
              const SizedBox(width: 3),
            ]),
          ),
        ),
        FutureBuilder<List<FotoSalva>>(
          future: _fotosDoAberto,
          builder: (_, s) {
            final fotos = s.data ?? const <FotoSalva>[];
            if (fotos.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(
                height: 58,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: fotos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, k) => GestureDetector(
                    onTap: () => _acabouDeEntrar ? null : _entrarNoItem(a, i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        // Foto no formato dela, sem corte (altura fixa, largura pela proporção); vídeo fica quadrado.
                        width: fotos[k].ehVideo ? 58 : null,
                        height: 58,
                        child: fotos[k].ehVideo
                            ? ColoredBox(
                                color: CoresRenova.linha,
                                child: Icon(Icons.play_arrow_rounded, color: CoresRenova.tinta))
                            : Image.file(File(fotos[k].miniatura),
                                height: 58,
                                fit: BoxFit.fitHeight,
                                cacheHeight: 180,
                                errorBuilder: (_, _, _) => ColoredBox(color: CoresRenova.linha)),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ]),
    );
  }

  /// Um item em uma linha, como no iPhone: bolinha, número, nome, situação ou texto e quantas fotos.
  Widget _linhaItem(Ambiente a, Item i, String numero) {
    final fotos = (_marcacoes[i.id] ?? const <String?>[]).length;
    final conf = conferir(texto: i.descricao, marcacoes: _marcacoes[i.id] ?? const [], exigeCantos: i.cantos && !_saida);
    final registro = registroDoItem(a.nome, i.nome, i.situacao) != null;
    final alerta = !registro && (_saida ? i.alterado && fotos == 0 : i.temTexto && fotos > 0 && !conf.bate);
    final motivoAjuste = _emAjuste ? _liberados[i.id] : null;
    final travado = _emAjuste && motivoAjuste == null;
    // No ajuste o toque segue entrando direto: o vistoriador já sabe o que refazer.
    final abre = i.temTexto && !_emAjuste;
    final itemAberto = abre && _itemAberto == i.id;
    final (String texto, Color cor, bool falta) = registro
        ? (i.temTexto ? i.descricao : (fotos > 0 ? 'registrado' : 'em branco'), CoresRenova.apagado, false)
        : _saida && i.situacao.isNotEmpty
            ? switch (i.situacao) {
                'igual' => ('sem alteração', CoresRenova.ok, false),
                'aprovado' => ('aprovado', CoresRenova.ok, false),
                'reprovado' => ('reprovado', CoresRenova.pendente, false),
                _ => ('com alteração', CoresRenova.pendente, false),
              }
            : !_saida && i.temTexto
                ? (i.descricao, CoresRenova.apagado, false)
                : (_saida ? 'a verificar' : 'falta descrever', CoresRenova.pendente, true);
    // A letra grande cresce só um pouco aqui, e só em tela que comporta (igual ao iPhone).
    final escala = Aparencia.instancia.letras > 0 && MediaQuery.sizeOf(context).width >= 375 ? 1.08 : 1.0;
    final bolinha = _pronto(i) && !alerta
        ? CoresRenova.ok
        : (fotos > 0 || i.temTexto || alerta ? CoresRenova.aviso : CoresRenova.linha);
    Widget pequeno(String t, Color c) => Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(t,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c, fontWeight: FontWeight.w600)),
        );
    final linha = InkWell(
      onTap: () {
        if (_acabouDeEntrar) return;
        abre ? _alternarItem(a, i) : _abrirItem(a, i);
      },
      onLongPress: _emAjuste ? null : () => _opcoesItem(a, i),
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: CoresRenova.linha))),
        padding: EdgeInsets.fromLTRB(i.paiId != null ? 18 : 2, 8, 2, 8),
        child: MediaQuery.withNoTextScaling(
          child: Row(children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: bolinha)),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 30),
              child: Text(numero,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontFamily: fonteMono, fontSize: 13, color: CoresRenova.apagado)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: i.nome, style: TextStyle(fontWeight: FontWeight.w600, color: CoresRenova.tinta)),
                    if (!itemAberto || texto != i.descricao)
                      TextSpan(
                          text: '  $texto',
                          style: TextStyle(
                              color: cor,
                              fontStyle: falta ? FontStyle.italic : null,
                              fontWeight: falta && CoresRenova.contrasteAtivo ? FontWeight.w700 : null)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14 * escala, height: 1.35),
                ),
                if (alerta) pequeno(_saida ? 'Alteração sem foto' : 'Fotos e texto não batem', CoresRenova.aviso),
                if (motivoAjuste != null)
                  pequeno(motivoAjuste.isEmpty ? 'Refazer' : 'Refazer: $motivoAjuste', CoresRenova.pendente),
              ]),
            ),
            if (fotos > 0) ...[
              const SizedBox(width: 8),
              Icon(Icons.photo_camera_rounded, size: 14, color: CoresRenova.apagado),
              const SizedBox(width: 3),
              Text('$fotos', style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
            ],
            if (abre) ...[
              const SizedBox(width: 8),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(shape: BoxShape.circle, color: CoresRenova.azulSuave),
                child: Icon(itemAberto ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    size: 20, color: CoresRenova.azul),
              ),
            ],
            if (_emAjuste) ...[
              const SizedBox(width: 8),
              Icon(travado ? Icons.lock_outline_rounded : Icons.edit_rounded,
                  size: 18, color: travado ? CoresRenova.apagado : CoresRenova.pendente),
            ],
          ]),
        ),
      ),
    );
    if (travado) return Opacity(opacity: 0.45, child: linha);
    if (motivoAjuste != null) return ColoredBox(color: CoresRenova.pendenteSuave.withValues(alpha: 0.6), child: linha);
    if (!abre) return linha;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(button: true, expanded: itemAberto, child: linha),
      if (itemAberto) _detalheDoItem(a, i),
    ]);
  }
}

/// Busca no servidor por endereço: entradas/constatações (padrão) ou os [tipos] pedidos.
class _BuscaEntradas extends StatefulWidget {
  final String enderecoInicial;
  final List<String>? tipos; // null = app_buscar_entradas (entrada e constatação)
  final String titulo;
  final String nenhuma;

  const _BuscaEntradas({
    required this.enderecoInicial,
    this.tipos,
    this.titulo = 'Entradas no servidor',
    this.nenhuma = 'Nenhuma entrada encontrada com esse endereço.',
  });

  @override
  State<_BuscaEntradas> createState() => _BuscaEntradasState();
}

class _BuscaEntradasState extends State<_BuscaEntradas> {
  late final _busca = TextEditingController(text: _sugestao(widget.enderecoInicial));
  List<EntradaRemota> _achadas = const [];
  bool _buscando = false;
  String? _erro;

  /// "Rua das Acácias, 214 · Ap 32" → "Rua das Acácias, 214" (o começo do endereço acha mais).
  static String _sugestao(String e) => e.split(RegExp(r'[·\-–]')).first.trim();

  @override
  void initState() {
    super.initState();
    _procurar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _procurar() async {
    setState(() => (_buscando = true, _erro = null));
    try {
      final busca = _busca.text.trim();
      final tipos = widget.tipos;
      final r = tipos == null
          ? await Sincronizacao.instancia.buscarEntradas(busca)
          : await Sincronizacao.instancia.buscarVistorias(busca, tipos);
      if (mounted) setState(() => _achadas = r);
    } on ErroEnvio catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Sem conexão com o servidor agora.');
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          builder: (_, rolagem) => ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), children: [
            Text(widget.titulo, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TextField(
              controller: _busca,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _procurar(),
              decoration: InputDecoration(
                hintText: 'Endereço',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(onPressed: _procurar, icon: const Icon(Icons.arrow_forward_rounded)),
              ),
            ),
            const SizedBox(height: 12),
            if (_buscando) const LinearProgressIndicator(color: CoresRenova.laranja),
            if (_erro != null) Text(_erro!, style: TextStyle(color: CoresRenova.pendente)),
            if (!_buscando && _erro == null && _achadas.isEmpty)
              Text(widget.nenhuma, style: TextStyle(color: CoresRenova.apagado)),
            for (final e in _achadas)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Cartao(
                  aoTocar: () => Navigator.pop(context, e),
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Row(children: [
                    Icon(Icons.cloud_rounded, color: CoresRenova.azul),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.endereco, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                            [
                              if (e.data != null) formatarData(e.data!),
                              if (e.vistoriador.isNotEmpty) e.vistoriador,
                              '${e.ambientes} ambientes',
                            ].join(' · '),
                            style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                      ]),
                    ),
                    Icon(Icons.download_rounded, color: CoresRenova.apagado),
                  ]),
                ),
              ),
          ]),
        ),
      );
}
