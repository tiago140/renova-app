import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/sessao.dart';
import '../dominio/modelos.dart';
import '../dominio/organizacao.dart';
import '../tema.dart';
import 'ui.dart';

/// Vistoria do mesmo imóvel guardada no servidor.
class VistoriaDoImovel {
  final String id;
  final TipoVistoria? tipo;
  final String endereco;
  final DateTime? data;
  final String vistoriador;
  final bool temDados;

  const VistoriaDoImovel({
    required this.id,
    this.tipo,
    this.endereco = '',
    this.data,
    this.vistoriador = '',
    this.temDados = true,
  });

  factory VistoriaDoImovel.deJson(Map<String, Object?> j) => VistoriaDoImovel(
        id: '${j['id']}',
        tipo: TipoVistoria.values.asNameMap()[j['tipo']],
        endereco: (j['endereco'] as String?) ?? '',
        data: j['data'] == null ? null : DateTime.tryParse('${j['data']}')?.toLocal(),
        vistoriador: (j['vistoriador'] as String?) ?? '',
        temDados: j['tem_snapshot'] != false,
      );

  bool get serveDeEntrada => tipo == TipoVistoria.entrada || tipo == TipoVistoria.constatacao;
}

/// "Histórico deste imóvel" (aba Geral): vistorias do servidor com endereço
/// parecido. Sem internet ou sem login vira uma linha discreta.
class HistoricoImovel extends StatefulWidget {
  final Vistoria vistoria;

  /// Saída sem entrada: tocar numa entrada/constatação oferece "Usar como entrada".
  final Future<void> Function(String idRemoto)? aoUsarComoEntrada;

  const HistoricoImovel({super.key, required this.vistoria, this.aoUsarComoEntrada});

  @override
  State<HistoricoImovel> createState() => _HistoricoImovelState();
}

class _HistoricoImovelState extends State<HistoricoImovel> {
  List<VistoriaDoImovel>? _lista;

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  Future<void> _buscar() async {
    final busca = buscaDoImovel(widget.vistoria.endereco);
    if (!Sessao.iniciada || !Sessao.logado) {
      setState(() => _lista = const []);
      return;
    }
    if (busca.length < 4) {
      setState(() => _lista = const []);
      return;
    }
    try {
      final r = await Supabase.instance.client
          .rpc('app_historico_imovel', params: {'busca': busca})
          .timeout(const Duration(seconds: 15));
      final lista = [
        if (r is List)
          for (final l in r) VistoriaDoImovel.deJson((l as Map).cast<String, Object?>()),
      ].where((h) => h.id != widget.vistoria.id).toList();
      if (mounted) setState(() => _lista = lista);
    } catch (_) {
      if (mounted) setState(() => _lista = const []);
    }
  }

  Future<void> _tocar(VistoriaDoImovel h) async {
    final usar = widget.aoUsarComoEntrada;
    if (usar == null || !h.serveDeEntrada || !h.temDados) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usar como entrada?'),
        content: Text('${rotuloTipo(h.tipo!)} de ${h.data == null ? '—' : formatarData(h.data!)}'
            '${h.vistoriador.isEmpty ? '' : ' · ${h.vistoriador}'}.\n\n'
            'A saída nasce com os ambientes e itens dela.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Usar como entrada')),
        ],
      ),
    );
    if (ok == true) await usar(h.id);
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    // Carregando, sem login, sem internet ou sem outras vistorias: não ocupa espaço.
    if (lista == null || lista.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Rotulo('Histórico deste imóvel'),
      if (lista.isEmpty)
        Text('Nenhuma outra vistoria deste endereço no servidor.',
            style: TextStyle(fontSize: 13, color: CoresRenova.apagado))
      else
        Cartao(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final h in lista.take(8))
              InkWell(
                onTap: () => _tocar(h),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  child: Row(children: [
                    if (h.tipo != null)
                      Selo(rotuloTipo(h.tipo!).toUpperCase(), cor: corDoTipo(h.tipo!))
                    else
                      Selo('VISTORIA', cor: CoresRenova.apagado),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                            [if (h.data != null) formatarData(h.data!), if (h.vistoriador.isNotEmpty) h.vistoriador]
                                .join(' · '),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        Text(h.endereco,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
                      ]),
                    ),
                    if (widget.aoUsarComoEntrada != null && h.serveDeEntrada && h.temDados)
                      Icon(Icons.download_rounded, color: CoresRenova.azul, size: 20),
                  ]),
                ),
              ),
          ]),
        ),
    ]);
  }
}
