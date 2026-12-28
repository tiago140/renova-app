import 'dart:io';

import 'package:flutter/material.dart';

import '../dados/cofre_fotos.dart';
import '../dados/sessao.dart';
import '../dados/sincronizacao.dart';
import '../dominio/faixa_envio.dart';
import '../tema.dart';
import 'desempenho_envio.dart';
import 'login_page.dart';

/// Peças de tela do envio para a nuvem: selo da vistoria, painel com o resumo
/// da fila e a foto que aparece mesmo quando ainda está só no servidor.

/// Cor e ícone do estado (verde = tudo lá; laranja = erro; azul = enviando).
({Color cor, IconData icone}) _visual(EstadoNuvem e) {
  if (!e.logado) return (cor: CoresRenova.apagado, icone: Icons.cloud_off_outlined);
  if (e.completo) return (cor: CoresRenova.ok, icone: Icons.cloud_done_outlined);
  // Fotos no servidor e vistoria não: laranja de aviso, nunca verde (21/12/2026).
  if (e.soFotosNaNuvem) return (cor: CoresRenova.laranja, icone: Icons.cloud_off_outlined);
  if (e.erros > 0) return (cor: CoresRenova.laranja, icone: Icons.cloud_off_outlined);
  return (cor: CoresRenova.azul, icone: Icons.cloud_upload_outlined);
}

String _textoSelo(EstadoNuvem e) {
  if (!e.logado) return 'Entre para enviar';
  // "Na nuvem" só quando a VISTORIA está confirmada no servidor, não só as fotos
  // (21/12/2026): era isto que mostrava "Na nuvem 83/83" com a vistoria perdida.
  if (e.soFotosNaNuvem) return 'Falta a vistoria! ${e.confirmadas}/${e.total} fotos';
  if (e.total == 0) return e.completo ? 'Na nuvem' : 'Enviando…';
  if (!e.dadosConfirmados) return 'Enviando… ${e.confirmadas}/${e.total}';
  return 'Na nuvem ${e.confirmadas}/${e.total}';
}

/// Faixa de envio (Tiago, 22/12/2026), fixa no alto da vistoria e do Início: subindo, tudo no sistema ou parado
/// (e por quê). Sem login aparece em vermelho e abre a tela de entrar. [vistoriaId] nulo = o celular inteiro.
class FaixaDeEnvio extends StatelessWidget {
  final String? vistoriaId;

  /// No Início: só aparece se o envio parou ou falta entrar. Subindo ou pronto, quem diz é a aba Envio.
  final bool soProblema;
  final VoidCallback? aoTocar;

  const FaixaDeEnvio({super.key, this.vistoriaId, this.soProblema = false, this.aoTocar});

  @override
  Widget build(BuildContext context) {
    final id = vistoriaId;
    return ValueListenableBuilder<EstadoNuvem>(
      valueListenable: id == null ? Sincronizacao.instancia.estado : Sincronizacao.instancia.estadoDa(id),
      // Fila ainda não lida (app abrindo) com login: espera, para não piscar "sem login".
      builder: (context, e, _) =>
          identical(e, EstadoNuvem.vazio) && Sessao.logado
              ? const SizedBox.shrink()
              : FaixaDeEnvioVisual(e, soProblema: soProblema, aoVer: aoTocar),
    );
  }
}

/// O desenho da faixa para um [EstadoNuvem] (separado para os testes e os prints).
class FaixaDeEnvioVisual extends StatelessWidget {
  final EstadoNuvem e;

  final bool soProblema;
  final VoidCallback? aoVer;

  const FaixaDeEnvioVisual(this.e, {super.key, this.soProblema = false, this.aoVer});

