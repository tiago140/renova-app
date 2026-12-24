part of 'vistoria_page.dart';

// Aba Geral da vistoria: descritivo, medidores, reparos e finalizar.

/// Tipo de imóvel, metragem e faxinado (vão no cabeçalho do laudo).
class _Descritivo extends StatefulWidget {
  final Vistoria vistoria;
  final void Function(String tipo, double? metragem, bool? faxinado) aoMudar;

  const _Descritivo({super.key, required this.vistoria, required this.aoMudar});

  @override
  State<_Descritivo> createState() => _DescritivoState();
}

class _DescritivoState extends State<_Descritivo> {
  static const _tipos = ['Casa', 'Apartamento', 'Sobrado', 'Casa em condomínio', 'Sala comercial', 'Galpão', 'Terreno'];
  late final _metragem = TextEditingController(
      text: widget.vistoria.metragem == null ? '' : widget.vistoria.metragem!.toStringAsFixed(2).replaceAll('.', ','));

  @override
  void dispose() {
    _metragem.dispose();
    super.dispose();
  }

  double? get _m2 => double.tryParse(_metragem.text.replaceAll('.', '').replaceAll(',', '.'));

  void _salvar({String? tipo, bool? faxinado, bool limparFaxinado = false}) => widget.aoMudar(
        tipo ?? widget.vistoria.tipoImovel,
        _m2,
        limparFaxinado ? null : (faxinado ?? widget.vistoria.faxinado),
      );

  @override
  Widget build(BuildContext context) {
    final v = widget.vistoria;
    // Vai dentro do cartão "Dados do imóvel". Tudo quebra a linha: com letra grande nada sai da tela.
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Rotulo('Tipo'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in _tipos)
          ChoiceChip(
            label: Text(t),
            selected: v.tipoImovel == t,
            showCheckmark: false,
            onSelected: (_) => _salvar(tipo: v.tipoImovel == t ? '' : t),
          ),
      ]),
      const SizedBox(height: 14),
      const Rotulo('Imóvel entregue limpo?'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (valor, rotulo) in [(true, 'Sim, faxinado'), (false, 'Não, precisa de faxina')])
          ChoiceChip(
            label: Text(rotulo),
            selected: v.faxinado == valor,
            showCheckmark: false,
            selectedColor: valor ? null : CoresRenova.pendente,
            onSelected: (_) => v.faxinado == valor ? _salvar(limparFaxinado: true) : _salvar(faxinado: valor),
          ),
      ]),
      const SizedBox(height: 14),
      TextField(
        controller: _metragem,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Metragem', suffixText: 'm²'),
        onEditingComplete: _salvar,
        onTapOutside: (_) => _salvar(),
      ),
      const SizedBox(height: 10),
    ]);
  }
}

class _MedidorCard extends StatefulWidget {
  final Medidor medidor;
  final int fotos;
  final ValueChanged<Medidor> aoMudar;
  final VoidCallback aoFotografar;

  /// Saída: o medidor como estava na entrada (para comparar a leitura).
  final MedidorEntrada? entrada;

  /// Mostra o que falta em todos os campos (tentou concluir ou veio de uma pendência).
  final bool mostrarErros;

  /// O botão de fotografar está no rodapé da tela (uma ação principal por tela): o cartão não repete.
  final bool botaoNoRodape;

  /// Miniaturas das fotos deste medidor.
  final Widget? tira;

  const _MedidorCard(
      {super.key,
      required this.medidor,
      required this.fotos,
      required this.aoMudar,
      required this.aoFotografar,
      this.entrada,
      this.mostrarErros = false,
      this.botaoNoRodape = false,
      this.tira});

  @override
  State<_MedidorCard> createState() => _MedidorCardState();
}

class _MedidorCardState extends State<_MedidorCard> {
  /// Motivos comuns do "Sem acesso" (um toque); dá para escrever outro.
  static const _motivos = ['Caixa ou porta trancada', 'Visor ilegível ou apagado', 'Fora do imóvel, sem acesso'];

  late final _numero = TextEditingController(text: widget.medidor.numero);
  late final _leitura = TextEditingController(text: widget.medidor.leitura);
  late final _motivo = TextEditingController(text: widget.medidor.motivoSemAcesso);

  /// O vistoriador já mexeu no campo (só então aparece o "Obrigatório").
  bool _tocouNumero = false, _tocouLeitura = false, _tocouMotivo = false;

  @override
  void didUpdateWidget(_MedidorCard antigo) {
    super.didUpdateWidget(antigo);
    // Preenchido pela Nova (leitura pela foto): entra no campo só se ele estava vazio.
    if (_numero.text.trim().isEmpty && widget.medidor.numero.isNotEmpty) _numero.text = widget.medidor.numero;
    if (_leitura.text.trim().isEmpty && widget.medidor.leitura.isNotEmpty) _leitura.text = widget.medidor.leitura;
  }

  @override
  void dispose() {
    _numero.dispose();
    _leitura.dispose();
    _motivo.dispose();
    super.dispose();
  }

  Medidor _com({bool? ligado, bool limparLigado = false, bool? naoPossui, bool? semAcesso}) => Medidor(
        vistoriaId: widget.medidor.vistoriaId,
        tipo: widget.medidor.tipo,
        ligado: limparLigado ? null : (ligado ?? widget.medidor.ligado),
        numero: _numero.text.trim(),
        leitura: _leitura.text.trim(),
        naoPossui: naoPossui ?? widget.medidor.naoPossui,
        semAcesso: semAcesso ?? widget.medidor.semAcesso,
        motivoSemAcesso: _motivo.text.trim(),
      );

