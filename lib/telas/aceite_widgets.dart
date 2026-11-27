import 'package:flutter/material.dart';

import '../dados/aceite_agenda.dart';
import '../dados/agenda_remota.dart';
import '../tema.dart';
import 'ui.dart';

/// "Novas vistorias para aceitar": cartões com Aceitar / Recusar no topo da Agenda.
/// A vistoria só entra na agenda do vistoriador depois do aceite (dados/aceite_agenda.dart).
class SecaoAceite extends StatelessWidget {
  final List<AgendaItem> itens;
  final Future<void> Function(AgendaItem) aoAceitar;
  final Future<void> Function(AgendaItem) aoRecusar;

  /// Agendamentos com resposta em andamento (botões travados).
  final Set<String> ocupados;

  const SecaoAceite({super.key, required this.itens, required this.aoAceitar, required this.aoRecusar, this.ocupados = const {}});

  @override
  Widget build(BuildContext context) {
    if (itens.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 2),
        child: Rotulo('Novas vistorias para aceitar · ${itens.length}'),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          'O escritório agendou para você. Aceite para entrar na sua agenda ou recuse para a equipe escolher outro vistoriador.',
          style: TextStyle(fontSize: 12, color: CoresRenova.apagado),
        ),
      ),
      for (final a in itens)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CartaoAceite(item: a, ocupado: ocupados.contains(a.id), aoAceitar: () => aoAceitar(a), aoRecusar: () => aoRecusar(a)),
        ),
      const SizedBox(height: 6),
    ]);
  }
}

class CartaoAceite extends StatelessWidget {
  final AgendaItem item;
  final bool ocupado;
  final VoidCallback aoAceitar;
  final VoidCallback aoRecusar;

  const CartaoAceite({super.key, required this.item, required this.aoAceitar, required this.aoRecusar, this.ocupado = false});

  @override
  Widget build(BuildContext context) {
    final a = item;
    final cor = a.tipo.cor;
    final quando = [rotuloDia(a.dia), a.horario].where((s) => s.isNotEmpty).join(' · ');
    return Container(
      decoration: BoxDecoration(
        color: CoresRenova.painel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CoresRenova.laranja, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x1A0B1650), blurRadius: 16, offset: Offset(0, 6))],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Wrap: em celular estreito o código desce para a linha de baixo em vez de estourar o cartão.
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Selo('NOVA · AGUARDANDO VOCÊ', cor: Colors.white, fundo: CoresRenova.laranja, icone: Icons.notifications_active_rounded),
          if (a.codigo.isNotEmpty) SeloCodigo(a.codigo),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Selo(a.tipo.rotulo.toUpperCase(), cor: cor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(quando, style: TextStyle(fontWeight: FontWeight.w800, color: cor, fontSize: 16)),
          ),
        ]),
        const SizedBox(height: 8),
        Text(a.endereco, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        if (a.local.isNotEmpty) Text(a.local, style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
        if (a.imobiliaria.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(a.imobiliaria, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ],
        if (a.resumoPorte != null) ...[
          const SizedBox(height: 4),
          Text(a.resumoPorte!, style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
        ],
        if (a.obs.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: CoresRenova.fundo, borderRadius: BorderRadius.circular(12)),
            child: Text(a.obs, style: const TextStyle(fontSize: 13)),
          ),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 2,
            child: OutlinedButton(
              onPressed: ocupado ? null : aoRecusar,
              style: OutlinedButton.styleFrom(foregroundColor: CoresRenova.pendente, side: BorderSide(color: CoresRenova.pendente)),
              child: const Text('Recusar', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: FilledButton.icon(
              onPressed: ocupado ? null : aoAceitar,
              style: FilledButton.styleFrom(backgroundColor: CoresRenova.ok),
              icon: const Icon(Icons.check_rounded, size: 20),
              label: const Text('Aceitar'),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Folha curta com o motivo da recusa (Agenda cheia, Longe, Imprevisto, Outro + texto).
/// Devolve o motivo pronto para o painel, ou null se cancelou.
Future<String?> escolherMotivoRecusa(BuildContext context, AgendaItem a) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FolhaMotivoRecusa(item: a),
    );

class FolhaMotivoRecusa extends StatefulWidget {
  final AgendaItem item;

  const FolhaMotivoRecusa({super.key, required this.item});

  @override
  State<FolhaMotivoRecusa> createState() => _FolhaMotivoRecusaState();
}

class _FolhaMotivoRecusaState extends State<FolhaMotivoRecusa> {
  String? _opcao;
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  bool get _pronto => _opcao != null && (_opcao != 'Outro' || _texto.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final a = widget.item;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.block_rounded, color: CoresRenova.pendente),
          const SizedBox(width: 8),
          const Expanded(child: Text('Recusar esta vistoria?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 4),
        Text(
          '${a.tipo.rotulo} · ${[rotuloDia(a.dia), a.horario].where((s) => s.isNotEmpty).join(' ')} · ${a.endereco}',
          style: TextStyle(color: CoresRenova.apagado, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Text(
          'Ela volta para o painel e a equipe escolhe outro vistoriador. Diga o motivo:',
          style: TextStyle(color: CoresRenova.apagado, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in motivosRecusa)
              ChoiceChip(
                label: Text(m),
                selected: _opcao == m,
                showCheckmark: false,
                selectedColor: CoresRenova.pendente,
                labelStyle: TextStyle(
                  color: _opcao == m ? Colors.white : CoresRenova.tinta,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _opcao = m),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _texto,
          maxLines: 2,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: _opcao == 'Outro' ? 'Qual o motivo?' : 'Detalhe (opcional)',
            counterText: '',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar'))),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: _pronto ? () => Navigator.pop(context, montarMotivo(_opcao, _texto.text)) : null,
              style: FilledButton.styleFrom(backgroundColor: CoresRenova.pendente),
              icon: const Icon(Icons.close_rounded),
              label: const Text('Recusar vistoria'),
            ),
          ),
        ]),
      ]),
    );
  }
}
