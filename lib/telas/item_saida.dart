part of 'ambiente_item_page.dart';

// Vistoria de saída: cartão Sem/Com alteração, entrada, reparo/classificação
// e comparar fotos.

extension _ItemSaida on _AmbienteItemPageState {
  /// Copiloto da saída: compara a saída com a entrada e aponta possíveis
  /// pendências (ligado ao modo "comparar" da IA). Para custar menos sem perder
  /// qualidade (copiloto_regras.dart): primeiro só pelos TEXTOS (Haiku); as fotos
  /// (2 + 2 a ~768 px; crítico 4 + 4 a 1024 px) só vão quando o item tem alteração/
  /// reparo, é crítico, o texto difere da entrada, ainda não foi marcado, ou a
  /// passada por texto levantou suspeita.
  Future<void> _copiloto() async {
    final item = _item;
    if (item == null || _iaTrabalhando) return;
    if (!IaRemota.configurada) {
      _avisar('Nova não configurada neste aparelho.');
      return;
    }
    _atualizar(() => _iaItemId = item.id);
    try {
      final textoSaida = _descricao.text.trim();
      final decisao = decidirCopiloto(
        nomeItem: item.nome,
        situacao: _situacao,
        textoEntrada: item.entradaTexto,
        textoSaida: textoSaida,
        reparo: _reparo,
        classificacao: _classificacao,
      );
      var fotosIa = const <FotoSalva>[];
      var reaproveitado = '';
      RespostaComparacao? r;
      if (!decisao.precisaFotos) {
        // 1ª passada: só textos (Haiku). Suspeita → olha as fotos.
        r = await IaRemota.comparar(
          ambiente: widget.ambiente.titulo,
          item: item.nome,
          textoEntrada: item.entradaTexto,
          textoSaida: textoSaida,
          situacao: _situacao,
        );
        reaproveitado = 'texto';
        if (respostaSuspeita(r)) r = null;
      }
      if (r == null) {
        fotosIa = selecionarFotosComparar(_fotos, critico: decisao.critico);
        // Fotos da entrada podem estar só na nuvem (entrada feita em outro celular).
        final entrada = <String>[];
        final legEntrada = <String>[];
        for (final f in selecionarFotosComparar(_fotosEntrada, critico: decisao.critico)) {
          final arq = await Sincronizacao.instancia.garantirArquivo(f);
          if (arq != null) {
            entrada.add(arq.path);
            legEntrada.add(f.marcacao ?? '');
          }
        }
        r = await IaRemota.comparar(
          ambiente: widget.ambiente.titulo,
          item: item.nome,
          textoEntrada: item.entradaTexto,
          textoSaida: textoSaida,
          situacao: _situacao,
          fotosEntrada: entrada,
          fotosSaida: [for (final f in fotosIa) f.caminho],
          legendasEntrada: legEntrada,
          legendasSaida: [for (final f in fotosIa) f.marcacao ?? ''],
          lado: ladoFotoComparar(decisao.critico),
          maxFotos: maxFotosComparar(decisao.critico),
        );
        reaproveitado = '';
      } else {
        r = RespostaComparacao(
          texto: r.texto,
          pendencias: r.pendencias,
          avisos: [...r.avisos, 'Comparado só pelos textos (sem alteração marcada); as fotos são conferidas na revisão do painel.'],
          modelo: r.modelo,
          reaproveitado: r.reaproveitado,
        );
      }
      if (!mounted) return;
      final resposta = r;
      void mostrar() => _mostrarCopiloto(resposta, fotosIa: [for (final f in fotosIa) f.id], reaproveitado: reaproveitado);
      // Já em outro item: o resultado espera pelo item que pediu.
      if (_item?.id != item.id) {
        _iaPendente[item.id] = mostrar;
        _avisar('A Nova terminou "${item.nome}". O resultado aparece quando você voltar a esse item.');
        return;
      }
      await _mostrarCopiloto(resposta, fotosIa: [for (final f in fotosIa) f.id], reaproveitado: reaproveitado);
    } on ErroIa catch (e) {
      _avisar(e.toString());
    } finally {
      if (mounted) {
        _atualizar(() {
          if (_iaItemId == item.id) _iaItemId = null;
        });
      }
    }
  }

