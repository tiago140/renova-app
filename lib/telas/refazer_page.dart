import 'package:flutter/material.dart';

import '../dados/painel_remoto.dart';
import '../dominio/modelos.dart';
import '../dominio/revisao.dart';
import '../main.dart';
import '../tema.dart';
import 'ui.dart';
import 'vistoria_page.dart';

/// Pedidos de refazer do escritório (rv_app_refazer) para uma vistoria já
/// enviada: ambiente/item e o motivo. "Reabrir para ajuste" libera só esses
/// itens; o resto da vistoria continua como foi enviado.
class RefazerPage extends StatefulWidget {
  final Servicos servicos;
  final String vistoriaId;

  const RefazerPage({super.key, required this.servicos, required this.vistoriaId});

  @override
  State<RefazerPage> createState() => _RefazerPageState();
}

class _RefazerPageState extends State<RefazerPage> {
  Vistoria? _vistoria;
  SituacaoRevisao? _situacao;
  List<PedidoRefazer> _pedidos = const [];
  bool _carregando = true;

  /// Nulo = lista atualizada do painel agora; texto = mostrando a cópia do celular.
  String? _aviso;

  @override
  void initState() {
    super.initState();
    _carregar(remoto: true);
  }

  Future<void> _carregar({bool remoto = false}) async {
    final b = widget.servicos.banco;
    await _lerLocal();
    if (!remoto) return;
    final remotos = await PainelRemoto.refazer(widget.vistoriaId);
    if (remotos != null) await b.salvarPedidosRefazer(widget.vistoriaId, remotos);
    if (!mounted) return;
    setState(() {
      _aviso = remotos == null ? 'Sem conexão com o painel — mostrando os pedidos salvos no celular.' : null;
    });
    await _lerLocal();
    if (mounted) setState(() => _carregando = false);
  }

  Future<void> _lerLocal() async {
    final b = widget.servicos.banco;
    final v = await b.vistoria(widget.vistoriaId);
    final s = (await b.situacoes())[v.id];
    final pedidos = await b.pedidosRefazer(v.id);
    if (mounted) setState(() => (_vistoria = v, _situacao = s, _pedidos = pedidos));
  }

  Future<void> _reabrir() async {
    final b = widget.servicos.banco;
    await b.reabrirParaAjuste(widget.vistoriaId);
    if (!mounted) return;
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => VistoriaPage(servicos: widget.servicos, vistoriaId: widget.vistoriaId)));
    if (!mounted) return;
    await _lerLocal();
    // Ajustes enviados: nada mais a fazer aqui.
    if (mounted && pedidosEmAberto(_pedidos) == 0) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final v = _vistoria;
    final abertos = pedidosEmAberto(_pedidos);
    final emAjuste = _pedidos.any((p) => p.estado == EstadoPedido.aberto);
    final codigo = v == null ? null : codigoParaMostrar(v, _situacao);
    return Scaffold(
      body: SafeArea(
        child: v == null
            ? const Center(child: CircularProgressIndicator())
            : Column(children: [
                Cabecalho(
                  titulo: v.endereco,
                  selo: Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Selo(rotuloTipo(v.tipo).toUpperCase(), cor: corDoTipo(v.tipo)),
                    if (codigo != null) SeloCodigo(codigo),
                  ]),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _carregar(remoto: true),
                    color: CoresRenova.laranja,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                      children: [
                        if (_carregando && _pedidos.isEmpty) const LinearProgressIndicator(color: CoresRenova.laranja),
                        if (_aviso != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Selo(_aviso!, cor: CoresRenova.aviso, icone: Icons.cloud_off_rounded, quebra: true),
                          ),
                        _resumo(abertos, emAjuste),
                        const SizedBox(height: 14),
                        if (_pedidos.isNotEmpty) Rotulo('Pedidos do escritório · ${_pedidos.length}'),
                        for (final p in _pedidos)
                          Padding(padding: const EdgeInsets.only(bottom: 10), child: _cartao(p)),
                        if (_pedidos.isEmpty && !_carregando)
                          Cartao(
                            child: Text(
                              (_situacao?.refazerPendentes ?? 0) > 0
                                  ? 'O painel tem ${_situacao!.refazerPendentes} pedidos, mas a lista não chegou. Conecte-se e puxe para atualizar.'
                                  : 'Nada para refazer nesta vistoria.',
                              style: TextStyle(color: CoresRenova.apagado),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ]),
      ),
      bottomNavigationBar: abertos == 0
          ? null
          : BarraFlutuante(children: [
              AcaoBarra(emAjuste ? Icons.edit_rounded : Icons.lock_open_rounded,
                  emAjuste ? 'Continuar ajuste' : 'Reabrir para ajuste', _reabrir,
                  destaque: true),
            ]),
    );
  }

  Widget _resumo(int abertos, bool emAjuste) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: abertos > 0 ? CoresRenova.pendenteSuave : CoresRenova.azulSuave,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(abertos > 0 ? Icons.replay_rounded : Icons.cloud_done_rounded,
              color: abertos > 0 ? CoresRenova.pendente : CoresRenova.azul, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                abertos > 0
                    ? (emAjuste ? 'Em ajuste · $abertos ${abertos == 1 ? 'item' : 'itens'}' : 'Refazer · $abertos ${abertos == 1 ? 'item' : 'itens'}')
                    : 'Ajustes enviados',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700, color: abertos > 0 ? CoresRenova.pendente : CoresRenova.azul),
              ),
              const SizedBox(height: 4),
              Text(
                abertos > 0
                    ? 'O escritório pediu para refazer só estes pontos. Ao reabrir, apenas eles podem ser editados e '
                        'fotografados; o restante fica como foi enviado.'
                    : 'Os ajustes estão subindo. O escritório é avisado assim que tudo chegar.',
                style: TextStyle(fontSize: 13, height: 1.35, color: CoresRenova.tinta),
              ),
            ]),
          ),
        ]),
      );

  Widget _cartao(PedidoRefazer p) {
    final (rotulo, cor) = switch (p.estado) {
      EstadoPedido.pendente => ('PEDIDO', CoresRenova.pendente),
      EstadoPedido.aberto => ('EM AJUSTE', CoresRenova.laranjaEscuro),
      EstadoPedido.enviado => ('ENVIADO', CoresRenova.azul),
      EstadoPedido.feito => ('FEITO', CoresRenova.ok),
    };
    return Cartao(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 6,
            decoration: BoxDecoration(color: cor, borderRadius: const BorderRadius.horizontal(left: Radius.circular(20))),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(p.titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  const SizedBox(width: 8),
                  Selo(rotulo, cor: cor),
                ]),
                const SizedBox(height: 6),
                Text(p.motivo.isEmpty ? 'Sem motivo informado.' : p.motivo,
                    style: TextStyle(fontSize: 14, height: 1.35, color: CoresRenova.tinta)),
                if (p.em != null) ...[
                  const SizedBox(height: 6),
                  Text('Pedido em ${formatarDataHora(p.em!)}', style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
