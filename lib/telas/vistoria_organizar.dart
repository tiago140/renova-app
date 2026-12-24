part of 'vistoria_page.dart';

// Organização da vistoria: próximo pendente, tela única de pendências,
// duplicar e reordenar ambientes, histórico do imóvel.

/// Uma linha da tela de pendências: o que falta e onde resolver.
class _LinhaPendencia {
  final String grupo;
  final IconData icone;
  final Color cor;
  final String texto;
  final Future<void> Function() resolver;

  const _LinhaPendencia(this.grupo, this.icone, this.cor, this.texto, this.resolver);
}

extension _VistoriaOrganizar on _VistoriaPageState {
  List<(Ambiente, Item)> get _itensPendentes => itensPendentes(_ambientesComItens, _itensConferir, _marcacoes, saida: _saida, entrada: _vistoria?.tipo == TipoVistoria.entrada);

  /// Barra compacta no topo da lista: "Próximo pendente · 7" e "Pendências".
  Widget _barraPendentes() {
    final faltam = _itensPendentes.length;
    final total = _linhasPendencias().length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: faltam == 0
              ? Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: CoresRenova.okSuave, borderRadius: BorderRadius.circular(14)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check_circle_rounded, color: CoresRenova.ok, size: 18),
                    SizedBox(width: 6),
                    Text('Itens prontos', style: TextStyle(color: CoresRenova.ok, fontWeight: FontWeight.w600)),
                  ]),
                )
              : FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _abrirProximoPendente,
                  icon: const Icon(Icons.skip_next_rounded, size: 20),
                  label: FittedBox(fit: BoxFit.scaleDown, child: Text('Próximo pendente · $faltam', maxLines: 1)),
                ),
        ),
        const SizedBox(width: 8),
        // Lista completa do que falta: só o ícone, para não competir com o número do Próximo pendente.
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(52, 44), padding: EdgeInsets.zero),
          onPressed: _abrirPendencias,
          child: Badge(
            isLabelVisible: total > 0,
            smallSize: 8,
            child: const Icon(Icons.checklist_rounded, size: 22, semanticLabel: 'Pendências'),
          ),
        ),
      ]),
    );
  }

  /// Abre direto o primeiro item que falta, na ordem dos ambientes.
  Future<void> _abrirProximoPendente() async {
    final proximo = _itensPendentes.firstOrNull;
    if (proximo == null) {
      _avisar('Nenhum item pendente.');
      return;
    }
    _abertos.add(proximo.$1.id);
    await _abrirItem(proximo.$1, proximo.$2);
  }

  /// Tudo o que falta (itens, fotos, cantos, medidores, chaves, faxina), por grupo.
  List<_LinhaPendencia> _linhasPendencias() {
    final v = _vistoria;
    if (v == null) return const [];
    final linhas = <_LinhaPendencia>[];
    // Medidores (fotos, nº e leitura): o toque leva direto ao medidor.
    for (final f in _faltasMedidores) {
      linhas.add(_LinhaPendencia('Medidores', Icons.speed_rounded, CoresRenova.pendente, f.descricao,
          () => _irAoMedidor(f.tipo)));
    }
    final itens = _saida
        ? pendenciasSaida(_ambientesParaConferir, _itensConferir, _marcacoes)
        : pendencias(_ambientesParaConferir, _itensConferir, _marcacoes, fichas: widget.servicos.fichas);
    for (final a in _ambientes) {
      for (final p in itens.where((p) => p.ambiente.id == a.id)) {
        final i = p.item;
        linhas.add(_LinhaPendencia(
          a.titulo,
          switch (p.falta) {
            Falta.foto || Falta.alteracaoSemFoto || Falta.fotoDoTexto => Icons.photo_camera_rounded,
            Falta.cantos => Icons.crop_free_rounded,
            Falta.itens => Icons.add_rounded,
            _ => Icons.edit_note_rounded,
          },
          p.importante ? CoresRenova.pendente : CoresRenova.aviso,
          p.descricao.replaceFirst('${a.titulo} › ', '').replaceFirst('${a.titulo}: ', ''),
          i == null
              ? () => _adicionarItem(a)
              : p.falta == Falta.cantos
                  ? () => _abrirFotos(a, i)
                  : () => _abrirItem(a, i),
        ));
      }
      if (_saida && a.faxina == null) {
        linhas.add(_LinhaPendencia(a.titulo, Icons.cleaning_services_rounded, CoresRenova.aviso,
            'Faxina: marcar se precisa', () async => _irParaAmbientes(() => _abertos.add(a.id))));
      }
    }
    // Chaves (quantidade, foto e onde estão, ou o motivo): travam a conclusão
    // como os medidores; o toque abre as chaves.
    for (final f in _faltasChaves) {
      linhas.add(_LinhaPendencia('Chaves', Icons.key_rounded, CoresRenova.aviso, f.descricao, () async {
        await _abrirChaves();
      }));
    }
    return linhas;
  }

  /// Tela única de pendências: cada linha abre o ponto exato.
  Future<void> _abrirPendencias() async {
    final linhas = _linhasPendencias();
    final escolhida = await showModalBottomSheet<_LinhaPendencia>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (_, rolagem) => ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          Text(linhas.isEmpty ? 'Nada pendente' : 'Pendências · ${linhas.length}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text(
              linhas.isEmpty
                  ? 'Pode finalizar no fim da tela Vistoria.'
                  : 'Toque numa linha para resolver. Medidores e chaves são obrigatórios; o resto não impede de concluir.',
              style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
          const SizedBox(height: 8),
          for (final (n, l) in linhas.indexed) ...[
            if (n == 0 || linhas[n - 1].grupo != l.grupo)
              Padding(padding: const EdgeInsets.only(top: 10), child: Rotulo(l.grupo)),
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(l.icone, color: l.cor, size: 22),
              title: Text(l.texto, style: const TextStyle(fontSize: 14)),
              trailing: Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
              onTap: () => Navigator.pop(ctx, l),
            ),
          ],
        ]),
      ),
    );
    if (escolhida != null && mounted) await escolhida.resolver();
  }

  /// Duplicar: só a estrutura (itens em branco) ou com os textos para ajustar.
  Future<void> _duplicarAmbiente(Ambiente a) async {
    // Ambiente "Chaves" de vistoria antiga não ganha cópia: as chaves ficam num lugar só.
    if (ehAmbienteChaves(a.nome)) return _avisarAmbienteChaves();
    final comTextos = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('Duplicar ${a.titulo}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Mesmos itens e subitens. Fotos não são copiadas.'),
          ),
          ListTile(
            leading: const Icon(Icons.crop_square_rounded),
            title: const Text('Só a estrutura'),
            subtitle: const Text('Itens em branco'),
            onTap: () => Navigator.pop(ctx, false),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note_rounded),
            title: const Text('Com os textos para ajustar'),
            subtitle: const Text('Descrição, campos e ficha vêm junto'),
            onTap: () => Navigator.pop(ctx, true),
          ),
        ]),
      ),
    );
    if (comTextos == null || !mounted) return;
    // Nome da cópia: fica igual ("Dormitório 2"), troca por outro ambiente ou digita um nome novo.
    final nome = await _pedirNomeDaCopia(a);
    if (nome == null || !mounted) return;
    if (ehAmbienteChaves(nome)) return _avisarAmbienteChaves();
    final ordemAntes = await Desfazer.ordemDosAmbientes(widget.servicos.banco, widget.vistoriaId);
    final novo = await widget.servicos.banco.duplicarAmbiente(a.id, comTextos: comTextos, nome: nome);
    await Desfazer.registrarDuplicado(widget.servicos.banco, widget.vistoriaId, novo, ordemAntes);
    _abertos.add(novo.id);
    _avisar(comTextos ? '${novo.nome} criado com os textos: confira cada item e tire as fotos.' : '${novo.nome} criado.');
    _carregar();
  }

  /// Pergunta o nome do ambiente novo ao duplicar: vem preenchido com o nome de sempre
  /// ("Dormitório 2"); dá para tocar em outro ambiente da lista ou digitar um nome livre.
  Future<String?> _pedirNomeDaCopia(Ambiente a) {
    final base = a.nome.replaceFirst(RegExp(r' \d+$'), '');
    final usados = _ambientes.map((x) => x.nome);
    final c = TextEditingController(text: nomeComNumeracao(base, usados));
    final tipos = [
      for (final t in widget.servicos.modelos.tiposDeAmbiente)
        if (!ehAmbienteChaves(t)) t,
    ];
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final texto = c.text.trim();
          final curto = texto.isNotEmpty && nomeDeAmbienteCurto(texto);
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Nome do ambiente novo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 4),
              Text('Cópia de ${a.titulo}. Deixe como está, toque em outro ambiente ou digite o nome.',
                  style: TextStyle(color: Theme.of(ctx).hintColor)),
              const SizedBox(height: 12),
              TextField(
                controller: c,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 60,
                decoration: InputDecoration(
                  labelText: 'Nome do ambiente',
                  counterText: '',
                  helperText: curto ? 'Nome com menos de 3 letras: confira se está completo.' : null,
                  suffixIcon: texto.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpar',
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () => setLocal(c.clear),
                        ),
                ),
                onChanged: (_) => setLocal(() {}),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
                },
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: SingleChildScrollView(
                  child: Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final t in tipos)
                      ActionChip(
                        label: Text(t),
                        onPressed: () => setLocal(() {
                          c.text = nomeComNumeracao(t, usados);
                          c.selection = TextSelection.collapsed(offset: c.text.length);
                        }),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar'))),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: texto.isEmpty ? null : () => Navigator.pop(ctx, texto),
                    child: const Text('Duplicar'),
                  ),
                ),
              ]),
            ]),
          );
        },
      ),
    );
  }

  /// Reordenar arrastando. A Sugestão de reparos continua sempre por último.
  Future<void> _reordenarAmbientes() async {
    final ordem = [..._ambientes];
    final salvar = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Reordenar ambientes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(_saida ? 'Segure e arraste.' : 'Segure e arraste. A Sugestão de reparos fica sempre por último.',
                style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
            const SizedBox(height: 8),
            Flexible(
              child: ReorderableListView(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                onReorderItem: (de, para) => setLocal(() => ordem.insert(para, ordem.removeAt(de))),
                children: [
                  for (final (n, a) in ordem.indexed)
                    ReorderableDelayedDragStartListener(
                      key: ValueKey(a.id),
                      index: n,
                      child: ListTile(
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: CoresRenova.secao(a.ordem).withValues(alpha: 0.15),
                          child: Text('${n + 1}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CoresRenova.secao(a.ordem))),
                        ),
                        title: Text(a.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                        trailing: ReorderableDragStartListener(
                            index: n, child: Icon(Icons.drag_handle_rounded, color: CoresRenova.apagado)),
                      ),
                    ),
                ],
              ),
            ),
            if (!_saida) ListTile(
              enabled: false,
              leading: const Icon(Icons.build_rounded, color: CoresRenova.laranja),
              title: Text('${ordem.length + 1}. Sugestão de reparos'),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar ordem')),
          ]),
        ),
      ),
    );
    if (salvar != true) return;
    await widget.servicos.banco.reordenarAmbientes([for (final a in ordem) a.id]);
    _carregar();
  }

  /// Saída ainda sem entrada: pode usar uma entrada/constatação do histórico.
  bool get _saidaSemEntrada => _saida && _resumo == null && _ambientes.isEmpty;

  Widget _historico(Vistoria v) => HistoricoImovel(
        key: ValueKey('hist-${v.id}'),
        vistoria: v,
        aoUsarComoEntrada: _saidaSemEntrada
            ? (id) async {
                await _montarComEntradaRemota(id);
                _irParaAmbientes();
              }
            : null,
      );
}