  /// Salva o que foi digitado; o campo vazio passa a mostrar "Obrigatório".
  void _salvarCampo({bool numero = false, bool leitura = false, bool motivo = false}) {
    setState(() {
      _tocouNumero |= numero;
      _tocouLeitura |= leitura;
      _tocouMotivo |= motivo;
    });
    widget.aoMudar(_com());
  }

  /// "Entrada: 1.234 · Saída: 1.398 · consumo 164".
  Widget _comparacaoEntrada(MedidorEntrada e, Medidor m) {
    final c = consumo(e.leitura, m.leitura);
    final partes = [
      e.naoPossui
          ? 'Entrada: não possui'
          : e.semAcesso
              ? 'Entrada: sem acesso'
              : 'Entrada: ${e.leitura.isEmpty ? 'sem leitura' : e.leitura}',
      if (m.leitura.isNotEmpty) 'Saída: ${m.leitura}',
      if (c != null) 'consumo ${c == c.roundToDouble() ? c.toInt() : c.toStringAsFixed(1)}',
    ];
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: CoresRenova.azulSuave, borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Icon(Icons.compare_arrows_rounded, size: 16, color: CoresRenova.azul),
        const SizedBox(width: 6),
        Expanded(
          child: Text(partes.join(' · '),
              style: TextStyle(fontSize: 12.5, color: CoresRenova.azul, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.medidor;
    final icone = switch (m.tipo) {
      TipoMedidor.energia => Icons.bolt_rounded,
      TipoMedidor.agua => Icons.water_drop_rounded,
      TipoMedidor.gas => Icons.local_fire_department_rounded,
    };
    final fotosOk = widget.fotos >= (m.naoPossui ? fotosMinimasNaoPossui : fotosMinimasMedidor);
    final resumo = resumoFaltaMedidor(m, widget.fotos);
    final pronto = resumo == null;
    // Nº e leitura: obrigatórios, salvo "Sem acesso" (aí vale o motivo).
    final obrigatorio = !m.semAcesso;
    final erroNumero = obrigatorio && (_tocouNumero || widget.mostrarErros) ? erroNumeroMedidor(_numero.text) : null;
    final erroLeitura = obrigatorio && (_tocouLeitura || widget.mostrarErros) ? erroLeituraMedidor(_leitura.text) : null;
    final faltaMotivo = m.semAcesso && _motivo.text.trim().isEmpty;
    final numeroEntrada = widget.entrada?.numero ?? '';
    return Cartao(
      cor: pronto ? CoresRenova.painel : Color.alphaBlend(CoresRenova.laranja.withValues(alpha: 0.07), CoresRenova.painel),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icone, color: CoresRenova.laranja, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(rotuloMedidor(m.tipo), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          // O estado de cada um já está nos três botões; aqui só o que trava.
          if (!fotosOk) Selo('FALTA A FOTO', cor: CoresRenova.pendente, icone: Icons.photo_camera_rounded),
        ]),
        if (widget.entrada case final e?) _comparacaoEntrada(e, m),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final (valor, rotulo) in [(true, 'Ligado'), (false, 'Desligado')])
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(rotulo),
              selected: !m.naoPossui && m.ligado == valor,
              showCheckmark: false,
              onSelected: m.naoPossui
                  ? null
                  : (_) => widget.aoMudar(m.ligado == valor ? _com(limparLigado: true) : _com(ligado: valor)),
            ),
          ChoiceChip(
            visualDensity: VisualDensity.compact,
            label: const Text('Não possui'),
            selected: m.naoPossui,
            showCheckmark: false,
            // "Não possui" dispensa tudo: o "Sem acesso" não faz sentido junto.
            onSelected: (_) => widget.aoMudar(_com(naoPossui: !m.naoPossui, limparLigado: true, semAcesso: false)),
          ),
          if (!m.naoPossui)
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: const Text('Sem acesso'),
              selected: m.semAcesso,
              showCheckmark: false,
              onSelected: (v) {
                if (v) setState(() => _tocouMotivo = false);
                widget.aoMudar(_com(semAcesso: v));
              },
            ),
        ]),
        // "Não possui" pede a prova: 1 foto do local onde o medidor deveria estar (Tiago, 30/11/2026).
        if (m.naoPossui) ...[
          const SizedBox(height: 4),
          Text('Foto do local onde não há medidor (quadro, cavalete ou área do gás).',
              style: TextStyle(color: CoresRenova.apagado, fontSize: 12)),
        ],
        if (!m.naoPossui) ...[
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _numero,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: obrigatorio ? 'Nº do medidor *' : 'Nº do medidor',
                  hintText: numeroEntrada.isNotEmpty ? 'Entrada: $numeroEntrada' : (obrigatorio ? 'Obrigatório' : 'Se der para ver'),
                  errorText: erroNumero,
                  errorMaxLines: 2,
                ),
                onChanged: (_) => setState(() {}),
                onEditingComplete: () => _salvarCampo(numero: true),
                onTapOutside: (_) => _salvarCampo(numero: true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _leitura,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: obrigatorio ? 'Leitura *' : 'Leitura',
                  hintText: obrigatorio ? 'Obrigatória' : 'Se der para ver',
                  errorText: erroLeitura,
                  errorMaxLines: 2,
                ),
                onChanged: (_) => setState(() {}),
                onEditingComplete: () => _salvarCampo(leitura: true),
                onTapOutside: (_) => _salvarCampo(leitura: true),
              ),
            ),
          ]),
          if (m.semAcesso) ...[
            const SizedBox(height: 8),
            const Rotulo('Motivo (obrigatório)'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final mot in _motivos)
                ChoiceChip(
                  label: Text(mot),
                  selected: _motivo.text.trim() == mot,
                  showCheckmark: false,
                  onSelected: (_) {
                    _motivo.text = mot;
                    _salvarCampo(motivo: true);
                  },
                ),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _motivo,
              decoration: InputDecoration(
                hintText: 'Ou escreva o motivo',
                errorText: faltaMotivo && (_tocouMotivo || widget.mostrarErros) ? 'Escreva o motivo do "Sem acesso"' : null,
              ),
              onChanged: (_) => setState(() {}),
              onEditingComplete: () => _salvarCampo(motivo: true),
              onTapOutside: (_) => _salvarCampo(motivo: true),
            ),
          ],
        ],
        if (widget.tira case final t? when widget.fotos > 0) ...[const SizedBox(height: 10), t],
        if (!fotosOk && !widget.botaoNoRodape) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: widget.aoFotografar,
              icon: const Icon(Icons.photo_camera_rounded),
              label: Text(m.naoPossui ? 'Fotografar o local' : 'Fotografar (faltam ${fotosMinimasMedidor - widget.fotos})'),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Miniaturas de um medidor; tocar abre as fotos (ver, marcar, tirar mais).
