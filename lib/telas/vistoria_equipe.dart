part of 'vistoria_page.dart';

// Vistoria em equipe na tela da vistoria (ver painel/EQUIPE_VISTORIA.md):
// faixa com a equipe, dono de cada ambiente, Pegar/Liberar, ambientes dos
// outros só para ver, "Concluir minha parte" e "Juntar agora".

extension _VistoriaEquipe on _VistoriaPageState {
  /// Começa a acompanhar a equipe (a cada 30 s com a tela aberta).
  void _iniciarEquipe() {
    _relogioEquipe = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_equipe != null) unawaited(_sincronizarEquipe());
    });
  }

  Future<void> _sincronizarEquipe({bool avisar = true}) async {
    final r = await EquipeVistoria.sincronizar(widget.servicos.banco, widget.servicos.modelos, widget.vistoriaId);
    if (!mounted) return;
    _atualizar(() => _equipeOnline = r.online);
    if (avisar) {
      for (final a in r.avisos) {
        _avisar(a);
      }
    }
    await _carregar();
  }

  String get _eu => _equipe?.meuEmail ?? '';

  /// Ambiente de outro membro (ou livre): só para ver até pegar.
  bool _travadoPelaEquipe(Ambiente a) => _equipe != null && !_equipe!.podeEditar(a.id);

  /// Guarda das ações de edição: explica e oferece Pegar.
  bool _bloqueioEquipe(Ambiente a) {
    final e = _equipe;
    if (e == null || e.podeEditar(a.id)) return false;
    final dono = e.donoDe(a.id);
    if (dono == null) {
      unawaited(_pegarAmbiente(a, perguntar: true));
    } else {
      _avisar('${a.titulo} está com ${e.estado.membro(dono).primeiroNome}. Só leitura neste celular.');
    }
    return true;
  }

  /// Progresso deste celular, por ambiente (o que está na memória da tela).
  Map<String, ProgressoAmbiente> get _progressoLocal => {
        for (final a in _ambientes)
          a.id: ProgressoAmbiente(
            itens: (_itens[a.id] ?? const <Item>[]).length,
            prontos: (_itens[a.id] ?? const <Item>[]).where((i) => i.temTexto || i.situacao.isNotEmpty).length,
            fotos: (_itens[a.id] ?? const <Item>[]).fold<int>(0, (s, i) => s + (_marcacoes[i.id]?.length ?? 0)),
          ),
      };

  Widget _faixaEquipe() {
    final e = _equipe!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FaixaEquipe(
        estado: e.estado,
        eu: _eu,
        progresso: progressoDosMembros(e.estado,
            eu: _eu, pendentes: e.pendentes, local: _progressoLocal, chaves: _ambientes.map((a) => a.id)),
        online: _equipeOnline,
        pendentes: e.pendentes.length,
        parteConcluida: e.parteConcluida,
        aoJuntar: _juntarAgora,
        aoConcluirParte: _concluirMinhaParte,
        aoReabrirParte: _reabrirMinhaParte,
        aoAtualizar: () => _sincronizarEquipe(),
      ),
    );
  }

  /// Avatar do dono + Pegar/Liberar no cabeçalho do ambiente.
  Widget _donoAmbiente(Ambiente a) {
    final e = _equipe!;
    return DonoDoAmbiente(
      estado: e.estado,
      eu: _eu,
      dono: e.donoDe(a.id),
      aoPegar: () => _pegarAmbiente(a),
      aoLiberar: () => _liberarAmbiente(a),
    );
  }

  /// "Com Bruno · 4/9 itens" sob o nome do ambiente (só na equipe).
  Widget? _legendaDono(Ambiente a) {
    final e = _equipe;
    if (e == null) return null;
    final dono = e.donoDe(a.id);
    final cor = dono == null ? CoresRenova.laranjaEscuro : corDoMembro(e.estado.indiceDe(dono));
    return Text(
      rotuloDono(e.estado, dono, _eu, dono == null ? null : e.estado.partes[dono]?.ambientes[a.id]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: cor),
    );
  }

  /// Linha de item de ambiente que não é meu: apagada e sem toque.
  Widget _comTravaEquipe(Ambiente a, Widget linha) =>
      _travadoPelaEquipe(a) ? IgnorePointer(child: Opacity(opacity: 0.5, child: linha)) : linha;

  Future<void> _pegarAmbiente(Ambiente a, {bool perguntar = false}) async {
    final e = _equipe;
    if (e == null) return;
    final pode = podePegar(e.estado, a.id, _eu, pendentes: e.pendentes);
    if (pode == PodePegar.jaEMeu) return;
    final dono = e.donoDe(a.id);
    final nomeDono = dono == null ? '' : e.estado.membro(dono).primeiroNome;
    final pergunta = switch (pode) {
      PodePegar.livre => perguntar ? 'Pegar ${a.titulo}? Os outros veem que está com você.' : null,
      PodePegar.abandonado => '$nomeDono está sem sinal há mais de ${abandonoAmbiente.inMinutes} min. Pegar ${a.titulo}?',
      PodePegar.forcarComoLider => '${a.titulo} está com $nomeDono. Como líder, você pode passar para você. '
          'O que $nomeDono já fez fica guardado.',
      _ => null,
    };
    if (pode == PodePegar.comOutro) {
      _avisar('${a.titulo} está com $nomeDono. Peça para liberar (ou ao líder).');
      return;
    }
    if (pergunta != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Pegar ${a.titulo}'),
          content: Text(pergunta),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Pegar')),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (pode == PodePegar.forcarComoLider) {
      // Líder passando por cima: direto no servidor (precisa de internet).
      try {
        await Supabase.instance.client
            .rpc('rv_equipe_pegar', params: {'p_vistoria': widget.vistoriaId, 'p_chave': a.id, 'p_forcar': true})
            .timeout(const Duration(seconds: 15));
      } catch (_) {
        _avisar('Sem internet: para passar um ambiente de outro vistoriador, conecte-se.');
        return;
      }
      await _sincronizarEquipe();
      return;
    }
    final r = await EquipeVistoria.pedir(widget.servicos.banco, widget.servicos.modelos, widget.vistoriaId, a.id, 'pegar');
    if (!mounted) return;
    _atualizar(() {
      _equipeOnline = r.online;
      _abertos.add(a.id);
    });
    for (final m in r.avisos) {
      _avisar(m);
    }
    if (r.avisos.isEmpty) _avisar(r.online ? '${a.titulo} está com você.' : '${a.titulo} está com você (sobe quando houver internet).');
    await _carregar();
  }

  Future<void> _liberarAmbiente(Ambiente a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Liberar ${a.titulo}?'),
        content: const Text('Outro vistoriador da equipe poderá pegar. O que você já fez continua guardado.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Liberar')),
        ],
      ),
    );
    if (ok != true) return;
    final r = await EquipeVistoria.pedir(widget.servicos.banco, widget.servicos.modelos, widget.vistoriaId, a.id, 'liberar');
    if (!mounted) return;
    _atualizar(() => _equipeOnline = r.online);
    for (final m in r.avisos) {
      _avisar(m);
    }
    await _carregar();
  }

  /// Ambiente criado neste celular numa vistoria de equipe: já fica com quem criou.
  Future<void> _aoCriarAmbienteEquipe(String ambienteId) async {
    if (_equipe == null) return;
    await EquipeVistoria.pedir(widget.servicos.banco, widget.servicos.modelos, widget.vistoriaId, ambienteId, 'pegar');
    if (mounted) await _carregar();
  }

  /// Membro que não é o líder: entrega a parte dele (o líder conclui a vistoria inteira).
  Future<void> _concluirMinhaParte() async {
    final e = _equipe;
    if (e == null) return;
    final meus = _ambientesComItens.where((a) => e.donoDe(a.id) == _eu).toList();
    final faltando = [
      for (final a in meus)
        for (final i in _itens[a.id] ?? const <Item>[])
          if (!_pronto(i)) i,
    ];
    if (textoObrigatorio()) {
      final travas = [...travasDaConclusao(meus, _itensConferir, saida: _saida), ...itensSemTexto(meus, _itensConferir, saida: _saida)];
      if (travas.isNotEmpty) return _mostrarTravas(travas);
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.task_alt_rounded, color: CoresRenova.ok, size: 36),
        title: const Text('Concluir minha parte'),
        content: Text(meus.isEmpty
            ? 'Você não está com nenhum ambiente. Concluir mesmo assim?'
            : '${meus.length} ${meus.length == 1 ? 'ambiente' : 'ambientes'} com você'
                '${faltando.isEmpty ? ', tudo pronto.' : ', ${faltando.length} ${faltando.length == 1 ? 'item ainda sem' : 'itens ainda sem'} texto/foto (fica registrado para a revisão).'}'
                '\n\nO líder conclui a vistoria inteira; o painel junta as partes.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Concluir minha parte')),
        ],
      ),
    );
    if (ok != true) return;
    // Cada vistoriador assina a parte dele (16/11/2026).
    final metodoAssinatura = await _assinarParaConcluir();
    if (metodoAssinatura == null || !mounted) return;
    await Assinatura.registrar(widget.vistoriaId, metodo: metodoAssinatura);
    for (final a in meus) {
      unawaited(Supabase.instance.client
          .rpc('rv_equipe_situacao_ambiente', params: {'p_vistoria': widget.vistoriaId, 'p_chave': a.id, 'p_situacao': 'concluido'})
          .then((_) {}, onError: (_) {}));
    }
    await EquipeVistoria.concluirMinhaParte(widget.servicos.banco, widget.vistoriaId);
    unawaited(Sincronizacao.instancia.enfileirarTudo());
    _avisar('Sua parte foi entregue. Ela sobe sozinha e entra na vistoria do líder.');
    await _carregar();
  }

  Future<void> _reabrirMinhaParte() async {
    final e = _equipe;
    if (e == null) return;
    for (final a in _ambientesComItens.where((a) => e.donoDe(a.id) == _eu)) {
      unawaited(Supabase.instance.client
          .rpc('rv_equipe_situacao_ambiente', params: {'p_vistoria': widget.vistoriaId, 'p_chave': a.id, 'p_situacao': 'em_andamento'})
          .then((_) {}, onError: (_) {}));
    }
    await EquipeVistoria.concluirMinhaParte(widget.servicos.banco, widget.vistoriaId, concluida: false);
    unawaited(Sincronizacao.instancia.enfileirarTudo());
    _avisar('Parte reaberta. Quando terminar, conclua de novo.');
    await _carregar();
  }

  Future<void> _juntarAgora() async {
    try {
      final r = await EquipeVistoria.juntarAgora(widget.vistoriaId);
      final conflitos = (r['conflitos'] as List?)?.length ?? 0;
      _avisar(r['ok'] == true
          ? 'Vistoria juntada: ${r['ambientes']} ambientes, ${r['fotos']} fotos'
              '${conflitos > 0 ? ', $conflitos ${conflitos == 1 ? 'divergência' : 'divergências'} para o painel' : ''}.'
          : '${r['mensagem'] ?? 'Ainda não há partes para juntar.'}');
      await _sincronizarEquipe(avisar: false);
    } on ErroEnvio catch (e) {
      _avisar(e.mensagem);
    } catch (_) {
      _avisar('Não deu para juntar agora. Confira a internet e tente de novo.');
    }
  }
}
