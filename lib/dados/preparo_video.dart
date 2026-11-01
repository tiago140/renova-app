import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:light_compressor/light_compressor.dart';

/// Vídeo leve para a nuvem (pedido do dono, 01/11/2026: "deixa tudo programado, por segurança").
///
/// A câmera do app já grava a 720p e 1 Mbps (leve). Este preparo é a rede de segurança: se um vídeo
/// grande chegar à fila de envio (outra câmera, gravação longa, versão antiga), ele é recomprimido
/// ANTES de subir — sozinho, sem o vistoriador fazer nada. Regras de segurança:
/// - o original NUNCA é alterado nem apagado aqui; sobe uma cópia (`<vídeo>.env.mp4`, ao lado);
/// - a cópia só vale se ficou pelo menos 10% menor; senão sobe o original;
/// - qualquer erro ou falta de suporte → sobe o original (nunca bloqueia o envio);
/// - a cópia fica guardada até o envio ser confirmado: se a internet cair e o envio recomeçar, o mesmo
///   arquivo é reaproveitado (o envio em pedaços não pode mudar de tamanho no meio);
/// - nada vai para a galeria (a saída é na pasta do app).

/// Vídeos até este tamanho sobem como estão (a câmera do app gera ~7,5 MB por minuto).
const limiteVideoParaComprimir = 25 * 1024 * 1024;

/// Puro (testável): vale tentar comprimir um vídeo deste tamanho?
bool deveComprimirVideo(int bytes) => bytes > limiteVideoParaComprimir;

/// Puro (testável): a cópia comprimida serve? (existe e é pelo menos 10% menor que o original.)
bool videoComprimidoServe({required int original, required int comprimido}) =>
    comprimido > 0 && comprimido <= original * 0.9;

/// Caminho da cópia leve de um vídeo.
String caminhoCopiaLeve(String caminho) => '$caminho.env.mp4';

class PreparoVideo {
  PreparoVideo._();

  /// Só nos testes: troca o compressor real.
  @visibleForTesting
  static Future<String?> Function(String origem, String destino)? compressorDeTeste;

  /// O arquivo que deve subir: a cópia leve, se valer a pena e der certo; senão o próprio [original].
  static Future<File> paraEnvio(File original) async {
    try {
      if (compressorDeTeste == null && !Platform.isAndroid) return original;
      final tamanho = await original.length();
      final copia = File(caminhoCopiaLeve(original.path));
      // Já preparada numa tentativa anterior: reaproveita (o envio recomeça do mesmo arquivo).
      if (await copia.exists() && videoComprimidoServe(original: tamanho, comprimido: await copia.length())) return copia;
      if (!deveComprimirVideo(tamanho)) return original;
      final tmp = '${copia.path}.parcial';
      await _apagar(File(tmp));
      final saida = await (compressorDeTeste ?? _comprimir)(original.path, tmp);
      if (saida == null) {
        await _apagar(File(tmp));
        return original;
      }
      final feito = File(saida);
      if (!await feito.exists() || !videoComprimidoServe(original: tamanho, comprimido: await feito.length())) {
        await _apagar(feito);
        return original;
      }
      await _apagar(copia);
      // A biblioteca grava na pasta do app dela (não escolhemos o destino): copia para ao lado do original.
      await feito.copy(copia.path);
      await _apagar(feito);
      return copia;
    } catch (e) {
      debugPrint('PreparoVideo: sobe o original ($e)');
      return original;
    }
  }

  /// Depois do envio confirmado: a cópia leve não é mais necessária.
  static Future<void> limpar(String caminhoOriginal) => _apagar(File(caminhoCopiaLeve(caminhoOriginal)));

  static Future<void> _apagar(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// [destino] só vale nos testes: a biblioteca escolhe a pasta (dentro do app, nunca a galeria).
  static Future<String?> _comprimir(String origem, String destino) async {
    final r = await LightCompressor().compressVideo(
      path: origem,
      videoQuality: VideoQuality.medium,
      isMinBitrateCheckEnabled: true,
      video: Video(videoName: 'envio_${DateTime.now().millisecondsSinceEpoch}'),
      android: AndroidConfig(isSharedStorage: false, saveAt: SaveAt.Movies),
      ios: IOSConfig(saveInGallery: false),
    );
    return r is OnSuccess ? r.destinationPath : null;
  }
}
