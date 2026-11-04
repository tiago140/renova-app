import 'package:flutter/material.dart';

import '../dominio/componentes.dart';
import '../dominio/marcas.dart';
import '../tema.dart';
import 'ui.dart';

/// Resultado da janela: o componente editado ou `null` com [excluir] = apagar.
class RespostaComponente {
  final Componente? componente;
  final bool excluir;

  /// Salvar e já abrir uma cópia para lançar outra peça parecida (Tiago, 03/11/2026).
  final bool duplicar;

  const RespostaComponente(this.componente, {this.excluir = false, this.duplicar = false});
}

/// Onde fica a peça: toque rápido que vai para a observação ("cinco tomadas… (uma atrás da TV)").
List<String> lugaresDaPeca(String nome) {
  final n = nome.toLowerCase();
  if (n.startsWith('tomada') || n.startsWith('interruptor') || n.startsWith('ponto')) {
    return ['ao lado da cama', 'atrás da TV', 'na bancada', 'ao lado da porta', 'próxima à pia', 'atrás da geladeira', 'no rodapé'];
  }
  if (ehIluminacao(n)) return ['no centro', 'sobre a bancada', 'sobre a mesa', 'na sanca', 'na parede', 'sobre o espelho'];
  return const [];
}

/// Janelinha rápida de um componente: o quê, quantos, material, os três
/// estados (conservação, completo?, funcionamento) e observação.
class ComponenteSheet extends StatefulWidget {
  final Componente? inicial;
  final List<String> sugestoes;

  /// Nome já escolhido (toque numa linha do checklist).
  final String? nomeInicial;

  /// Ficha e nome do item em que a peça está: o puxador do box não é o do armário.
  final String fichaId;
  final String nomeItem;

  /// [inicial] é só o ponto de partida de uma peça NOVA (cópia de "Duplicar" ou "outra separada").
  final bool comoNovo;

  const ComponenteSheet(
      {super.key,
      this.inicial,
      required this.sugestoes,
      this.nomeInicial,
      this.fichaId = '',
      this.nomeItem = '',
      this.comoNovo = false});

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
  late int _lampadas = widget.inicial?.lampadas ?? 0;
  late int _queimadas = widget.inicial?.queimadas ?? 0;
  late String _tipo = widget.inicial?.tipo ?? '';
  late String _marca = widget.inicial?.marca ?? '';
  late String _variante = widget.inicial?.variante ?? '';
  bool _todasMarcas = false;

  /// Vários tipos na mesma peça, cada um com o seu contador.
  late final Map<String, int> _porTipo = {...?widget.inicial?.porTipo};
  late bool _variosTipos = _porTipo.isNotEmpty;

  PerfilPeca get _perfil => perfilDaPeca(_nome, ficha: widget.fichaId, item: widget.nomeItem);

  List<String> get _materiais => materiaisDaPeca(_nome, ficha: widget.fichaId, item: widget.nomeItem);

  int get _somaTipos => _porTipo.values.fold(0, (s, v) => s + v);

  void _mudarTipo(String t, int v) {
    if (v <= 0) {
      _porTipo.remove(t);
    } else {
      _porTipo[t] = v;
    }
    if (_somaTipos > 0) _qtd = _somaTipos;
  }

  /// Total de lâmpadas da linha (por peça × peças); 0 = não informado.
  int get _totalLampadas => _lampadas * _qtd;

