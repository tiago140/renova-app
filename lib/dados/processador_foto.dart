import 'dart:io';

import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;

import '../dominio/estabilizador.dart';
import '../dominio/foto_preta.dart';
import '../dominio/mao_na_foto.dart';
import '../dominio/repetidas.dart';
import 'cofre_fotos.dart' show ladoMiniatura;
import 'desempenho.dart';
import 'detector_mao.dart';

// A nitidez mínima e a decisão "foto tremida" ficam em dominio/tremida.dart
// (puro); seguem visíveis por aqui para quem já importava este arquivo.
export '../dominio/tremida.dart' show nitidezMinima, fotoTalvezTremida;

class FotoProcessada {
  final Uint8List bytes;
  final int hash;
  final double nitidez;

  /// Miniatura (~[ladoMiniatura] px no lado menor), já na posição certa: vira o
  /// arquivo `.mini.jpg` sem comprimir de novo. Nula = o cofre gera.
  final Uint8List? miniatura;

  /// SHA-256 de [bytes], calculado fora da thread de UI. Nulo = o cofre calcula.
  final String? sha256;

  /// Brilho médio (0–255) e percentil 95 da miniatura; nulos sem miniatura. Ver [fotoPreta].
  final double? brilho;
  final int? claro;

  /// Mão ou dedo na frente da câmera (joinha): ver [maoNaFoto].
  final bool mao;

  const FotoProcessada(this.bytes, this.hash, this.nitidez,
      {this.miniatura, this.sha256, this.brilho, this.claro, this.mao = false});

  /// A foto saiu preta (câmera tapada, no bolso): não deve entrar na vistoria.
  bool get preta => fotoPreta(media: brilho, p95: claro);

  /// Motivo para a foto não entrar na vistoria (o vistoriador tira de novo); nulo = foto aceita.
  /// Imagem lisa, sem nada (medida só quando a miniatura existe).
  bool get vazia => miniatura != null && nitidez < nitidezMaximaFotoVazia;

  RecusaFoto? get recusa => preta
      ? const RecusaFoto('Foto preta', mensagemFotoPreta)
      : vazia
          ? const RecusaFoto('Foto vazia', mensagemFotoVazia)
          : mao
          ? const RecusaFoto('Mão na foto', mensagemMaoNaFoto)
          : null;
}

