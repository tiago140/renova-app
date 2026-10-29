import 'package:flutter/material.dart';

import '../tema.dart';

/// Peças visuais comuns: cartões arredondados, barra flutuante, selos e cabeçalho.

List<BoxShadow> get sombraSuave => [
  BoxShadow(color: CoresRenova.sombra, blurRadius: 24, offset: const Offset(0, 8)),
];

class Cartao extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? aoTocar;

  /// Fundo do cartão (nulo = cartão do tema: branco no claro, azul-escuro no escuro).
  final Color? cor;

  const Cartao({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.aoTocar,
    this.cor,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: cor ?? CoresRenova.painel,
      borderRadius: BorderRadius.circular(20),
      boxShadow: sombraSuave,
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: aoTocar,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// Selo pequeno colorido (ENTRADA, EM ANDAMENTO, +2 iguais…).
class Selo extends StatelessWidget {
  final String texto;
  /// Cor do texto/ícone (nula = azul do tema).
  final Color? corTexto;
  final Color? fundo;
  final IconData? icone;

  Color get cor => corTexto ?? CoresRenova.azul;

  /// Texto longo quebra a linha em vez de vazar (só onde a largura é limitada,
  /// ex.: direto numa coluna ou lista; dentro de uma Row deixe false).
  final bool quebra;

  const Selo(
    this.texto, {
    super.key,
    Color? cor,
    this.fundo,
    this.icone,
    this.quebra = false,
  }) : corTexto = cor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: fundo ?? cor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icone != null) ...[
          Icon(icone, size: 13, color: cor),
          const SizedBox(width: 4),
        ],
        if (quebra) Flexible(child: _texto()) else _texto(),
      ],
    ),
  );

  Widget _texto() => Text(
    texto,
    style: TextStyle(
      color: cor,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
    ),
  );
}

/// Código da vistoria no painel Renova ("RV-2026-00042"), em letra fixa e discreta.
class SeloCodigo extends StatelessWidget {
  final String codigo;
  final bool claro;

  const SeloCodigo(this.codigo, {super.key, this.claro = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: claro ? const Color(0x26FFFFFF) : CoresRenova.realce.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: claro ? const Color(0x40FFFFFF) : CoresRenova.realce.withValues(alpha: 0.22)),
    ),
    child: Text(
      codigo,
      maxLines: 1,
      style: TextStyle(
        fontFamily: fonteMono,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: claro ? Colors.white : CoresRenova.realce,
        letterSpacing: 0.2,
      ),
    ),
  );
}

/// Botão redondo de ícone (voltar, buscar…), alvo de 44 px.
class BotaoRedondo extends StatelessWidget {
  final IconData icone;
  final String rotulo;
  final VoidCallback? aoTocar;

  /// Nulos = cores do tema (cartão e texto).
  final Color? fundo;
  final Color? cor;

  const BotaoRedondo(
    this.icone,
    this.rotulo,
    this.aoTocar, {
    super.key,
    this.fundo,
    this.cor,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: rotulo,
    child: Material(
      color: fundo ?? CoresRenova.painel,
      shape: const CircleBorder(),
      elevation: 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: aoTocar,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icone, color: cor ?? CoresRenova.tinta, size: 22),
        ),
      ),
    ),
  );
}

/// Cabeçalho leve: voltar, título/subtítulo e ações (sem barra pesada).
class Cabecalho extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final Widget? selo;
  final List<Widget> acoes;
  final bool voltar;

  const Cabecalho({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.selo,
    this.acoes = const [],
    this.voltar = true,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
    child: Row(
      children: [
        if (voltar)
          BotaoRedondo(
            Icons.arrow_back_rounded,
            'Voltar',
            () => Navigator.maybePop(context),
          ),
        if (voltar) const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: CoresRenova.tinta,
                  height: 1.2,
                ),
              ),
              if (subtitulo != null || selo != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  // Wrap: com selo largo (tipo + código RV) o subtítulo desce para a linha de baixo em vez de vazar.
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ?selo,
                      if (subtitulo != null)
                        Text(
                          subtitulo!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: CoresRenova.apagado,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        ...acoes,
      ],
    ),
  );
}

/// Barra flutuante em pílula no rodapé (substitui menus e FAB).
class BarraFlutuante extends StatelessWidget {
  final List<Widget> children;

  const BarraFlutuante({super.key, required this.children});

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          // No escuro, um pouco mais claro que o fundo para a barra não sumir.
          color: CoresRenova.escuroAtivo ? const Color(0xFF1F2B66) : CoresRenova.marinho,
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x400B1650),
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Row(children: children),
      ),
    ),
  );
}

/// Ação dentro da barra flutuante. [destaque] = botão laranja principal.
class AcaoBarra extends StatelessWidget {
  final IconData icone;
  final String rotulo;
  final VoidCallback? aoTocar;
  final bool destaque;
  final int flex;

