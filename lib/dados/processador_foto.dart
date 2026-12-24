import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;

import '../dominio/estabilizador.dart';
import '../dominio/foto_preta.dart';
import '../dominio/foto_refeita.dart';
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

  /// A foto inteira é de uma cor só (a câmera não entregou imagem). Ver [umaCorSo] em dominio/foto_refeita.dart:
  /// só a câmera do app usa isto, para tirar outra sozinha.
  final bool semImagem;

  const FotoProcessada(this.bytes, this.hash, this.nitidez,
      {this.miniatura, this.sha256, this.brilho, this.claro, this.mao = false, this.semImagem = false});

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
/// - a análise da miniatura e o SHA-256 rodam num isolate: a tela não trava.
///
/// Rajada (21/12/2026) — o preparo custava memória demais e era isso que travava a câmera entre uma foto e
/// outra. Três mudanças, todas conferidas no código do plugin (flutter_image_compress_common 1.1.1 do
/// pubspec.lock, `CommonHandler.handleFile`: `inPreferredConfig = ARGB_8888` e `inSampleSize` repassados
/// direto ao `BitmapFactory.Options`, e um segundo bitmap em `createScaledBitmap`):
/// 1. a foto do sensor é decodificada JÁ REDUZIDA ([amostragemPara]): num sensor de 50 MP (8160×6120) o
///    bitmap cai de ~200 MB para ~50 MB. Num de 12 MP não dá para reduzir sem a foto sair menor que 1600 px,
///    então ele segue decodificado inteiro (~48 MB) — e aí vale a mudança 2;
/// 2. a miniatura das grades sai da FOTO JÁ REDUZIDA (240 px a partir de 1600 px), não mais de uma segunda
///    abertura do arquivo cru. Some uma decodificação do sensor inteiro por foto e some o pico de dois
///    bitmaps grandes ao mesmo tempo;
/// 3. o reconhecedor de mão (ML Kit, que também abre a foto) só roda em paralelo em celular rápido; nos
///    outros ele espera a compressão terminar.
///
/// [medir] falso: não entra na medida de velocidade do celular (fotos da câmera do celular são maiores e
/// fariam um celular bom parecer lento).
Future<FotoProcessada> processarFoto(String caminho, {int rotacao = 0, bool medir = true}) async {
  final relogio = Stopwatch()..start();
  final nivel = Desempenho.instancia.nivel;
  final perfil = perfilFoto(nivel);
  final amostra = await amostragemDoArquivo(caminho, perfil.ladoMenor);
  // Mão/joinha: em celular rápido o reconhecedor olha o arquivo original enquanto a foto é reduzida; em
  // celular médio/lento ele espera, para não haver dois bitmaps grandes abertos ao mesmo tempo.
  final maoEmParalelo = nivel == Nivel.rapido ? detectarMao(caminho) : null;
  final bytes = await FlutterImageCompress.compressWithFile(
    caminho,
    minWidth: perfil.ladoMenor,
    minHeight: perfil.ladoMenor,
    inSampleSize: amostra,
    quality: perfil.qualidade,
    rotate: rotacao,
    autoCorrectionAngle: true,
    keepExif: false,
  );
  if (bytes == null || bytes.isEmpty) throw StateError('Não foi possível processar a foto');
  // Miniatura das grades a partir da foto já reduzida (1600 px): barata e sem reabrir a foto do sensor.
  // Os bytes não têm EXIF (keepExif: false) e já estão na posição certa: nada de girar nem de ler ângulo.
  Uint8List? mini;
  try {
    mini = await FlutterImageCompress.compressWithList(
      bytes,
      minWidth: ladoMiniatura,
      minHeight: ladoMiniatura,
      quality: qualidadeMiniatura,
      autoCorrectionAngle: false,
      keepExif: false,
    );
  } catch (_) {
    mini = null;
  }
  if (mini != null && mini.isEmpty) mini = null;
  final a = await compute(analisarFoto, (mini: mini, foto: bytes));
  final temMao = await (maoEmParalelo ?? detectarMao(caminho));
  if (medir) Desempenho.instancia.registrar(relogio.elapsed);
  return FotoProcessada(bytes, a.hash, a.nitidez,
      miniatura: mini, sha256: a.sha256, brilho: a.brilho, claro: a.claro, mao: temMao, semImagem: a.semImagem);
}

// ------------------------------------------------- custo de memória do preparo

/// Quanto do começo do arquivo é lido para achar os lados do JPEG. O marcador
/// SOF vem depois do EXIF (que pode levar uma miniatura dentro): 128 KB cobre
/// com folga o que a câmera do Android grava.
const bytesDeCabecalho = 128 * 1024;

/// Folga sobre o alvo antes de reduzir na decodificação: o bitmap decodificado
/// nunca fica abaixo de `alvo × esta folga`, para a redução final (filtro
/// bilinear do Android) não borrar a foto. Não aumentar sem medir nitidez.
const folgaAmostragem = 1.5;