  Future<void> _tocar(BuildContext context, AcaoFaixa acao) async {
    switch (acao) {
      case AcaoFaixa.entrar:
        // O login pode só não ter aberto com o app: tenta recuperar antes de pedir a senha.
        await Sessao.recuperar();
        if (Sessao.logado) {
          await Sincronizacao.instancia.tentarAgora();
        } else if (context.mounted) {
          await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LoginPage(emailInicial: Sessao.email)));
        }
      case AcaoFaixa.tentar:
        await Sincronizacao.instancia.tentarAgora();
      case AcaoFaixa.nenhuma:
        aoVer != null ? aoVer!() : await abrirTelaNuvem(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = faixaEnvio(
      logado: e.logado,
      registrada: e.registrada,
      total: e.total,
      confirmadas: e.confirmadas,
      textosNoSistema: e.dadosConfirmados,
      completo: e.completo,
      semRede: e.semRede,
      esperandoWifi: e.esperandoWifi,
      falhou: e.erros > 0 && e.enviando == 0,
    );
    if (f == null) return const SizedBox.shrink();
    if (soProblema && (f.tom == TomFaixa.subindo || f.tom == TomFaixa.noSistema)) return const SizedBox.shrink();
    final (cor, icone) = switch (f.tom) {
      TomFaixa.subindo => (CoresRenova.azulForte, Icons.cloud_upload_rounded),
      TomFaixa.noSistema => (CoresRenova.okForte, Icons.cloud_done_rounded),
      TomFaixa.parado => (const Color(0xFF9A4A00), Icons.cloud_off_rounded),
      TomFaixa.semLogin => (CoresRenova.pendenteForte, Icons.no_accounts_rounded),
      TomFaixa.semSinal => (CoresRenova.apagado, Icons.cloud_off_rounded),
    };
    // Terminou: uma linha discreta. Cor cheia só quando está subindo ou precisa do vistoriador (docs/VISUAL.md).
    if (f.tom == TomFaixa.noSistema || f.tom == TomFaixa.semSinal) {
      final forte = f.tom == TomFaixa.noSistema ? CoresRenova.ok : CoresRenova.apagado;
      return Semantics(
        liveRegion: true,
        button: true,
        child: InkWell(
          onTap: () => _tocar(context, f.acao),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
            child: Row(children: [
              Icon(icone, color: forte, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: f.titulo, style: TextStyle(color: forte, fontWeight: FontWeight.w700)),
                    TextSpan(text: ' · ${f.apoio}', style: TextStyle(color: CoresRenova.apagado)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ]),
          ),
        ),
      );
    }
    return Semantics(
      liveRegion: true,
      button: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
        child: Material(
          color: cor,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _tocar(context, f.acao),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(children: [
                  if (f.tom == TomFaixa.subindo)
                    const SizedBox(
                        width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  else
                    Icon(icone, color: Colors.white, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.titulo,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                      Text(f.apoio, style: const TextStyle(color: Colors.white, fontSize: 12)),
                    ]),
                  ),
                  if (f.acao != AcaoFaixa.nenhuma) const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ]),
              ),
              if (f.fracao != null && f.tom != TomFaixa.noSistema)
                LinearProgressIndicator(
                    value: f.fracao, minHeight: 5, color: Colors.white, backgroundColor: Colors.white.withValues(alpha: 0.25)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Envio da vistoria em destaque (18/12/2026), dentro de "Finalizar": barra, "X de Y fotos" e uma frase
/// clara do que fazer (continuar usando o app; nada se perde). Some enquanto a vistoria não entrou na fila.
class ProgressoEnvio extends StatelessWidget {
  final String vistoriaId;

  const ProgressoEnvio(this.vistoriaId, {super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<EstadoNuvem>(
        valueListenable: Sincronizacao.instancia.estadoDa(vistoriaId),
        builder: (context, e, _) {
          if (!e.logado || !e.registrada) return const SizedBox.shrink();
          final v = _visual(e);
          // Fotos no servidor e a vistoria não: aviso claro, nunca "Tudo enviado" (21/12/2026).
          final titulo = e.completo
              ? 'Tudo enviado'
              : e.soFotosNaNuvem
                  ? 'As fotos subiram; a VISTORIA ainda não'
                  : e.erros > 0
                      ? 'Envio com falha, tentando de novo'
                      : 'Enviando ${e.confirmadas} de ${e.total} fotos';
          final apoio = e.completo
              ? 'A vistoria já está com a Renova.'
              : e.soFotosNaNuvem
                  ? 'Não apague nada e não desinstale o app. Toque em Sincronizar e avise o escritório: '
                      'o app continua tentando sozinho até a vistoria chegar.'
                  : e.erros > 0
                      ? 'Nada foi perdido: as fotos ficam guardadas e sobem sozinhas quando a conexão voltar.'
                      : 'Pode continuar usando o app. As fotos que faltam sobem sozinhas.';
          return Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: v.cor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: v.cor.withValues(alpha: 0.35)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(v.icone, color: v.cor, size: 22),
                const SizedBox(width: 8),
                Expanded(child: Text(titulo, style: TextStyle(fontWeight: FontWeight.w700, color: v.cor))),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: e.fracao.clamp(0.0, 1.0), minHeight: 8, color: v.cor, backgroundColor: v.cor.withValues(alpha: 0.15)),
              ),
              const SizedBox(height: 6),
              Text(apoio, style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
            ]),
          );
        },
      );
}

/// Selo "Na nuvem 38/40" da vistoria: gira enquanto envia, verde com tudo
/// confirmado, laranja com erro. Tocar mostra o motivo e "Tentar agora".
class SeloNuvem extends StatelessWidget {
  final String vistoriaId;

