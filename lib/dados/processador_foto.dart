import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;

import '../dominio/estabilizador.dart';
import '../dominio/repetidas.dart';
import 'cofre_fotos.dart' show ladoMiniatura;
import 'desempenho.dart';

class FotoProcessada {
  final Uint8List bytes;
  final int hash;
  final double nitidez;

  /// Miniatura (~[ladoMiniatura] px no lado menor), já na posição certa: vira o
  /// arquivo `.mini.jpg` sem comprimir de novo. Nula = o cofre gera.
  final Uint8List? miniatura;

  /// SHA-256 de [bytes], calculado fora da thread de UI. Nulo = o cofre calcula.
  final String? sha256;

  const FotoProcessada(this.bytes, this.hash, this.nitidez, {this.miniatura, this.sha256});
}

/// Prepara a foto (câmera do app ou galeria) para guardar, numa passada só:
/// - grava os pixels já na posição em que o celular estava (sem depender de
///   EXIF, que cada visualizador interpreta de um jeito);
/// - reduz conforme o celular (lado menor 1600/1080/1080 px, JPEG 84/84/80 —
///   ver [perfilFoto]): nítido no laudo A4 e leve na nuvem e no celular;
/// - a foto e a miniatura das grades saem do mesmo arquivo cru, em paralelo no
///   compressor nativo (que decodifica já reduzido); a miniatura serve também
///   para a impressão digital (repetidas) e a nitidez;
/// - a análise da miniatura e o SHA-256 rodam num isolate: a tela não trava e
///   a foto grande nunca é decodificada no Dart.
///
/// [medir] falso: não entra na medida de velocidade do celular (fotos da
/// câmera do celular são bem maiores que as da câmera do app e fariam um
/// celular bom parecer lento).
Future<FotoProcessada> processarFoto(String caminho, {int rotacao = 0, bool medir = true}) async {
  final relogio = Stopwatch()..start();
  final perfil = perfilFoto(Desempenho.instancia.nivel);
  final grande = FlutterImageCompress.compressWithFile(
    caminho,
    minWidth: perfil.ladoMenor,
    minHeight: perfil.ladoMenor,
    quality: perfil.qualidade,
    rotate: rotacao,
    autoCorrectionAngle: true,
    keepExif: false,
  );
  final pequena = FlutterImageCompress.compressWithFile(
    caminho,
    minWidth: ladoMiniatura,
    minHeight: ladoMiniatura,
    quality: qualidadeMiniatura,
    rotate: rotacao,
    autoCorrectionAngle: true,
    keepExif: false,
  ).then<Uint8List?>((m) => m, onError: (_) => null);
  final bytes = await grande;
  if (bytes == null) throw StateError('Não foi possível processar a foto');
  var mini = await pequena;
  if (mini == null || mini.isEmpty) {
    // Reserva: miniatura a partir da foto já reduzida.
    try {
      mini = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: ladoMiniatura,
        minHeight: ladoMiniatura,
        quality: qualidadeMiniatura,
        keepExif: false,
      );
    } catch (_) {
      mini = null;
    }
  }
  final a = await compute(analisarFoto, (mini: mini, foto: bytes));
  if (medir) Desempenho.instancia.registrar(relogio.elapsed);
  return FotoProcessada(bytes, a.hash, a.nitidez, miniatura: mini, sha256: a.sha256);
}

/// Nitidez (variância do laplaciano na miniatura) abaixo da qual a foto
/// provavelmente saiu tremida/desfocada: o app só AVISA ("tire outra"), nunca
/// descarta nem impede.
const nitidezMinima = 25.0;

/// Puro (testável): avisar que a foto pode ter saído tremida? Sem medida (0) não avisa.
bool fotoTalvezTremida(double nitidez) => nitidez > 0 && nitidez < nitidezMinima;

/// Qualidade JPEG da miniatura das grades.
const qualidadeMiniatura = 72;

