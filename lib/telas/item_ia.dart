part of 'ambiente_item_page.dart';

// IA do item: menu, chamadas (escrever/corrigir), proposta e contagem.

extension _ItemIa on _AmbienteItemPageState {
  /// Um botão só (12/11/2026): com texto, a Nova corrige (sem internet ou sem a
  /// Nova, o corretor do celular); sem texto e com fotos, a Nova escreve pelas
  /// fotos. Segurar o botão abre as três opções de antes ([_menuIa]).
  Future<void> _corrigirUmToque() async {
    final temTexto = _descricao.text.trim().isNotEmpty;
    if (temTexto) {
      if (!IaRemota.configurada) {
        _corrigirNoCelular();
        return;
      }
      await _chamarIa(
          corrigir: true,
          aoFalhar: (e) {
            _corrigirNoCelular();
            _avisar('Sem a Nova agora ($e). Usei o corretor do celular.');
          });
      return;
    }
    final temFotos = _fotos.any((f) => !f.ehVideo && !f.repetidaEscondida);
    if (IaRemota.configurada && temFotos) {
      await _chamarIa(corrigir: false);
      return;
    }
    _corrigirNoCelular();
  }

  /// Corretor do celular (rápido, sem internet): mostra a proposta para conferir.
  void _corrigirNoCelular() {
    final antes = _descricao.text.trim();
    final r = _AmbienteItemPageState._redator.escrever(_doFormulario());
    if (r.texto.isEmpty) {
      _avisar('Toque nos campos, dite algo ou tire as fotos primeiro.');
      return;
    }
    // Correções aprendidas da equipe (funcionam sem internet).
    final aprendidas = TrocasAprendidas.aplicar(r.texto);
    _mostrarProposta(PropostaIa(
      antes: antes,
      texto: aprendidas.texto,
      alteracoes: [for (final x in [...r.alteracoes, ...aprendidas.alteracoes]) Alteracao(de: '', para: x, motivo: 'termo oficial')],
      avisos: r.avisos,
    ));
  }

