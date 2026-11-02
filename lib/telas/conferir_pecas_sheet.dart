import 'package:flutter/material.dart';

import '../dominio/comparacao_saida.dart';
import '../dominio/componentes.dart';
import '../tema.dart';
import 'ui.dart';

/// Saída: confere cada peça da entrada (quantas há, lâmpadas queimadas, estado, marca)
/// e a área revestida; devolve os apontamentos prontos ("[motivo], [reparo].").
class ConferirPecasSheet extends StatefulWidget {
  final String nomeItem;
  final List<Componente> pecas;
  final Map<String, Object?> fichaEntrada;

  const ConferirPecasSheet({super.key, required this.nomeItem, required this.pecas, required this.fichaEntrada});

  @override
  State<ConferirPecasSheet> createState() => _ConferirPecasSheetState();
}

class _ConferirPecasSheetState extends State<ConferirPecasSheet> {
  late List<PecaNaSaida> _pecas = [for (final c in widget.pecas) PecaNaSaida.igual(c)];
  late String _revEstado = '${widget.fichaEntrada['rev_estado'] ?? ''}';
  late String _revRejunte = '${widget.fichaEntrada['rev_rejunte'] ?? ''}';

  bool get _temRevestimento => '${widget.fichaEntrada['rev_onde'] ?? ''}'.trim().isNotEmpty;

  List<String> get _apontamentos => [
        ...apontamentosDasPecas(_pecas, nomeItem: widget.nomeItem),
        ...apontamentosDoRevestimento(widget.fichaEntrada,
            estado: _revEstado, rejunte: _revRejunte, nomeItem: widget.nomeItem),
      ];

  void _mudar(int i, PecaNaSaida p) => setState(() => _pecas = [..._pecas]..[i] = p);

  Widget _contador(String rotulo, int valor, int max, ValueChanged<int> mudar) => Row(children: [
        Expanded(child: Text(rotulo, style: const TextStyle(fontSize: 13))),
        IconButton(onPressed: valor > 0 ? () => mudar(valor - 1) : null, icon: const Icon(Icons.remove_rounded)),
        SizedBox(width: 28, child: Text('$valor', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
        IconButton(onPressed: valor < max ? () => mudar(valor + 1) : null, icon: const Icon(Icons.add_rounded)),
      ]);

  Widget _estados(List<String> opcoes, String valor, ValueChanged<String> mudar) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final o in opcoes)
          ChoiceChip(
            label: Text(o, style: const TextStyle(fontSize: 12)),
            selected: o == valor,
            showCheckmark: false,
            onSelected: (_) => mudar(o),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final apont = _apontamentos;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text('Conferir com a entrada · ${widget.nomeItem}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Comece tudo igual à entrada; mude só o que está diferente.',
                style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
            for (final (i, p) in _pecas.indexed) ...[
              const Divider(height: 22),
              Text(p.entrada.resumo, style: const TextStyle(fontWeight: FontWeight.w700)),
              _contador('Quantas há agora', p.presentes, p.entrada.quantidade, (v) => _mudar(i, p.com(presentes: v))),
              if (ehIluminacao(p.entrada.nome) && p.entrada.lampada != semLampada)
                _contador('Lâmpadas queimadas agora', p.queimadas,
                    p.entrada.lampadas > 0 ? p.entrada.lampadas * p.entrada.quantidade : 99, (v) => _mudar(i, p.com(queimadas: v))),
              if (p.entrada.conservacao.isNotEmpty) ...[
                const SizedBox(height: 4),
                _estados(conservacaoComponente, p.estado, (v) => _mudar(i, p.com(estado: v))),
              ],
              if (p.entrada.marca.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, children: [
                  ChoiceChip(
                    label: Text('Marca ${p.entrada.marca}'),
                    selected: p.marca == p.entrada.marca,
                    onSelected: (_) => _mudar(i, p.com(marca: p.entrada.marca)),
                  ),
                  ChoiceChip(
                    label: const Text('Outra / sem marca'),
                    selected: p.marca != p.entrada.marca,
                    onSelected: (_) => _mudar(i, p.com(marca: '')),
                  ),
                ]),
              ],
            ],
            if (_temRevestimento) ...[
              const Divider(height: 22),
              Text('Área revestida · ${widget.fichaEntrada['rev_onde']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Rotulo('Estado agora'),
              _estados(const ['novo', 'em bom estado', 'com desgastes', 'danificado'], _revEstado, (v) => setState(() => _revEstado = v)),
              const SizedBox(height: 8),
              const Rotulo('Rejunte agora'),
              _estados(const ['novo', 'em bom estado', 'com desgastes', 'escurecido', 'faltando'], _revRejunte,
                  (v) => setState(() => _revRejunte = v)),
            ],
            const Divider(height: 22),
            if (apont.isEmpty)
              Text('Nada diferente da entrada.', style: TextStyle(color: CoresRenova.apagado))
            else
              for (final a in apont)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.warning_amber_rounded, size: 16, color: CoresRenova.pendente),
                    const SizedBox(width: 6),
                    Expanded(child: Text(a, style: const TextStyle(fontSize: 13))),
                  ]),
                ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: apont.isEmpty ? null : () => Navigator.pop(context, apont),
              icon: const Icon(Icons.playlist_add_check_rounded),
              label: Text(apont.length == 1 ? 'Usar o apontamento' : 'Usar os ${apont.length} apontamentos'),
            ),
          ]),
        ),
      ),
    );
  }
}