/// `inSampleSize` para o arquivo em [caminho] (1 = decodifica inteiro).
/// Qualquer problema de leitura responde 1: no pior caso é o que o app fazia antes.
Future<int> amostragemDoArquivo(String caminho, int alvo) async {
  try {
    final arquivo = await File(caminho).open();
    try {
      final cabecalho = await arquivo.read(bytesDeCabecalho);
      final lados = ladosDoJpeg(cabecalho);
      if (lados == null) return 1;
      return amostragemPara(ladoMenor: math.min(lados.$1, lados.$2), alvo: alvo);
    } finally {
      await arquivo.close();
    }
  } catch (_) {
    return 1;
  }
}

/// Puro (testável): `inSampleSize` (potência de 2, que é o que o
/// `BitmapFactory` aceita) para o bitmap decodificado ficar o menor possível
/// sem baixar de `alvo × [folgaAmostragem]` no lado menor.
///
/// A foto guardada continua com [alvo] px no lado menor e a mesma qualidade:
/// reduzir mais do que isto deixaria a foto MENOR que o alvo, e o Tiago pediu
/// para não baixar a qualidade (ver [perfilFoto]).
int amostragemPara({required int ladoMenor, required int alvo}) {
  if (ladoMenor <= 0 || alvo <= 0) return 1;
  final minimo = (alvo * folgaAmostragem).round();
  var n = 1;
  while (ladoMenor ~/ (n * 2) >= minimo) {
    n *= 2;
  }
  return n;
}

/// Puro (testável): largura e altura de um JPEG lidas só do cabeçalho
/// (marcador SOF), sem decodificar nada. Nulo = não é JPEG ou o pedaço
/// recebido acabou antes do SOF.
(int largura, int altura)? ladosDoJpeg(Uint8List cabecalho) {
  final b = cabecalho;
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return null;
  var i = 2;
  while (i + 1 < b.length) {
    if (b[i] != 0xFF) {
      i++;
      continue;
    }
    final marcador = b[i + 1];
    // 0xFF de enchimento entre marcadores.
    if (marcador == 0xFF) {
      i++;
      continue;
    }
    i += 2;
    // Marcadores sem conteúdo.
    if (marcador == 0x01 || (marcador >= 0xD0 && marcador <= 0xD9)) continue;
    // Começou a imagem comprimida sem passar por um SOF: não dá para saber.
    if (marcador == 0xDA) return null;
    if (i + 1 >= b.length) return null;
    final tamanho = (b[i] << 8) | b[i + 1];
    if (tamanho < 2) return null;
    // SOF0..SOF15 (menos DHT 0xC4, JPG 0xC8 e DAC 0xCC): altura e largura logo
    // depois do tamanho e da precisão.
    final sof = marcador >= 0xC0 && marcador <= 0xCF && marcador != 0xC4 && marcador != 0xC8 && marcador != 0xCC;
    if (sof) {
      if (i + 6 >= b.length) return null;
      final altura = (b[i + 3] << 8) | b[i + 4];
      final largura = (b[i + 5] << 8) | b[i + 6];
      return largura > 0 && altura > 0 ? (largura, altura) : null;
    }
    i += tamanho;
  }
  return null;
}

/// Qualidade JPEG da miniatura das grades.
const qualidadeMiniatura = 72;

/// Puro (roda no isolate; testável): impressão digital e nitidez pela
/// miniatura + SHA-256 da foto. Sem miniatura, só o SHA-256 (hash 0 = sem
/// assinatura, a foto não entra no agrupamento de repetidas).
({int hash, double nitidez, String sha256, double? brilho, int? claro, bool semImagem}) analisarFoto(
    ({Uint8List? mini, Uint8List foto}) e) {
  final sha = crypto.sha256.convert(e.foto).toString();
  final (hash, nit) = e.mini == null ? (0, 0.0) : assinaturaDaMiniatura(e.mini!);
  final luz = e.mini == null ? null : brilhoDaMiniatura(e.mini!);
  return (hash: hash, nitidez: nit, sha256: sha, brilho: luz?.$1, claro: luz?.$2, semImagem: e.mini != null && miniaturaDeUmaCorSo(e.mini!));
}

/// Puro (testável): a miniatura JPEG é toda de uma cor só? Inválida → falso (na dúvida, a foto tem imagem).
bool miniaturaDeUmaCorSo(Uint8List jpeg) {
  try {
    final foto = img.decodeJpg(jpeg);
    return foto != null && umaCorSo(foto.map((p) => (p.r.toInt(), p.g.toInt(), p.b.toInt())));
  } catch (_) {
    return false;
  }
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
/// compressor nativo, que decodifica já reduzido ([amostragemPara]): a captura grande não estoura a memória.
///
/// Conferido em 21/12/2026 no código do plugin que está no pubspec.lock (camera_android_camerax 0.7.6,
/// `AndroidCameraCameraX._getResolutionSelectorFromPreset`), porque valia a pena saber se uma resolução 4:3
/// menor resolveria a lentidão: NÃO existe. O plugin fixa `AspectRatio.ratio16To9` em high (1280×720),
/// veryHigh (1920×1080) e ultraHigh (3840×2160) — todas cortam o sensor 4:3. `medium` (720×480) não fixa
/// proporção, mas 480 px no lado menor é bem menos que os 1600 px da foto guardada. `low` é 4:3 e 240 px.
/// Só `max` usa `ResolutionStrategy.highestAvailableStrategy` sem nenhuma regra de proporção, ou seja, o
/// quadro nativo do sensor. Então fica "max" e a economia vem do preparo, não da captura.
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
