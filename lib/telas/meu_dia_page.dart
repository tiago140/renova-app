import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../tema.dart';
import 'ui.dart';

/// "Meu dia" (03/12/2026): o vistoriador vê as vistorias dele, quantas já saíram, quantas a Nova liberaria
/// sozinha e o que segurou as outras. É para aprender com o próprio número; não mostra nota nem ranking.
/// Servidor: rv_app_meu_dia(p_dias) (só as vistorias do próprio login).
class MeuDiaPage extends StatefulWidget {
  const MeuDiaPage({super.key});

  @override
  State<MeuDiaPage> createState() => _MeuDiaPageState();
}

class _MeuDiaPageState extends State<MeuDiaPage> {
  int _dias = 1;
  Map<String, dynamic>? _dados;
  String? _erro;
  bool _lendo = false;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    setState(() {
      _lendo = true;
      _erro = null;
    });
    try {
      final r = await Supabase.instance.client
          .rpc('rv_app_meu_dia', params: {'p_dias': _dias}).timeout(const Duration(seconds: 15));
      if (!mounted) return;
      setState(() => _dados = (r as Map).cast<String, dynamic>());
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não deu para carregar agora. Confira a internet e tente de novo.');
    } finally {
      if (mounted) setState(() => _lendo = false);
    }
  }

  int _n(String k) => (_dados?[k] as num?)?.toInt() ?? 0;

  Widget _numero(String titulo, String valor, {Color? cor}) => Expanded(
        child: Cartao(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titulo, style: TextStyle(fontSize: 12, color: CoresRenova.apagado)),
            const SizedBox(height: 4),
            Text(valor, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: cor ?? CoresRenova.tinta)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = _dados;
    final motivos = [for (final m in (d?['motivos'] as List? ?? const [])) if (m is Map) m];
    final vistorias = [for (final v in (d?['vistorias'] as List? ?? const [])) if (v is Map) v];
    final concluidas = _n('concluidas');
    return Scaffold(
      appBar: AppBar(title: const Text('Meu dia')),
      body: RefreshIndicator(
        onRefresh: _ler,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          Wrap(spacing: 8, children: [
            for (final (n, rotulo) in [(1, 'Hoje'), (7, '7 dias'), (30, '30 dias')])
              ChoiceChip(
                label: Text(rotulo),
                selected: _dias == n,
                showCheckmark: false,
                onSelected: (_) {
                  setState(() => _dias = n);
                  _ler();
                },
              ),
          ]),
          const SizedBox(height: 12),
          if (_erro != null) Text(_erro!, style: TextStyle(color: CoresRenova.pendente)),
          if (d == null && _lendo) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (d != null) ...[
            Row(children: [
              _numero('Concluídas', '$concluidas'),
              const SizedBox(width: 8),
              _numero('Já liberadas', '${_n('liberadas')}'),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              _numero('Sairiam sozinhas', '${_n('sairiam_sozinhas')}', cor: CoresRenova.ok),
              const SizedBox(width: 8),
              _numero('Em revisão', '${_n('em_revisao')}'),
            ]),
            const SizedBox(height: 8),
            Text('"Sairiam sozinhas": a Nova conferiu e não achou nada que precisasse da equipe.',
                style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
            if (motivos.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Rotulo('O que segurou na revisão'),
              for (final m in motivos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Icon(Icons.info_outline_rounded, size: 18, color: CoresRenova.laranja),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${m['exemplo'] ?? m['codigo']}'.replaceAll('_', ' '))),
                    Text('${m['n']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                ),
            ],
            const SizedBox(height: 16),
            Rotulo('Vistorias · ${vistorias.length}'),
            if (vistorias.isEmpty)
              Text('Nenhuma vistoria concluída neste período.', style: TextStyle(color: CoresRenova.apagado)),
            for (final v in vistorias)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Cartao(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text('${v['codigo'] ?? ''}'.isEmpty ? 'Vistoria' : '${v['codigo']}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      Selo(
                        v['pela_nova'] == true
                            ? 'SAIU SOZINHA'
                            : v['liberada'] == true
                                ? 'LIBERADA'
                                : v['sairia'] == true
                                    ? 'PRONTA'
                                    : 'EM REVISÃO',
                        cor: v['liberada'] == true || v['sairia'] == true ? CoresRenova.ok : CoresRenova.aviso,
                      ),
                    ]),
                    if ('${v['endereco'] ?? ''}'.isNotEmpty)
                      Text('${v['endereco']}', style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
                    for (final m in (v['motivos'] as List? ?? const []))
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• $m', style: const TextStyle(fontSize: 12.5)),
                      ),
                  ]),
                ),
              ),
          ],
        ]),
      ),
    );
  }
}
