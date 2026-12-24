import 'package:flutter/material.dart';

import '../dominio/componentes.dart';
import '../dominio/fichas.dart';
import '../dominio/marcas.dart';
import '../tema.dart';
import 'ui.dart';

/// Checklist visual do item, na ordem da ficha (ex.: Porta → abertura,
/// material, estado, pintura, acabamento, defeitos, fechadura, chaves).
/// Nada trava: campo vazio simplesmente não entra na frase.
class FichaCampos extends StatelessWidget {
  final Ficha ficha;
  final Map<String, List<CorPaleta>> paletas;
  final Map<String, Object?> respostas;
  final ValueChanged<Map<String, Object?>> aoMudar;
  final Widget? direitaTitulo;

  /// Nome do item aberto: filtra as opções (ventilador não vê geladeira).
  final String nomeItem;

  /// Ambiente do item: a área revestida da cozinha não oferece "área do box".
  final String nomeAmbiente;

  /// Sem cartão próprio (quando vai dentro de um bloco que abre e fecha).
  final bool embutido;

  /// Escolha mais usada em cada campo nesta vistoria: aparece primeiro na lista.
  final Map<String, String> preferidas;

  const FichaCampos({
    super.key,
    required this.ficha,
    required this.paletas,
    required this.respostas,
    required this.aoMudar,
    this.direitaTitulo,
    this.nomeItem = '',
    this.nomeAmbiente = '',
    this.embutido = false,
    this.preferidas = const {},
  });

  void _definir(String id, Object? valor) {
    final novo = {...respostas};
    final vazio =
        valor == null ||
        (valor is String && valor.isEmpty) ||
        (valor is List && valor.isEmpty) ||
        (valor is Map && valor.isEmpty);
    if (vazio) {
      novo.remove(id);
    } else {
      novo[id] = valor;
    }
    aoMudar(limparAoTrocarAcabamento(novo, id));
  }

