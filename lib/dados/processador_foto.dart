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
/// Tiago, 20/12/2026 (21:02): "como estava antes mas sem cortar a foto. Leve o suficiente sem perder qualidade".
/// - a câmera captura o sensor inteiro em 4:3 (ver [presetCaptura]) e NADA é cortado aqui: a foto guardada tem
///   a mesma proporção e o mesmo campo do visor;
/// - a foto é reduzida para o lado menor de [perfilFoto] (1600 px, JPEG 80, cerca de 350 a 450 KB em 4:3), igual
///   em TODOS os níveis de celular: nítida no laudo A4 e leve na nuvem e no celular;
/// - grava os pixels já na posição em que o celular estava (sem depender de EXIF);
/// - a foto e a miniatura das grades saem do mesmo arquivo cru, em paralelo no compressor nativo (que decodifica
///   já reduzido: a foto grande do sensor nunca é aberta inteira na memória do Dart);
/// - a análise da miniatura e o SHA-256 rodam num isolate: a tela não trava.
///
/// [medir] falso: não entra na medida de velocidade do celular (fotos da câmera do celular são maiores e
/// fariam um celular bom parecer lento).
Future<FotoProcessada> processarFoto(String caminho, {int rotacao = 0, bool medir = true}) async {
  final relogio = Stopwatch()..start();
  // Mão/joinha: o reconhecedor do celular olha o arquivo original enquanto a foto é reduzida.
  final mao = detectarMao(caminho);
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
  if (bytes == null || bytes.isEmpty) throw StateError('Não foi possível processar a foto');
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
  final temMao = await mao;
  if (medir) Desempenho.instancia.registrar(relogio.elapsed);
  return FotoProcessada(bytes, a.hash, a.nitidez,
      miniatura: mini, sha256: a.sha256, brilho: a.brilho, claro: a.claro, mao: temMao);
}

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

/// Resolução da câmera para fotos: SEMPRE o sensor inteiro (Tiago, 20/12/2026, Samsung A17).
/// As predefinições ultraHigh/veryHigh/high do plugin são 16:9 e o sensor é 4:3: a foto e o visor saíam cortados em
/// cima e embaixo (o 1× parecia zoom). "max" é a única predefinição na proporção nativa (4:3, campo inteiro), em
/// todos os níveis e em todas as lentes. A foto guardada é reduzida depois para 1600 px ([perfilFoto]) pelo
/// compressor nativo, que decodifica já reduzido: a captura grande não estoura a memória.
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