/// Prepara a foto (câmera do app ou galeria) para guardar, numa passada só.
///
/// Resolução cheia (Tiago, 20/12/2026: "100% da qualidade e das configurações da câmera"):
/// - a foto NUNCA é reduzida: sai com todos os pixels que a câmera entregou;
/// - já em pé e sem giro pendente no EXIF: guarda o arquivo da câmera como veio (zero recompressão);
/// - precisa girar (celular deitado ou EXIF de rotação, o normal da câmera do app): os pixels são
///   girados e regravados no mesmo tamanho, em JPEG [qualidadeFotoCheia] (a câmera grava em ~95);
/// - se o giro falhar (memória curta com foto muito grande), guarda o arquivo cru da câmera assim
///   mesmo: nunca se perde uma foto;
/// - a miniatura das grades sai do mesmo arquivo cru (o compressor nativo decodifica já reduzido) e
///   serve para a impressão digital (repetidas), a nitidez e o brilho;
/// - a análise da miniatura e o SHA-256 rodam num isolate: a tela não trava e a foto grande nunca é
///   decodificada no Dart.
///
/// [medir] falso: não entra na medida de velocidade do celular (fotos da câmera do celular são maiores e
/// fariam um celular bom parecer lento).
Future<FotoProcessada> processarFoto(String caminho, {int rotacao = 0, bool medir = true}) async {
  final relogio = Stopwatch()..start();
  // Mão/joinha: o reconhecedor do celular olha o arquivo original enquanto a foto é preparada.
  final mao = detectarMao(caminho);
  final pequena = FlutterImageCompress.compressWithFile(
    caminho,
    minWidth: ladoMiniatura,
    minHeight: ladoMiniatura,
    quality: qualidadeMiniatura,
    rotate: rotacao,
    autoCorrectionAngle: true,
    keepExif: false,
  ).then<Uint8List?>((m) => m, onError: (_) => null);
  final crua = await compute(lerFotoCrua, caminho);
  Uint8List bytes;
  if (!precisaRegravar(rotacao: rotacao, orientacaoExif: crua.orientacao)) {
    bytes = crua.bytes; // exatamente o que a câmera gravou
  } else {
    Uint8List? girada;
    try {
      girada = await FlutterImageCompress.compressWithFile(
        caminho,
        // Mínimo maior que qualquer sensor: o compressor nunca reduz (ele também nunca amplia).
        minWidth: ladoSemReducao,
        minHeight: ladoSemReducao,
        quality: qualidadeFotoCheia,
        rotate: rotacao,
        autoCorrectionAngle: true,
        keepExif: false,
      );
    } catch (_) {
      girada = null;
    }
    // Sem giro (memória curta): fica o arquivo cru da câmera, com o EXIF de rotação. Nunca perde a foto.
    bytes = girada == null || girada.isEmpty ? crua.bytes : girada;
  }
  if (bytes.isEmpty) throw StateError('Não foi possível processar a foto');
  var mini = await pequena;
  if (mini == null || mini.isEmpty) {
    // Reserva: miniatura a partir da foto já pronta.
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
  final temMao = await mao;
  if (medir) Desempenho.instancia.registrar(relogio.elapsed);
  return FotoProcessada(bytes, a.hash, a.nitidez,
      miniatura: mini, sha256: a.sha256, brilho: a.brilho, claro: a.claro, mao: temMao);
}

/// Qualidade JPEG quando a foto precisa ser girada (a câmera do Android grava em ~95). Não baixar.
const qualidadeFotoCheia = 95;

/// "Lado mínimo" passado ao compressor para ele nunca reduzir a foto (maior que qualquer sensor).
const ladoSemReducao = 20000;

/// Puro (roda no isolate; testável): o arquivo da câmera e a orientação gravada no EXIF (1 = em pé; nulo = sem EXIF).
({Uint8List bytes, int? orientacao}) lerFotoCrua(String caminho) {
  final bytes = File(caminho).readAsBytesSync();
  return (bytes: bytes, orientacao: orientacaoExif(bytes));
}

/// Puro (testável): orientação EXIF de um JPEG (1–8) sem decodificar a imagem. Sem EXIF ou inválido: nulo.
int? orientacaoExif(Uint8List jpeg) {
  try {
    final exif = img.decodeJpgExif(jpeg);
    if (exif == null || !exif.imageIfd.hasOrientation) return null;
    return exif.imageIfd.orientation;
  } catch (_) {
    return null;
  }
}

/// Puro (testável): a foto precisa ser regravada para ficar em pé? Só quando há giro a aplicar (celular deitado)
/// ou o EXIF pede rotação/espelho (2–8). Em pé e sem EXIF de giro: guarda o arquivo da câmera como veio.
bool precisaRegravar({required int rotacao, int? orientacaoExif}) =>
    rotacao % 360 != 0 || (orientacaoExif != null && orientacaoExif > 1);

/// Qualidade JPEG da miniatura das grades.
const qualidadeMiniatura = 72;

/// Puro (roda no isolate; testável): impressão digital e nitidez pela
/// miniatura + SHA-256 da foto. Sem miniatura, só o SHA-256 (hash 0 = sem
/// assinatura, a foto não entra no agrupamento de repetidas).
({int hash, double nitidez, String sha256, double? brilho, int? claro}) analisarFoto(({Uint8List? mini, Uint8List foto}) e) {
  final sha = crypto.sha256.convert(e.foto).toString();
  final (hash, nit) = e.mini == null ? (0, 0.0) : assinaturaDaMiniatura(e.mini!);
  final luz = e.mini == null ? null : brilhoDaMiniatura(e.mini!);
  return (hash: hash, nitidez: nit, sha256: sha, brilho: luz?.$1, claro: luz?.$2);
}

/// Puro (testável): brilho médio e percentil 95 de uma miniatura JPEG. Inválida → null (não recusa).
(double, int)? brilhoDaMiniatura(Uint8List jpeg) {
  try {
    final foto = img.decodeJpg(jpeg);
    if (foto == null) return null;
    return medirBrilho(foto.map((p) => (p.r.toInt(), p.g.toInt(), p.b.toInt())));
  } catch (_) {
    return null;
  }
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

/// Resolução da câmera para fotos: SEMPRE o sensor inteiro na maior resolução (Tiago, 20/12/2026, Samsung A17).
/// As predefinições ultraHigh/veryHigh/high são 16:9 e o sensor é 4:3: a foto e o visor saíam cortados em cima e
/// embaixo (o 1× parecia zoom). "max" no CameraX = maior resolução disponível na proporção nativa (4:3), em todos
/// os níveis de desempenho e em todas as lentes. O nível do celular não reduz mais a foto.
ResolutionPreset presetCaptura([Nivel? nivel]) => ResolutionPreset.max;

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
