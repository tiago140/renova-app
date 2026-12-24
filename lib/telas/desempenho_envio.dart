import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dados/medida_envio.dart';
import '../dados/relatorio_erros.dart';
import '../dados/sincronizacao.dart';
import '../tema.dart';

/// Contador de desempenho e de erros do envio (tela "Envio para a nuvem").
/// Mostra o que o celular mediu: velocidade, tempo por foto, fotos enviadas,
/// falhas e os últimos erros do app. Não envia nada: só lê [MedidaEnvio] e
/// [RelatorioErros].

/// Puro (testável): velocidade em texto. [kbps] = kbit/s; 0 = ainda não mediu.
String textoVelocidade(double kbps) {
  if (kbps <= 0) return '—';
  if (kbps >= 1000) return '${(kbps / 1000).toStringAsFixed(1).replaceAll('.', ',')} Mbit/s';
  return '${kbps.round()} kbit/s';
}

/// Puro (testável): quanto tempo faz, em texto curto ("agora", "há 3 min", "há 2 h", "há 4 dias").
String textoHa(DateTime? quando, DateTime agora) {
  if (quando == null) return 'ainda não';
  final d = agora.difference(quando);
  if (d.inSeconds < 45) return 'agora';
  if (d.inMinutes < 60) return 'há ${d.inMinutes < 1 ? 1 : d.inMinutes} min';
  if (d.inHours < 24) return 'há ${d.inHours} h';
  return 'há ${d.inDays} ${d.inDays == 1 ? 'dia' : 'dias'}';
}

/// Puro (testável): tamanho enviado em texto (KB, MB, GB).
String textoTamanho(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / 1048576).toStringAsFixed(1).replaceAll('.', ',')} MB';
  return '${(bytes / 1073741824).toStringAsFixed(2).replaceAll('.', ',')} GB';
}

/// Puro (testável): tempo médio por foto na última rodada ("1,8 s"); nulo se não deu para medir.
String? textoTempoPorFoto(RodadaMedida? r) {
  if (r == null || r.fotos <= 0 || r.duracao.inMilliseconds <= 0) return null;
  final s = r.duracao.inMilliseconds / 1000 / r.fotos;
  return '${s.toStringAsFixed(1).replaceAll('.', ',')} s';
}

/// Puro (testável): resumo em texto para copiar e mandar ao suporte.
String resumoParaCopiar({
  required MedidaEnvio medida,
  required int pendentes,
  required int errosApp,
  required DateTime agora,
  String versao = RelatorioErros.versao,
}) =>
    [
      'Renova App $versao',
      'Velocidade média: ${textoVelocidade(medida.kbpsMedio)} (última rodada: ${textoVelocidade(medida.kbpsUltima)})',
      'Fotos enviadas: ${medida.fotosTotal} (${textoTamanho(medida.bytesTotal)})',
      'Falhas de envio: ${medida.falhasNasUltimas24h(agora)} nas últimas 24 h (${medida.falhasTotal} no total) · Erros do app nesta sessão: $errosApp',
      'Pendentes na fila: $pendentes',
      'Última sincronização: ${textoHa(medida.ultimoSucessoEm, agora)}',
      if (medida.ultimoErro != null) 'Último erro de envio: ${medida.ultimoErro}',
    ].join('\n');

class PainelDesempenho extends StatefulWidget {
  const PainelDesempenho({super.key});

  @override
  State<PainelDesempenho> createState() => _PainelDesempenhoState();
}

class _PainelDesempenhoState extends State<PainelDesempenho> {
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    // A medição muda sozinha enquanto envia: atualiza a cada 2 s com a tela aberta.
    _relogio = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  Widget _numero(String titulo, String valor, {Color? cor}) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: CoresRenova.fundo, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(valor,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: cor ?? CoresRenova.tinta)),
            const SizedBox(height: 2),
            Text(titulo, style: TextStyle(fontSize: 11.5, color: CoresRenova.apagado)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final m = MedidaEnvio.instancia;
    final erros = RelatorioErros.instancia;
    final agora = DateTime.now();
    final pendentes = Sincronizacao.instancia.estado.value.pendentes;
    final porFoto = textoTempoPorFoto(m.ultimaRodada);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: CoresRenova.painel, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.speed_rounded, size: 20, color: CoresRenova.azul),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Desempenho do envio',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CoresRenova.tinta)),
          ),
          IconButton(
            tooltip: 'Copiar resumo',
            icon: const Icon(Icons.copy_rounded, size: 20),
            onPressed: () async {
              final texto = resumoParaCopiar(medida: m, pendentes: pendentes, errosApp: erros.errosNaSessao, agora: DateTime.now());
              await Clipboard.setData(ClipboardData(text: texto));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Resumo copiado.')));
              }
            },
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          _numero('velocidade média', textoVelocidade(m.kbpsMedio)),
          const SizedBox(width: 8),
          _numero('tempo por foto', porFoto ?? '—'),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          _numero('fotos enviadas (${textoTamanho(m.bytesTotal)})', '${m.fotosTotal}'),
          const SizedBox(width: 8),
          _numero('na fila agora', '$pendentes'),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          _numero('falhas de envio (24 h)', '${m.falhasNasUltimas24h()}', cor: m.falhasNasUltimas24h() > 0 ? CoresRenova.laranja : null),
          const SizedBox(width: 8),
          _numero('erros do app (sessão)', '${erros.errosNaSessao}',
              cor: erros.errosNaSessao > 0 ? CoresRenova.pendente : null),
        ]),
        const SizedBox(height: 10),
        Text('Última sincronização com sucesso: ${textoHa(m.ultimoSucessoEm, agora)}',
            style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
        if (erros.aguardandoEnvio > 0)
          Text('${erros.aguardandoEnvio} erro(s) esperando internet para subir ao escritório.',
              style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
        if (m.ultimoErro != null) ...[
          const SizedBox(height: 6),
          Text('Último erro de envio (${textoHa(m.ultimoErroEm, agora)}): ${m.ultimoErro}',
              style: TextStyle(fontSize: 12.5, color: CoresRenova.laranja)),
        ],
        if (erros.recentes.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('ÚLTIMOS ERROS DO APP',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .6, color: CoresRenova.apagado)),
          const SizedBox(height: 4),
          for (final e in erros.recentes.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${textoHa(e.quando, agora)} · ${e.origem}: ${e.texto}',
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: CoresRenova.tinta)),
            ),
        ],
      ]),
    );
  }
}