  const AcaoBarra(
    this.icone,
    this.rotulo,
    this.aoTocar, {
    super.key,
    this.destaque = false,
    this.flex = 1,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    flex: flex,
    child: Tooltip(
      message: rotulo.isEmpty
          ? (icone == Icons.chevron_left_rounded
                ? 'Item anterior'
                : 'Próximo item')
          : rotulo,
      child: Material(
        color: destaque ? CoresRenova.laranja : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: aoTocar,
          child: Container(
            height: 52,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icone,
                  color: aoTocar == null ? Colors.white38 : Colors.white,
                  size: rotulo.isEmpty ? 28 : 20,
                ),
                if (rotulo.isNotEmpty) const SizedBox(width: 6),
                if (rotulo.isNotEmpty)
                  Flexible(
                    child: Text(
                      rotulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: aoTocar == null ? Colors.white38 : Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Título de seção dentro de um cartão (rótulo pequeno em caixa alta).
class Rotulo extends StatelessWidget {
  final String texto;
  final Widget? direita;

  const Rotulo(this.texto, {super.key, this.direita});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            texto.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: CoresRenova.apagado,
              letterSpacing: 0.8,
            ),
          ),
        ),
        ?direita,
      ],
    ),
  );
}

/// Anel de progresso pequeno (itens prontos do ambiente).
class AnelProgresso extends StatelessWidget {
  final double valor;
  final Color cor;
  final Widget? centro;

  const AnelProgresso({
    super.key,
    required this.valor,
    required this.cor,
    this.centro,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 44,
    child: Stack(
      alignment: Alignment.center,
      children: [
        CircularProgressIndicator(
          value: valor.clamp(0, 1),
          strokeWidth: 4,
          backgroundColor: cor.withValues(alpha: 0.14),
          valueColor: AlwaysStoppedAnimation(cor),
          strokeCap: StrokeCap.round,
        ),
        ?centro,
      ],
    ),
  );
}

/// Bloco que abre e fecha com um toque: linha curta com ícone, título e
/// resumo; o conteúdo só aparece quando o vistoriador quer.
class Recolhivel extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String? resumo;
  final bool aberto;
  final ValueChanged<bool> aoAlternar;
  final Widget child;
  /// Cor do ícone (nula = azul do tema).
  final Color? corIcone;
  final Widget? acao;

  Color get cor => corIcone ?? CoresRenova.azul;

  const Recolhivel({
    super.key,
    required this.icone,
    required this.titulo,
    this.resumo,
    required this.aberto,
    required this.aoAlternar,
    required this.child,
    Color? cor,
    this.acao,
  }) : corIcone = cor;

  @override
  Widget build(BuildContext context) => Cartao(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => aoAlternar(!aberto),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: cor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
                  child: Icon(icone, size: 19, color: cor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    if (resumo != null && resumo!.isNotEmpty)
                      Text(resumo!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                  ]),
                ),
                ?acao,
                AnimatedRotation(
                  turns: aberto ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(Icons.expand_more_rounded, color: CoresRenova.apagado),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: aberto
                ? Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: child)
                : const SizedBox(width: double.infinity),
          ),
        ]),
      );
}

/// "Deslize para concluir": arrastar a bolinha até o fim. Um toque sem querer
/// não dispara nada (ações importantes: concluir, enviar).
class DeslizarParaConfirmar extends StatefulWidget {
  final String texto;
  final IconData icone;
  final Future<void> Function() aoConfirmar;
  final Color cor;
  final bool ativo;

  const DeslizarParaConfirmar({
    super.key,
    required this.texto,
    required this.aoConfirmar,
    this.icone = Icons.check_rounded,
    this.cor = CoresRenova.laranja,
    this.ativo = true,
  });

  @override
  State<DeslizarParaConfirmar> createState() => _DeslizarParaConfirmarState();
}

class _DeslizarParaConfirmarState extends State<DeslizarParaConfirmar> {
  double _x = 0;
  bool _trabalhando = false;

  static const _bola = 56.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final max = c.maxWidth - _bola - 8;
        final progresso = max <= 0 ? 0.0 : (_x / max).clamp(0.0, 1.0);
        return Container(
          height: _bola + 8,
          decoration: BoxDecoration(
            color: Color.lerp(widget.cor.withValues(alpha: 0.14), widget.cor, progresso),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Stack(alignment: Alignment.centerLeft, children: [
            Center(
              child: Opacity(
                opacity: 1 - progresso,
                child: Text(_trabalhando ? 'Aguarde…' : widget.texto,
                    style: TextStyle(color: widget.cor, fontWeight: FontWeight.w700, fontSize: 15)),
              ),
            ),
            Positioned(
              left: 4 + _x,
              child: GestureDetector(
                onHorizontalDragUpdate: !widget.ativo || _trabalhando
                    ? null
                    : (d) => setState(() => _x = (_x + d.delta.dx).clamp(0, max)),
                onHorizontalDragEnd: !widget.ativo || _trabalhando
                    ? null
                    : (_) async {
                        if (_x >= max * 0.92) {
                          setState(() {
                            _x = max;
                            _trabalhando = true;
                          });
                          try {
                            await widget.aoConfirmar();
                          } finally {
                            if (mounted) {
                              setState(() {
                                _trabalhando = false;
                                _x = 0;
                              });
                            }
                          }
                        } else {
                          setState(() => _x = 0);
                        }
                      },
                child: Container(
                  width: _bola,
                  height: _bola,
                  decoration: BoxDecoration(
                    color: widget.ativo ? widget.cor : CoresRenova.apagado,
                    shape: BoxShape.circle,
                    boxShadow: sombraSuave,
                  ),
                  child: _trabalhando
                      ? const Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                      : Icon(progresso > 0.9 ? widget.icone : Icons.chevron_right_rounded, color: Colors.white, size: 28),
                ),
              ),
            ),
          ]),
        );
      });
}
