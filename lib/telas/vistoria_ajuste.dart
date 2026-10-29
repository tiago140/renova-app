part of 'vistoria_page.dart';

// Vistoria concluída "em ajuste": o escritório pediu para refazer alguns itens
// (rv_refazer). Só esses itens abrem para editar e fotografar; o resto fica só
// leitura. "Enviar ajustes" fecha de novo, reenvia pela fila normal e avisa o
// painel (rv_app_refazer_feito) quando tudo tiver subido.

extension _VistoriaAjuste on _VistoriaPageState {
  bool get _emAjuste => _pedidosAjuste.isNotEmpty;

  /// Fora do ajuste tudo segue como antes; no ajuste só os itens pedidos.
  bool _podeEditar(Item i) => !_emAjuste || _liberados.containsKey(i.id);

  /// Avisa e devolve verdadeiro quando o item está travado no ajuste.
  bool _travadoNoAjuste([Item? i]) {
    if (!_emAjuste || (i != null && _podeEditar(i))) return false;
    _avisar(i == null
        ? 'Em ajuste: só os itens pedidos pelo escritório podem ser alterados.'
        : '${i.nome} não foi pedido para refazer: fica como foi enviado.');
    return true;
  }

  /// Topo da aba Ambientes no ajuste: o que o escritório pediu, item a item.
  Widget _cartaoAjuste() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          decoration: BoxDecoration(
            color: CoresRenova.pendenteSuave,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: CoresRenova.pendente.withValues(alpha: 0.35)),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.replay_rounded, color: CoresRenova.pendente),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Em ajuste · ${_pedidosAjuste.length} ${_pedidosAjuste.length == 1 ? 'pedido' : 'pedidos'}',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CoresRenova.pendente)),
              ),
            ]),
            Padding(
              padding: EdgeInsets.only(top: 2, bottom: 6),
              child: Text('Refaça só o que o escritório pediu. Os outros itens ficam como foram enviados.',
                  style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
            ),
            for (final p in _pedidosAjuste)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _abrirPedido(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.subdirectory_arrow_right_rounded, size: 18, color: CoresRenova.pendente),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        if (p.motivo.isNotEmpty)
                          Text(p.motivo, style: TextStyle(fontSize: 13, height: 1.3, color: CoresRenova.tinta)),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
                  ]),
                ),
              ),
          ]),
        ),
      );

  /// Toque num pedido: abre o item (ou o ambiente, se foi o ambiente inteiro).
  void _abrirPedido(PedidoRefazer p) {
    final a = _ambientes.where((a) => a.id == p.ambienteId).firstOrNull;
    if (a == null) {
      _avisar('Ambiente não encontrado neste celular.');
      return;
    }
    final itens = _itens[a.id] ?? const <Item>[];
    final i = p.itemId == null ? itens.firstOrNull : itens.where((i) => i.id == p.itemId).firstOrNull;
    if (i == null) {
      _atualizar(() => _abertos.add(a.id));
      return;
    }
    _abrirItem(a, i);
  }

  Future<void> _enviarAjustes() async {
    final v = _vistoria;
    if (v == null || !_emAjuste) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.cloud_upload_rounded, color: CoresRenova.azul, size: 36),
        title: const Text('Enviar ajustes?'),
        content: Text('A vistoria volta a ficar fechada e '
            '${_pedidosAjuste.length == 1 ? 'o ajuste sobe' : 'os ${_pedidosAjuste.length} ajustes sobem'} '
            'para o escritório. O painel é avisado assim que tudo chegar.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Continuar ajustando')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enviar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final banco = widget.servicos.banco;
    await banco.marcarAjustesEnviados(v.id);
    // Reenvio pela fila normal (o snapshot mudou); depois avisa o painel item a item.
    unawaited(() async {
      try {
        await Sincronizacao.instancia.tentarAgora();
        await PainelRemoto.confirmarAjustes(banco, naNuvem: Sincronizacao.instancia.vistoriaTodaNaNuvem);
      } catch (_) {
        // Sem internet: o início confere de novo ao abrir, ao puxar a lista e ao sincronizar.
      }
    }());
    if (!mounted) return;
    final codigo = v.codigoRv == null ? '' : ' da ${v.codigoRv}';
    _avisar('Ajustes$codigo enviados. O escritório é avisado assim que tudo subir.');
    Navigator.pop(context);
  }
}
