part of 'vistoria_page.dart';

// Topo, menu de três pontos e botão do rodapé da vistoria: o mesmo desenho e as mesmas medidas do iPhone
// (iphone-ios/src/App.tsx e estilo.css). As letras do topo não crescem: o endereço cabe em até duas linhas.

extension _VistoriaTopo on _VistoriaPageState {
  ({int prontos, int total}) get _contagem {
    final l = [for (final i in _itensConferir.values) ...i];
    return (prontos: l.where(_pronto).length, total: l.length);
  }

  /// O que falta na tela Imóvel: medidores e o tipo do imóvel.
  int get _faltaImovel {
    final v = _vistoria;
    if (v == null || v.status != StatusVistoria.emAndamento || _emAjuste || (_equipe?.souAjudante ?? false)) return 0;
    return _medidores.where((m) => resumoFaltaMedidor(m, _marcacoes[m.itemId]?.length ?? 0) != null).length +
        (v.tipoImovel.trim().isEmpty ? 1 : 0);
  }

  /// O topo como primeiro item da lista (PDF em meia tela).
  List<Widget> _cabecaSolta(Vistoria v) => _topoSolto ? [_topo(v)] : const [];

  Widget _topo(Vistoria v) => MediaQuery.withNoTextScaling(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_buscando) _campoBusca() else _barra(v),
            const SizedBox(height: 12),
            _abas(),
            if (_aba == _Aba.vistoria && _contagem.total > 0) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                    value: _contagem.prontos / _contagem.total,
                    minHeight: 6,
                    color: CoresRenova.azul,
                    backgroundColor: CoresRenova.linha),
              ),
            ],
            // Só aparece se o envio parou ou falta entrar: subindo ou pronto, quem diz é a aba Envio.
            if (_aba != _Aba.envio)
              FaixaDeEnvio(vistoriaId: v.id, soProblema: true, aoTocar: () => _atualizar(() => _aba = _Aba.envio)),
          ]),
        ),
      );

  Widget _campoBusca() => TextField(
        autofocus: true,
        decoration: InputDecoration(
          hintText: 'Buscar item',
          prefixIcon: const Icon(Icons.search_rounded),
          fillColor: CoresRenova.campo,
          suffixIcon: IconButton(
            tooltip: 'Fechar a busca',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => _atualizar(() {
              _buscando = false;
              _busca = '';
            }),
          ),
        ),
        onChanged: (t) => _atualizar(() => _busca = t.trim().toLowerCase()),
      );

  Widget _barra(Vistoria v) {
    final c = _contagem;
    return Row(children: [
      BotaoRedondo(Icons.arrow_back_rounded, 'Voltar', () => Navigator.maybePop(context)),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v.endereco,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 18, height: 1.2, fontWeight: FontWeight.w700, color: CoresRenova.tinta)),
          const SizedBox(height: 2),
          Row(children: [
            Selo(rotuloTipo(v.tipo).toUpperCase(), cor: Colors.white, fundo: seloDoTipo(v.tipo)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(c.total == 0 ? 'sem ambientes' : '${c.prontos} de ${c.total} itens',
                  maxLines: 1,
                  style: TextStyle(fontSize: 13, height: 1.45, fontWeight: FontWeight.w500, color: CoresRenova.apagado)),
            ),
          ]),
        ]),
      ),
      const SizedBox(width: 10),
      BotaoRedondo(Icons.more_vert_rounded, 'Mais opções', () => _menuDaVistoria(v)),
    ]);
  }

  Widget _abas() => LayoutBuilder(
        builder: (_, espaco) => TrilhoDeAbas(children: [
          for (final (aba, icone, rotulo) in [
            (_Aba.vistoria, Icons.home_rounded, 'Vistoria'),
            (_Aba.imovel, Icons.apartment_rounded, 'Imóvel'),
            (_Aba.envio, Icons.arrow_upward_rounded, 'Envio'),
          ])
            BotaoAba(
              rotulo: rotulo,
              icone: espaco.maxWidth < 318 ? null : icone,
              escolhida: _aba == aba,
              numero: aba == _Aba.imovel ? _faltaImovel : 0,
              aoTocar: () => aba == _Aba.vistoria ? _irParaAmbientes() : _atualizar(() => _aba = aba),
            ),
        ]),
      );

  /// Três pontinhos: tudo o que não é a ação principal da tela.
  Future<void> _menuDaVistoria(Vistoria v) async {
    final id = v.agendaId;
    final temPdf = id != null && _saida && (await situacaoDoPdf(id)).tem;
    if (!mounted) return;
    final aberta = v.status == StatusVistoria.emAndamento && !_emAjuste;
    final rev = v.tipo == TipoVistoria.revistoria;
    final pendencias = aberta ? _linhasPendencias().length : 0;
    final reparos = _saida || _ambientes.isEmpty
        ? null
        : sugestaoDeReparos(_ambientesComItens, _itensConferir, _marcacoes, fichas: widget.servicos.fichas).length;
    final tempo = v.inicio == null ? '' : Cronometro.formatar(Cronometro(inicio: v.inicio!, fim: v.fim).decorrido());
    final acao = await showModalBottomSheet<VoidCallback>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        Widget op(IconData icone, String rotulo, VoidCallback f, {String? apoio}) => ListTile(
              leading: Icon(icone, color: CoresRenova.azul),
              title: Text(rotulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              subtitle: apoio == null ? null : Text(apoio),
              onTap: () => Navigator.pop(ctx, f),
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(v.endereco, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              op(Icons.map_rounded, 'Abrir no mapa', () => _abrirMapa(v)),
              if (temPdf)
                op(Icons.description_rounded, 'PDF da ${rev ? 'saída' : 'entrada'}',
                    () => abrirPdfInicial(agendaId: id, revistoria: rev, endereco: v.endereco)),
              if (_ambientes.isNotEmpty) op(Icons.search_rounded, 'Buscar item', () {
                _irParaAmbientes(() => _buscando = true);
              }),
              if (pendencias > 0) op(Icons.checklist_rounded, 'Pendências · $pendencias', _abrirPendencias),
              if (aberta) ...[
                op(Icons.edit_rounded, 'Observação do imóvel', () => _abrirRegistro(v, TipoRegistro.observacao, _registroJaFeito(TipoRegistro.observacao))),
                op(Icons.description_outlined, 'Termo de comparecimento', () => _abrirRegistro(v, TipoRegistro.termo, _registroJaFeito(TipoRegistro.termo))),
              ],
              if (reparos != null) op(Icons.build_rounded, 'Sugestão de reparos · $reparos', _abrirReparos),
              if (aberta && _saida && _ambientes.isNotEmpty)
                op(Icons.cleaning_services_rounded, 'Faxina em todo o imóvel', _faxinaGeral),
              if (aberta && _ambientes.isNotEmpty && IaRemota.configurada && loteDescreverVale(v.tipo))
                op(Icons.auto_awesome_rounded, 'Nova descreve os itens em branco', () => _descreverLote()),
              if (aberta) op(Icons.home_rounded, 'Adicionar ambiente', _adicionarAmbiente),
              if (_ambientes.isNotEmpty)
                op(RevisaoGeral.feita(v.id) ? Icons.fact_check_rounded : Icons.manage_search_rounded,
                    RevisaoGeral.feita(v.id) ? 'Revisão geral feita · ver de novo' : 'Revisão geral', _revisaoGeral),
              if (_ambientes.isNotEmpty && IaRemota.configurada)
                op(RevisaoPadrao.feita(v.id) ? Icons.verified_rounded : Icons.auto_awesome_rounded,
                    RevisaoPadrao.feita(v.id) ? 'Revisão padrão feita · revisar de novo' : 'Revisão padrão',
                    () { if (!_revisandoPadrao) unawaited(_revisaoPadrao()); },
                    apoio: 'A Nova corrige a escrita e confere texto e fotos'),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Text([if (tempo.isNotEmpty) 'Tempo de vistoria: $tempo', ?v.codigoRv].join(' · '),
                    style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
              ),
            ]),
          ),
        );
      },
    );
    if (mounted) acao?.call();
  }

  (Ambiente, Item)? _registroJaFeito(TipoRegistro t) {
    for (final a in _ambientes) {
      for (final i in _itens[a.id] ?? const <Item>[]) {
        if (registroDoItem(a.nome, i.nome, i.situacao) == t) return (a, i);
      }
    }
    return null;
  }

  /// Uma ação principal por tela: em Vistoria, o próximo passo; em Imóvel, a foto do medidor que falta.
  Widget? _rodape(Vistoria v) {
    if (_aba == _Aba.envio || _buscando) return null;
    if (_emAjuste) return BotaoBaixo('Enviar ajustes', _enviarAjustes, icone: Icons.arrow_upward_rounded);
    if (v.status != StatusVistoria.emAndamento) return null;
    if (_aba == _Aba.imovel) {
      final m = _fotografarNoRodape;
      if (m == null) return null;
      final n = _marcacoes[m.itemId]?.length ?? 0;
      return BotaoBaixo(
          '${m.naoPossui ? 'Fotografar o local' : 'Fotografar ${rotuloMedidor(m.tipo).toLowerCase()}'}${n > 0 ? ' ($n)' : ''}',
          () => _fotografarMedidor(v, m),
          icone: Icons.photo_camera_rounded);
    }
    if (_ambientes.isEmpty) return BotaoBaixo('Adicionar ambiente', _adicionarAmbiente, icone: Icons.home_rounded);
    final proximo = _proximoItem;
    if (proximo != null) {
      return BotaoBaixo('Continuar: ${proximo.$2.nome} · ${proximo.$1.titulo}', () {
        _abertos.add(proximo.$1.id);
        unawaited(_abrirItem(proximo.$1, proximo.$2));
      });
    }
    if (!_medidoresOk) {
      return BotaoBaixo('Registrar os medidores', () => _irAoMedidor(null), icone: Icons.speed_rounded);
    }
    if (_equipe?.souAjudante ?? false) return null;
    if (faltasChaves(v, _marcacoes[v.itemChaves]?.length ?? 0).isNotEmpty) {
      return BotaoBaixo('Registrar as chaves', () => _abrirChaves(), icone: Icons.key_rounded);
    }
    return BotaoBaixo('Finalizar e enviar', _concluindo ? null : _concluir, icone: Icons.arrow_upward_rounded);
  }

  /// O primeiro que falta: no ambiente aberto, se houver; na equipe, só nos meus ambientes.
  (Ambiente, Item)? get _proximoItem {
    final l = [for (final p in _itensPendentes) if (!_travadoPelaEquipe(p.$1)) p];
    return l.where((p) => _abertos.contains(p.$1.id)).firstOrNull ?? l.firstOrNull;
  }
}
