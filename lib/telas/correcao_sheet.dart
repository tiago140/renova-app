import 'package:flutter/material.dart';

import '../dados/ia_remota.dart';
import '../tema.dart';
import 'ui.dart';

/// O que a IA (ou o corretor local) propôs para o texto do item.
class PropostaIa {
  final String antes;
  final String texto;
  final List<Alteracao> alteracoes;
  final List<String> avisos;
  final List<DefeitoIa> defeitos;
  final int fotosLidas;

  const PropostaIa({
    required this.antes,
    required this.texto,
    this.alteracoes = const [],
    this.avisos = const [],
    this.defeitos = const [],
    this.fotosLidas = 0,
  });
}

/// Tela de correção: antes → depois, cada troca com o motivo, avisos
/// (texto × fotos) e defeitos que vão para "Sugestão de reparos".
/// O texto corrigido pode ser ajustado aqui mesmo. Devolve o texto escolhido.
class CorrecaoSheet extends StatefulWidget {
  final PropostaIa proposta;

  const CorrecaoSheet({super.key, required this.proposta});

  @override
  State<CorrecaoSheet> createState() => _CorrecaoSheetState();
}

class _CorrecaoSheetState extends State<CorrecaoSheet> {
  late final _texto = TextEditingController(text: widget.proposta.texto);
  bool _verAntes = false;

  /// Mudanças de fato aceitas (a IA não aplica sozinha: o vistoriador decide).
  final _aceitas = <Alteracao>{};

  void _alternarFato(Alteracao a, bool aceitar) {
    final t = _texto.text;
    final de = aceitar ? a.de : a.para;
    final para = aceitar ? a.para : a.de;
    final i = t.indexOf(de);
    setState(() {
      if (i >= 0) _texto.text = t.replaceRange(i, i + de.length, para);
      aceitar ? _aceitas.add(a) : _aceitas.remove(a);
    });
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.proposta;
    final igual = p.antes.trim() == p.texto.trim();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.82,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (_, rolagem) => Column(children: [
          Expanded(
            child: ListView(
              controller: rolagem,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              children: [
                Row(children: [
                  const Icon(Icons.auto_fix_high_rounded, color: CoresRenova.laranja),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Correção no padrão Renova', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                  if (p.fotosLidas > 0)
                    Selo('${p.fotosLidas} fotos lidas', cor: CoresRenova.azul, icone: Icons.photo_library_rounded),
                ]),
                const SizedBox(height: 12),
                if (p.antes.isNotEmpty) ...[
                  InkWell(
                    onTap: () => setState(() => _verAntes = !_verAntes),
                    child: Row(children: [
                      Text(igual ? 'SEU TEXTO JÁ ESTÁ CERTO' : 'ANTES',
                          style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w700,
                              color: igual ? CoresRenova.ok : CoresRenova.apagado)),
                      const Spacer(),
                      Icon(_verAntes ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                          size: 18, color: CoresRenova.apagado),
                    ]),
                  ),
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 180),
                    crossFadeState: _verAntes ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                    firstChild: Text(p.antes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
                    secondChild: Text(p.antes, style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
                  ),
                  const SizedBox(height: 12),
                ],
                Text('DEPOIS (pode ajustar)',
                    style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w700, color: CoresRenova.ok)),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: CoresRenova.okSuave,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: CoresRenova.ok.withValues(alpha: 0.35)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: TextField(
                    controller: _texto,
                    minLines: 2,
                    maxLines: 10,
                    textCapitalization: TextCapitalization.sentences,
                    style: TextStyle(fontSize: 15.5, height: 1.45, color: CoresRenova.tinta),
                    decoration: const InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                if (p.alteracoes.any((a) => a.ehFato)) ...[
                  const SizedBox(height: 16),
                  _faixa(
                    Icons.priority_high_rounded,
                    CoresRenova.laranjaEscuro,
                    CoresRenova.laranjaSuave,
                    const Text('A Nova sugere mudar um fato. Marque só o que estiver certo.',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  for (final a in p.alteracoes.where((a) => a.ehFato))
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _aceitas.contains(a),
                      onChanged: (v) => _alternarFato(a, v ?? false),
                      title: _alteracao(a),
                      subtitle: Text(_aceitas.contains(a) ? 'Aceita' : 'Toque para aceitar',
                          style: TextStyle(fontSize: 11, color: CoresRenova.apagado)),
                    ),
                ],
                if (p.alteracoes.any((a) => !a.ehFato)) ...[
                  const SizedBox(height: 16),
                  Rotulo('Correções de escrita · ${p.alteracoes.where((a) => !a.ehFato).length}'),
                  for (final a in p.alteracoes.where((a) => !a.ehFato)) _alteracao(a),
                ],
                if (p.avisos.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Rotulo('Confira'),
                  for (final a in p.avisos)
                    _faixa(Icons.warning_amber_rounded, CoresRenova.aviso, CoresRenova.avisoSuave, Text(a)),
                ],
                if (p.defeitos.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Rotulo('Defeitos · vão para a Sugestão de reparos'),
                  for (final d in p.defeitos)
                    _faixa(
                      Icons.build_circle_rounded,
                      CoresRenova.pendente,
                      CoresRenova.pendenteSuave,
                      Text.rich(TextSpan(children: [
                        TextSpan(text: d.descricao, style: const TextStyle(fontWeight: FontWeight.w600)),
                        if (d.reparo.isNotEmpty) TextSpan(text: '  ›  ${d.reparo}'),
                      ])),
                    ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Manter o meu')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, _texto.text.trim()),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Usar corrigido'),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _alteracao(Alteracao a) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [
          if (a.de.isNotEmpty)
            Text(a.de,
                style: TextStyle(
                    color: CoresRenova.pendente, decoration: TextDecoration.lineThrough, fontSize: 14)),
          if (a.de.isNotEmpty) Icon(Icons.arrow_forward_rounded, size: 16, color: CoresRenova.apagado),
          Text(a.para, style: TextStyle(color: CoresRenova.ok, fontWeight: FontWeight.w700, fontSize: 14)),
          if (a.motivo.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: CoresRenova.fundo, borderRadius: BorderRadius.circular(999)),
              child: Text(a.motivo, style: TextStyle(fontSize: 11, color: CoresRenova.apagado)),
            ),
        ]),
      );

  Widget _faixa(IconData icone, Color cor, Color fundo, Widget texto) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: fundo, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icone, color: cor, size: 18),
          const SizedBox(width: 8),
          Expanded(child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 13, height: 1.35), child: texto)),
        ]),
      );
}
