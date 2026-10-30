import 'package:flutter/material.dart';

import '../dominio/catalogo.dart';
import '../dominio/modelos_painel.dart';
import '../tema.dart';

class NovoAmbiente {
  final String tipo;
  final ModeloAmbiente modelo;
  final String complemento;
  final String observacao;

  /// Pediu um ambiente para as chaves: não cria, abre as chaves (Geral › Chaves).
  final bool chaves;

  const NovoAmbiente(this.tipo, this.modelo, this.complemento, this.observacao, {this.chaves = false});

  static const abrirChaves = NovoAmbiente('', ModeloAmbiente.painel, '', '', chaves: true);
}

/// Adicionar ambiente: 1 toque no nome oficial (numera sozinho: Dormitório 2, 3…);
/// nome livre só em "Outro"; complemento, observação e modelo opcionais.
/// Nome de chaves ("Chaves", "Chaves da casa"…) não vira ambiente: avisa e
/// oferece abrir as chaves, que ficam num lugar só.
class AdicionarAmbienteSheet extends StatefulWidget {
  /// Tipos que o painel conhece (os extras entram depois da lista oficial).
  final List<String> tipos;

  const AdicionarAmbienteSheet({super.key, required this.tipos});

  @override
  State<AdicionarAmbienteSheet> createState() => _AdicionarAmbienteSheetState();
}

class _AdicionarAmbienteSheetState extends State<AdicionarAmbienteSheet> {
  final _busca = TextEditingController();
  final _outro = TextEditingController();
  final _complemento = TextEditingController();
  final _observacao = TextEditingController();
  late final _lista = listaDeAmbientes(widget.tipos);
  String? _tipo;
  bool _escrevendoOutro = false;
  var _modelo = ModeloAmbiente.painel;
  bool _detalhes = false;

  @override
  void dispose() {
    _busca.dispose();
    _outro.dispose();
    _complemento.dispose();
    _observacao.dispose();
    super.dispose();
  }

  /// Nome escolhido: o da lista, ou o "Outro" já normalizado.
  String? get _nome {
    if (!_escrevendoOutro) return _tipo;
    final n = normalizarNomeAmbiente(_outro.text, oficiais: _lista);
    return n.isEmpty ? null : n;
  }

  void _confirmar() {
    final nome = _nome;
    if (nome == null) return;
    // Chaves não viram ambiente: volta pedindo para abrir as chaves.
    if (ehAmbienteChaves(nome)) {
      Navigator.pop(context, NovoAmbiente.abrirChaves);
      return;
    }
    Navigator.pop(context, NovoAmbiente(nome, _modelo, _complemento.text.trim(), _observacao.text.trim()));
  }

  void _abrirOutro() => setState(() {
        _escrevendoOutro = true;
        _tipo = null;
        if (_outro.text.isEmpty) _outro.text = _busca.text.trim();
      });

  @override
  Widget build(BuildContext context) {
    final filtro = semAcento(_busca.text.trim());
    final tipos = _lista.where((t) => semAcento(t).contains(filtro)).toList();
    final nome = _nome;
    final chaves = nome != null && ehAmbienteChaves(nome);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Adicionar ambiente', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              Text('Toque no nome · numera sozinho', style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
              const SizedBox(height: 12),
              TextField(
                controller: _busca,
                decoration: const InputDecoration(hintText: 'Buscar', prefixIcon: Icon(Icons.search_rounded)),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: SingleChildScrollView(
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final t in tipos)
                      ChoiceChip(
                        label: Text(t),
                        selected: !_escrevendoOutro && t == _tipo,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => (_tipo = t, _escrevendoOutro = false)),
                      ),
                    ChoiceChip(
                      avatar: const Icon(Icons.edit_rounded, size: 16),
                      label: Text(tipos.isEmpty && filtro.isNotEmpty ? 'Outro: "${_busca.text.trim()}"' : 'Outro'),
                      selected: _escrevendoOutro,
                      showCheckmark: false,
                      onSelected: (_) => _abrirOutro(),
                    ),
                  ]),
                ),
              ),
              if (_escrevendoOutro) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _outro,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Nome do ambiente (ex.: Sala de TV)'),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              if (chaves) ...[
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.key_rounded, size: 18, color: CoresRenova.pendente),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(avisoAmbienteChaves,
                        style: TextStyle(color: CoresRenova.pendente, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ]),
              ],
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => setState(() => _detalhes = !_detalhes),
                icon: Icon(_detalhes ? Icons.expand_less_rounded : Icons.tune_rounded),
                label: Text(_detalhes ? 'Menos opções' : 'Complemento, observação e modelo'),
              ),
              if (_detalhes) ...[
                SegmentedButton<ModeloAmbiente>(
                  segments: [for (final m in ModeloAmbiente.values) ButtonSegment(value: m, label: Text(rotuloModelo(m)))],
                  selected: {_modelo},
                  onSelectionChanged: (s) => setState(() => _modelo = s.first),
                ),
                const SizedBox(height: 10),
                TextField(controller: _complemento, decoration: const InputDecoration(hintText: 'Complemento (ex.: com suíte, térreo)')),
                const SizedBox(height: 10),
                TextField(controller: _observacao, decoration: const InputDecoration(hintText: 'Observação')),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: nome == null ? null : _confirmar,
                child: Text(nome == null ? 'Escolha o ambiente' : (chaves ? 'Abrir as chaves' : 'Adicionar $nome')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
