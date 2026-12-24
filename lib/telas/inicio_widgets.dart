import 'package:flutter/material.dart';

import '../dados/agenda_remota.dart' show SeloEntrada;
import '../dominio/arrumar_inicio.dart';
import '../tema.dart';
import 'ui.dart';
import 'visor_pdf.dart';

/// Vistoria em andamento: um cartão só, com quanto falta e os dois botões (igual ao iPhone).
class HeroVistoria extends StatelessWidget {
  final String tipo;
  final Color cor;
  final String hora;
  final String endereco;
  final String imobiliaria;
  final ({int prontos, int total}) contagem;

  /// Aviso do escritório (agenda mudou depois de começar).
  final Widget? aviso;
  final VoidCallback aoContinuar;
  final VoidCallback aoMapa;

  const HeroVistoria(
      {super.key,
      required this.tipo,
      required this.cor,
      required this.hora,
      required this.endereco,
      required this.contagem,
      required this.aoContinuar,
      required this.aoMapa,
      this.imobiliaria = '',
      this.aviso});

  @override
  Widget build(BuildContext context) => Cartao(
        raio: 24,
        aoTocar: aoContinuar,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Selo(tipo.toUpperCase(), cor: Colors.white, fundo: seloDoRotulo(tipo, cor)),
            const Spacer(),
            Text(hora, style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
          ]),
          const SizedBox(height: 10),
          Text(endereco, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, height: 1.25)),
          if (imobiliaria.trim().isNotEmpty)
            Text(imobiliaria, style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
          if (aviso != null) ...[const SizedBox(height: 8), aviso!],
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
                value: contagem.total == 0 ? 0 : contagem.prontos / contagem.total,
                minHeight: 8,
                color: CoresRenova.azul,
                backgroundColor: CoresRenova.linha),
          ),
          const SizedBox(height: 6),
          Text(contagemDeItens(contagem), style: TextStyle(fontSize: 13, color: CoresRenova.apagado)),
          const SizedBox(height: 12),
          BotoesDoCartao(aoMapa: aoMapa, principal: 'Continuar', aoPrincipal: aoContinuar),
        ]),
      );
}

/// Mapa, PDF (quando há) e o botão laranja. Com o PDF, o laranja desce para a sua própria linha: nada encolhe nem corta.
class BotoesDoCartao extends StatelessWidget {
  final VoidCallback aoMapa;
  final VoidCallback? aoPdf;
  final String principal;
  final VoidCallback aoPrincipal;

  const BotoesDoCartao(
      {super.key, required this.aoMapa, required this.principal, required this.aoPrincipal, this.aoPdf});

  @override
  Widget build(BuildContext context) {
    // Botões lado a lado: a letra grande não cresce aqui (só onde há espaço).
    Widget menor(IconData icone, String rotulo, VoidCallback acao) => OutlinedButton.icon(
          onPressed: acao,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 14)),
          icon: Icon(icone, size: 20),
          label: Text(rotulo, maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling),
        );
    final laranja = FilledButton.icon(
      onPressed: aoPrincipal,
      style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48), backgroundColor: CoresRenova.laranja, foregroundColor: Colors.white),
      icon: const Icon(Icons.play_arrow_rounded),
      label: FittedBox(
          fit: BoxFit.scaleDown, child: Text(principal, maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling)),
    );
    if (aoPdf == null) {
      return Row(children: [
        menor(Icons.map_rounded, 'Mapa', aoMapa),
        const SizedBox(width: 8),
        Expanded(child: laranja),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: menor(Icons.map_rounded, 'Mapa', aoMapa)),
        const SizedBox(width: 8),
        Expanded(child: menor(Icons.picture_as_pdf_rounded, 'PDF', aoPdf!)),
      ]),
      const SizedBox(height: 8),
      laranja,
    ]);
  }
}

/// Vistoria em uma linha: hora, endereço, tipo e lugar. O toque abre.
class LinhaCurta extends StatelessWidget {
  final String hora;
  final String titulo;
  final String apoio;
  final Color cor;
  final bool nova;
  final SeloEntrada? selo;
  final Widget? aviso;
  final VoidCallback aoTocar;

