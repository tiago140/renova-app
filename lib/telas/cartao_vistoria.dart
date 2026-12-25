import 'package:flutter/material.dart';

import '../tema.dart';
import 'ui.dart';

/// Topo dos cartões de vistoria (Tiago, 20/12/2026: "as informações principais com mais destaque").
///
/// Em destaque, nesta ordem: horário (grande, sem caixa de largura fixa, nunca cortado: "09:00", "Manhã",
/// "Tarde"), tipo de vistoria (na cor do tipo) e imobiliária. O endereço vem logo abaixo. Com letras extra
/// grandes ou celular estreito, o horário e o tipo descem de linha em vez de se atropelarem.
class TopoCartaoVistoria extends StatelessWidget {
  final String horario;

  /// Dia curto ("20/12"), quando o cartão não está agrupado por dia.
  final String? dia;
  final String tipo;
  final Color cor;
  final String imobiliaria;
  final String endereco;
  final String local;

  /// Selos de alerta que ficam visíveis (ex.: NOVO).
  final List<Widget> selos;

  const TopoCartaoVistoria({
    super.key,
    required this.horario,
    required this.tipo,
    required this.cor,
    required this.imobiliaria,
    required this.endereco,
    this.local = '',
    this.dia,
    this.selos = const [],
  });

  @override
  Widget build(BuildContext context) {
    final semHorario = horario.trim().isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            semHorario ? 'Sem horário' : horario,
            softWrap: true,
            style: TextStyle(
              fontSize: semHorario ? 15 : 18,
              height: 1.1,
              fontWeight: FontWeight.w800,
              color: cor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (dia != null && dia!.isNotEmpty)
            Text(dia!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: CoresRenova.apagado)),
          Selo(tipo.toUpperCase(), cor: Colors.white, fundo: seloDoRotulo(tipo, cor)),
          ...selos,
        ],
      ),
      if (imobiliaria.trim().isNotEmpty) ...[
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.apartment_rounded, size: 18, color: CoresRenova.apagado),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(imobiliaria, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.25)),
          ),
        ]),
      ],
      const SizedBox(height: 6),
      Text(endereco, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, height: 1.3)),
      if (local.isNotEmpty) Text(local, style: TextStyle(color: CoresRenova.apagado, fontSize: 13)),
    ]);
  }
}

/// "Ver mais": o que não é principal (código, porte, observação, equipe, frustrada, cancelar) fica
/// recolhido até o vistoriador tocar.
class VerMaisCartao extends StatelessWidget {
  final bool aberto;
  final VoidCallback aoTocar;
  final List<Widget> filhos;

  const VerMaisCartao({super.key, required this.aberto, required this.aoTocar, required this.filhos});

  @override
  Widget build(BuildContext context) {
    if (filhos.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextButton.icon(
        onPressed: aoTocar,
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          foregroundColor: CoresRenova.azul,
        ),
        icon: Icon(aberto ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20),
        label: Text(aberto ? 'Ver menos' : 'Ver mais'),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.topCenter,
        child: aberto
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final f in filhos) Padding(padding: const EdgeInsets.only(bottom: 8), child: f),
              ])
            : const SizedBox(width: double.infinity),
      ),
    ]);
  }
}