/// Puro (roda no isolate; testável): impressão digital e nitidez pela
/// miniatura + SHA-256 da foto. Sem miniatura, só o SHA-256 (hash 0 = sem
/// assinatura, a foto não entra no agrupamento de repetidas).
({int hash, double nitidez, String sha256}) analisarFoto(({Uint8List? mini, Uint8List foto}) e) {
  final sha = crypto.sha256.convert(e.foto).toString();
  final (hash, nit) = e.mini == null ? (0, 0.0) : assinaturaDaMiniatura(e.mini!);
  return (hash: hash, nitidez: nit, sha256: sha);
}

/// Puro (testável): dHash 9×8 e nitidez (variância do laplaciano) de uma
/// miniatura JPEG. Miniatura inválida → (0, 0).
(int, double) assinaturaDaMiniatura(Uint8List jpeg) {
  img.Image? foto;
  try {
    foto = img.decodeJpg(jpeg);
  } catch (_) {
    foto = null;
  }
  if (foto == null) return (0, 0.0);
  final cinza = img.grayscale(foto);
  Uint8List canal(img.Image i) {
    final out = Uint8List(i.width * i.height);
    var k = 0;
    for (final p in i) {
      out[k++] = p.r.toInt();
    }
    return out;
  }

  final pequena = img.copyResize(cinza, width: 9, height: 8, interpolation: img.Interpolation.average);
  return (dHash(canal(pequena)), nitidez(canal(cinza), cinza.width, cinza.height));
}

// ---------------------------------------------------------------- captura

/// Resolução da câmera para fotos, no máximo 4K (lado menor 2160 px) mesmo
/// no celular rápido: o laudo grava no máximo [perfilFoto] (1600/1080/1080 px),
/// então "max" (sensores de 50 MP+) só deixava o disparo, a compressão e a
/// memória mais pesados sem ganho no laudo. Médio e lento 1080p. Nunca abaixo
/// do que o perfil grava (o perfil só reduz).
ResolutionPreset presetCaptura(Nivel nivel) => switch (nivel) {
      Nivel.rapido => ResolutionPreset.ultraHigh,
      Nivel.medio => ResolutionPreset.veryHigh,
      Nivel.lento => ResolutionPreset.veryHigh,
    };

/// Lado menor (px) que cada predefinição entrega.
int ladoMenorDoPreset(ResolutionPreset p) => switch (p) {
  ResolutionPreset.low => 240,
  ResolutionPreset.medium => 480,
  ResolutionPreset.high => 720,
  ResolutionPreset.veryHigh => 1080,
  ResolutionPreset.ultraHigh => 2160,
  ResolutionPreset.max => 3000,
};

/// Espera máxima do estabilizador: passou disso, dispara assim mesmo.
const esperaMaximaEstabilizador = Duration(milliseconds: 1200);

/// Estabilizador do disparo: janela curta e limites mais tolerantes (mão de
/// quem fotografa em sequência nunca fica 100% parada).
DetectorEstabilidade detectorDeDisparo() =>
    DetectorEstabilidade(janela: const Duration(milliseconds: 220), limiteAceleracao: 0.55, limiteGiro: 0.2);

/// Puro (testável): dispara agora? Estável ou passou da espera máxima.
bool deveDisparar({required bool estavel, required Duration esperando}) =>
    estavel || esperando >= esperaMaximaEstabilizador;

/// Guarda o resultado de uma consulta cara (lista de câmeras, lentes) pelo
/// resto da sessão do app: reabrir a câmera não pergunta de novo ao sistema.
/// Falha ou resultado inválido ([valido] falso) não fica guardado: a próxima
/// chamada tenta de novo.
class UmaVezPorSessao<T> {
  final Future<T> Function() _carregar;
  final bool Function(T valor)? valido;
  Future<T>? _pronto;

  UmaVezPorSessao(this._carregar, {this.valido});

  Future<T> call() {
    final atual = _pronto;
    if (atual != null) return atual;
    final f = _carregar();
    _pronto = f;
    f.then((v) {
      final ok = valido;
      if (ok != null && !ok(v) && identical(_pronto, f)) _pronto = null;
    }, onError: (Object _) {
      if (identical(_pronto, f)) _pronto = null;
    });
    return f;
  }

  /// Esquece o guardado (ex.: a câmera sumiu).
  void esquecer() => _pronto = null;
}