class _TiraDoMedidor extends StatefulWidget {
  final Servicos servicos;
  final String itemId;
  final int fotos;
  final VoidCallback aoTocar;

  const _TiraDoMedidor({super.key, required this.servicos, required this.itemId, required this.fotos, required this.aoTocar});

  @override
  State<_TiraDoMedidor> createState() => _TiraDoMedidorState();
}

class _TiraDoMedidorState extends State<_TiraDoMedidor> {
  List<FotoSalva> _fotos = const [];

  @override
  void initState() {
    super.initState();
    _ler();
  }

  @override
  void didUpdateWidget(_TiraDoMedidor antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.fotos != widget.fotos) _ler();
  }

  Future<void> _ler() async {
    final l = await widget.servicos.banco.fotosDoItem(widget.itemId);
    if (mounted) setState(() => _fotos = l);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final f in _fotos)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GestureDetector(
                onTap: widget.aoTocar,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ImagemFoto(f, miniatura: true, width: 56, height: 56),
                ),
              ),
            ),
          Semantics(
            button: true,
            label: 'Ver ou tirar mais fotos',
            child: InkWell(
              onTap: widget.aoTocar,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 56,
                decoration: BoxDecoration(color: CoresRenova.azulSuave, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.add_a_photo_rounded, size: 20, color: CoresRenova.azul),
              ),
            ),
          ),
        ]),
      );
}

