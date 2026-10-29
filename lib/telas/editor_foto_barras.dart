part of 'editor_foto_page.dart';

// Editor: barras de ferramentas (superior e inferior) e botões.

class _Dica extends StatelessWidget {
  final String texto;

  const _Dica(this.texto);

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(20)),
        child: Text(texto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
      );
}

class _BotaoEscuro extends StatelessWidget {
  final IconData icone;
  final String dica;
  final VoidCallback? aoTocar;
  final Color? fundo;

  const _BotaoEscuro({super.key, required this.icone, required this.dica, required this.aoTocar, this.fundo});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: dica,
      onPressed: aoTocar,
      icon: Icon(icone),
      iconSize: 26,
      color: Colors.white,
      disabledColor: Colors.white38,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      style: IconButton.styleFrom(backgroundColor: fundo ?? Colors.white.withValues(alpha: 0.14)),
    );
  }
}

extension _EditorBarras on _EditorFotoPageState {
  Widget _barraSuperior() {
    final pronto = _tamanhoOriginal != null;
    final selecionada = _desenho.selecionada != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      child: Row(
        children: [
          _BotaoEscuro(icone: Icons.close_rounded, dica: 'Cancelar', aoTocar: () => Navigator.maybePop(context)),
          const SizedBox(width: 8),
          _BotaoEscuro(icone: Icons.rotate_right_rounded, dica: 'Girar 90°', aoTocar: pronto ? _girar : null),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            child: selecionada
                ? _BotaoEscuro(
                    key: const ValueKey('lixeira'),
                    icone: Icons.delete_outline_rounded,
                    dica: 'Apagar marca',
                    fundo: _vermelho,
                    aoTocar: _apagarSelecionada,
                  )
                : const SizedBox(key: ValueKey('vazio'), width: 48),
          ),
          const Spacer(),
          Tooltip(
            message: 'Salvar foto editada',
            child: FilledButton.icon(
              onPressed: pronto ? _concluir : null,
              icon: const Icon(Icons.check_rounded, size: 24),
              label: const Text('Salvar'),
              style: FilledButton.styleFrom(
                backgroundColor: CoresRenova.laranja,
                foregroundColor: Colors.white,
                minimumSize: const Size(112, 48),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(fontFamily: _fonte, fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Barra clara de baixo: atalhos de defeito, cores/espessura e ferramentas.
  Widget _barraInferior() {
    final atalho = _ferramenta == Ferramenta.defeito;
    return Container(
      decoration: BoxDecoration(
        color: CoresRenova.painel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Text('Defeito',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: CoresRenova.apagado)),
                    ),
                    for (final (nome, _) in atalhosDefeito) _chipDefeito(nome),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Cores e espessura não valem para os atalhos (sempre vermelho).
              AnimatedOpacity(
                duration: const Duration(milliseconds: 150),
                opacity: atalho ? 0.35 : 1,
                child: IgnorePointer(
                  ignoring: atalho,
                  child: Row(
                    children: [
                      for (final (cor, nome) in _cores) _bolinhaCor(cor, nome),
                      const Spacer(),
                      for (var i = 0; i < _espessuras.length; i++) _botaoEspessura(i),
                    ],
                  ),
                ),
              ),
              Divider(height: 14, color: CoresRenova.linha),
              Row(
                children: [
                  _botaoFerramenta(Ferramenta.caneta, Icons.edit_rounded, 'Caneta'),
                  _botaoFerramenta(Ferramenta.circulo, Icons.circle_outlined, 'Círculo'),
                  _botaoFerramenta(Ferramenta.seta, Icons.north_east_rounded, 'Seta'),
                  _botaoFerramenta(Ferramenta.retangulo, Icons.crop_square_rounded, 'Retângulo'),
                  _botaoFerramenta(Ferramenta.texto, Icons.text_fields_rounded, 'Texto'),
                  Container(width: 1, height: 40, color: CoresRenova.linha),
                  _botaoBarra(
                    icone: Icons.undo_rounded,
                    nome: 'Desfazer',
                    ativo: false,
                    aoTocar: _historico.isEmpty ? null : _desfazer,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipDefeito(String nome) {
    final ativo = _defeito == nome;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: ativo,
        button: true,
        label: 'Atalho $nome',
        excludeSemantics: true,
        child: Material(
          color: ativo ? CoresRenova.pendente : CoresRenova.pendenteSuave,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => _escolherDefeito(nome),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.radio_button_unchecked_rounded,
                      size: 18, color: ativo ? Colors.white : CoresRenova.pendente),
                  const SizedBox(width: 6),
                  Text(nome,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: ativo ? Colors.white : CoresRenova.pendente)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _botaoFerramenta(Ferramenta f, IconData icone, String nome) =>
      _botaoBarra(icone: icone, nome: nome, ativo: _ferramenta == f, aoTocar: () => _escolherFerramenta(f));

  Widget _botaoBarra({required IconData icone, required String nome, required bool ativo, VoidCallback? aoTocar}) {
    final habilitado = aoTocar != null;
    final cor = ativo ? Colors.white : (habilitado ? CoresRenova.tinta : CoresRenova.linha);
    return Expanded(
      child: Semantics(
        selected: ativo,
        button: true,
        enabled: habilitado,
        label: nome,
        excludeSemantics: true,
        child: Tooltip(
          message: nome,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 48,
                    height: 40,
                    decoration: BoxDecoration(
                      color: ativo ? CoresRenova.laranja : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icone, size: 28, color: cor),
                  ),
                  const SizedBox(height: 2),
                  Text(nome,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: ativo ? FontWeight.w700 : FontWeight.w500,
                        color: ativo ? CoresRenova.laranjaEscuro : (habilitado ? CoresRenova.apagado : CoresRenova.linha),
                      )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bolinhaCor(Color cor, String nome) {
    final ativa = _cor == cor;
    return Semantics(
      selected: ativa,
      button: true,
      label: 'Cor $nome',
      excludeSemantics: true,
      child: Tooltip(
        message: nome,
        child: InkResponse(
          onTap: () => _escolherCor(cor),
          radius: 22,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: ativa ? 32 : 26,
                height: ativa ? 32 : 26,
                decoration: BoxDecoration(
                  color: cor,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: ativa ? CoresRenova.laranja : CoresRenova.linha, width: ativa ? 3 : 1.5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _botaoEspessura(int nivel) {
    final ativo = _nivel == nivel;
    final nome = _espessuras[nivel].$2;
    return Semantics(
      selected: ativo,
      button: true,
      label: 'Espessura ${nome.toLowerCase()}',
      excludeSemantics: true,
      child: Tooltip(
        message: nome,
        child: InkResponse(
          onTap: () => _atualizar(() => _nivel = nivel),
          radius: 22,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ativo ? CoresRenova.laranjaSuave : Colors.transparent,
            ),
            child: Container(
              width: 6.0 + nivel * 6,
              height: 6.0 + nivel * 6,
              decoration: BoxDecoration(
                color: _cor,
                shape: BoxShape.circle,
                border: Border.all(color: CoresRenova.apagado.withValues(alpha: 0.5)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