  Future<void> _digitarLivre(String titulo, String dica, ValueChanged<String> usar) async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: dica),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Usar')),
        ],
      ),
    );
    c.dispose();
    if (v != null && v.isNotEmpty) setState(() => usar(v));
  }

  Widget _contador(String rotulo, int valor, ValueChanged<int> mudar, {int max = 99}) => Row(
        children: [
          Expanded(child: Text(rotulo, style: const TextStyle(fontWeight: FontWeight.w600))),
          IconButton(onPressed: valor > 0 ? () => setState(() => mudar(valor - 1)) : null, icon: const Icon(Icons.remove_rounded)),
          SizedBox(
            width: 34,
            child: Text(valor == 0 ? '–' : '$valor',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          IconButton(onPressed: valor < max ? () => setState(() => mudar(valor + 1)) : null, icon: const Icon(Icons.add_rounded)),
        ],
      );

  List<Widget> _blocoMarca() {
    final cats = _perfil.marcas;
    final dic = Marcas.instancia;
    if (cats.isEmpty) return const [];
    final lista = dic == null ? const <String>[] : dic.sugerir(cats, '', limite: _todasMarcas ? 400 : 8);
    return [
      const Rotulo('Marca (opcional, só a visível)'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final m in {...lista, if (_marca.isNotEmpty) _marca})
            ChoiceChip(
              label: Text(m),
              selected: m == _marca,
              showCheckmark: false,
              onSelected: (_) => setState(() => _marca = m == _marca ? '' : m),
            ),
          if (dic != null && !_todasMarcas && lista.length >= 8)
            ActionChip(
              avatar: const Icon(Icons.expand_more_rounded, size: 16),
              label: const Text('Mais marcas'),
              onPressed: () => setState(() => _todasMarcas = true),
            ),
          ActionChip(
            avatar: const Icon(Icons.edit_rounded, size: 16),
            label: const Text('Digitar'),
            onPressed: () => _digitarLivre('Marca', 'Ex.: Deca', (v) => _marca = v),
          ),
        ],
      ),
      const SizedBox(height: 14),
    ];
  }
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

  Componente _montar() => Componente(
        nome: _nome,
        quantidade: _qtd,
        material: _material,
        estado: _estado,
        completude: ehEstruturaFixa(_nome) || !_perfil.completo ? '' : _completude,
        funcionamento: ehEstruturaFixa(_nome) || _lampada == semLampada || !_perfil.funciona ? '' : _funcionamento,
        lampada: ehIluminacao(_nome) ? _lampada : '',
        lampadas: ehIluminacao(_nome) && _lampada != semLampada ? _lampadas : 0,
        queimadas: ehIluminacao(_nome) && _lampada != semLampada ? _queimadas : 0,
        tipo: _variosTipos ? (_porTipo.length == 1 ? _porTipo.keys.first : '') : _tipo,
        porTipo: _variosTipos && _porTipo.length > 1 ? {..._porTipo} : const {},
        marca: _marca,
        variante: _perfil.variantes.isEmpty ? '' : _variante,
        obs: _obs.text.trim(),
        excecoes: _excecoes,
      );

  @override
  Widget build(BuildContext context) {
    final novo = widget.inicial == null || widget.comoNovo;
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
                          onPressed: !_variosTipos && _qtd > 1 && _qtd > _usadas ? () => setState(() => _qtd--) : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        Text('$_qtd', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        IconButton(onPressed: _variosTipos ? null : () => setState(() => _qtd++), icon: const Icon(Icons.add_rounded)),
                      ],
                    ),
                  ),
                ],
              ),
              if ((novo && !widget.comoNovo) || _nome.isEmpty) ...[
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
                        onSelected: (_) => setState(() {
                          _nome = o;
                          if (_tipo.isNotEmpty && !_perfil.tipos.contains(_tipo)) _tipo = '';
                          _porTipo.removeWhere((t, _) => !_perfil.tipos.contains(t));
                        }),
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
              if (_perfil.tipos.isNotEmpty) ...[
                Row(children: [
                  Expanded(child: Rotulo(_perfil.rotuloTipo)),
                  // Ex.: três porta-toalhas, um de barra, um de argola e um de gancho.
                  FilterChip(
                    label: const Text('Vários tipos'),
                    selected: _variosTipos,
                    labelStyle: _variosTipos ? const TextStyle(color: Colors.white, fontWeight: FontWeight.w600) : null,
                    onSelected: (v) => setState(() {
                      _variosTipos = v;
                      if (v && _tipo.isNotEmpty && _porTipo.isEmpty) _porTipo[_tipo] = _qtd;
                      if (!v) {
                        _tipo = _porTipo.length == 1 ? _porTipo.keys.first : _tipo;
                        _porTipo.clear();
                      }
                    }),
                  ),
                ]),
                if (_variosTipos)
                  ...[for (final t in {..._perfil.tipos, ..._porTipo.keys}) _contador(t, _porTipo[t] ?? 0, (v) => _mudarTipo(t, v))]
                else
                  _chips({..._perfil.tipos, if (_tipo.isNotEmpty) _tipo}.toList(), _tipo, (v) => setState(() => _tipo = v)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _digitarLivre(_perfil.rotuloTipo, 'Outro tipo', (v) {
                      if (_variosTipos) {
                        _mudarTipo(v, 1);
                      } else {
                        _tipo = v;
                      }
                    }),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Outro tipo'),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              // Segunda característica: amperagem da tomada, teclas do interruptor.
              if (_perfil.variantes.isNotEmpty) ...[
                Rotulo(_perfil.rotuloVariante),
                _chips({..._perfil.variantes, if (_variante.isNotEmpty) _variante}.toList(), _variante,
                    (v) => setState(() => _variante = v)),
                const SizedBox(height: 14),
              ],
              if (_materiais.isNotEmpty) ...[
                const Rotulo('Material'),
                _chips({..._materiais, if (_material.isNotEmpty) _material}.toList(), _material,
                    (v) => setState(() => _material = v)),
                const SizedBox(height: 14),
              ],
              ..._blocoMarca(),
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
                  if (v == semLampada) {
                    _funcionamento = '';
                    _lampadas = 0;
                    _queimadas = 0;
                  }
                })),
                if (_lampada != semLampada) ...[
                  const SizedBox(height: 6),
                  _contador(_qtd > 1 ? 'Lâmpadas em cada peça' : 'Quantas lâmpadas', _lampadas, (v) {
                    _lampadas = v;
                    if (_totalLampadas > 0 && _queimadas > _totalLampadas) _queimadas = _totalLampadas;
                  }),
                  _contador('Queimadas (opcional)', _queimadas, (v) => _queimadas = v,
                      max: _totalLampadas > 0 ? _totalLampadas : 99),
                ],
                const SizedBox(height: 14),
              ],
              if (!ehEstruturaFixa(_nome)) ...[
              if (_perfil.completo) ...[
                const Rotulo('Completo? (opcional)'),
                _chips(
                  completudeComponente,
                  _completude,
                  (v) => setState(() => _completude = v),
                  corNegativa: CoresRenova.pendente,
                ),
                const SizedBox(height: 14),
              ],
              // Sem lâmpada não dá para testar; vidro, espelho, assento… não "funcionam".
              if (_lampada != semLampada && _perfil.funciona) ...[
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
              if (lugaresDaPeca(_nome).isNotEmpty) ...[
                const Rotulo('Onde fica (opcional)'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final l in lugaresDaPeca(_nome))
                    ChoiceChip(
                      label: Text(l),
                      selected: _obs.text == l,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _obs.text = _obs.text == l ? '' : l),
                    ),
                ]),
                const SizedBox(height: 8),
              ],
              TextField(
                controller: _obs,
                decoration: const InputDecoration(hintText: 'Observação (opcional): ex. faltando espelho'),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (!novo)
                    IconButton(
                      tooltip: 'Excluir',
                      onPressed: () => Navigator.pop(context, const RespostaComponente(null, excluir: true)),
                      icon: Icon(Icons.delete_outline_rounded, color: CoresRenova.pendente),
                    ),
                  const Spacer(),
                  // Lança outra peça parecida: salva esta e abre uma cópia para mudar só o que é diferente.
                  if (_nome.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => Navigator.pop(context, RespostaComponente(_montar(), duplicar: true)),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Duplicar'),
                    ),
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
                                completude: ehEstruturaFixa(_nome) || !_perfil.completo ? '' : _completude,
                                funcionamento:
                                    ehEstruturaFixa(_nome) || _lampada == semLampada || !_perfil.funciona ? '' : _funcionamento,
                                lampada: ehIluminacao(_nome) ? _lampada : '',
                                lampadas: ehIluminacao(_nome) && _lampada != semLampada ? _lampadas : 0,
                                queimadas: ehIluminacao(_nome) && _lampada != semLampada ? _queimadas : 0,
                                tipo: _variosTipos ? (_porTipo.length == 1 ? _porTipo.keys.first : '') : _tipo,
                                porTipo: _variosTipos && _porTipo.length > 1 ? {..._porTipo} : const {},
                                marca: _marca,
                                variante: _perfil.variantes.isEmpty ? '' : _variante,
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