extension _VistoriaGeral on _VistoriaPageState {
  /// Garantia da locação: vem da agenda; sem agenda (ou para corrigir), o vistoriador escolhe.
  Future<void> _escolherGarantia(Vistoria v) async {
    final g = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Seguro fiança, Título, Credaluga e Garantidora pedem pintura nova em Teto, Paredes, Portas e Janelas.'),
          ),
          for (final (c, n) in opcoesDeGarantia)
            ListTile(
              title: Text(n),
              trailing: c == v.garantia ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(ctx, c),
            ),
        ]),
      ),
    );
    if (g == null || g == v.garantia) return;
    await widget.servicos.banco.salvarGarantia(v.id, g);
    await _carregar();
  }

  Future<void> _fotografarMedidor(Vistoria v, Medidor m) async {
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => FotosItemPage(
        servicos: widget.servicos,
        alvo: AlvoFotos(
          vistoriaId: v.id,
          ambienteNome: 'Medidores',
          itemId: m.itemId,
          itemNome: 'Medidor de ${rotuloMedidor(m.tipo).toLowerCase()}',
        ),
      ),
    ));
    await _carregar();
    // A Nova lê o nº e a leitura na foto e preenche o que está vazio (o vistoriador confere).
    if (mounted) unawaited(_lerMedidorPelaFoto(m.tipo));
  }

  /// Na tela Imóvel com medidor faltando, o botão laranja do rodapé fotografa o medidor aberto.
  Medidor? get _fotografarNoRodape => _abaGeral && _medidoresEmBotoes && _faltasMedidores.isNotEmpty
      ? _medidores.where((m) => m.tipo == _medidorAberto).firstOrNull
      : null;

  Widget _geral(Vistoria v) {
    final tempo = v.inicio == null ? '—' : Cronometro.formatar(Cronometro(inicio: v.inicio!, fim: v.fim).decorrido());
    Widget linha(IconData icone, String rotulo, String valor) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(icone, size: 18, color: CoresRenova.azul),
            const SizedBox(width: 10),
            SizedBox(width: 112, child: Text(rotulo, style: TextStyle(color: CoresRenova.apagado, fontSize: 13))),
            Expanded(child: Text(valor, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
        );
    return ListView(
      controller: _rolagemGeral,
      padding: EdgeInsets.fromLTRB(16, 4, 16, 120 + MediaQuery.viewPaddingOf(context).bottom),
      children: [
        if (_emAjuste) ...[
          Selo('Em ajuste: dados gerais e medidores ficam como foram enviados.',
              cor: CoresRenova.pendente, icone: Icons.lock_outline_rounded, quebra: true),
          const SizedBox(height: 12),
        ],
        // Junto dos medidores, logo no começo (Tiago, 19/12/2026): o medidor fica do lado de fora e pode ser fotografado antes de descobrir que não entra.
        if (_podeFrustrar(v)) ...[
          _cartaoFrustrada(v),
          const SizedBox(height: 12),
        ],
        _quadroMedidores(),
        const SizedBox(height: 10),
        for (final m in _medidores)
          if (!_medidoresEmBotoes || m.tipo == _medidorAberto)
          Padding(
            // Chave para uma pendência do medidor rolar a tela até ele.
            key: _chavesMedidor[m.tipo],
            padding: const EdgeInsets.only(bottom: 10),
            child: AbsorbPointer(absorbing: _emAjuste, child: Opacity(opacity: _emAjuste ? 0.55 : 1, child: _MedidorCard(
              key: ValueKey(m.tipo),
              medidor: m,
              entrada: _resumo?.medidor(m.tipo),
              fotos: _marcacoes[m.itemId]?.length ?? 0,
              mostrarErros: _destacarMedidores,
              aoMudar: (novo) async {
                // acabou de marcar "Desligado": alerta na hora (popup + aviso à equipe e à imobiliária)
                final desligou = novo.ligado == false && !novo.naoPossui && m.ligado != false;
                await widget.servicos.banco.salvarMedidor(novo);
                _carregar();
                if (desligou) await _alertarDesligado(v, novo);
              },
              botaoNoRodape: _fotografarNoRodape != null,
              tira: _TiraDoMedidor(
                  key: ValueKey('tira ${m.itemId}'),
                  servicos: widget.servicos,
                  itemId: m.itemId,
                  fotos: _marcacoes[m.itemId]?.length ?? 0,
                  aoTocar: () => _fotografarMedidor(v, m)),
              aoFotografar: () => _fotografarMedidor(v, m),
            ))),
          ),
        const SizedBox(height: 2),
        // O que quase não se mexe fica fechado numa linha (igual ao iPhone).
        KeyedSubtree(
          key: _chaveDados,
          child: Cartao(
            padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(
                button: true,
                expanded: _verDados,
                child: InkWell(
                  onTap: () => _atualizar(() => _verDados = !_verDados),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      Icon(v.tipoImovel.isEmpty ? Icons.home_work_outlined : Icons.check_circle_rounded,
                          color: v.tipoImovel.isEmpty ? CoresRenova.laranja : CoresRenova.ok),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Dados do imóvel', style: TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                              v.tipoImovel.isEmpty
                                  ? 'falta o tipo do imóvel'
                                  : [
                                      v.tipoImovel,
                                      if (v.metragem != null) formatarM2(v.metragem!),
                                      if (v.garantia.isNotEmpty) nomeDaGarantia(v.garantia),
                                    ].join(' · '),
                              style: TextStyle(
                                  fontSize: 12.5,
                                  color: v.tipoImovel.isEmpty ? CoresRenova.pendente : CoresRenova.apagado)),
                        ]),
                      ),
                      Icon(_verDados ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: CoresRenova.apagado),
                    ]),
                  ),
                ),
              ),
              if (_verDados) ...[
                // Em ajuste só os itens pedidos mudam: o resto fica só leitura.
                AbsorbPointer(absorbing: _emAjuste, child: Opacity(opacity: _emAjuste ? 0.55 : 1, child: _Descritivo(
                  key: ValueKey('desc-${v.id}'),
                  vistoria: v,
                  aoMudar: (tipo, metragem, faxinado) async {
                    await widget.servicos.banco.salvarDescritivo(v.id, tipoImovel: tipo, metragem: metragem, faxinado: faxinado);
                    _carregar();
                  },
                ))),
                if (v.codigoRv != null) linha(Icons.tag_rounded, 'Código', v.codigoRv!),
                // O tempo corre no topo da tela; aqui só o que não aparece lá.
                if (v.inicio == null)
                  linha(Icons.event_rounded, 'Agendamento', formatarDataHora(v.agendadaPara))
                else
                  linha(Icons.play_circle_outline_rounded, 'Início', '${formatarDataHora(v.inicio!)} · $tempo'),
                linha(Icons.person_outline_rounded, 'Vistoriador', v.vistoriador.isEmpty ? '—' : v.vistoriador),
                linha(Icons.apartment_rounded, 'Solicitante', v.solicitante.isEmpty ? '—' : v.solicitante),
                InkWell(
                  onTap: () => _escolherGarantia(v),
                  child: linha(
                    Icons.verified_user_outlined,
                    'Garantia',
                    v.garantia.isEmpty
                        ? 'não informada · tocar para escolher'
                        : '${nomeDaGarantia(v.garantia)}${garantiaPedePinturaNova(v.garantia) ? ' · pintura nova' : ''}',
                  ),
                ),
                if (v.excecaoLocal || v.temLocal)
                  linha(Icons.my_location_rounded, 'Localização',
                      v.excecaoLocal ? 'liberada pelo gestor' : 'raio de ${v.raioMetros} m'),
                const SizedBox(height: 8),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 16),
        const Rotulo('Registros'),
        _cartaoRegistro(v, TipoRegistro.observacao, Icons.edit_note_rounded, 'Observação do imóvel'),
        const SizedBox(height: 8),
        _cartaoRegistro(v, TipoRegistro.termo, Icons.assignment_ind_rounded, 'Termo de comparecimento'),
        const SizedBox(height: 16),
        _historico(v),
      ],
    );
  }

  /// Observação do imóvel e Termo de comparecimento: só registro, nunca pendência.
  Widget _cartaoRegistro(Vistoria v, TipoRegistro t, IconData icone, String titulo) {
    (Ambiente, Item)? achado;
    for (final a in _ambientes) {
      for (final i in _itens[a.id] ?? const <Item>[]) {
        if (registroDoItem(a.nome, i.nome, i.situacao) == t) achado = (a, i);
      }
    }
    final assinado = t == TipoRegistro.termo && achado == null ? _termo : null;
    final item = achado?.$2;
    final fotos = item == null ? 0 : (_marcacoes[item.id]?.length ?? 0);
    final tem = assinado != null || (item?.temTexto ?? false) || fotos > 0;
    final editar = v.status == StatusVistoria.emAndamento && !_emAjuste;
    return Cartao(
      aoTocar: !editar && !tem ? null : () => _abrirRegistro(v, t, achado),
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(children: [
        Icon(tem ? Icons.check_circle_rounded : icone, color: tem ? CoresRenova.ok : CoresRenova.azul),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(
                assinado?.resumo ??
                    ((item?.temTexto ?? false) ? item!.descricao : (fotos > 0 ? '$fotos ${fotos == 1 ? 'foto' : 'fotos'}' : 'opcional')),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
          ]),
        ),
        if (editar || tem) Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
      ]),
    );
  }

  /// Saída e revistoria, fora de equipe: o termo é assinado na tela. Nos outros casos (e quando o item já existe), abre
  /// o item de texto e foto.
  Future<void> _abrirRegistro(Vistoria v, TipoRegistro t, (Ambiente, Item)? achado) async {
    final editar = v.status == StatusVistoria.emAndamento && !_emAjuste;
    if (t == TipoRegistro.termo && achado == null && (_termo != null || (_saida && _equipe == null))) {
      await Navigator.push(context,
          MaterialPageRoute<bool>(builder: (_) => TermoPage(banco: widget.servicos.banco, vistoria: v, editavel: editar)));
      return _carregar();
    }
    if (achado == null) {
      final (a, i, novo) = await widget.servicos.banco.abrirRegistro(v.id, t);
      if (novo) unawaited(_aoCriarAmbienteEquipe(a.id));
      await _carregar();
      achado = (a, i);
    }
    if (mounted) await _abrirItem(achado.$1, achado.$2);
  }

  /// Quadro dos medidores no topo da aba Geral: um selo por medidor (fotos, nº
  /// e leitura, "Não possui" ou "Sem acesso") e, na etapa obrigatória, o que
  /// falta para abrir os ambientes. Tocar num selo leva ao medidor.
  /// Imóvel sem energia, água ou gás: popup chamativo e alerta disparado na mesma hora (Tiago, 02/12/2026).
  /// Medidor pela foto (03/12/2026): a Nova lê o nº e a leitura e preenche SÓ o que está vazio. Certeza baixa,
  /// sem internet ou sem a Nova: nada muda. O vistoriador vê o aviso e confere (pode apagar e digitar).
  Future<void> _lerMedidorPelaFoto(TipoMedidor tipo) async {
    final m = _medidores.where((x) => x.tipo == tipo).firstOrNull;
    if (m == null || m.naoPossui || m.semAcesso || !IaRemota.configurada) return;
    if (m.numero.isNotEmpty && m.leitura.isNotEmpty) return;
    final fotos = (await widget.servicos.banco.fotosDoItem(m.itemId)).where((f) => !f.ehVideo).toList();
    if (fotos.isEmpty) return;
    try {
      final r = await IaRemota.lerFoto(
          modo: 'medidor', tipoMedidor: rotuloMedidor(tipo).toLowerCase(), fotos: [for (final f in fotos.take(3)) f.caminho]);
      if ('${r['confianca']}' == 'baixa' || !mounted) return;
      final atual = _medidores.where((x) => x.tipo == tipo).firstOrNull;
      if (atual == null || atual.naoPossui || atual.semAcesso) return;
      final numero = atual.numero.isEmpty ? '${r['numero'] ?? ''}' : atual.numero;
      final leitura = atual.leitura.isEmpty ? '${r['leitura'] ?? ''}' : atual.leitura;
      if (numero == atual.numero && leitura == atual.leitura) return;
      await widget.servicos.banco.salvarMedidor(Medidor(
        vistoriaId: atual.vistoriaId,
        tipo: atual.tipo,
        ligado: atual.ligado,
        numero: numero,
        leitura: leitura,
        naoPossui: atual.naoPossui,
        semAcesso: atual.semAcesso,
        motivoSemAcesso: atual.motivoSemAcesso,
      ));
      await _carregar();
      _avisar('A Nova leu o medidor de ${rotuloMedidor(tipo).toLowerCase()} pela foto'
          '${numero != atual.numero ? ': nº $numero' : ''}${leitura != atual.leitura ? ', leitura $leitura' : ''}. Confira.');
    } catch (_) {
      // Sem internet ou a Nova não leu: o vistoriador digita como sempre.
    }
  }

  Future<void> _alertarDesligado(Vistoria v, Medidor novo) async {
    String estadoDe(Medidor x) => x.naoPossui ? 'nao_possui' : (x.ligado == null ? '' : (x.ligado! ? 'ligado' : 'desligado'));
    final estado = {for (final x in _medidores) x.tipo.name: estadoDe(x.tipo == novo.tipo ? novo : x)};
    // dispara já, sem esperar o "Entendi"
    unawaited(AlertaFornecimento.disparar(
        vistoriaId: v.id, agendaId: v.agendaId, endereco: v.endereco, tipoVistoria: v.tipo.name, tipo: novo.tipo.name, estado: estado));
    if (!mounted) return;
    final nome = rotuloMedidor(novo.tipo).toUpperCase();
    final efeito = switch (novo.tipo) {
      TipoMedidor.energia => 'Não dá para testar tomadas, luzes, chuveiro e equipamentos elétricos.',
      TipoMedidor.agua => 'Não dá para testar torneiras, descargas, chuveiros e vazamentos.',
      TipoMedidor.gas => 'Não dá para testar fogão, aquecedor e pontos de gás.',
    };
    String linha(TipoMedidor t) {
      final e = estado[t.name] ?? '';
      final txt = e == 'desligado' ? 'DESLIGADO' : e == 'ligado' ? 'ligado' : e == 'nao_possui' ? 'não possui' : 'não informado';
      return '${rotuloMedidor(t)}: $txt';
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFB42318),
        icon: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 64),
        title: Text('IMÓVEL SEM $nome',
            textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(efeito, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          for (final t in TipoMedidor.values)
            Text(linha(t), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          const Text('A equipe Renova e a imobiliária estão sendo avisadas agora. Descreva nos itens o que não pôde ser testado.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 14)),
        ]),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFFB42318),
                padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14)),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ENTENDI', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ),
        ],
      ),
    );
  }

  /// Só em andamento e fora de ajuste os medidores viram botões; concluída, todos aparecem como foram enviados.
  bool get _medidoresEmBotoes => _vistoria?.status == StatusVistoria.emAndamento && !_emAjuste;

  /// O medidor aberto: o escolhido, ou o primeiro que ainda falta, ou o de energia.
  TipoMedidor get _medidorAberto {
    if (_medAberto != null) return _medAberto!;
    for (final m in _medidores) {
      if (resumoFaltaMedidor(m, _marcacoes[m.itemId]?.length ?? 0) != null) return m.tipo;
    }
    return _medidores.isEmpty ? TipoMedidor.energia : _medidores.first.tipo;
  }

  /// Um ícone para cada medidor, igual ao iPhone (docs/VISUAL.md).
  IconData _iconeMedidor(TipoMedidor t) => switch (t) {
        TipoMedidor.energia => Icons.bolt_rounded,
        TipoMedidor.agua => Icons.water_drop_rounded,
        TipoMedidor.gas => Icons.local_fire_department_rounded,
      };

  Widget _quadroMedidores() {
    final pronto = _faltasMedidores.isEmpty;
    final cor = pronto ? CoresRenova.ok : CoresRenova.laranja;
    return Cartao(
      cor: Color.alphaBlend(cor.withValues(alpha: 0.08), CoresRenova.painel),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(pronto ? Icons.check_circle_rounded : Icons.speed_rounded, color: cor),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Medidores',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          Text('${_medidores.where((m) => resumoFaltaMedidor(m, _marcacoes[m.itemId]?.length ?? 0) == null).length} de ${_medidores.length}',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: CoresRenova.apagado)),
        ]),
        const SizedBox(height: 4),
        Text(
          pronto
              ? 'Medidores prontos.'
              : '2 fotos, nº e leitura de cada um.',
          style: TextStyle(color: CoresRenova.apagado, fontSize: 12.5),
        ),
        const SizedBox(height: 6),
        IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final m in _medidores)
            Expanded(
              child: () {
                final n = _marcacoes[m.itemId]?.length ?? 0;
                final falta = resumoFaltaMedidor(m, n);
                final ok = falta == null;
                final sel = m.tipo == _medidorAberto;
                final texto = m.naoPossui
                    ? (falta ?? 'não possui')
                    : falta ?? (m.semAcesso ? 'sem acesso' : 'pronto');
                final corBotao = ok ? CoresRenova.ok : CoresRenova.laranja;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => _irAoMedidor(m.tipo, rolar: false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                      decoration: BoxDecoration(
                        color: CoresRenova.painel,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? CoresRenova.azul : CoresRenova.linha, width: sel ? 2 : 1.2),
                      ),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(_iconeMedidor(m.tipo), color: corBotao, size: 22),
                        const SizedBox(height: 2),
                        // Três na mesma linha: a letra grande não cresce aqui (só onde há espaço).
                        Text(rotuloMedidor(m.tipo),
                            maxLines: 1,
                            softWrap: false,
                            textScaler: TextScaler.noScaling,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                        Text(texto,
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(fontSize: 11.5, color: corBotao)),
                      ]),
                    ),
                  ),
                );
              }(),
            ),
        ])),
        if (pronto && _vistoria?.status == StatusVistoria.emAndamento && !_emAjuste) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _irParaAmbientes,
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('Ir para os ambientes'),
            ),
          ),
        ],
      ]),
    );
  }

  /// Chaves num lugar só: com chaves (quantidade, fotos e onde estão) ou sem
  /// chaves (o motivo), o que falta e, na saída, como estavam na entrada.
  /// Tocar abre as chaves (só com a vistoria em andamento).
  Widget _cartaoChaves(Vistoria v) {
    final fotos = _marcacoes[v.itemChaves]?.length ?? 0;
    final faltas = faltasChaves(v, fotos);
    final pronto = faltas.isEmpty;
    // Concluída (ou em ajuste) fica como foi enviada: só mostra, sem cobrar.
    final editar = _podeEditarChaves;
    final cobrar = !pronto && v.status == StatusVistoria.emAndamento;
    final qtd = v.quantidadeChaves;
    final estado = switch (v.comChaves) {
      null => 'Ainda não informado',
      false => 'Sem chaves${v.motivoSemChaves.isEmpty ? '' : ' · ${v.motivoSemChaves}'}',
      true => [
          '$qtd ${qtd == 1 ? 'chave' : 'chaves'}',
          if (v.descricaoChaves.isNotEmpty) v.descricaoChaves,
          if (v.localChaves.isNotEmpty) v.localChaves,
          '$fotos ${fotos == 1 ? 'foto' : 'fotos'}',
        ].join(' · '),
    };
    final entrada = _chavesNaEntrada;
    return Cartao(
      cor: cobrar ? Color.alphaBlend(CoresRenova.laranja.withValues(alpha: 0.07), CoresRenova.painel) : null,
      aoTocar: editar ? () => _abrirChaves() : null,
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(children: [
        Icon(pronto ? Icons.check_circle_rounded : Icons.key_rounded, color: pronto ? CoresRenova.ok : CoresRenova.laranja),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(estado, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (entrada != null)
              Text('Na entrada: $entrada', style: TextStyle(fontSize: 12.5, color: CoresRenova.azul)),
            if (cobrar)
              Text('${resumoFaltaChaves(faltas)} Sem isso, a conclusão fica com divergência.',
                  style: TextStyle(fontSize: 12.5, color: CoresRenova.pendente, fontWeight: FontWeight.w600)),
          ]),
        ),
        if (editar) Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
      ]),
    );
  }

  /// Fim da tela Vistoria: resumo do que falta e o botão de finalizar.
  Widget _finalizar(Vistoria v) {
    final concluida = v.status != StatusVistoria.emAndamento;
    final lista = _saida ? pendenciasSaida(_ambientesParaConferir, _itensConferir, _marcacoes) : pendencias(_ambientesParaConferir, _itensConferir, _marcacoes);
    return Cartao(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.flag_rounded, color: CoresRenova.realce),
          SizedBox(width: 8),
          Text('Finalizar vistoria', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        Text(
          _emAjuste
              ? 'Em ajuste: refaça os itens pedidos e toque em "Enviar ajustes".'
              : concluida
              ? 'Vistoria concluída.'
              : !_medidoresOk
                  ? 'Falta completar os medidores, na tela Imóvel.'
                  : lista.isEmpty
                      ? 'Tudo pronto. Ao concluir, confirme as chaves (quantidade, foto e onde estão).'
                      : '${lista.length} ${lista.length == 1 ? 'ponto para conferir' : 'pontos para conferir'} — dá para concluir assim mesmo.',
          style: TextStyle(color: lista.isEmpty && _medidoresOk ? CoresRenova.ok : CoresRenova.apagado, fontSize: 13),
        ),
        const SizedBox(height: 14),
        if (concluida)
          OutlinedButton.icon(
            onPressed: () => _atualizar(() => _aba = _Aba.envio),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.cloud_upload_rounded, size: 20),
            label: const Text('Ver o envio'),
          )
        else if (!_emAjuste)
          FilledButton.icon(
            onPressed: _concluindo ? null : _concluir,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            icon: const Icon(Icons.flag_rounded, size: 20),
            label: const Text('Finalizar e enviar'),
          ),
        const SizedBox(height: 16),
        Divider(height: 1, color: CoresRenova.linha),
        const SizedBox(height: 12),
        // Revisão geral: o vistoriador confere tudo com os próprios olhos antes de enviar.
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton.icon(
            onPressed: _revisaoGeral,
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            icon: Icon(RevisaoGeral.feita(v.id) ? Icons.fact_check_rounded : Icons.manage_search_rounded, size: 20,
                color: RevisaoGeral.feita(v.id) ? CoresRenova.ok : null),
            label: Text(RevisaoGeral.feita(v.id) ? 'Revisão geral feita · ver de novo' : 'Revisão geral'),
          ),
        ),
        // Revisão padrão: a Nova faz tudo e libera o envio final.
        if (IaRemota.configurada) _botaoRevisaoPadrao(v),
        // Envio: acontece sozinho por trás; aqui só o acompanhamento e o "enviar agora".
        Row(children: [
          Icon(Icons.cloud_rounded, color: CoresRenova.azul, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: SeloNuvem(v.id))),
          TextButton.icon(
            onPressed: () {
              if (RevisaoPadrao.retida(v.id)) {
                _avisar('O envio final espera a Revisão padrão da Nova. Toque em "Revisão padrão".');
                return;
              }
              Sincronizacao.instancia.tentarAgora();
              _avisar('Enviando o que falta…');
            },
            icon: const Icon(Icons.cloud_upload_rounded, size: 18),
            label: const Text('Enviar agora'),
          ),
        ]),
      ]),
    );
  }

  /// Botão "Revisão padrão" (em cima do envio): a Nova corrige e revisa tudo e libera o envio.
  Widget _botaoRevisaoPadrao(Vistoria v) {
    final retida = RevisaoPadrao.retida(v.id);
    final feita = RevisaoPadrao.feita(v.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton.icon(
          onPressed: _revisandoPadrao ? null : _revisaoPadrao,
          style: FilledButton.styleFrom(
            backgroundColor: feita ? CoresRenova.ok : CoresRenova.laranja,
            minimumSize: const Size.fromHeight(48),
          ),
          icon: Icon(feita ? Icons.verified_rounded : Icons.auto_awesome_rounded, size: 20),
          label: Text(feita ? 'Revisão padrão feita · revisar de novo' : 'Revisão padrão'),
        ),
        const SizedBox(height: 4),
        Text(
          retida
              ? 'O envio final está retido até a Nova revisar tudo. Ela corrige a escrita, confere as fotos e libera.'
              : feita
                  ? 'Envio liberado.'
                  : 'A Nova corrige a escrita, confere texto e fotos de todos os itens e libera o envio.',
          style: TextStyle(fontSize: 12.5, color: retida ? CoresRenova.pendente : CoresRenova.apagado),
        ),
      ]),
    );
  }

  /// Lembrete dos medidores no topo dos ambientes (só aviso: os ambientes
  /// seguem liberados; um toque leva ao primeiro medidor que falta).
  Widget _lembreteMedidores() {
    final pendentes = [
      for (final m in _medidores)
        if (resumoFaltaMedidor(m, _marcacoes[m.itemId]?.length ?? 0) case final falta?) (m.tipo, falta),
    ];
    final faltam = [for (final (tipo, falta) in pendentes) '${rotuloMedidor(tipo)}: $falta'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Cartao(
        cor: Color.alphaBlend(CoresRenova.laranja.withValues(alpha: 0.08), CoresRenova.painel),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        aoTocar: () => _irAoMedidor(pendentes.firstOrNull?.$1),
        child: Row(children: [
          const Icon(Icons.speed_rounded, color: CoresRenova.laranja),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Faltam dados dos medidores', style: TextStyle(fontWeight: FontWeight.w700)),
              Text('${faltam.join(' · ')} — obrigatório para enviar.',
                  style: TextStyle(color: CoresRenova.apagado, fontSize: 12.5)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
        ]),
      ),
    );
  }

  Future<void> _abrirReparos() async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ReparosPage(servicos: widget.servicos, vistoria: _vistoria!, abrirItem: _abrirItem)));
    _carregar();
  }

  /// Último ambiente: Sugestão de reparos (montado sozinho, sempre por último).
  Widget _cartaoReparos() {
    final lista = sugestaoDeReparos(_ambientesComItens, _itensConferir, _marcacoes, fichas: widget.servicos.fichas);
    return Cartao(
      padding: EdgeInsets.zero,
      cor: lista.isEmpty ? CoresRenova.painel : Color.alphaBlend(CoresRenova.laranja.withValues(alpha: 0.07), CoresRenova.painel),
      aoTocar: _abrirReparos,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: CoresRenova.laranja, shape: BoxShape.circle),
              child: const Icon(Icons.build_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_ambientes.length + 1}. Sugestão de reparos',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text(lista.isEmpty ? 'Nenhum defeito constatado' : '${lista.length} reparos · toque para conferir',
                    style: TextStyle(color: lista.isEmpty ? CoresRenova.ok : CoresRenova.laranjaEscuro, fontSize: 12)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
          ]),
        ),
        if (lista.isNotEmpty) ...[
          Divider(height: 1, color: CoresRenova.linha),
          for (final r in lista.take(3))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 44,
                  child: Text(r.numero,
                      style: TextStyle(fontFamily: fonteMono, color: CoresRenova.azul, fontWeight: FontWeight.w600)),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${r.item.nome}: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                      TextSpan(text: r.defeito),
                      TextSpan(
                          text: '  ·  ${r.reparo}',
                          style: TextStyle(color: CoresRenova.laranjaEscuro, fontWeight: FontWeight.w600)),
                    ]),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ]),
            ),
          if (lista.length > 3)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('+ ${lista.length - 3} reparos', style: TextStyle(color: CoresRenova.azul, fontSize: 12)),
            ),
        ],
      ]),
    );
  }
}