  /// Campos que valem para este item, na ordem da ficha.
  List<Campo> get visiveis {
    // Contagens de componentes (tomadas, luminárias…) ficam na lista de Componentes.
    final aparelho = '${respostas['aparelho'] ?? ''}';
    return [
      for (final c in ficha.campos)
        if (ficha.mostrar(c, respostas) &&
            (!ehCampoDeComponentes(ficha, c) || temContagemAntiga(c, respostas)) &&
            ficha.campoServe(c, nomeItem, aparelhoEscolhido: aparelho) &&
            !_semOpcaoAqui(c, aparelho))
          c,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final visiveis = this.visiveis;
    final corpo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < visiveis.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          Rotulo(visiveis[i].rotulo, direita: i == 0 ? direitaTitulo : null),
          if (visiveis[i].ajuda != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(visiveis[i].ajuda!, style: TextStyle(fontSize: 11, color: CoresRenova.apagado)),
            ),
          campo(context, visiveis[i]),
        ],
        if (visiveis.isEmpty && direitaTitulo != null) Rotulo('Quantidade', direita: direitaTitulo),
      ],
    );
    return embutido ? corpo : Cartao(child: corpo);
  }

  /// Campo de escolha sem nenhuma opção para este item/ambiente (gás na geladeira, área revestida no
  /// dormitório) some da tela, a não ser que já tenha resposta (dado antigo continua à vista).
  bool _semOpcaoAqui(Campo c, String aparelho) {
    if (c.tipo != TipoCampo.escolha && c.tipo != TipoCampo.multi) return false;
    if (c.opcoes.isEmpty) return false;
    final v = respostas[c.id];
    if (v != null && !(v is String && v.isEmpty) && !(v is List && v.isEmpty)) return false;
    return ficha.opcoesPara(c, nomeItem, aparelhoEscolhido: aparelho, respostas: respostas, ambiente: nomeAmbiente).isEmpty;
  }

  /// Só as opções de um campo (sem o título).
  Widget campo(BuildContext context, Campo c) {
    final v = respostas[c.id];
    switch (c.tipo) {
      case TipoCampo.escolha:
        final todas = ficha.opcoesPara(c, nomeItem,
            aparelhoEscolhido: '${respostas['aparelho'] ?? ''}', respostas: respostas, ambiente: nomeAmbiente);
        // A escolha mais usada nesta vistoria vem primeiro.
        final pref = preferidas[c.id];
        final ops = [
          ...todas.where((o) => o.valor == pref),
          ...todas.where((o) => o.valor != pref),
        ];
        final escolhida = v is String ? c.opcao(v) : null;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Escolha que deixou de valer (ex.: "novo" depois de marcar defeito): continua à vista para desmarcar.
            if (escolhida != null && !ops.contains(escolhida))
              _Chip(rotulo: escolhida.valor, marcado: true, negativo: true, aoTocar: () => _definir(c.id, null)),
            for (final o in ops)
              _Chip(
                rotulo: o.valor,
                marcado: '$v' == o.valor,
                negativo: o.negativo,
                aoTocar: () => _definir(c.id, '$v' == o.valor ? null : o.valor),
              ),
            if (v is String && v.isNotEmpty && c.opcao(v) == null)
              _Chip(rotulo: v, marcado: true, aoTocar: () => _definir(c.id, null)),
            if (c.outro)
              ActionChip(
                avatar: const Icon(Icons.add, size: 16),
                label: const Text('Outro'),
                onPressed: () async {
                  final t = await _digitar(context, c.rotulo);
                  if (t != null && t.isNotEmpty) _definir(c.id, t);
                },
              ),
          ],
        );
      case TipoCampo.multi:
        final lista = v is List ? v.map((e) => '$e').toList() : <String>[];
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in ficha.opcoesPara(c, nomeItem,
                aparelhoEscolhido: '${respostas['aparelho'] ?? ''}', respostas: respostas, ambiente: nomeAmbiente))
              _Chip(
                rotulo: o.valor,
                marcado: lista.contains(o.valor),
                negativo: o.negativo || c.defeito,
                aoTocar: () => _definir(c.id, lista.contains(o.valor) ? (lista..remove(o.valor)) : [...lista, o.valor]),
              ),
            for (final extra in lista.where((x) => c.opcao(x) == null))
              _Chip(
                rotulo: extra,
                marcado: true,
                negativo: c.defeito,
                aoTocar: () => _definir(c.id, lista..remove(extra)),
              ),
            if (c.outro)
              ActionChip(
                avatar: const Icon(Icons.add, size: 16),
                label: const Text('Outro'),
                onPressed: () async {
                  final t = await _digitar(context, c.rotulo);
                  if (t != null && t.isNotEmpty) _definir(c.id, [...lista, t]);
                },
              ),
          ],
        );
      case TipoCampo.simnao:
        final atual = v is bool ? (v ? 'sim' : 'não') : (v == null ? null : '$v');
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in ['sim', 'não', if (c.semTeste) 'sem teste'])
              _Chip(
                rotulo: o[0].toUpperCase() + o.substring(1),
                marcado: atual == o,
                negativo: o == 'não',
                aoTocar: () => _definir(c.id, atual == o ? null : o),
              ),
          ],
        );
      case TipoCampo.contagem:
        final mapa = v is Map ? v.map((k, x) => MapEntry('$k', (x as num).toInt())) : <String, int>{};
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in c.opcoes)
              _Contador(
                rotulo: o.valor,
                valor: mapa[o.valor] ?? 0,
                aoMudar: (n) => _definir(c.id, {...mapa, o.valor: n}..removeWhere((_, x) => x <= 0)),
              ),
          ],
        );
      case TipoCampo.cor:
        // Só a paleta "tinta" mostra as marcas; as outras (piso, louças,
        // metais, madeira, simples) vão direto às cores sem marca.
        final paleta = ficha.paletaDe(c, respostas) ?? paletaTinta;
        // sem as cores que não existem neste item (ex.: "bege" em parede, teto, porta e janela)
        return _SeletorCor(
          paletas: paleta == paletaTinta
              ? paletas.map((m, cs) => MapEntry(m, coresDaFicha(ficha.id, cs)))
              : {
                  '': coresDaFicha(
                      ficha.id,
                      ficha.coresDaPaleta(paleta).isEmpty
                          ? (paletas['Genéricas'] ?? const [])
                          : ficha.coresDaPaleta(paleta)),
                },
          comMarcas: paleta == paletaTinta,
          valor: v is Map ? v.map((k, x) => MapEntry('$k', '$x')) : null,
          aoMudar: (cor) => _definir(c.id, cor),
          digitar: () => _digitar(context, 'Cor'),
        );
      case TipoCampo.texto:
      case TipoCampo.numero:
        return _CampoTexto(
          key: ValueKey('${ficha.id}-${c.id}'),
          inicial: v == null ? '' : '$v',
          numero: c.tipo == TipoCampo.numero,
          sufixo: c.unidade,
          sugerir: c.id == 'marca' && Marcas.instancia != null && categoriasDoItem(ficha.id, nomeItem) != null
              ? (t, limite) => Marcas.instancia!.sugerir(categoriasDoItem(ficha.id, nomeItem)!, t,
                  limite: limite, destaques: destaquesDaFicha[ficha.id] ?? const [])
              : null,
          aoMudar: (t) => _definir(c.id, c.tipo == TipoCampo.numero ? num.tryParse(t.replaceAll(',', '.')) : t.trim()),
        );
    }
  }
}