  /// Resultado do copiloto: o que ele achou, cada um com a classificação e a
  /// regra; o vistoriador marca o que vale e aplica (ou marca sem alteração).
  Future<void> _mostrarCopiloto(RespostaComparacao r, {List<String> fotosIa = const [], String reaproveitado = ''}) async {
    final marcadas = <PendenciaIa>{for (final p in r.pendencias) if (p.certeza == 'alta') p};
    final acao = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          builder: (_, rolagem) => Column(children: [
            Expanded(
              child: ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(20, 4, 20, 12), children: [
                const Row(children: [
                  Icon(Icons.auto_awesome_rounded, color: CoresRenova.laranja),
                  SizedBox(width: 8),
                  Text('Nova · entrada × saída', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 10),
                if (r.pendencias.isEmpty)
                  Text('Nenhuma diferença encontrada em relação à entrada.',
                      style: TextStyle(color: CoresRenova.ok, fontWeight: FontWeight.w600)),
                for (final p in r.pendencias)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: marcadas.contains(p),
                    onChanged: (v) => set(() => v == true ? marcadas.add(p) : marcadas.remove(p)),
                    title: Text(p.descricao, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      [
                        if (p.reparo.isNotEmpty) p.reparo,
                        p.rotuloClassificacao,
                        if (p.certeza != 'alta') 'confira',
                        if (p.regra.isNotEmpty) p.regra,
                      ].join(' · '),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                if (r.texto.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Rotulo('Texto sugerido'),
                  Text(r.texto, style: const TextStyle(fontSize: 14.5, height: 1.4)),
                ],
                for (final a in r.avisos)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.info_outline_rounded, size: 18, color: CoresRenova.aviso),
                      const SizedBox(width: 8),
                      Expanded(child: Text(a, style: const TextStyle(fontSize: 13))),
                    ]),
                  ),
              ]),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: r.pendencias.isEmpty
                    ? Row(children: [
                        Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar'))),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: () => Navigator.pop(ctx, 'igual'),
                            icon: const Icon(Icons.check_rounded),
                            label: const Text('Marcar sem alteração'),
                          ),
                        ),
                      ])
                    : Row(children: [
                        Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Ignorar'))),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: marcadas.isEmpty ? null : () => Navigator.pop(ctx, 'aplicar'),
                            icon: const Icon(Icons.check_rounded),
                            label: Text('Aplicar ${marcadas.length}'),
                          ),
                        ),
                      ]),
              ),
            ),
          ]),
        ),
      ),
    );
    if (!mounted) return;
    _registrarCopiloto(r,
        resultado: switch (acao) {
          'igual' => 'igual',
          'aplicar' => 'aplicado',
          _ => r.pendencias.isEmpty ? 'fechado' : 'ignorado',
        },
        aplicadas: acao == 'aplicar' ? marcadas : const {},
        fotosIa: fotosIa,
        reaproveitado: reaproveitado);
    if (acao == null) return;
    if (acao == 'igual') {
      _atualizar(() => _situacao = 'igual');
      _salvar();
      return;
    }
    final escolhidas = r.pendencias.where(marcadas.contains).toList();
    final atual = _descricao.text.trim();
    final novo = atual.isEmpty && r.texto.isNotEmpty
        ? r.texto
        : [
            if (atual.isNotEmpty) atual.replaceFirst(RegExp(r'[.\s]+$'), ''),
            for (final p in escolhidas)
              if (!atual.toLowerCase().contains(p.descricao.toLowerCase()))
                '${p.descricao}${p.reparo.isEmpty ? '' : ', ${p.reparo.toLowerCase()}'}',
          ].join('. ');
    _atualizar(() {
      _situacao = 'alterado';
      _trocarTexto(novo.endsWith('.') ? novo : '$novo.');
      if (_reparo.isEmpty) _reparo = escolhidas.first.reparo;
      if (_classificacao.isEmpty) _classificacao = escolhidas.first.classificacao;
    });
    _salvar();
  }

  /// Guarda o que o copiloto comparou e a decisão do vistoriador (vai para o painel,
  /// que assim sabe o que a IA olhou e o que não olhou).
  void _registrarCopiloto(RespostaComparacao r,
      {required String resultado, Set<PendenciaIa> aplicadas = const {}, List<String> fotosIa = const [], String reaproveitado = ''}) {
    final item = _item;
    if (item == null) return;
    widget.servicos.banco
        .salvarCopiloto(
          item.id,
          registroCopiloto(
            resposta: r,
            resultado: resultado,
            textoSaida: _descricao.text.trim(),
            situacao: _situacao,
            fotosSaida: [for (final f in _fotos.where((f) => !f.ehVideo && !f.repetidaEscondida)) f.id],
            fotosEntrada: [for (final f in _fotosEntrada.where((f) => !f.ehVideo)) f.id],
            aplicadas: aplicadas,
            fotosIa: fotosIa,
            reaproveitado: r.reaproveitado ? 'cache' : reaproveitado,
          ),
        )
        .ignore();
  }

  /// Peças e área revestida da entrada (a saída guarda a ficha da entrada).
  bool _temConferencia(Item item) {
    if (_revistoria) return false;
    final r = respostasDeJson(item.ficha);
    return componentesDe(r).isNotEmpty || '${r['rev_onde'] ?? ''}'.trim().isNotEmpty;
  }

  /// Confere as peças com a entrada; o que mudou vira apontamento no texto da saída.
  Future<void> _conferirPecas(Item item) async {
    final r = respostasDeJson(item.ficha);
    final apont = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SafeArea(top: false, child: ConferirPecasSheet(nomeItem: item.nome, pecas: componentesDe(r), fichaEntrada: r)),
    );
    if (apont == null || apont.isEmpty || !mounted || _item?.id != item.id) return;
    final atual = _descricao.text.trim();
    final novos = apont.where((a) => !atual.contains(a)).toList();
    if (novos.isEmpty) return;
    _atualizar(() {
      _situacao = 'alterado';
      _trocarTexto([if (atual.isNotEmpty) atual, ...novos].join(' '));
    });
    _salvar();
  }

  /// Saída: sem alteração (um toque) ou com alteração (motivo + reparo).
  Widget _cartaoSaida(Item item) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: _fundoEscuro,
        padding: const EdgeInsets.fromLTRB(10, 10, 6, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: _revistoria
                  ? _botaoSituacao('aprovado', 'Aprovado', Icons.verified_rounded, CoresRenova.okClaro)
                  : _botaoSituacao('igual', 'Sem alteração', Icons.check_circle_rounded, CoresRenova.okClaro),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _revistoria
                  ? _botaoSituacao('reprovado', 'Reprovado', Icons.cancel_rounded, CoresRenova.defeito)
                  : _botaoSituacao('alterado', 'Com alteração', Icons.warning_rounded, CoresRenova.destaque),
            ),
            const SizedBox(width: 4),
          ]),
          if (_situacao == 'alterado' || _situacao == 'novo' || _situacao == 'reprovado') ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: _caixaTexto(item,
                  dica: _revistoria
                      ? 'O que ainda falta? Ex.: pintura com manchas, refazer a pintura'
                      : 'O que mudou? Ex.: com manchas de sujeira, fazer pintura',
                  escuro: true),
            ),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _botaoDitar(),
              _botaoIa(rotulo: 'Corrigir', aoTocar: _corrigirUmToque, aoSegurar: _menuIa),
              if (!_iaTrabalhando) _botaoIa(rotulo: 'Comparar', aoTocar: _copiloto),
              _pilulaMais(item),
            ]),
          ] else
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 0, 0),
              child: Row(children: [
                Expanded(
                  child: Text(
                      switch (_situacao) {
                        'igual' => 'Devolvido conforme a entrada. Fotografe para comprovar.',
                        'aprovado' => 'Reparo feito: APROVADO. Fotografe para comprovar.',
                        _ => 'Compare com a ${_revistoria ? 'saída' : 'entrada'} e escolha.',
                      },
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                ),
                const SizedBox(width: 6),
                _botaoIa(rotulo: 'Comparar', aoTocar: _copiloto),
                const SizedBox(width: 6),
                _pilulaMais(item),
              ]),
            ),
        ]),
      );

  Widget _botaoSituacao(String valor, String rotulo, IconData icone, Color cor) {
    final marcado = _situacao == valor || (valor == 'alterado' && _situacao == 'novo');
    return Material(
      color: marcado ? cor : const Color(0x1FFFFFFF),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          _atualizar(() {
            _situacao = marcado ? '' : valor;
            _sugerirEstrutura();
          });
          _salvar();
          // "Sem alteração"/"Aprovado": um toque e segue para o próximo item.
          if (!marcado && (valor == 'igual' || valor == 'aprovado') && _indice < _itens.length - 1) {
            Future.delayed(const Duration(milliseconds: 350), () {
              if (mounted && _situacao == valor) _irPara(_indice + 1);
            });
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icone, size: 17, color: marcado ? CoresRenova.marinho : Colors.white),
            const SizedBox(width: 6),
            // Os dois botões dividem a linha: a letra grande não cresce aqui, e em tela estreita encolhe em vez de cortar.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(rotulo,
                  maxLines: 1,
                  softWrap: false,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: marcado ? CoresRenova.marinho : Colors.white, fontSize: 13)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  void _semFotosEntrada(Item item) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.photo_library_outlined, color: CoresRenova.azul, size: 36),
          title: Text('${item.nome} · fotos da entrada'),
          content: const Text('As fotos da entrada deste item ainda não estão no app '
              '(ex.: entrada lida de um laudo do Guess, sem acesso às fotos). '
              'Assim que o acesso às fotos for liberado, elas aparecem aqui para comparar com a saída.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi'))],
        ),
      );

  /// Entrada do item SEMPRE à vista, numa faixa fixa logo acima do cartão da
  /// saída (fora da lista que rola): o texto inteiro em letra menor (rola por
  /// dentro se for muito longo) e o atalho para as fotos da entrada/comparar.
  Widget _faixaEntrada(Item item) {
    final texto = item.entradaTexto.trim();
    final teclado = MediaQuery.viewInsetsOf(context).bottom > 0;
    final alturaMax = _alturaUtil * (teclado ? 0.15 : 0.26);
    final origem = _revistoria ? 'saída' : 'entrada';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: CoresRenova.fundo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CoresRenova.linha),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.history_rounded, size: 14, color: CoresRenova.apagado),
          const SizedBox(width: 4),
          Expanded(
            child: Text(_revistoria ? 'APONTADO NA SAÍDA' : 'ENTRADA',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 10.5, letterSpacing: 0.6, fontWeight: FontWeight.w800, color: CoresRenova.apagado)),
          ),
          // Sempre visível, mesmo sem as fotos ainda (ex.: laudo do Guess sem acesso às fotos).
          Flexible(
            flex: 2,
            child: Material(
              color: CoresRenova.azulSuave,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: _fotosEntrada.isEmpty ? () => _semFotosEntrada(item) : _compararFotos,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.photo_library_rounded, size: 14, color: CoresRenova.azul),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text('fotos da $origem · ${_fotosEntrada.length}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: CoresRenova.azul)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
        if (_temPdf)
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              onTap: () => abrirPdfInicial(
                  agendaId: widget.vistoria.agendaId!,
                  revistoria: _revistoria,
                  endereco: widget.vistoria.endereco,
                  ambiente: widget.ambiente.nome,
                  item: item.nome),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Ver no PDF ›',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CoresRenova.azul)),
              ),
            ),
          ),
        const SizedBox(height: 3),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: alturaMax),
          child: Scrollbar(
            child: SingleChildScrollView(
              child: SelectableText(
                texto.isNotEmpty
                    ? texto
                    : _estruturaTravada && item.entradaItemId == null
                        ? 'Não consta na $origem: item adicionado na vistoria.'
                        : _temPdf
                            ? 'Está no PDF.'
                            : 'Sem texto na $origem.',
                style: TextStyle(fontSize: 12.5, height: 1.35, color: CoresRenova.tinta),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  /// Classificação sugerida pelo texto da saída (Tiago, 26/11/2026): estrutura (infiltração, trinca de parede,
  /// piso oco…) = "A cargo do locador · estrutura"; desgaste do uso normal = "Desgaste natural"; causa do
  /// locatário (ralo entupido, batida, mau uso) = nenhuma (fica o reparo do locatário). Só enquanto o
  /// vistoriador não escolheu a classificação; ele pode trocar. Chamado a cada mudança.
  void _sugerirEstrutura() {
    if (!_saida || _revistoria || _classificacaoEscolhida) return;
    final id = _item?.id;
    if (id == null || origemClassificacao(id) == 'nova') return;   // a NOVA já classificou: a regra não troca
    final texto = _descricao.text;
    final sug = (_situacao == 'alterado' || _situacao == 'novo')
        ? classificacaoSugerida(texto, item: _item?.nome ?? '')
        : null;
    if (sug != null && (_classificacao.isEmpty || _estruturaSugerida)) {
      _classificacao = sug;
      _estruturaSugerida = true;
      marcarOrigemClassificacao(id, 'regra');
    }
    final reparoSug = sug == Classificacao.manutencao.name ? (reparoLocadorPara(texto) ?? '') : '';
    if (_estruturaSugerida && (_reparo.isEmpty || _reparo == _reparoSugerido) && reparoSug != _reparoSugerido) {
      _reparo = _reparoSugerido = reparoSug;
    }
    if (_estruturaSugerida && sug == null) {
      marcarOrigemClassificacao(id, '');
      _classificacao = '';
      if (_reparo == _reparoSugerido) _reparo = '';
      _estruturaSugerida = false;
      _reparoSugerido = '';
    }
  }

  /// Reparo e classificação (base do parecer comparativo). Com "Estrutura ·
  /// locador", os reparos mudam para os de estrutura, a cargo do locador.
  Widget _blocoReparoSaida(Item item) {
    final locador = _classificacao == Classificacao.manutencao.name;
    final opcoes = locador
        ? [for (final r in reparosLocador) (rotulo: r.rotulo, texto: r.texto)]
        : [for (final r in reparosSaida) (rotulo: r, texto: r)];
    return Cartao(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Rotulo(locador ? 'Reparo · a cargo do locador' : 'Reparo'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in opcoes)
            ChoiceChip(
              label: Text(r.rotulo, style: const TextStyle(fontSize: 12.5)),
              visualDensity: VisualDensity.compact,
              selected: _reparo == r.texto,
              showCheckmark: false,
              onSelected: (_) {
                _atualizar(() {
                  _reparo = _reparo == r.texto ? '' : r.texto;
                  _reparoSugerido = '';
                });
                _salvar();
              },
            ),
        ]),
        const SizedBox(height: 12),
        const Rotulo('Classificação'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final c in Classificacao.values)
            ChoiceChip(
              label: Text(c.rotulo, style: const TextStyle(fontSize: 12.5)),
              visualDensity: VisualDensity.compact,
              selected: _classificacao == c.name,
              showCheckmark: false,
              selectedColor: c == Classificacao.dano ? CoresRenova.pendente : null,
              onSelected: (_) {
                _atualizar(() {
                  final antes = _classificacao;
                  _classificacao = _classificacao == c.name ? '' : c.name;
                  _classificacaoEscolhida = true;
                  _estruturaSugerida = false;
                  if (_item != null) marcarOrigemClassificacao(_item!.id, 'manual');
                  // Trocou entre estrutura (locador) e o resto: o reparo escolhido era do outro lado.
                  final eraLocador = antes == Classificacao.manutencao.name;
                  final ehLocador = _classificacao == Classificacao.manutencao.name;
                  if (eraLocador != ehLocador) {
                    final doLocador = reparosLocador.any((r) => r.texto == _reparo);
                    if (ehLocador ? reparosSaida.contains(_reparo) : doLocador) _reparo = '';
                    if (ehLocador && _reparo.isEmpty) _reparo = reparoLocadorPara(_descricao.text) ?? '';
                  }
                });
                _salvar();
              },
            ),
        ]),
        if (!_estruturaSugerida && !_classificacaoEscolhida && _classificacao.isNotEmpty && _item != null &&
            origemClassificacao(_item!.id) == 'nova')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.auto_awesome_rounded, size: 15, color: CoresRenova.azul),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Classificado pela NOVA comparando com a entrada. Troque se não for.',
                    style: TextStyle(fontSize: 12, color: CoresRenova.azul)),
              ),
            ]),
          ),
        if (_estruturaSugerida)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.foundation_rounded, size: 15, color: CoresRenova.azul),
              const SizedBox(width: 6),
              Expanded(
                child: Text(_classificacao == Classificacao.desgaste.name
                        ? 'Sugerido pelo texto: desgaste do uso normal, não cobrável do locatário. Troque se não for.'
                        : 'Sugerido pelo texto: sinal de estrutura, reparo a cargo do locador. Troque se não for.',
                    style: TextStyle(fontSize: 12, color: CoresRenova.azul)),
              ),
            ]),
          ),
        if (Classificacao.de(_classificacao) case final c?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(c.artigo, style: TextStyle(fontSize: 11.5, color: CoresRenova.apagado, fontFamily: fonteMono)),
          ),
      ]),
    );
  }

  Future<void> _compararFotos({int inicialEntrada = 0}) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CompararFotosPage(
            titulo: '${widget.ambiente.titulo} › ${_item!.nome}',
            entrada: _fotosEntrada,
            saida: _fotos.where((f) => !f.ehVideo).toList(),
            inicialEntrada: inicialEntrada,
          ),
        ),
      );
}
