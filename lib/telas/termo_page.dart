import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/banco.dart';
import '../dados/localizacao.dart';
import '../dados/sessao.dart';
import '../dados/telemetria.dart';
import '../dominio/modelos.dart';
import '../dominio/termo.dart';
import '../tema.dart';
import 'assinatura_page.dart' show PintorAssinatura;
import 'ui.dart';

/// Termo de comparecimento: quem compareceu assina na tela. Fica dentro da vistoria e funciona sem internet.
/// Saída e revistoria. Igual ao iPhone (iphone-ios/src/Termo.tsx).
class TermoPage extends StatefulWidget {
  final Banco banco;
  final Vistoria vistoria;
  final bool editavel;

  const TermoPage({super.key, required this.banco, required this.vistoria, this.editavel = true});

  @override
  State<TermoPage> createState() => _TermoPageState();
}

class _TermoPageState extends State<TermoPage> {
  Termo? _feito;
  bool _leu = false, _guardando = false;
  SituacaoTermo _situacao = SituacaoTermo.compareceu;
  bool _representante = false;
  final _nome = TextEditingController(), _cpf = TextEditingController(), _emNomeDe = TextEditingController();
  final List<List<Offset>> _tracos = [];

  int get _pontos => _tracos.fold(0, (n, t) => n + t.length);

  @override
  void initState() {
    super.initState();
    widget.banco.termo(widget.vistoria.id).then((t) {
      if (mounted) {
        setState(() {
          _feito = t;
          _leu = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _nome.dispose();
    _cpf.dispose();
    _emNomeDe.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    try {
      final em = DateTime.now();
      Posicao? p;
      try {
        p = await posicaoAtual().timeout(const Duration(seconds: 8));
      } catch (_) {
        // Sem GPS: o termo vale do mesmo jeito, "sem localização".
      }
      final v = widget.vistoria;
      final t = Termo.fechar(
        situacao: _situacao,
        representante: _representante,
        nome: _nome.text,
        cpf: _cpf.text,
        emNomeDe: _emNomeDe.text,
        tracos: [
          for (final l in _tracos)
            [
              for (final o in l) [double.parse(o.dx.toStringAsFixed(3)), double.parse(o.dy.toStringAsFixed(3))],
            ],
        ],
        endereco: v.endereco,
        tipoVistoria: v.tipo.name,
        em: em,
        latitude: p?.latitude,
        longitude: p?.longitude,
        precisao: p?.precisao,
        aparelho: await Telemetria.instancia.aparelho(),
        vistoriador: Sessao.email ?? v.vistoriador,
      );
      await widget.banco.salvarTermo(v.id, t);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível guardar: $e. Tente de novo.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Termo de comparecimento')),
        body: SafeArea(
          child: !_leu
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.viewInsetsOf(context).bottom),
                  // Assinando com o dedo, a tela não rola junto (o quadro segura o gesto).
                  children: _feito != null ? _pronto(_feito!) : _formulario(),
                ),
        ),
      );

  List<Widget> _pronto(Termo t) {
    final d = t.ler()!;
    final tracos = [
      for (final l in (d['tracos'] as List? ?? const []))
        [for (final p in l as List) Offset(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble())],
    ];
    final cpf = mascararCpf('${d['cpf'] ?? ''}');
    return [
      Cartao(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.resumo[0].toUpperCase() + t.resumo.substring(1),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (cpf.isNotEmpty) Text('CPF $cpf'),
          Text(
              '${d['papel'] == 'representante' ? 'Representante do locatário' : 'Locatário'} · '
              '${d['lat'] == null ? 'sem localização' : 'com localização'}',
              style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
          if (tracos.isNotEmpty) ...[
            const SizedBox(height: 12),
            AspectRatio(
              aspectRatio: 3,
              child: DecoratedBox(
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                  child: CustomPaint(painter: PintorAssinatura(tracos))),
            ),
          ],
        ]),
      ),
      if (widget.editavel) ...[
        const SizedBox(height: 12),
        TextButton(
          onPressed: () async {
            final sim = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Fazer o termo de novo?'),
                content: const Text('O termo atual é trocado quando o novo for guardado.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                  FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Fazer de novo')),
                ],
              ),
            );
            if (sim == true && mounted) setState(() => _feito = null);
          },
          child: const Text('Fazer de novo'),
        ),
      ],
    ];
  }

  Widget _chips<T>(List<(T, String)> opcoes, T atual, ValueChanged<T> aoEscolher) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (v, r) in opcoes)
            ChoiceChip(label: Text(r), selected: v == atual, showCheckmark: false, onSelected: (_) => aoEscolher(v)),
        ]),
      );

  List<Widget> _formulario() {
    final assina = _situacao == SituacaoTermo.compareceu;
    final falta = assina ? faltaNoTermo(nome: _nome.text, cpf: _cpf.text, pontos: _pontos) : '';
    return [
      _chips([
        (SituacaoTermo.compareceu, 'Compareceu'),
        (SituacaoTermo.recusou, 'Não quis assinar'),
        (SituacaoTermo.ausente, 'Não compareceu'),
      ], _situacao, (v) => setState(() => _situacao = v)),
      if (_situacao != SituacaoTermo.ausente) ...[
        _chips([(false, 'Locatário'), (true, 'Representante')], _representante, (v) => setState(() => _representante = v)),
        TextField(
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: assina ? 'Nome completo de quem assina' : 'Nome (se informou)'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        if (_representante) ...[
          TextField(
            controller: _emNomeDe,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Em nome de qual locatário'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
        ],
      ],
      if (assina) ...[
        TextField(
          controller: _cpf,
          keyboardType: TextInputType.number,
          inputFormatters: [
            TextInputFormatter.withFunction((_, novo) {
              final t = formatarCpf(novo.text);
              return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
            }),
          ],
          decoration: const InputDecoration(labelText: 'CPF'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Text(
            declaracaoDoTermo(widget.vistoria.tipo.name, widget.vistoria.endereco,
                representante: _representante, emNomeDe: _emNomeDe.text),
            style: const TextStyle(fontSize: 14, height: 1.4)),
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: 3,
          child: LayoutBuilder(builder: (_, caixa) {
            final t = Size(caixa.maxWidth, caixa.maxHeight);
            Offset n(Offset p) => Offset((p.dx / t.width).clamp(0.0, 1.0), (p.dy / t.height).clamp(0.0, 1.0));
            return GestureDetector(
              onPanStart: (d) {
                FocusScope.of(context).unfocus();
                setState(() => _tracos.add([n(d.localPosition)]));
              },
              onPanUpdate: (d) => setState(() => _tracos.last.add(n(d.localPosition))),
              child: DecoratedBox(
                decoration: BoxDecoration(
                    color: Colors.white, border: Border.all(color: Colors.black26), borderRadius: BorderRadius.circular(10)),
                child: CustomPaint(painter: PintorAssinatura(_tracos), size: t),
              ),
            );
          }),
        ),
        Row(children: [
          Expanded(
              child: Text('Assine com o dedo.', style: TextStyle(fontSize: 13, color: CoresRenova.apagado))),
          TextButton(onPressed: _tracos.isEmpty ? null : () => setState(_tracos.clear), child: const Text('Limpar')),
        ]),
      ],
      const SizedBox(height: 8),
      FilledButton(
        onPressed: falta.isNotEmpty || _guardando ? null : _guardar,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        child: Text(_guardando ? 'Guardando…' : (falta.isNotEmpty ? falta : (assina ? 'Assinar o termo' : 'Registrar'))),
      ),
    ];
  }
}