  const SeloNuvem(this.vistoriaId, {super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<EstadoNuvem>(
        valueListenable: Sincronizacao.instancia.estadoDa(vistoriaId),
        builder: (context, e, _) {
          if (e.logado && !e.registrada) return const SizedBox.shrink();
          final v = _visual(e);
          return Material(
            color: v.cor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _mostrarDetalhes(context, e),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (e.logado && e.enviando > 0)
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.8, color: v.cor),
                    )
                  else
                    Icon(v.icone, size: 14, color: v.cor),
                  const SizedBox(width: 5),
                  Text(
                    _textoSelo(e),
                    style: TextStyle(color: v.cor, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.3),
                  ),
                ]),
              ),
            ),
          );
        },
      );

  void _mostrarDetalhes(BuildContext context, EstadoNuvem e) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: ValueListenableBuilder<EstadoNuvem>(
            valueListenable: Sincronizacao.instancia.estadoDa(vistoriaId),
            builder: (context, atual, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Envio desta vistoria',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: CoresRenova.tinta)),
                const SizedBox(height: 12),
                _ResumoEstado(atual),
                const SizedBox(height: 16),
                if (atual.logado && !atual.completo)
                  FilledButton.icon(
                    onPressed: () => Sincronizacao.instancia.tentarAgora(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tentar agora'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de progresso + frase + motivos dos erros.
class _ResumoEstado extends StatelessWidget {
  final EstadoNuvem e;

  const _ResumoEstado(this.e);

  @override
  Widget build(BuildContext context) {
    final v = _visual(e);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(v.icone, color: v.cor, size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            e.mensagem.isEmpty ? 'Nada para enviar' : e.mensagem,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: CoresRenova.tinta),
          ),
        ),
      ]),
      if (e.total > 0) ...[
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: e.fracao,
            minHeight: 8,
            color: v.cor,
            backgroundColor: CoresRenova.linha,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${e.confirmadas} de ${e.total} fotos e vídeos confirmados no servidor',
          style: TextStyle(fontSize: 13, color: CoresRenova.apagado),
        ),
      ],
      for (final m in e.motivos.take(4))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline, size: 18, color: CoresRenova.laranja),
            const SizedBox(width: 6),
            Expanded(child: Text(m, style: TextStyle(fontSize: 13, color: CoresRenova.tinta))),
          ]),
        ),
      if (e.logado && !e.completo)
        Padding(
          padding: EdgeInsets.only(top: 10),
          child: Text(
            'Nenhuma foto se perde: tudo fica guardado no celular e o envio recomeça sozinho de onde parou.',
            style: TextStyle(fontSize: 12, color: CoresRenova.apagado),
          ),
        ),
    ]);
  }
}

/// Resumo da fila do celular inteiro, "Tentar agora" e a escolha Wi-Fi/4G.
class PainelNuvem extends StatefulWidget {
  const PainelNuvem({super.key});

  @override
  State<PainelNuvem> createState() => _PainelNuvemState();
}

class _PainelNuvemState extends State<PainelNuvem> {
  bool _tentando = false;

