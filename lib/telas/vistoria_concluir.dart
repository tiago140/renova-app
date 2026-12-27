part of 'vistoria_page.dart';

// Concluir a vistoria: medidores, chaves, pendências e GPS.

extension _VistoriaConcluir on _VistoriaPageState {
  /// Medidores prontos: 2 fotos, o nº e a leitura de cada (ou o motivo do
  /// "Sem acesso"), ou "não possui" (comum no gás).
  bool get _medidoresOk =>
      // Equipe: medidores são do líder; os outros membros não dependem deles.
      (_equipe?.souAjudante ?? false) || _faltasMedidores.isEmpty;

  /// Ambientes que ESTE celular confere ao concluir. Equipe: os ambientes de outro membro ficam fora (ele confere e
  /// entrega a parte dele; as fotos dele não estão neste celular). Tiago, 05/12/2026: o líder era travado por "faltam
  /// fotos" nos ambientes do colega.
  List<Ambiente> get _ambientesParaConferir {
    final e = _equipe;
    if (e == null) return _ambientesComItens;
    return [
      for (final a in _ambientesComItens)
        if (() { final d = e.donoDe(a.id); return d == null || d == e.meuEmail; }()) a,
    ];
  }

  List<FaltaMedidor> get _faltasMedidores => faltasDosMedidores(_medidores, (id) => _marcacoes[id]?.length ?? 0);

  /// Etapa obrigatória ao abrir (regra de 27/10): enquanto faltarem os medidores,
  /// a vistoria em andamento fica na aba Geral e os ambientes esperam. É uma
  /// opção da Renova (painel › Ajustes, [medidoresNoInicio]): desligada, os
  /// ambientes abrem logo e os medidores só travam o envio.
  bool get _etapaMedidores =>
      _vistoria?.status == StatusVistoria.emAndamento &&
      !_emAjuste &&
      ((medidoresNoInicio() && !_medidoresOk) || (medidorObrigatorio() && !_inicioMedidoresOk));

  /// Medidor obrigatório por vistoriador (17/12/2026): cada medidor com ao menos 1 foto (a do medidor ou a que
  /// comprova que não há leitura). Equipe: só o líder fotografa.
  bool get _inicioMedidoresOk =>
      (_equipe?.souAjudante ?? false) || faltasInicioMedidores(_medidores, (id) => _marcacoes[id]?.length ?? 0).isEmpty;

  /// Vai para os ambientes, salvo na etapa dos medidores (aí avisa e fica na Geral).
  void _irParaAmbientes([VoidCallback? junto]) {
    if (_etapaMedidores) {
      _atualizar(() => _abaGeral = true);
      _avisar(medidorObrigatorio() && !_inicioMedidoresOk
          ? 'Primeiro a foto de cada medidor (ou a foto que comprove que não há leitura). Depois os ambientes abrem.'
          : 'Primeiro os medidores: 2 fotos, o nº e a leitura de cada (ou "Não possui"). Depois os ambientes abrem.');
      return;
    }
    _atualizar(() {
      _abaGeral = false;
      junto?.call();
    });
  }