// Visita frustrada de dentro da vistoria (junto dos medidores, antes de começar por dentro).
extension _VistoriaFrustrada on _VistoriaPageState {
  /// Vistoria da agenda que ainda não começou por dentro: nenhuma foto de ambiente e nenhum item escrito.
  /// Foto de medidor ou de chaves não impede (Tiago, 07/12/2026, igual ao iPhone): o medidor fica do lado de fora
  /// e o vistoriador fotografa antes de descobrir que não entra. Em equipe, não aparece (a vistoria é de todos).
  bool _podeFrustrar(Vistoria v) =>
      v.agendaId != null &&
      v.status == StatusVistoria.emAndamento &&
      !_emAjuste &&
      _equipe == null &&
      _marcacoes.entries.every((e) => e.value.isEmpty || e.key.startsWith('medidor:') || e.key.startsWith('chaves:')) &&
      _itens.values.every((l) => l.every((i) => i.descricao.trim().isEmpty));

  Widget _cartaoFrustrada(Vistoria v) => Cartao(
        cor: Color.alphaBlend(CoresRenova.aviso.withValues(alpha: 0.10), CoresRenova.painel),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.no_meeting_room_rounded, color: CoresRenova.aviso),
            const SizedBox(width: 8),
            const Expanded(child: Text('Não conseguiu entrar no imóvel?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          ]),
          const SizedBox(height: 4),
          Text('Ninguém apareceu, chave não abre, imóvel impedido ou cancelada na hora. Registre a visita frustrada antes de começar a vistoria por dentro.',
              style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            OutlinedButton.icon(
              onPressed: () => _registrarFrustrada(v),
              icon: const Icon(Icons.report_gmailerrorred_rounded),
              label: const Text('Visita frustrada'),
            ),
            TextButton.icon(
              onPressed: () => _cancelarPeloApp(v),
              style: TextButton.styleFrom(foregroundColor: CoresRenova.pendente),
              icon: const Icon(Icons.event_busy_rounded),
              label: const Text('Cancelar vistoria'),
            ),
          ]),
        ]),
      );

  /// Cancelar de dentro da vistoria (ainda sem fotos): sai da agenda e do celular.
  Future<void> _cancelarPeloApp(Vistoria v) async {
    final id = v.agendaId;
    if (id == null) return;
    final msg = await cancelarVistoriaPeloApp(context, id, endereco: v.endereco);
    if (msg == null || !mounted) return;
    if (msg.startsWith('Vistoria cancelada')) {
      try {
        await widget.servicos.banco.excluirVistoriaVazia(v.id);
      } catch (e) {
        debugPrint('Cancelar: vistoria ${v.id} não saiu do celular: $e');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      Navigator.of(context).pop();
      return;
    }
    _avisar(msg);
  }

  /// Mesma folha da agenda. Registrada, a vistoria vazia sai do celular e o app volta para a
  /// agenda (o cartão fica apagado, com o selo). A prova (foto, GPS, hora) fica na fila até subir.
  Future<void> _registrarFrustrada(Vistoria v) async {
    final cache = await AgendaRemota.lerCache();
    final a = cache?.itens.where((x) => x.id == v.agendaId).firstOrNull;
    if (!mounted) return;
    if (a == null) {
      _avisar('Não achei este agendamento na sua agenda. Abra a Agenda com internet e tente de novo.');
      return;
    }
    final msg = await registrarVisitaFrustrada(context, a);
    if (msg == null || !mounted) return;
    try {
      await widget.servicos.banco.excluirVistoriaVazia(v.id);
    } catch (e) {
      debugPrint('Visita frustrada: vistoria ${v.id} não saiu do celular: $e');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    Navigator.of(context).pop();
  }
}