  Future<void> _tentar() async {
    setState(() => _tentando = true);
    try {
      await Sincronizacao.instancia.tentarAgora();
    } finally {
      if (mounted) setState(() => _tentando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Sincronizacao.instancia;
    return ValueListenableBuilder<EstadoNuvem>(
      valueListenable: s.estado,
      builder: (context, e, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: CoresRenova.painel, borderRadius: BorderRadius.circular(20)),
            child: _ResumoEstado(e),
          ),
          if (e.logado && e.pendentes > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Faltam ${e.pendentes} ${e.pendentes == 1 ? 'item' : 'itens'} na fila'
              '${e.erros > 0 ? ' (${e.erros} com erro)' : ''}.',
              style: TextStyle(fontSize: 13, color: CoresRenova.apagado),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _tentando || !e.logado ? null : _tentar,
            icon: _tentando
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.refresh),
            label: Text(e.logado ? 'Tentar agora' : 'Entre para enviar'),
          ),
          const SizedBox(height: 12),
          const PainelDesempenho(),
          const SizedBox(height: 12),
          // Material (e não Container com cor) para o SwitchListTile pintar o toque.
          Material(
            color: CoresRenova.painel,
            borderRadius: BorderRadius.circular(20),
            child: StatefulBuilder(
              builder: (context, atualizar) => SwitchListTile(
                value: s.soWifi,
                onChanged: (v) {
                  s.soWifi = v;
                  atualizar(() {});
                },
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                title: Text('Enviar fotos só no Wi-Fi',
                    style: TextStyle(fontWeight: FontWeight.w600, color: CoresRenova.tinta)),
                subtitle: Text(
                  s.soWifi
                      ? 'Fotos e vídeos esperam o Wi-Fi. O texto da vistoria sobe sempre.'
                      : 'Usa Wi-Fi e 4G (recomendado: as fotos ficam seguras mais cedo).',
                  style: TextStyle(fontSize: 12, color: CoresRenova.apagado),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'As fotos viajam criptografadas (HTTPS) e ficam guardadas criptografadas no servidor da Renova. '
            'Com o app fechado o envio continua por um tempo; ao abrir o app, recomeça de onde parou.',
            style: TextStyle(fontSize: 12, color: CoresRenova.apagado),
          ),
        ],
      ),
    );
  }
}

/// Tela cheia com o [PainelNuvem].
Future<void> abrirTelaNuvem(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Envio para a nuvem')),
          body: const SafeArea(
            child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 8, 16, 24), child: PainelNuvem()),
          ),
        ),
      ),
    );

/// Foto (ou miniatura) que está no celular ou só no servidor (vistoria baixada
/// de outro celular): mostra na hora se está aqui; senão baixa e mostra.
class ImagemFoto extends StatefulWidget {
  final FotoSalva foto;
  final bool miniatura;
  final BoxFit fit;
  final double? width;
  final double? height;

  const ImagemFoto(this.foto, {super.key, this.miniatura = false, this.fit = BoxFit.cover, this.width, this.height});

  @override
  State<ImagemFoto> createState() => _ImagemFotoState();
}

class _ImagemFotoState extends State<ImagemFoto> {
  Future<File?>? _arquivo;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(ImagemFoto antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.foto.id != widget.foto.id || antigo.miniatura != widget.miniatura) _carregar();
  }

  void _carregar() {
    _arquivo = widget.foto.ehVideo ? null : Sincronizacao.instancia.garantirArquivo(widget.foto, miniatura: widget.miniatura);
  }

  Widget _caixa(Widget filho) => Container(
        width: widget.width,
        height: widget.height,
        color: CoresRenova.fundo,
        alignment: Alignment.center,
        child: filho,
      );

  @override
  Widget build(BuildContext context) {
    if (widget.foto.ehVideo) {
      return _caixa(Icon(Icons.play_circle_outline, color: CoresRenova.apagado, size: 32));
    }
    return FutureBuilder<File?>(
      future: _arquivo,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          // Foto inteira ainda descendo: mostra a miniatura que já está no celular (nunca fica em branco).
          final mini = widget.miniatura ? null : Sincronizacao.instancia.arquivoLocal(widget.foto, miniatura: true);
          if (mini != null) {
            return Stack(alignment: Alignment.center, children: [
              Image.file(mini, fit: widget.fit, width: widget.width, height: widget.height, gaplessPlayback: true,
                  errorBuilder: (context, _, _) => _caixa(const SizedBox.shrink())),
              SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: CoresRenova.linha)),
            ]);
          }
          return _caixa(SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: CoresRenova.linha),
          ));
        }
        final f = snap.data;
        if (f == null) return _erro();
        return Image.file(
          f,
          fit: widget.fit,
          width: widget.width,
          height: widget.height,
          cacheWidth: widget.miniatura ? ladoMiniatura * 2 : null,
          gaplessPlayback: true,
          errorBuilder: (context, _, _) => _erro(),
        );
      },
    );
  }

  Widget _erro() => _caixa(
        InkWell(
          onTap: () => setState(_carregar),
          child: Padding(
            padding: EdgeInsets.all(6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.cloud_off_outlined, color: CoresRenova.apagado, size: 22),
              SizedBox(height: 2),
              Text('Toque para tentar',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: CoresRenova.apagado)),
            ]),
          ),
        ),
      );
}