Future<String?> _digitar(BuildContext context, String titulo) async {
  final c = TextEditingController();
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Usar')),
      ],
    ),
  );
  c.dispose();
  return v;
}

class _Rolagem extends StatelessWidget {
  final List<Widget> children;

  const _Rolagem({required this.children});

  @override
  Widget build(BuildContext context) => RolagemHorizontal(
    child: Row(
      children: [for (final w in children) Padding(padding: const EdgeInsets.only(right: 8), child: w)],
    ),
  );
}

class _Chip extends StatelessWidget {
  final String rotulo;
  final bool marcado;
  final bool negativo;
  final VoidCallback aoTocar;

  const _Chip({required this.rotulo, required this.marcado, required this.aoTocar, this.negativo = false});

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(rotulo),
    selected: marcado,
    showCheckmark: false,
    selectedColor: negativo ? CoresRenova.pendente : null,
    onSelected: (_) => aoTocar(),
  );
}

class _Contador extends StatelessWidget {
  final String rotulo;
  final int valor;
  final ValueChanged<int> aoMudar;

  const _Contador({required this.rotulo, required this.valor, required this.aoMudar});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    decoration: BoxDecoration(
      color: valor > 0 ? CoresRenova.azulSuave : CoresRenova.fundo,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: valor > 0 ? CoresRenova.azul : CoresRenova.linha),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: valor > 0 ? () => aoMudar(valor - 1) : null,
          child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.remove_rounded, size: 16)),
        ),
        Text(
          valor > 0 ? '$valor $rotulo' : rotulo,
          style: TextStyle(fontWeight: valor > 0 ? FontWeight.w700 : FontWeight.w500, fontSize: 13),
        ),
        InkWell(
          customBorder: const CircleBorder(),
          onTap: () => aoMudar(valor + 1),
          child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.add_rounded, size: 16)),
        ),
      ],
    ),
  );
}

Color _corHex(String hex) {
  final h = hex.replaceAll('#', '');
  return Color(int.tryParse('FF$h', radix: 16) ?? 0xFFCCCCCC);
}

/// Paleta "tinta": marca (Suvinil, Coral, Glasu, Sherwin-Williams, genéricas)
/// → amostras. Outras paletas: só as amostras, sem marca. Sempre com
/// "Não se aplica" (não escreve nada) e "Digitar outra".
class _SeletorCor extends StatefulWidget {
  final Map<String, List<CorPaleta>> paletas;

  /// Mostra a fileira de marcas (só na paleta "tinta").
  final bool comMarcas;
  final Map<String, String>? valor;
  final ValueChanged<Map<String, String>?> aoMudar;
  final Future<String?> Function() digitar;

  const _SeletorCor({
    required this.paletas,
    required this.comMarcas,
    required this.valor,
    required this.aoMudar,
    required this.digitar,
  });

  @override
  State<_SeletorCor> createState() => _SeletorCorState();
}

class _SeletorCorState extends State<_SeletorCor> {
  String? _marcaEscolhida;

  /// Marca aberta: a tocada, senão a da resposta, senão Genéricas.
  String get _marca {
    final p = widget.paletas;
    if (!widget.comMarcas) return p.keys.firstOrNull ?? '';
    if (_marcaEscolhida != null && p.containsKey(_marcaEscolhida)) return _marcaEscolhida!;
    final m = widget.valor?['marca'];
    if (m != null && p.containsKey(m)) return m;
    return p.containsKey('Genéricas') ? 'Genéricas' : (p.keys.firstOrNull ?? '');
  }

  bool get _naoSeAplica => (widget.valor?['nome'] ?? '').toLowerCase() == corNaoSeAplica;