  /// Abre a aba Geral no medidor [tipo] (nulo = no quadro dos medidores) e
  /// passa a mostrar o que falta em cada campo.
  Future<void> _irAoMedidor(TipoMedidor? tipo, {bool rolar = true}) async {
    _atualizar(() {
      _abaGeral = true;
      _destacarMedidores = true;
      if (tipo != null) _medAberto = tipo;
    });
    // Tocar no botão do medidor deixa a tela TRAVADA, sem rolar nem balançar (Tiago, 19/12/2026).
    if (!rolar) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_rolagemGeral.hasClients) return;
    // Vindo de uma pendência, vai ao cartão: não sobe a tela (Tiago, 19/12/2026): vai direto ao cartão dele, onde estão as linhas
    // do medidor. Só sobe ao topo quando não há medidor escolhido ou o cartão ainda não está montado.
    if (tipo == null) {
      _rolagemGeral.jumpTo(0);
      return;
    }
    var alvo = _chavesMedidor[tipo]?.currentContext;
    if (alvo == null || !alvo.mounted) {
      _rolagemGeral.jumpTo(0);
      await WidgetsBinding.instance.endOfFrame;
      alvo = _chavesMedidor[tipo]?.currentContext;
    }
    if (alvo == null || !alvo.mounted) return;
    await Scrollable.ensureVisible(alvo, duration: const Duration(milliseconds: 250), alignment: 0.05);
  }

  Future<int> _fotografarChaves(Vistoria v) async {
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => FotosItemPage(
        servicos: widget.servicos,
        alvo: AlvoFotos(vistoriaId: v.id, ambienteNome: 'Chaves', itemId: v.itemChaves, itemNome: 'Chaves'),
      ),
    ));
    return (await widget.servicos.banco.fotosDoItem(v.itemChaves)).length;
  }

  /// Chaves pela foto (03/12/2026): a Nova conta. Certeza baixa, sem internet ou sem fotos: nulo.
  Future<({int quantidade, String descricao})?> _contarChavesPelaFoto(Vistoria v) async {
    try {
      final fotos = (await widget.servicos.banco.fotosDoItem(v.itemChaves)).where((f) => !f.ehVideo).toList();
      if (fotos.isEmpty) return null;
      final r = await IaRemota.lerFoto(modo: 'chaves', fotos: [for (final f in fotos.reversed.take(3)) f.caminho]);
      final q = r['quantidade'];
      if ('${r['confianca']}' == 'baixa' || q is! int || q <= 0) return null;
      return (quantidade: q, descricao: '${r['descricao'] ?? ''}');
    } catch (_) {
      return null;
    }
  }

  /// O que falta nas chaves agora (vazio = prontas), para a lista de
  /// pendências. Na equipe as chaves são do líder: os outros membros não
  /// dependem delas; concluída ou em ajuste, não cobra mais.
  List<FaltaChaves> get _faltasChaves {
    final v = _vistoria;
    if (v == null || !_podeEditarChaves) return const [];
    return faltasChaves(v, _marcacoes[v.itemChaves]?.length ?? 0);
  }

  /// Saída: como as chaves estavam na entrada ("4 · simples e tetra"). Nulo =
  /// não é saída, ou a origem é uma saída (revistoria), que não compara chaves.
  String? get _chavesNaEntrada {
    final r = _resumo;
    if (!_saida || r == null || r.origem == 'saida' || _vistoria?.tipo == TipoVistoria.revistoria) return null;
    final desc = r.descricaoChaves;
    if (r.quantidadeChaves == null) return desc.isEmpty ? 'não informado' : desc;
    return '${r.quantidadeChaves}${desc.isEmpty ? '' : ' · $desc'}';
  }

  /// Chaves num lugar só: abre a folha (quantidade, foto e onde estão, ou o
  /// motivo do "sem chaves") e salva o que foi respondido. Devolve o que ainda
  /// falta (vazio = prontas), ou nulo se voltou sem salvar.
  Future<List<FaltaChaves>?> _abrirChaves({bool concluindo = false}) async {
    final v = _vistoria;
    if (v == null) return null;
    final banco = widget.servicos.banco;
    final fotos = (await banco.fotosDoItem(v.itemChaves)).length;
    if (!mounted) return null;
    final r = await showModalBottomSheet<RespostaChaves>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      builder: (_) => SafeArea(top: false, child: ChavesSheet(
        comChaves: v.comChaves,
        quantidade: v.quantidadeChaves,
        descricao: v.descricaoChaves,
        motivo: v.motivoSemChaves,
        local: v.localChaves,
        fotos: fotos,
        naEntrada: _chavesNaEntrada,
        rotuloConfirmar: concluindo ? 'Confirmar e concluir' : 'Confirmar',
        abrirFotos: () => _fotografarChaves(v),
        contarPelaFoto: IaRemota.configurada ? () => _contarChavesPelaFoto(v) : null,
      )),
    );
    if (r == null) return null;
    await banco.salvarChaves(v.id,
        comChaves: r.comChaves, quantidade: r.quantidade, descricao: r.descricao, motivo: r.motivo, local: r.local);
    final faltas = r.faltas((await banco.fotosDoItem(v.itemChaves)).length);
    await _carregar();
    if (!concluindo && mounted) {
      _avisar(faltas.isEmpty
          ? 'Chaves prontas.'
          : 'Chaves salvas. ${resumoFaltaChaves(faltas)} Sem isso, a conclusão fica com divergência.');
    }
    return faltas;
  }

  /// Chaves obrigatórias (Tiago, 25/11/2026: voltaram a travar): com chaves, a
  /// quantidade, a foto e onde estão; sem chaves, o motivo. Devolve a falta
  /// tocada, true para abrir as chaves, ou nulo/false para voltar.
  Future<Object?> _avisarFaltaChaves(List<FaltaChaves> faltas) => showDialog<Object>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.key_rounded, color: CoresRenova.aviso, size: 40),
          title: const Text('Faltam as chaves'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('As chaves ainda não estão completas: conte, fotografe e diga com quem '
                  'ficaram. Não tem chaves? Marque "Sem chaves" e diga o motivo. Você pode concluir assim mesmo; '
                  'fica registrado como divergência. Toque no que falta:'),
              const SizedBox(height: 10),
              for (final f in faltas)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.pop(ctx, f),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.error_outline_rounded, size: 18, color: CoresRenova.pendente),
                      const SizedBox(width: 8),
                      Expanded(child: Text(f.descricao, style: const TextStyle(fontWeight: FontWeight.w600))),
                      Icon(Icons.chevron_right_rounded, size: 20, color: CoresRenova.apagado),
                    ]),
                  ),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
            TextButton(onPressed: () => Navigator.pop(ctx, 'seguir'), child: const Text('Concluir assim mesmo')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Abrir as chaves')),
          ],
        ),
      );

  /// Chaves editáveis aqui: vistoria em andamento, fora do ajuste, e de quem
  /// lidera a equipe (ou faz a vistoria sozinho).
  bool get _podeEditarChaves =>
      _vistoria?.status == StatusVistoria.emAndamento && !_emAjuste && !(_equipe?.souAjudante ?? false);

  /// Ambiente "Chaves" não existe mais: avisa e (se dá) oferece abrir as chaves.
  void _avisarAmbienteChaves() {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 6),
      content: const Text(avisoAmbienteChaves),
      action: _podeEditarChaves ? SnackBarAction(label: 'Abrir', onPressed: () => _abrirChaves()) : null,
    ));
  }

  /// Medidores e chaves travam (sem eles a vistoria não é concluída nem
  /// enviada). Pendências, sugestões da Nova e endereço são avisos com
  /// "Concluir assim mesmo" (o que faltou fica registrado e a revisão no painel confere).
  /// Trava do envio: sem os medidores completos (2 fotos, nº e leitura, ou o
  /// motivo do "Sem acesso") a vistoria não é concluída (e por isso não é
  /// enviada). Todo o resto da vistoria continua liberado. Tocar numa linha
  /// leva direto ao medidor.
  Future<void> _avisarFaltaMedidores(List<FaltaMedidor> faltas) async {
    final escolha = await showDialog<Object>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.speed_rounded, color: CoresRenova.aviso, size: 40),
        title: const Text('Faltam dados dos medidores'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('A vistoria fica salva, mas só pode ser enviada com os medidores completos. '
                'Toque no que falta para resolver:'),
            const SizedBox(height: 10),
            for (final f in faltas)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => Navigator.pop(ctx, f),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.error_outline_rounded, size: 18, color: CoresRenova.pendente),
                    const SizedBox(width: 8),
                    Expanded(child: Text(f.descricao, style: const TextStyle(fontWeight: FontWeight.w600))),
                    Icon(Icons.chevron_right_rounded, size: 20, color: CoresRenova.apagado),
                  ]),
                ),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ir aos medidores')),
        ],
      ),
    );
    if (!mounted) return;
    if (escolha is FaltaMedidor) {
      await _irAoMedidor(escolha.tipo);
    } else if (escolha == true) {
      await _irAoMedidor(faltas.firstOrNull?.tipo);
    }
  }

  /// Tipo do imóvel vazio: trava como os medidores e leva ao Geral, onde ficam os tipos.
  Future<void> _avisarFaltaTipoImovel() async {
    final ir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.home_work_outlined, color: CoresRenova.aviso, size: 40),
        title: const Text('Falta o tipo do imóvel'),
        content: const Text('A vistoria fica salva, mas só pode ser concluída com o tipo do imóvel '
            '(casa, apartamento, sobrado…). Escolha na tela Imóvel.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Escolher o tipo')),
        ],
      ),
    );
    if (!mounted || ir != true) return;
    _atualizar(() {
      _abaGeral = true;
      _verDados = true;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && _rolagemGeral.hasClients) _rolagemGeral.jumpTo(_rolagemGeral.position.maxScrollExtent);
    await WidgetsBinding.instance.endOfFrame;
    final alvo = _chaveDados.currentContext;
    if (alvo != null && alvo.mounted) await Scrollable.ensureVisible(alvo, duration: const Duration(milliseconds: 200));
  }

  /// Alerta antes de concluir com fotos mínimas faltando. Devolve true para concluir.
  Future<bool> _confirmarDivergencias(List<String> linhas) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: CoresRenova.aviso, size: 40),
        title: Text('Concluir com ${linhas.length} ${linhas.length == 1 ? 'item incompleto' : 'itens incompletos'}?'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Tem certeza de que deseja concluir e enviar assim? Estes itens estão incompletos:'),
            const SizedBox(height: 10),
            for (final l in linhas.take(12))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.error_outline_rounded, size: 18, color: CoresRenova.pendente),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l, style: const TextStyle(fontWeight: FontWeight.w600))),
                ]),
              ),
            if (linhas.length > 12) Text('e mais ${linhas.length - 12}.'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar e corrigir')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Concluir mesmo assim')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _concluir() async {
    final v = _vistoria;
    if (v == null || _concluindo) return;
    // Equipe: só o líder conclui a vistoria inteira; os outros entregam a parte deles.
    if (_equipe?.souAjudante ?? false) return _concluirMinhaParte();
    if (v.status != StatusVistoria.emAndamento) {
      _avisar('Esta vistoria já foi concluída.');
      return;
    }
    // Medidores e tipo do imóvel continuam travando (obrigatórios). Já as fotos mínimas da entrada deixam concluir,
    // mas só depois de um alerta com a divergência (Tiago, 02/12/2026). Fica salvo e o painel revisa.
    final faltas = _faltasMedidores;
    if (faltas.isNotEmpty) return _avisarFaltaMedidores(faltas);
    // Tipo do imóvel obrigatório (Tiago, 28/11/2026: estava vazio em 56% das vistorias e cegava os indicadores).
    if (v.tipoImovel.trim().isEmpty) return _avisarFaltaTipoImovel();
    final divergencias = <String>[
      if (v.tipo == TipoVistoria.entrada)
        for (final f in faltasDeFotosEntrada(_ambientesParaConferir, _itensConferir, _marcacoes)) '${f.ambiente.titulo} › ${f.descricao}',
    ];
    if (divergencias.isNotEmpty && !await _confirmarDivergencias(divergencias)) return;
    if (!mounted) return;
    // Entrada e saída: os três medidores como "não possui" é raro; confirma antes de seguir. Cada "não possui" já
    // exige a foto do local comprovando (Tiago, 30/11/2026), então aqui é só a conferência final.
    if ((v.tipo == TipoVistoria.entrada || v.tipo == TipoVistoria.saida) && todosMedidoresNaoPossui(_medidores)) {
      if (!await _confirmarSemMedidores()) {
        if (mounted) await _irAoMedidor(null);
        return;
      }
      if (!mounted) return;
    }
    // Revistoria: item aprovado sem foto (o reparo feito precisa aparecer no laudo). Só aviso.
    if (v.tipo == TipoVistoria.revistoria) {
      final semFoto = aprovadosSemFoto(_ambientesParaConferir, _itensConferir, _marcacoes);
      if (semFoto.isNotEmpty) {
        final escolha = await _avisarAprovadosSemFoto(semFoto);
        if (!mounted) return;
        if (escolha is (Ambiente, Item)) return _abrirItem(escolha.$1, escolha.$2);
        if (escolha != true) return;
      }
    }
    // Trava (07/12/2026): só o texto de preenchimento ("Sistema."), que já foi avisado na hora, no item.
    // Não tem "concluir mesmo assim" (ver dominio/trava_conclusao.dart).
    // Desde 22/12/2026 o item sem texto também trava.
    final travas = [
      ...travasDaConclusao(_ambientesParaConferir, _itensConferir, saida: _saida),
      if (textoObrigatorio()) ...itensSemTexto(_ambientesParaConferir, _itensConferir, saida: _saida),
    ];
    if (travas.isNotEmpty) {
      await _mostrarTravas(travas);
      return;
    }
    final lista = [
      ...(_saida
          ? pendenciasSaida(_ambientesParaConferir, _itensConferir, _marcacoes)
          : pendencias(_ambientesParaConferir, _itensConferir, _marcacoes, fichas: widget.servicos.fichas, garantia: _vistoria?.garantia ?? '')),
    ];
    // Revisão geral do copiloto antes de concluir (opcional, precisa de internet).
    // Já passou pela Revisão padrão: não pergunta de novo.
    if (IaRemota.configurada && !RevisaoPadrao.feita(v.id)) {
      final achados = await _revisaoCopiloto();
      if (!mounted) return;
      lista.addAll(achados);
    }
    if (lista.isNotEmpty && !await _mostrarPendencias(lista)) return;
    if (!mounted) return;
    // A5 (03/12/2026): sem nada a conferir, o vistoriador sabe que a vistoria tende a sair sozinha.
    if (lista.isEmpty) _avisar('Tudo conferido no app: a vistoria pode sair liberada sozinha depois da conferência da Nova.');

    // Chaves (travam, como os medidores): pedidas sempre. Com chaves: quantidade,
    // foto e onde estão; sem chaves: o motivo. Tocar no que falta volta às chaves.
    // De 12/11 a 25/11/2026 foram só aviso ("Concluir assim mesmo") e vistorias subiram sem
    // chaves; voltaram a travar (Tiago, 25/11/2026). Quem não tem chaves marca "Sem chaves".
    var faltasCh = await _abrirChaves(concluindo: true);
    while (true) {
      if (!mounted) return;
      // Voltou sem salvar: se já estava tudo certo, é desistência; senão pergunta.
      final faltas = faltasCh ?? _faltasChaves;
      if (faltas.isEmpty) {
        if (faltasCh == null) return;
        break;
      }
      final escolha = await _avisarFaltaChaves(faltas);
      if (!mounted) return;
      if (escolha == 'seguir') break;
      if (escolha != true && escolha is! FaltaChaves) return;
      if (escolha == FaltaChaves.foto) {
        await _fotografarChaves(v);
        if (!mounted) return;
      }
      faltasCh = await _abrirChaves(concluindo: true);
    }
    final chaves = await widget.servicos.banco.vistoria(v.id);
    // Saída: chaves a menos que na entrada viram pendência (só aviso).
    final naEntrada = _chavesNaEntrada == null ? null : _resumo?.quantidadeChaves;
    final naSaida = chaves.comChaves == true ? chaves.quantidadeChaves : 0;
    if (naEntrada != null && naSaida < naEntrada && mounted) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.key_off_rounded, color: CoresRenova.aviso, size: 40),
          title: const Text('Chaves a menos'),
          content: Text('Entrada: $naEntrada chaves · Saída: $naSaida.\n\n'
              'Fica registrado como pendência na vistoria.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Concluir assim mesmo')),
          ],
        ),
      );
      if (seguir != true) return;
    }

    // Assinatura do vistoriador (16/11/2026): cadastra uma vez e assina cada vistoria ao concluir.
    final metodoAssinatura = await _assinarParaConcluir();
    if (metodoAssinatura == null || !mounted) return;

    _atualizar(() => _concluindo = true);
    try {
      double? distancia;
      String local;
      Posicao? gps;
      try {
        final p = gps = await posicaoAtual();
        final r = verificarLocal(v, latitude: p.latitude, longitude: p.longitude, precisao: p.precisao);
        local = r.mensagem;
        if (!r.permitido) {
          distancia = r.distancia;
          if (!mounted) return;
          final seguir = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              icon: Icon(Icons.location_off_rounded, color: CoresRenova.aviso, size: 40),
              title: const Text('Fora do endereço'),
              content: Text('${r.mensagem}\n\nPode concluir assim mesmo: a distância fica registrada na vistoria e no painel.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Concluir assim mesmo')),
              ],
            ),
          );
          if (seguir != true) return;
        }
      } catch (_) {
        local = 'Localização indisponível no momento.';
      }
      await widget.servicos.banco.limparRegistrosVazios(v.id);
      await widget.servicos.banco.concluir(v.id, distancia: distancia);
      // A assinatura guarda a "impressão" do conteúdo da vistoria neste instante (o mesmo hash que sobe com os dados).
      String? hashAssinado;
      try {
        hashAssinado = hashSnapshot(await exportarVistoria(widget.servicos.banco, v.id));
      } catch (_) {
        hashAssinado = null;
      }
      await Assinatura.registrar(v.id,
          metodo: metodoAssinatura, latitude: gps?.latitude, longitude: gps?.longitude, hash: hashAssinado);
      // O envio final espera a Revisão padrão da Nova (ou a liberação sem revisão).
      RevisaoPadrao.aoConcluir(v.id, novaDisponivel: IaRemota.configurada);
      final fim = await widget.servicos.banco.vistoria(v.id);
      // Check-in de conclusão (mesmo GPS da trava de endereço), sem esperar a internet.
      unawaited(Rastreio.instancia.checkin(fim, 'fim', posicao: gps));
      if (!mounted) return;
      final tempo = Cronometro.formatar(Cronometro(inicio: fim.inicio!, fim: fim.fim).decorrido());
      _avisar('Vistoria ${fim.codigoRv == null ? '' : '${fim.codigoRv} '}concluída em $tempo. $local');
      // Finalizou: vai direto para o Envio, com a porcentagem (Tiago, 24/12/2026). Voltar leva ao começo.
      final servicos = widget.servicos;
      unawaited(Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
          builder: (ctx) => EnvioPage(
              banco: servicos.banco,
              aoAbrir: (id) => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(builder: (_) => VistoriaPage(servicos: servicos, vistoriaId: id)))))));
    } finally {
      if (mounted) _atualizar(() => _concluindo = false);
    }
  }

  /// Assinatura ao concluir. Sem assinatura cadastrada, abre o cadastro (uma vez). Depois pede "Assinar e concluir"
  /// e a confirmação do bloqueio do celular (digital, PIN…). Devolve como assinou ('bloqueio' ou 'toque') ou nulo
  /// se o vistoriador desistiu. Celular sem bloqueio de tela assina só com o toque (fica registrado assim).
  Future<String?> _assinarParaConcluir() async {
    if (!await Assinatura.tenho()) {
      if (!mounted) return null;
      final salvou = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AssinaturaPage()));
      if (salvou != true || !mounted) return null;
    }
    if (!mounted) return null;
    final assinar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.draw_rounded, color: CoresRenova.azul, size: 40),
        title: const Text('Assinar e concluir'),
        content: const Text('Ao assinar, você declara que vistoriou este imóvel e que as fotos e as descrições são '
            'suas. A sua assinatura entra na vistoria, com a data e a hora.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Assinar e concluir')),
        ],
      ),
    );
    if (assinar != true) return null;
    final r = await Assinatura.confirmarBloqueio();
    if (r == 'ok') return 'bloqueio';
    if (r == 'cancelado') {
      if (mounted) _avisar('Assinatura não confirmada. A vistoria não foi concluída.');
      return null;
    }
    // Celular sem bloqueio de tela (ou a tela do sistema não abriu): assina com o toque já dado.
    return 'toque';
  }

  /// Os três medidores como "não possui" (entrada e saída): verdadeiro = o
  /// vistoriador confirmou que o imóvel não tem medidores; falso = voltar.
  Future<bool> _confirmarSemMedidores() async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.speed_rounded, color: CoresRenova.aviso, size: 40),
          title: const Text('Nenhum medidor no imóvel?'),
          content: const Text('Energia, água e gás estão marcados como "Não possui", cada um com a foto do local. '
              'É raro um imóvel sem nenhum medidor, e a vistoria vai sair dizendo que ele não tem.\n\n'
              'Se algum existe (mesmo trancado ou sem acesso), volte e preencha: fotos, nº e leitura, ou "Sem acesso".'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar e preencher')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmo: o imóvel não tem medidores')),
          ],
        ),
      ) ??
      false;

  /// Defeitos que impedem concluir (sem "concluir mesmo assim"): só dá para voltar e resolver.
  Future<void> _mostrarTravas(List<String> travas) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.block_rounded, color: CoresRenova.pendente, size: 40),
          title: Text(travas.length == 1 ? 'Falta resolver 1 item' : 'Falta resolver ${travas.length} itens'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('A vistoria fica salva, mas não conclui assim. Complete cada item: na entrada, '
                  'material, cor e estado; na saída, marque se mudou e escreva o que mudou. Se o item não existe no imóvel, remova o item.'),
              const SizedBox(height: 8),
              for (final t in travas.take(15)) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $t')),
              if (travas.length > 15)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text('… e mais ${travas.length - 15}')),
            ]),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Voltar e resolver'))],
        ),
      );

  /// Revistoria: itens aprovados sem foto. Devolve o item tocado (para abrir e
  /// fotografar), true para concluir mesmo assim, ou falso/nulo para voltar.
  Future<Object?> _avisarAprovadosSemFoto(List<(Ambiente, Item)> lista) => showDialog<Object>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.no_photography_rounded, color: CoresRenova.aviso, size: 40),
          title: Text(lista.length == 1 ? 'Item aprovado sem foto' : '${lista.length} itens aprovados sem foto'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('A revistoria mostra a foto do reparo feito. '
                  'Toque num item para fotografar agora:'),
              const SizedBox(height: 10),
              for (final par in lista)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.pop(ctx, par),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.error_outline_rounded, size: 18, color: CoresRenova.aviso),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text('${par.$1.titulo} › ${par.$2.nome}',
                              style: const TextStyle(fontWeight: FontWeight.w600))),
                      Icon(Icons.chevron_right_rounded, size: 20, color: CoresRenova.apagado),
                    ]),
                  ),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, lista.first), child: const Text('Voltar e fotografar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Concluir mesmo assim')),
          ],
        ),
      );

  /// Verdadeiro = seguir. Tudo é aviso: o vistoriador decide.
  Future<bool> _mostrarPendencias(List<Pendencia> lista) async {
    final r = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(top: false, child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, rolagem) => Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text('Confira antes de concluir (${lista.length})',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text('Nada aqui impede de concluir. Toque num ponto para ajustar agora, '
                'ou conclua assim — fica anotado para a revisão.',
                style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
          ),
          Expanded(
            child: ListView(controller: rolagem, children: [
              for (final p in lista)
                ListTile(
                  dense: true,
                  leading: Icon(p.importante ? Icons.error_outline_rounded : Icons.info_outline_rounded,
                      color: p.importante ? CoresRenova.pendente : CoresRenova.aviso),
                  title: Text(p.descricao),
                  trailing: p.item == null ? null : const Icon(Icons.chevron_right_rounded),
                  onTap: p.item == null ? null : () => Navigator.pop(ctx, p),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar e ajustar')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Concluir assim mesmo')),
              ),
            ]),
          ),
        ]),
      )),
    );
    if (r is Pendencia && r.item != null) {
      _abrirItem(r.ambiente, r.item!);
      return false;
    }
    return r == true;
  }

  Future<void> _abrirMapa(Vistoria v) async {
    final ok = await abrirMapa(lat: v.temLocal ? v.latitude : null, lng: v.temLocal ? v.longitude : null, endereco: v.endereco);
    if (!ok) _avisar('Não foi possível abrir o mapa.');
  }

  /// Revisão do copiloto: compara entrada × saída item a item (os que têm foto
  /// de saída) e devolve o que pode ter faltado descrever. Nunca trava.
  /// Na entrada, confere texto × fotos de cada item descrito (o que ficou sem
  /// descrever, divergências e possíveis erros de ditado).
  Future<List<Pendencia>> _revisaoCopiloto() async {
    // Texto que a Nova escreveu em lote e ninguém conferiu ainda: lembra, sem travar.
    final naoConferidos = [
      for (final a in _ambientesParaConferir)
        for (final i in _itens[a.id] ?? const <Item>[])
          if (i.temTexto && textoEscritoPelaNova(i.id) == i.descricao.trim())
            Pendencia(a, i, Falta.livre, '${a.titulo} › ${i.nome}: texto escrito pela Nova, ainda não conferido'),
    ];
    return [...naoConferidos, ...await _revisaoCopilotoNova()];
  }

  Future<List<Pendencia>> _revisaoCopilotoNova() async {
    final alvos = [
      for (final a in _ambientesParaConferir)
        for (final i in _itens[a.id] ?? const <Item>[])
          if ((_marcacoes[i.id] ?? const []).isNotEmpty && (_saida || i.temTexto)) (a, i),
    ];
    if (alvos.isEmpty) return [];
    final rodar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.auto_awesome_rounded, color: CoresRenova.laranja, size: 36),
        title: const Text('Revisão da Nova'),
        content: Text('${_saida ? 'A Nova compara as fotos da entrada com as da saída' : 'A Nova confere o texto com as fotos'} '
            'em ${alvos.length} itens e aponta o que pode ter ficado sem descrever. '
            'Leva cerca de ${(alvos.length * 8 / 60).ceil()} min com internet.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Pular')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Revisar')),
        ],
      ),
    );
    if (rodar != true || !mounted) return [];
    final progresso = ValueNotifier(0);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: ValueListenableBuilder(
          valueListenable: progresso,
          builder: (_, n, _) => Row(children: [
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: 16),
            Expanded(child: Text('Revisando item $n de ${alvos.length}…')),
          ]),
        ),
      ),
    ));
    final achados = <Pendencia>[];
    final falhas = <(Ambiente, Item)>[];
    for (final (a, i) in alvos) {
      progresso.value++;
      try {
        if (!_saida) {
          achados.addAll(await _revisarItemEntrada(a, i));
          continue;
        }
        achados.addAll(await _revisarItemSaida(a, i));
      } catch (e, pilha) {
        // Sem internet ou erro num item: segue para o próximo, mas conta a falha
        // (antes ela sumia e a tela dizia "nada encontrado" sem ter revisado).
        falhas.add((a, i));
        RelatorioErros.instancia.registrar(e, pilha, origem: 'nova');
      }
    }
    if (mounted) Navigator.of(context, rootNavigator: true).pop();
    progresso.dispose();
    if (falhas.isNotEmpty) {
      final (a, i) = falhas.first;
      final nomes = [for (final (a, i) in falhas.take(3)) '${a.titulo} › ${i.nome}'].join('; ');
      final resto = falhas.length > 3 ? ' e mais ${falhas.length - 3}' : '';
      achados.insert(
          0,
          Pendencia(a, i, Falta.livre,
              'A Nova não conseguiu revisar ${falhas.length} de ${alvos.length} itens (sem internet ou falha no servidor): '
              '$nomes$resto. Tente de novo com internet ou conclua assim mesmo.'));
    }
    return achados;
  }

  /// Saída: compara entrada × saída com as regras de custo (copiloto_regras.dart):
  /// item igual ao já comparado (mesmo hash) → reaproveita sem chamar a IA; "sem
  /// alteração" com o mesmo texto → não chama (o painel confere as fotos no nível 2,
  /// barato); senão 2 + 2 fotos a ~768 px (crítico: 4 + 4 a 1024 px) e o hash vai como
  /// chave para o cache do servidor. O painel reaproveita esta comparação.
  Future<List<Pendencia>> _revisarItemSaida(Ambiente a, Item i) async {
    final banco = widget.servicos.banco;
    final decisao = decidirCopiloto(
      nomeItem: i.nome,
      situacao: i.situacao,
      textoEntrada: i.entradaTexto,
      textoSaida: i.descricao,
      reparo: i.reparo,
      classificacao: i.classificacao,
    );
    final comFotos = !decisao.semAlteracao;
    final todasSaida = (await banco.fotosDoItem(i.id)).where((f) => !f.ehVideo).toList();
    final todasEntrada = (await banco.fotosDaEntrada(i)).where((f) => !f.ehVideo).toList();
    final fotosIa = comFotos ? selecionarFotosComparar(todasSaida, critico: decisao.critico) : const <FotoSalva>[];
    final entradaIa = comFotos ? selecionarFotosComparar(todasEntrada, critico: decisao.critico) : const <FotoSalva>[];
    final hash = hashRevisaoItem(
      textoEntrada: i.entradaTexto,
      textoSaida: i.descricao,
      situacao: i.situacao,
      reparo: i.reparo,
      classificacao: i.classificacao,
      fotosSaida: [for (final f in fotosIa) f.id],
      fotosEntrada: [for (final f in entradaIa) f.id],
      comFotos: comFotos,
    );
    final anterior = await banco.copiloto(i.id);
    RespostaComparacao r;
    String reaproveitado;
    if (revisaoReaproveitavel(anterior, hash)) {
      // Nada mudou desde a última comparação: nem chama.
      r = RespostaComparacao(pendencias: pendenciasDoRegistro(anterior));
      reaproveitado = 'cache';
    } else if (!comFotos) {
      r = const RespostaComparacao();
      reaproveitado = 'sem_alteracao';
    } else {
      // Fotos da entrada podem estar só na nuvem (entrada feita em outro celular).
      final entrada = <String>[];
      for (final f in entradaIa) {
        final arq = await Sincronizacao.instancia.garantirArquivo(f);
        if (arq != null) entrada.add(arq.path);
      }
      r = await IaRemota.comparar(
        ambiente: a.titulo,
        item: i.nome,
        textoEntrada: i.entradaTexto,
        textoSaida: i.descricao,
        situacao: i.situacao,
        fotosEntrada: entrada,
        fotosSaida: [for (final f in fotosIa) f.caminho],
        legendasSaida: [for (final f in fotosIa) f.marcacao ?? ''],
        lado: ladoFotoComparar(decisao.critico),
        maxFotos: maxFotosComparar(decisao.critico),
        chave: hash,
      );
      reaproveitado = r.reaproveitado ? 'cache' : '';
    }
    if (reaproveitado != 'cache' || !revisaoReaproveitavel(anterior, hash)) {
      await banco.salvarCopiloto(i.id, {
        ...?anterior,
        'revisao_final': registroCopiloto(
          resposta: r,
          resultado: 'revisao_final',
          textoSaida: i.descricao,
          situacao: i.situacao,
          fotosSaida: [for (final f in todasSaida) f.id],
          fotosEntrada: [for (final f in todasEntrada) f.id],
          fotosIa: [for (final f in fotosIa) f.id],
          reaproveitado: reaproveitado,
          hash: hash,
        ),
      });
    }
    return [
      for (final p in r.pendencias)
        if (p.certeza != 'baixa' && !i.descricao.toLowerCase().contains(p.descricao.toLowerCase()))
          Pendencia(a, i, Falta.livre, '${a.titulo} › ${i.nome}: ${p.descricao} (Nova · ${p.rotuloClassificacao})'),
    ];
  }

  /// Entrada: confere o texto com 3 fotos (~768 px). Item já conferido com o mesmo
  /// texto e as mesmas fotos (hash) não é pago de novo.
  Future<List<Pendencia>> _revisarItemEntrada(Ambiente a, Item i) async {
    IaRemota.agendaAtual = _vistoria!.agendaId ?? '';
    IaRemota.garantiaAtual = _vistoria!.garantia;
    final r = await conferirItemComFotos(widget.servicos, i, ambiente: a.titulo, tipoVistoria: _vistoria!.tipo.name);
    final avisos = r.avisos;
    final propostas = r.propostas;
    return [
      for (final aviso in avisos) Pendencia(a, i, Falta.livre, '${a.titulo} › ${i.nome}: $aviso (Nova)'),
      for (final (de, para) in propostas) Pendencia(a, i, Falta.livre, '${a.titulo} › ${i.nome}: "$de" → "$para"? (Nova)'),
    ];
  }

  /// "Revisão geral": o vistoriador vê a vistoria inteira antes de enviar. Tocar num item
  /// abre o item; ao voltar, a tela reabre já atualizada.
  Future<void> _revisaoGeral() async {
    final v = _vistoria;
    if (v == null) return;
    while (mounted) {
      await _carregar();
      if (!mounted) return;
      final alvo = await Navigator.push<(Ambiente, Item)>(
        context,
        MaterialPageRoute(
          builder: (_) => RevisaoGeralPage(
            vistoria: v,
            ambientes: _ambientes,
            itens: _itens,
            marcacoes: _marcacoes,
            pendencias: _saida ? pendenciasSaida(_ambientesParaConferir, _itensConferir, _marcacoes) : pendencias(_ambientesParaConferir, _itensConferir, _marcacoes),
            saida: _saida,
          ),
        ),
      );
      if (alvo == null || !mounted) break;
      await _abrirItem(alvo.$1, alvo.$2);
    }
    if (mounted) _atualizar(() {});
  }

  /// "Revisão padrão": a Nova faz tudo sozinha, sem perguntar nada: corrige a
  /// escrita de todos os itens e revisa cada um (entrada: texto × fotos; saída:
  /// entrada × saída). Terminando sem falhas, libera o envio final. Se algum
  /// item não puder ser revisado (sem internet), não libera: tenta de novo ou
  /// o vistoriador libera sem revisão.
  Future<void> _revisaoPadrao() async {
    const paraleloRevisao = 5;
    final v = _vistoria;
    if (v == null || _revisandoPadrao) return;
    if (!IaRemota.configurada || !Sessao.logado) {
      await _liberarSemRevisao(v, 'A Nova não está disponível agora (sem login ou sem internet).');
      return;
    }
    final banco = widget.servicos.banco;
    final todos = <(Ambiente, Item)>[
      for (final a in _ambientesParaConferir)
        for (final i in _itens[a.id] ?? const <Item>[]) (a, i),
    ];
    _atualizar(() => _revisandoPadrao = true);
    final progresso = ValueNotifier('Preparando…');
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          icon: const Icon(Icons.auto_awesome_rounded, color: CoresRenova.laranja, size: 36),
          title: const Text('Revisão padrão'),
          content: ValueListenableBuilder(
            valueListenable: progresso,
            builder: (_, texto, _) => Row(children: [
              const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
              const SizedBox(width: 16),
              Expanded(child: Text(texto)),
            ]),
          ),
        ),
      ),
    ));
    final achadosPorItem = <int, List<Pendencia>>{};
    final falhas = <(Ambiente, Item)>[];
    var proximo = 0;
    var feitos = 0;
    // Vários itens ao mesmo tempo (cada um é independente): a revisão fica várias vezes mais rápida.
    Future<void> trabalhar() async {
      while (true) {
        final k = proximo++;
        if (k >= todos.length) return;
        final (a, original) = todos[k];
        var item = original;
        final temFoto = (_marcacoes[item.id] ?? const []).isNotEmpty;
        try {
          // 1) Corrige a escrita (só escrita; fato fica para o vistoriador).
          if (item.descricao.trim().length >= 12) {
            IaRemota.agendaAtual = v.agendaId ?? '';
            IaRemota.garantiaAtual = v.garantia;
            await corrigirEmSegundoPlano(widget.servicos, item, ambiente: a.titulo, tipoVistoria: v.tipo.name);
            item = (await banco.itens(a.id)).where((x) => x.id == item.id).firstOrNull ?? item;
          }
          // 2) Revisão completa do item (mesma da conclusão).
          if (temFoto && (_saida || item.temTexto)) {
            achadosPorItem[k] = _saida ? await _revisarItemSaida(a, item) : await _revisarItemEntrada(a, item);
          }
        } catch (e, pilha) {
          falhas.add((a, item));
          RelatorioErros.instancia.registrar(e, pilha, origem: 'nova');
        }
        feitos++;
        progresso.value = 'A Nova revisou $feitos de ${todos.length} itens…';
      }
    }

    try {
      progresso.value = 'A Nova está revisando $paraleloRevisao itens por vez…';
      await Future.wait([for (var w = 0; w < paraleloRevisao && w < todos.length; w++) trabalhar()]);
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      progresso.dispose();
    }
    final achados = <Pendencia>[for (final k in (achadosPorItem.keys.toList()..sort())) ...achadosPorItem[k]!];
    if (!mounted) return;
    await _carregar();
    _atualizar(() => _revisandoPadrao = false);
    if (!mounted) return;
    if (falhas.isNotEmpty) {
      final nomes = [for (final (a, i) in falhas.take(3)) '${a.titulo} › ${i.nome}'].join('; ');
      await _liberarSemRevisao(v,
          'A Nova não conseguiu revisar ${falhas.length} de ${todos.length} itens (sem internet ou falha no servidor): $nomes.');
      return;
    }
    RevisaoPadrao.liberar(v.id);
    unawaited(Sincronizacao.instancia.tentarAgora());
    if (achados.isEmpty) {
      _avisar('Revisão padrão concluída: nada a ajustar. Envio liberado.');
      return;
    }
    final abrir = await showModalBottomSheet<Pendencia>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(top: false, child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, rolagem) => Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text('Revisão padrão concluída · envio liberado',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text('A Nova apontou ${achados.length} ${achados.length == 1 ? 'ponto' : 'pontos'}. '
                'Nada trava: toque num ponto para ajustar agora, ou deixe como está — fica anotado para a revisão.',
                style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
          ),
          Expanded(
            child: ListView(controller: rolagem, children: [
              for (final p in achados)
                ListTile(
                  dense: true,
                  leading: Icon(Icons.info_outline_rounded, color: CoresRenova.aviso),
                  title: Text(p.descricao),
                  trailing: p.item == null ? null : const Icon(Icons.chevron_right_rounded),
                  onTap: p.item == null ? null : () => Navigator.pop(ctx, p),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi')),
            ),
          ),
        ]),
      )),
    );
    if (abrir != null && abrir.item != null) _abrirItem(abrir.ambiente, abrir.item!);
  }

  /// A Nova não pôde revisar tudo: o vistoriador escolhe tentar de novo ou
  /// liberar o envio assim mesmo (nunca fica preso).
  Future<void> _liberarSemRevisao(Vistoria v, String motivo) async {
    final liberar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.cloud_off_rounded, color: CoresRenova.aviso, size: 40),
        title: const Text('Revisão padrão incompleta'),
        content: Text('$motivo\n\nTente de novo com internet, ou libere o envio sem a revisão.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Liberar sem revisão')),
        ],
      ),
    );
    if (liberar != true || !mounted) return;
    RevisaoPadrao.liberar(v.id);
    unawaited(Sincronizacao.instancia.tentarAgora());
    _atualizar(() {});
    _avisar('Envio liberado sem a revisão da Nova.');
  }
}