  /// As três opções (segurar o botão): corrigir com a Nova, a Nova escrever pelas fotos ou o corretor do celular.
  Future<void> _menuIa() async {
    final temTexto = _descricao.text.trim().isNotEmpty;
    final escolha = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(
            title: Text('Nova', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Sua assistente no padrão Renova. Você confere antes de usar.'),
          ),
          ListTile(
            leading: const Icon(Icons.auto_fix_high_rounded, color: CoresRenova.laranja),
            title: const Text('Corrigir com a Nova'),
            subtitle: Text(!IaRemota.configurada
                ? 'Nova não configurada neste aparelho'
                : temTexto
                    ? 'Revisa o seu texto comparando com as fotos (internet)'
                    : 'Escreva ou dite o texto primeiro'),
            enabled: IaRemota.configurada && temTexto,
            onTap: () => Navigator.pop(ctx, 'ia'),
          ),
          ListTile(
            leading: Icon(Icons.auto_awesome_rounded, color: CoresRenova.azul),
            title: const Text('Nova lê as fotos e escreve'),
            subtitle: Text(IaRemota.configurada
                ? 'Usa até ${IaRemota.maxFotosDescrever} fotos deste item (internet)'
                : 'Nova não configurada neste aparelho'),
            enabled: IaRemota.configurada,
            onTap: () => Navigator.pop(ctx, 'fotos'),
          ),
          ListTile(
            leading: Icon(Icons.spellcheck_rounded, color: CoresRenova.apagado),
            title: const Text('Corrigir português e termos'),
            subtitle: const Text('Rápido, sem internet'),
            onTap: () => Navigator.pop(ctx, 'local'),
          ),
        ]),
      ),
    );
    if (escolha == 'local') {
      _corrigirNoCelular();
    } else if (escolha == 'fotos') {
      await _chamarIa(corrigir: false);
    } else if (escolha == 'ia') {
      await _chamarIa(corrigir: true);
    }
  }

  /// Fotos para a IA: as marcadas primeiro (cantos, componentes, defeitos).
  /// Descrever lê 4 fotos; corrigir confere com 3 (o servidor ignora as demais,
  /// então não vale a pena enviar mais) — painel/CUSTO_IA.md.
  List<FotoSalva> _fotosParaIa({required bool corrigir}) {
    final fotos = _fotos.where((f) => !f.ehVideo && !f.repetidaEscondida).toList()
      ..sort((a, b) => (b.marcacao != null ? 1 : 0) - (a.marcacao != null ? 1 : 0));
    return fotos.take(corrigir ? IaRemota.maxFotosCorrigir : IaRemota.maxFotosDescrever).toList();
  }

  /// Rótulos dos campos que a ficha do item espera (a IA avisa o que faltou).
  List<String> get _camposEsperados => [
        for (final c in _ficha.campos)
          if (!ehCampoDeComponentes(_ficha, c) && !c.legado) c.rotulo,
        // O servidor aceita rótulos de até 80 caracteres: a lista dos componentes vai na ficha, não aqui.
        if (_ficha.checklist.isNotEmpty) 'Cada componente do checklist, com quantidade, estado e problema',
        'Componentes com quantidade, material e estado',
      ];

  Future<void> _chamarIa({required bool corrigir, void Function(ErroIa erro)? aoFalhar}) async {
    final item = _doFormulario();
    final fotos = _fotosParaIa(corrigir: corrigir);
    if (!corrigir && fotos.isEmpty) {
      _avisar('Tire as fotos do item primeiro: a Nova escreve a partir delas.');
      return;
    }
    final antes = _descricao.text.trim();
    _atualizar(() => _iaItemId = item.id);
    try {
      // Fotos grandes já liberadas do celular voltam da nuvem para a Nova ler.
      final caminhos = <String>[];
      final legendas = <String>[];
      for (final f in fotos) {
        final arq = await Sincronizacao.instancia.garantirArquivo(f);
        if (arq == null) continue;
        caminhos.add(arq.path);
        legendas.add(f.marcacao ?? '');
      }
      IaRemota.agendaAtual = widget.vistoria.agendaId ?? '';
    IaRemota.garantiaAtual = widget.vistoria.garantia;
      final r = corrigir
          ? await IaRemota.corrigir(
              texto: antes,
              item: item.nome,
              ambiente: widget.ambiente.titulo,
              tipoVistoria: widget.vistoria.tipo.name,
              ficha: _respostas.isEmpty ? null : _respostas,
              fichaId: _ficha.id,
              camposEsperados: _camposEsperados,
              fotos: caminhos,
              legendas: legendas,
            )
          : await IaRemota.descrever(
              tipoVistoria: widget.vistoria.tipo.name,
              ambiente: widget.ambiente.titulo,
              item: item.nome,
              quantidade: item.quantidade,
              material: item.material,
              pintura: item.pintura,
              cor: item.cor,
              estado: item.estado,
              textoAtual: antes,
              ficha: _respostas.isEmpty ? null : _respostas,
              fichaId: _ficha.id,
              camposEsperados: _camposEsperados,
              fotos: caminhos,
              legendas: legendas,
              // Descrever lê a foto inteira: 1024 px para não perder itens pequenos (lixeira, tampa, pedra).
              lado: IaRemota.ladoMaior,
            );
      // Mesmo vindo da IA, passa pelo corretor de termos oficiais.
      // (menos quando o texto veio no padrão de escrita da imobiliária)
      final rev = r.padraoProprio ? RevisaoTexto(r.texto) : _AmbienteItemPageState._redator.corrigir(r.texto);
      if (!mounted) return;
      void usar() => _usarRespostaIa(r, rev, corrigir: corrigir, antes: antes, fotosLidas: fotos.length);
      // O vistoriador já está em outro item: a resposta espera pelo item que pediu.
      if (_item?.id != item.id) {
        _iaPendente[item.id] = usar;
        _avisar('A Nova terminou "${item.nome}". O resultado aparece quando você voltar a esse item.');
        return;
      }
      usar();
    } on ErroIa catch (e) {
      if (aoFalhar != null && mounted && _item?.id == item.id) {
        aoFalhar(e);
      } else {
        _avisar(e.toString());
      }
    } finally {
      if (mounted) {
        _atualizar(() {
          if (_iaItemId == item.id) _iaItemId = null;
        });
      }
    }
  }

  /// Resposta da Nova aplicada no item que está na tela (que é o que pediu).
  void _usarRespostaIa(RespostaIa r, RevisaoTexto rev,
      {required bool corrigir, required String antes, required int fotosLidas}) {
    _atualizar(() {
      _contagemIa = [for (final c in r.contagem) if (c.quantidade > 0) c];
      _avisosIa = [...r.avisos, ...rev.avisos];
    });
    final fatos = r.alteracoes.where((a) => a.ehFato).toList();
    // Meio-termo: correção só de escrita entra sozinha (com "Desfazer"), se o texto
    // não mudou desde o pedido; texto novo pelas fotos ou mudança de fato pergunta antes.
    if (corrigir && fatos.isEmpty && _descricao.text.trim() == antes) {
      _aplicarTexto(rev.texto, r.defeitos, desfazerPara: antes);
      return;
    }
    _mostrarProposta(PropostaIa(
      antes: antes,
      texto: rev.texto,
      alteracoes: [
        ...fatos,
        ...r.alteracoes.where((a) => !a.ehFato),
        for (final x in rev.alteracoes) Alteracao(de: '', para: x, motivo: 'termo oficial'),
      ],
      avisos: _avisosIa,
      defeitos: r.defeitos,
      fotosLidas: fotosLidas,
    ));
  }

  /// Usa o texto da IA e guarda os defeitos dela para a Sugestão de reparos.
  void _aplicarTexto(String texto, List<DefeitoIa> defeitos, {String? desfazerPara}) {
    final antesRespostas = _respostas;
    final alvo = _item?.id;
    _atualizar(() {
      _auto = false;
      _trocarTexto(texto);
      if (defeitos.isNotEmpty) {
        _respostas = guardarDefeitosIa(_respostas, [for (final d in defeitos) (descricao: d.descricao, reparo: d.reparo)]);
        // Novo não tem defeito: a Nova achou defeito, então "nova/novo" vira "em bom estado".
        final regra = semNovoComDefeito(_respostas, temDefeito: true);
        _respostas = regra.respostas;
        if (regra.aviso.isNotEmpty) _avisoFicha = regra.aviso;
      }
    });
    _salvar();
    if (desfazerPara == null) return;
    final mudou = desfazerPara != texto;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 6),
      content: Text(mudou ? 'Texto corrigido no padrão Renova.' : 'O texto já estava certo.'),
      action: mudou
          ? SnackBarAction(
              label: 'Desfazer',
              onPressed: () {
                // "Desfazer" só vale no item em que a correção entrou.
                if (_item?.id != alvo) return;
                _atualizar(() {
                  _trocarTexto(desfazerPara);
                  _respostas = antesRespostas;
                });
                _salvar();
              },
            )
          : null,
    ));
  }

  Future<void> _mostrarProposta(PropostaIa p) async {
    final alvo = _item?.id;
    final texto = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => CorrecaoSheet(proposta: p),
    );
    // Só aplica no mesmo item em que a proposta foi aberta.
    if (texto != null && mounted && _item?.id == alvo) _aplicarTexto(texto, p.defeitos);
  }

  /// A contagem da IA vira componentes (substitui os do mesmo nome).
  void _usarContagem() {
    final novos = [
      for (final c in _contagemIa)
        Componente(
          nome: c.componente,
          quantidade: c.quantidade,
          material: c.material,
          // Novo não tem defeito: peça "nova" com problema na observação fica "em bom estado".
          estado: c.estado == 'novo' && c.observacao.isNotEmpty && problemaNaObservacao(c.observacao) ? 'em bom estado' : c.estado,
          obs: c.observacao,
          tipo: c.tipo,
          marca: c.marca,
          lampada: ehIluminacao(c.componente) && tiposLampada.contains(c.lampada) ? c.lampada : '',
          lampadas: ehIluminacao(c.componente) ? c.lampadasPorPeca : 0,
          queimadas: ehIluminacao(c.componente) ? c.queimadas : 0,
        ),
    ];
    final nomes = {for (final c in novos) c.nome.toLowerCase()};
    _trocarComponentes([
      ..._componentes.where((c) => !nomes.contains(c.nome.toLowerCase())),
      ...novos,
    ]);
    _atualizar(() => _contagemIa = []);
    _salvar();
  }

  /// Nova na linha de ações (pílula pequena); trabalhando, mostra o giro.
  Widget _botaoIa({required String rotulo, required VoidCallback aoTocar, VoidCallback? aoSegurar}) => _iaTrabalhando
      ? const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
      : _pilula(Icons.auto_awesome_rounded, rotulo, aoTocar,
          corIcone: const Color(0xFFFFB27F),
          dica: rotulo == 'Comparar' ? 'Nova: comparar com a entrada' : 'Corrigir com a Nova (segure para mais opções)',
          aoSegurar: aoSegurar);
}