  @override
  Widget build(BuildContext context) {
    final escolhida = widget.valor;
    final marca = _marca;
    final cores = widget.paletas[marca] ?? const <CorPaleta>[];
    final extras = [
      ChoiceChip(
        label: const Text('Não se aplica', style: TextStyle(fontSize: 12)),
        selected: _naoSeAplica,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => widget.aoMudar(_naoSeAplica ? null : corEscolhida(marca: '', nome: corNaoSeAplica)),
      ),
      ActionChip(
        avatar: const Icon(Icons.edit_rounded, size: 16),
        label: const Text('Digitar outra', style: TextStyle(fontSize: 12)),
        visualDensity: VisualDensity.compact,
        onPressed: () async {
          final t = await widget.digitar();
          if (t != null && t.isNotEmpty) widget.aoMudar(corEscolhida(marca: 'Outra', nome: t));
        },
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Rolagem(
          children: [
            if (widget.comMarcas)
              for (final m in widget.paletas.keys)
                ChoiceChip(
                  label: Text(m, style: const TextStyle(fontSize: 12)),
                  selected: m == marca,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _marcaEscolhida = m),
                ),
            ...extras,
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 72,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final c in cores)
                Builder(
                  builder: (_) {
                    // Sem marcas, vale só o nome (cor guardada antes em "Genéricas" continua marcada).
                    final marcada =
                        escolhida?['nome'] == c.nome && (!widget.comMarcas || (escolhida?['marca'] ?? '') == marca);
                    final cor = _corHex(c.hex);
                    return GestureDetector(
                      onTap: () => widget.aoMudar(
                        marcada ? null : corEscolhida(marca: widget.comMarcas ? marca : '', nome: c.nome, hex: c.hex),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: SizedBox(
                          width: 56,
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: cor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: marcada ? CoresRenova.laranja : CoresRenova.linha,
                                    width: marcada ? 3 : 1,
                                  ),
                                ),
                                child: marcada
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: 18,
                                        color: cor.computeLuminance() > 0.5 ? CoresRenova.tinta : Colors.white,
                                      )
                                    : null,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                c.nome,
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 9.5, height: 1.1, color: CoresRenova.apagado),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        if (escolhida != null && !_naoSeAplica)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Selo('Cor: ${descreverCor(escolhida)}', cor: CoresRenova.azul, icone: Icons.palette_rounded),
          ),
      ],
    );
  }
}

class _CampoTexto extends StatefulWidget {
  final String inicial;
  final bool numero;
  final String? sufixo;
  final ValueChanged<String> aoMudar;

  /// Sugestões enquanto digita (marcas do dicionário); o vistoriador toca para usar.
  final List<String> Function(String digitado, int limite)? sugerir;

  const _CampoTexto({super.key, required this.inicial, required this.numero, this.sufixo, required this.aoMudar, this.sugerir});

  @override
  State<_CampoTexto> createState() => _CampoTextoState();
}

class _CampoTextoState extends State<_CampoTexto> {
  late final _c = TextEditingController(text: widget.inicial);

  /// "Mais marcas": a lista toda da categoria, não só os destaques.
  bool _todas = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _usar(String marca) {
    setState(() => _c.text = marca);
    widget.aoMudar(marca);
  }

  @override
  Widget build(BuildContext context) {
    final campo = TextField(
      controller: _c,
      keyboardType: widget.numero ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(isDense: true, suffixText: widget.sufixo),
      onChanged: (t) {
        setState(() {});
        widget.aoMudar(t);
      },
    );
    final sugestoes = widget.sugerir?.call(_c.text, _todas ? 400 : 8) ?? const <String>[];
    final jaEscolhida = sugestoes.length == 1 && sugestoes.first.toLowerCase() == _c.text.trim().toLowerCase();
    if (sugestoes.isEmpty || jaEscolhida) return campo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        campo,
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final m in sugestoes)
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text(m, style: const TextStyle(fontSize: 12)),
                onPressed: () => _usar(m),
              ),
            if (!_todas && sugestoes.length >= 8)
              ActionChip(
                visualDensity: VisualDensity.compact,
                avatar: const Icon(Icons.expand_more_rounded, size: 16),
                label: const Text('Mais marcas', style: TextStyle(fontSize: 12)),
                onPressed: () => setState(() => _todas = true),
              ),
          ],
        ),
        Text(
          'Só escreva a marca que está visível no aparelho.',
          style: TextStyle(fontSize: 11, color: CoresRenova.apagado),
        ),
      ],
    );
  }
}

/// Dicas para o vistoriador novo (recolhidas; um toque abre).
class DicasFicha extends StatelessWidget {
  final List<String> dicas;

  const DicasFicha(this.dicas, {super.key});

  @override
  Widget build(BuildContext context) => Cartao(
    padding: EdgeInsets.zero,
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        leading: Icon(Icons.lightbulb_rounded, color: CoresRenova.aviso),
        title: Text('Dicas (${dicas.length})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final d in dicas)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '•  ',
                    style: TextStyle(color: CoresRenova.laranja, fontWeight: FontWeight.w800),
                  ),
                  Expanded(child: Text(d, style: const TextStyle(fontSize: 13, height: 1.35))),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
