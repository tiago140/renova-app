import 'package:flutter/material.dart';

import '../dominio/fichas.dart';
import '../dominio/modelos.dart';
import '../dominio/reparos.dart';
import '../main.dart';
import '../tema.dart';
import 'ui.dart';

const _reparosPadrao = [
  'Fazer pintura',
  'Fazer pintura na mesma cor',
  'Fazer reparo',
  'Fazer reparo e pintura',
  'Fazer faxina',
  'Trocar a lâmpada',
  'Fazer substituição',
  'Trocar torneira',
];

/// Último ambiente da vistoria: Sugestão de reparos. Todo defeito (texto, fotos,
/// ficha, componentes, IA) aparece aqui um a um; o vistoriador troca o reparo,
/// tira o que não é defeito ou acrescenta outro. O que a IA sugeriu fica guardado.
class ReparosPage extends StatefulWidget {
  final Servicos servicos;
  final Vistoria vistoria;
  final Future<void> Function(Ambiente a, Item i) abrirItem;

  const ReparosPage({super.key, required this.servicos, required this.vistoria, required this.abrirItem});

  @override
  State<ReparosPage> createState() => _ReparosPageState();
}

class _ReparosPageState extends State<ReparosPage> {
  List<Ambiente> _ambientes = const [];
  Map<String, List<Item>> _itens = const {};
  Map<String, List<String?>> _marcacoes = const {};
  bool _verRemovidos = false;
  bool _carregou = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final banco = widget.servicos.banco;
    final ambientes = await banco.ambientes(widget.vistoria.id);
    final itens = {for (final a in ambientes) a.id: await banco.itens(a.id)};
    final marcacoes = await banco.marcacoesPorItem(widget.vistoria.id);
    if (!mounted) return;
    setState(() {
      _ambientes = ambientes;
      _itens = itens;
      _marcacoes = marcacoes;
      _carregou = true;
    });
  }

  List<Reparo> get _lista => sugestaoDeReparos(
    _ambientes,
    _itens,
    _marcacoes,
    fichas: widget.servicos.fichas,
    incluirRemovidos: _verRemovidos,
  );

  Future<void> _gravar(Item item, Map<String, Object?> Function(Map<String, Object?>) mudar) async {
    final novo = item.copyWith(ficha: respostasParaJson(mudar(respostasDeJson(item.ficha))));
    await widget.servicos.banco.salvarItem(novo);
    await _carregar();
  }

  int _indiceManual(Reparo r) => int.tryParse(r.chave.split(':').last) ?? -1;

  Future<void> _editar(Reparo r) async {
    if (r.origem == 'faxina') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A faxina se ajusta no próprio ambiente (caixa "Faxina necessária").')),
      );
      return;
    }
    final c = TextEditingController(text: r.reparo);
    final d = TextEditingController(text: r.defeito);
    final manual = r.origem == 'manual';
    final resultado = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${r.numero}  ${r.ambiente.titulo} › ${r.item.nome}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: 8),
                if (manual)
                  TextField(
                    controller: d,
                    decoration: const InputDecoration(labelText: 'Defeito'),
                  )
                else
                  Text(r.defeito, style: const TextStyle(fontSize: 15)),
                const SizedBox(height: 12),
                const Rotulo('Reparo'),
                StatefulBuilder(
                  builder: (_, set) => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final o in {..._reparosPadrao, r.reparoSugerido})
                        ChoiceChip(
                          label: Text(o),
                          selected: c.text == o,
                          showCheckmark: false,
                          onSelected: (_) => set(() => c.text = o),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: c,
                  decoration: const InputDecoration(hintText: 'Ou escreva o reparo'),
                ),
                if (r.editado)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Sugerido: ${r.reparoSugerido}',
                      style: TextStyle(fontSize: 12, color: CoresRenova.apagado),
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => Navigator.pop(ctx, '__remover'),
                      icon: Icon(Icons.delete_outline_rounded, color: CoresRenova.pendente),
                      label: Text(
                        manual ? 'Apagar' : 'Não é defeito',
                        style: TextStyle(color: CoresRenova.pendente),
                      ),
                    ),
                    const Spacer(),
                    FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Salvar')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final novoDefeito = d.text.trim();
    c.dispose();
    d.dispose();
    if (resultado == null) return;
    if (manual) {
      final i = _indiceManual(r);
      await _gravar(
        r.item,
        (resp) => resultado == '__remover'
            ? reparoManual(resp, indice: i)
            : reparoManual(resp, indice: i, descricao: novoDefeito, reparo: resultado.isEmpty ? r.reparo : resultado),
      );
    } else if (resultado == '__remover') {
      await _gravar(r.item, (resp) => ajustarReparo(resp, r.chave, removido: true));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${r.defeito}" saiu da lista.'),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => _gravar(r.item, (resp) => ajustarReparo(resp, r.chave, removido: false)),
          ),
        ),
      );
    } else if (resultado.isNotEmpty) {
      await _gravar(r.item, (resp) => ajustarReparo(resp, r.chave, reparo: resultado));
    }
  }

  Future<void> _novo() async {
    final opcoes = [
      for (final a in _ambientes)
        for (final i in _itens[a.id] ?? const <Item>[]) (a, i),
    ];
    if (opcoes.isEmpty) return;
    final escolha = await showModalBottomSheet<(Ambiente, Item)>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(top: false, child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, rolagem) => ListView(
          controller: rolagem,
          children: [
            const ListTile(
              title: Text('Em qual item?', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final (a, i) in opcoes)
              ListTile(
                dense: true,
                title: Text(i.paiId != null ? '↳ ${i.nome}' : i.nome),
                subtitle: Text(a.titulo),
                onTap: () => Navigator.pop(ctx, (a, i)),
              ),
          ],
        ),
      )),
    );
    if (escolha == null || !mounted) return;
    final d = TextEditingController();
    final defeito = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Defeito em ${escolha.$2.nome}'),
        content: TextField(
          controller: d,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Ex.: rodapé solto perto da porta'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, d.text.trim()), child: const Text('Adicionar')),
        ],
      ),
    );
    d.dispose();
    if (defeito == null || defeito.isEmpty) return;
    await _gravar(
      escolha.$2,
      (resp) => reparoManual(resp, descricao: defeito, reparo: reparoParaTexto(defeito, escolha.$2.nome)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    final ativos = lista.where((r) => !r.removido).length;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Cabecalho(
              titulo: 'Sugestão de reparos',
              subtitulo: widget.vistoria.endereco,
              selo: Selo('$ativos REPAROS', cor: CoresRenova.laranja, icone: Icons.build_rounded),
              acoes: [
                BotaoRedondo(
                  _verRemovidos ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  _verRemovidos ? 'Esconder removidos' : 'Ver removidos',
                  () => setState(() => _verRemovidos = !_verRemovidos),
                ),
              ],
            ),
            Expanded(
              child: !_carregou
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                      children: [
                        Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Defeitos constatados nesta vistoria, um a um. Toque para trocar o reparo ou tirar o que não é defeito.',
                            style: TextStyle(color: CoresRenova.apagado, fontSize: 13),
                          ),
                        ),
                        if (lista.isEmpty)
                          Cartao(
                            child: Row(
                              children: [
                                Icon(Icons.verified_rounded, color: CoresRenova.ok),
                                SizedBox(width: 10),
                                Expanded(child: Text('Nenhum defeito constatado até agora.')),
                              ],
                            ),
                          ),
                        for (final r in lista) Padding(padding: const EdgeInsets.only(bottom: 8), child: _linha(r)),
                      ],
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BarraFlutuante(
        children: [AcaoBarra(Icons.add_rounded, 'Acrescentar reparo', _novo, destaque: true, flex: 2)],
      ),
    );
  }

  Widget _linha(Reparo r) {
    final origem = switch (r.origem) {
      'foto' => (Icons.photo_camera_rounded, 'foto'),
      'ia' => (Icons.auto_awesome_rounded, 'Nova'),
      'componente' => (Icons.electrical_services_rounded, 'componente'),
      'ficha' => (Icons.checklist_rounded, 'ficha'),
      'manual' => (Icons.edit_rounded, 'manual'),
      'saida' => (Icons.compare_rounded, 'saída'),
      'faxina' => (Icons.cleaning_services_rounded, 'faxina'),
      _ => (Icons.notes_rounded, 'texto'),
    };
    return Opacity(
      opacity: r.removido ? 0.45 : 1,
      child: Cartao(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        aoTocar: r.removido
            ? () => _gravar(r.item, (resp) => ajustarReparo(resp, r.chave, removido: false))
            : () => _editar(r),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 4,
              height: 54,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(color: CoresRenova.laranja, borderRadius: BorderRadius.circular(4)),
            ),
            SizedBox(
              width: 46,
              child: Text(
                r.numero,
                style: TextStyle(fontFamily: fonteMono, color: CoresRenova.azul, fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${r.ambiente.titulo} › ${r.item.nome}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    r.defeito,
                    style: TextStyle(fontSize: 13, decoration: r.removido ? TextDecoration.lineThrough : null),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: CoresRenova.laranjaSuave,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.arrow_forward_rounded, size: 14, color: CoresRenova.laranjaEscuro),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                r.reparo,
                                style: TextStyle(
                                  color: CoresRenova.laranjaEscuro,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(origem.$1, size: 13, color: CoresRenova.apagado),
                          const SizedBox(width: 3),
                          Text(
                            r.removido ? 'removido · toque para voltar' : origem.$2,
                            style: TextStyle(fontSize: 11, color: CoresRenova.apagado),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (r.origem != 'faxina')
              IconButton(
                tooltip: 'Abrir o item',
                onPressed: () async {
                  await widget.abrirItem(r.ambiente, r.item);
                  _carregar();
                },
                icon: Icon(Icons.open_in_new_rounded, size: 20, color: CoresRenova.apagado),
              ),
          ],
        ),
      ),
    );
  }
}
