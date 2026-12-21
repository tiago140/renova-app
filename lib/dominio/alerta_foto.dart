// Foto direta (Tiago, 20/12/2026): a câmera do app guarda TODA foto tirada, sem perguntar se ficou boa. O que
// antes recusava a foto (preta, vazia, mão na frente, tremida) agora só vira um alerta: a foto entra na vistoria,
// o vistoriador vê um aviso curto que não trava a câmera e o revisor recebe o sinal (rv_app_desempenho,
// tipo 'foto_alerta'). Não reintroduzir etapa de aprovação na câmera.
import 'mao_na_foto.dart' show RecusaFoto;

class AlertaFoto {
  /// Código curto para a telemetria: 'preta', 'vazia', 'mao', 'tremida'.
  final String codigo;

  /// Aviso curto ao vistoriador (não trava nada).
  final String aviso;

  const AlertaFoto(this.codigo, this.aviso);
}

/// Puro (testável): o alerta da foto já guardada. [recusa] = o que o processador viu (preta, vazia, mão);
/// [tremida] = nitidez baixa com o celular mexendo. Nulo = foto sem alerta.
AlertaFoto? alertaDaFoto({RecusaFoto? recusa, bool tremida = false}) {
  if (recusa != null) {
    final codigo = switch (recusa.titulo) {
      'Foto preta' => 'preta',
      'Foto vazia' => 'vazia',
      'Mão na foto' => 'mao',
      _ => 'outro',
    };
    final motivo = switch (codigo) {
      'preta' => 'saiu escura',
      'vazia' => 'saiu sem imagem',
      'mao' => 'parece ter mão ou dedo na frente',
      _ => 'pode ter problema',
    };
    return AlertaFoto(codigo, 'Foto guardada, mas $motivo. Se quiser, tire outra.');
  }
  if (tremida) return const AlertaFoto('tremida', 'Foto guardada, mas pode ter saído tremida. Se quiser, tire outra.');
  return null;
}
