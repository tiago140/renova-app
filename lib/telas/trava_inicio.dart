import 'package:flutter/material.dart';

import '../dados/localizacao.dart';
import '../dados/painel_remoto.dart';
import '../dominio/geofence.dart';
import '../dominio/modelos.dart';

/// Trava de GPS ao INICIAR a vistoria (Tiago, 17/12/2026): para o vistoriador que a equipe marcou, só inicia a até
/// 150 m do endereço. Fora do raio, o app explica, deixa avisar a equipe e só segue quando ela libera (ou quando
/// chegar ao endereço). Devolve verdadeiro se pode iniciar.
Future<bool> podeIniciarNoEndereco(BuildContext context, Vistoria v) async {
  if (!gpsNoInicio() || v.excecaoLocal) return true;
  while (true) {
    final agenda = v.agendaId;
    final liberado = agenda != null && await PainelRemoto.inicioLiberado(agenda);
    Posicao? p;
    try {
      p = await posicaoAtual();
    } catch (_) {
      p = null;
    }
    final r = verificarInicio(
      liberado: liberado,
      alvoLatitude: v.latitude,
      alvoLongitude: v.longitude,
      latitude: p?.latitude,
      longitude: p?.longitude,
      precisao: p?.precisao ?? 0,
    );
    if (r.permitido) return true;
    if (!context.mounted) return false;
    final acao = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(r.motivo == MotivoInicio.semGps ? 'Ligue a localização' : 'Você não está no endereço'),
        content: Text('${r.mensagem}\n\nEndereço da vistoria errado? Avise a equipe: ela confere e libera o início ou corrige o endereço.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop('voltar'), child: const Text('Voltar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop('avisar'), child: const Text('Avisar a equipe')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop('tentar'), child: const Text('Tentar de novo')),
        ],
      ),
    );
    if (acao == 'avisar') {
      final ok = agenda != null && await PainelRemoto.avisarInicioFora(agenda, r.distancia?.round());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ok
              ? 'Equipe avisada. Quando ela liberar, toque em Tentar de novo.'
              : 'Sem internet para avisar agora. Tente de novo com sinal.'),
        ));
      }
      continue;
    }
    if (acao == 'tentar') continue;
    return false;
  }
}