  const LinhaCurta(
      {super.key,
      required this.hora,
      required this.titulo,
      required this.apoio,
      required this.cor,
      required this.aoTocar,
      this.nova = false,
      this.selo,
      this.aviso});

  @override
  Widget build(BuildContext context) => Cartao(
        aoTocar: aoTocar,
        padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
        child: Row(children: [
          // Largura mínima para as horas alinharem; "Manhã" e "Tarde" crescem um pouco. Nunca corta.
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 46),
            child: Text(hora.isEmpty ? '—' : hora,
                maxLines: 1,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: cor,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.3)),
              Text(apoio, style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
              if (nova || selo != null || aviso != null) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (nova) Selo('NOVO', cor: Colors.white, fundo: CoresRenova.laranja),
                  if (selo != null) SeloDaEntrada(selo!),
                  ?aviso,
                ]),
              ],
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: CoresRenova.apagado),
        ]),
      );
}

/// Topo do Início: o dia, quantas vistorias há hoje e as duas abas.
class TopoInicio extends StatelessWidget {
  final DateTime agora;
  final bool envio;

  /// Vistorias de hoje na agenda; null = ainda não se sabe.
  final int? hoje;

  /// Quantas fotos (e textos) ainda faltam subir, e se o envio está parado.
  final int faltam;
  final bool parado;
  final ValueChanged<bool> aoTrocar;
  final VoidCallback aoPerfil;

  const TopoInicio(
      {super.key,
      required this.agora,
      required this.envio,
      required this.hoje,
      required this.faltam,
      required this.parado,
      required this.aoTrocar,
      required this.aoPerfil});

  static const _dias = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo'];

  @override
  Widget build(BuildContext context) {
    final n = hoje ?? 0;
    final titulo = envio ? 'Envio' : (n > 0 ? 'Hoje · $n ${n == 1 ? 'vistoria' : 'vistorias'}' : 'Suas vistorias');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_dias[agora.weekday - 1]}, ${formatarData(agora).substring(0, 5)}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: CoresRenova.azul)),
              Text(titulo, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.15, color: CoresRenova.tinta)),
            ]),
          ),
          BotaoRedondo(Icons.person_outline_rounded, 'Perfil', aoPerfil),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: CoresRenova.linha.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            _aba(false, Icons.event_note_rounded, 'Vistorias'),
            _aba(true, Icons.cloud_upload_rounded, 'Envio'),
          ]),
        ),
      ]),
    );
  }

  Widget _aba(bool valor, IconData icone, String rotulo) {
    final sel = envio == valor;
    return Expanded(
      child: Semantics(
        button: true,
        selected: sel,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => aoTrocar(valor),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: sel ? CoresRenova.painel : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                boxShadow: sel ? sombraSuave : null),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icone, size: 18, color: sel ? CoresRenova.tinta : CoresRenova.apagado),
              const SizedBox(width: 6),
              // Duas abas na mesma linha: a letra grande não cresce aqui.
              Text(rotulo,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontWeight: FontWeight.w600, color: sel ? CoresRenova.tinta : CoresRenova.apagado)),
              if (valor && faltam > 0) ...[
                const SizedBox(width: 6),
                Semantics(
                  label: '$faltam para subir',
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 22),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    alignment: Alignment.center,
                    height: 22,
                    decoration: BoxDecoration(
                        color: parado ? const Color(0xFF9A4A00) : CoresRenova.azulForte, borderRadius: BorderRadius.circular(99)),
                    child: Text(faltam > 999 ? '999+' : '$faltam',
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.1, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Finalizadas que ainda não estão inteiras no sistema: saíram da lista, mas o Início diz quantas são e leva até elas.
class LinhaSubindo extends StatelessWidget {
  final int quantas;
  final VoidCallback aoTocar;
  const LinhaSubindo({super.key, required this.quantas, required this.aoTocar});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: aoTocar,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Row(children: [
            Icon(Icons.cloud_upload_rounded, size: 18, color: CoresRenova.azul),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  quantas == 1 ? '1 finalizada ainda subindo: ver no Envio' : '$quantas finalizadas ainda subindo: ver no Envio',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: CoresRenova.azul)),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: CoresRenova.azul),
          ]),
        ),
      );
}
