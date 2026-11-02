import 'package:flutter/material.dart';

import '../dominio/componentes.dart';
import '../tema.dart';
import 'ui.dart';

/// Resultado da janela: o componente editado ou `null` com [excluir] = apagar.
class RespostaComponente {
  final Componente? componente;
  final bool excluir;

  const RespostaComponente(this.componente, {this.excluir = false});
}

/// Janelinha rápida de um componente: o quê, quantos, material, os três
/// estados (conservação, completo?, funcionamento) e observação.
class ComponenteSheet extends StatefulWidget {
  final Componente? inicial;
  final List<String> sugestoes;

  /// Nome já escolhido (toque numa linha do checklist).
  final String? nomeInicial;

  const ComponenteSheet({super.key, this.inicial, required this.sugestoes, this.nomeInicial});

  @override
  State<ComponenteSheet> createState() => _ComponenteSheetState();
}

class _ComponenteSheetState extends State<ComponenteSheet> {
  late String _nome = widget.inicial?.nome ?? widget.nomeInicial ?? '';
  late int _qtd = widget.inicial?.quantidade ?? 1;
  late String _material = widget.inicial?.material ?? '';
  late String _estado = widget.inicial?.conservacao ?? 'em bom estado';
  late String _completude = widget.inicial?.completude ?? '';
  late String _funcionamento = widget.inicial?.funcionamentoEfetivo ?? '';
  late String _lampada = widget.inicial?.lampada ?? '';
  late final _obs = TextEditingController(text: widget.inicial?.obs ?? '');
  late List<ExcecaoComponente> _excecoes = [...?widget.inicial?.excecoes];

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<void> _outroNome() async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Componente'),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.none,
          decoration: const InputDecoration(hintText: 'Ex.: sensor de presença'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Usar')),
        ],
      ),
    );
    c.dispose();
    if (v != null && v.isNotEmpty) setState(() => _nome = v.toLowerCase());
  }

  /// Soma das unidades já marcadas com problema (não passa do total).
  int get _usadas => _excecoes.fold(0, (s, e) => s + e.quantidade);

  Future<void> _novaExcecao() async {
    final livres = _qtd - _usadas;
    if (livres <= 0) return;
    final texto = TextEditingController();
    var q = 1;
    final r = await showDialog<ExcecaoComponente>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Problema em parte de ${_nome.isEmpty ? 'componente' : _nome}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Quantas?'),
                    const Spacer(),
                    IconButton(
                      onPressed: q > 1 ? () => setD(() => q--) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Text('$q de $_qtd', style: const TextStyle(fontWeight: FontWeight.w800)),
                    IconButton(
                      onPressed: q < livres ? () => setD(() => q++) : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in problemasComuns(_nome))
                      ActionChip(label: Text(p), onPressed: () => setD(() => texto.text = p)),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: texto,
                  decoration: const InputDecoration(hintText: 'Qual o problema? Ex.: encostando nos trilhos'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final t = texto.text.trim();
                Navigator.pop(ctx, t.isEmpty ? null : ExcecaoComponente(quantidade: q, problema: t));
              },
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    texto.dispose();
    if (r != null) {
      setState(() {
        _excecoes = [..._excecoes, r];
        // Novo é novo: com problema em parte das peças, o conjunto fica "em bom estado".
        if (_estado == 'novo') _estado = 'em bom estado';
      });
    }
  }

  Widget _chips(List<String> opcoes, String valor, ValueChanged<String> aoMudar, {Color? corNegativa}) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in opcoes)
        ChoiceChip(
          label: Text(o),
          selected: o == valor,
          showCheckmark: false,
          selectedColor: corNegativa != null && estadosComDefeito.contains(o) ? fundoForte(corNegativa) : null,
          labelStyle: corNegativa != null && estadosComDefeito.contains(o)
              ? TextStyle(color: o == valor ? Colors.white : corNegativa, fontWeight: FontWeight.w600)
              : null,
          onSelected: (_) => aoMudar(o == valor ? '' : o),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final novo = widget.inicial == null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _nome.isEmpty ? 'Novo componente' : _nome[0].toUpperCase() + _nome.substring(1),
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(color: CoresRenova.fundo, borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: _qtd > 1 && _qtd > _usadas ? () => setState(() => _qtd--) : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        Text('$_qtd', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        IconButton(onPressed: () => setState(() => _qtd++), icon: const Icon(Icons.add_rounded)),
                      ],
                    ),
                  ),
                ],
              ),
              if (novo || _nome.isEmpty) ...[
                const SizedBox(height: 8),
                const Rotulo('O quê'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final o in widget.sugestoes)
                      ChoiceChip(
                        label: Text(o),
                        selected: o == _nome,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _nome = o),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 16),
                      label: const Text('Outro'),
                      onPressed: _outroNome,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              const Rotulo('Material'),
              _chips(materiaisDaPeca(_nome), _material, (v) => setState(() => _material = v)),
              const SizedBox(height: 14),
              // Um chip por grupo; tocar de novo desmarca. Negativos em vermelho.
              const Rotulo('Conservação'),
              _chips(
                // Com problema em parte das peças não existe "novo".
                [for (final c in conservacoesPara(_nome)) if (c != 'novo' || _excecoes.isEmpty || _estado == 'novo') c],
                _estado,
                (v) => setState(() => _estado = v),
                corNegativa: CoresRenova.pendente,
              ),
              const SizedBox(height: 14),
              // Todo ponto de luz diz a lâmpada (ou "sem lâmpada").
              if (ehIluminacao(_nome)) ...[
                const Rotulo('Lâmpada'),
                _chips(tiposLampada, _lampada, (v) => setState(() {
                  _lampada = v;
                  if (v == semLampada) _funcionamento = '';
                })),
                const SizedBox(height: 14),
              ],
              if (!ehEstruturaFixa(_nome)) ...[
              const Rotulo('Completo? (opcional)'),
              _chips(
                completudeComponente,
                _completude,
                (v) => setState(() => _completude = v),
                corNegativa: CoresRenova.pendente,
              ),
              const SizedBox(height: 14),
              // Sem lâmpada não dá para testar.
              if (_lampada != semLampada) ...[
                const Rotulo('Funcionamento (opcional)'),
                _chips(
                  // Gaveta, trilho e porta de armário: se corre/abre bem, não "funcionando".
                  {...funcionamentosPara(_nome), if (_funcionamento.isNotEmpty) _funcionamento}.toList(),
                  _funcionamento,
                  (v) => setState(() => _funcionamento = v),
                  corNegativa: CoresRenova.pendente,
                ),
                const SizedBox(height: 14),
              ],
              ],
              const Rotulo('Problema em parte das unidades (opcional)'),
              for (final (i, e) in _excecoes.indexed)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.warning_amber_rounded, color: CoresRenova.pendente),
                  title: Text('${e.quantidade} de $_qtd · ${e.problema}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _excecoes = [..._excecoes]..removeAt(i)),
                  ),
                ),
              if (_nome.isNotEmpty && _qtd > _usadas)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _novaExcecao,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(_qtd > 1 ? 'Alguma(s) com problema' : 'Informar problema'),
                  ),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _obs,
                decoration: const InputDecoration(hintText: 'Observação (opcional): ex. faltando espelho'),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (!novo)
                    TextButton.icon(
                      onPressed: () => Navigator.pop(context, const RespostaComponente(null, excluir: true)),
                      icon: Icon(Icons.delete_outline_rounded, color: CoresRenova.pendente),
                      label: Text('Excluir', style: TextStyle(color: CoresRenova.pendente)),
                    ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _nome.isEmpty
                        ? null
                        : () => Navigator.pop(
                            context,
                            RespostaComponente(
                              Componente(
                                nome: _nome,
                                quantidade: _qtd,
                                material: _material,
                                estado: _estado,
                                completude: ehEstruturaFixa(_nome) ? '' : _completude,
                                funcionamento: ehEstruturaFixa(_nome) || _lampada == semLampada ? '' : _funcionamento,
                                lampada: ehIluminacao(_nome) ? _lampada : '',
                                obs: _obs.text.trim(),
                                excecoes: _excecoes,
                              ),
                            ),
                          ),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(novo ? 'Adicionar' : 'Salvar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
