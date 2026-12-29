// Consumo do celular no expediente (Tiago, 29/12/2026: "app consumindo muita bateria e esquentando"). A cada
// 5 minutos anota em rv_app_desempenho, tipo 'consumo': bateria, temperatura, quanto do processador o Renova
// usou desde a medida anterior e o que estava ligado. Só mede: não muda nada no app. Só Android.
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../dominio/jornada.dart';
import 'banco.dart';
import 'ditado_app.dart';
import 'galeria_camera.dart';
import 'rastreio.dart';
import 'retorno_camera.dart';
import 'sincronizacao.dart';
import 'telemetria.dart';

class MedidorConsumo {
  MedidorConsumo._();

  static Timer? _laco;
  static Map<String, Object?>? _anterior;

  static void iniciar(Banco banco) {
    _laco ??= Timer.periodic(const Duration(minutes: 5), (_) => unawaited(_medir(banco)));
  }

  static Future<void> _medir(Banco banco) async {
    try {
      if (!emExpediente(await banco.vistorias(), DateTime.now())) {
        _anterior = null;
        return;
      }
      final agora = await Aparelho.consumo();
      if (agora == null) return;
      final onde = RetornoCamera.ativa
          ? 'camera_celular'
          : GaleriaCamera.cameraDoAppAberta > 0
              ? 'camera_app'
              : WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed
                  ? 'tela'
                  : 'fora';
      Telemetria.instancia.anotar('consumo', extra: {
        ...extraConsumo(_anterior, agora),
        'onde': onde,
        'mic': DitadoApp.instancia.ouvindo,
        'gps': Rastreio.instancia.noFundo,
        'pendentes': Sincronizacao.instancia.estado.value.pendentes,
      });
      _anterior = agora;
    } catch (e) {
      debugPrint('Consumo: $e');
    }
  }
}

/// Puro (testável): a leitura do Android com `cpu_pct` (processador do Renova desde a leitura anterior,
/// 100 = um núcleo inteiro o tempo todo) no lugar dos contadores.
Map<String, Object?> extraConsumo(Map<String, Object?>? anterior, Map<String, Object?> agora) {
  final m = Map<String, Object?>.of(agora)
    ..remove('cpu_ms')
    ..remove('relogio_ms');
  final cpu = (agora['cpu_ms'] as num?), relogio = (agora['relogio_ms'] as num?);
  final cpu0 = (anterior?['cpu_ms'] as num?), relogio0 = (anterior?['relogio_ms'] as num?);
  if (cpu == null || relogio == null || cpu0 == null || relogio0 == null) return m;
  final passou = relogio - relogio0, usou = cpu - cpu0;
  // Contador zera quando o Android mata e reabre o app.
  if (passou > 0 && usou >= 0) m['cpu_pct'] = (usou * 1000 / passou).round() / 10;
  return m;
}
