import 'dart:typed_data';

/// Fotos repetidas: mesmo ângulo, mesma posição, quase a mesma imagem.
///
/// Cada foto ganha uma "impressão digital" de 64 bits (dHash) calculada numa
/// miniatura 9×8 em tons de cinza; fotos com impressões quase iguais são
/// agrupadas, e o laudo usa só a mais nítida do grupo.

/// dHash de uma miniatura 9×8 em cinza (72 valores 0–255, linha a linha).
int dHash(Uint8List cinza9x8) {
  assert(cinza9x8.length == 72);
  var h = 0;
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      h = (h << 1) | (cinza9x8[y * 9 + x] > cinza9x8[y * 9 + x + 1] ? 1 : 0);
    }
  }
  return h;
}

int distancia(int a, int b) {
  var v = a ^ b;
  var n = 0;
  while (v != 0) {
    v &= v - 1;
    n++;
  }
  return n;
}

/// Até 6 bits diferentes de 64 = mesma cena, mesmo enquadramento.
const limiteRepetida = 6;

/// TRAVA (Tiago, 19/12/2026): só é repetida a foto tirada a MENOS de 2 segundos da outra (disparo em rajada).
/// Com 2 segundos ou mais entre uma foto e outra, o vistoriador fez de propósito: nunca se agrupa nem se esconde.
/// Igual a iphone-ios/src/qualidade.ts.
const janelaRepetida = Duration(seconds: 2);

/// Teto de fotos escondidas por repetidas (Tiago, 18/12/2026): no máximo metade das fotos do item
/// (10 fotos → até 5 escondidas, 30 → até 15). Igual a iphone-ios/src/qualidade.ts.
const fracaoMaximaEscondidas = 0.5;

/// Quantas fotos de um item com [totalFotos] podem ficar escondidas por repetidas.
int maximoEscondidas(int totalFotos) => (totalFotos * fracaoMaximaEscondidas).floor();

/// Foto de defeito (marcação "Defeito: …") nunca é agrupada nem escondida.
bool ehFotoDeDefeito(String? marcacao) => (marcacao ?? '').trim().toLowerCase().startsWith('defeito');

class AssinaturaFoto {
  final String id;
  final int hash;
  final double nitidez;
  final DateTime capturadaEm;
  final String? grupo;

  const AssinaturaFoto(this.id, this.hash, this.nitidez, this.capturadaEm, [this.grupo]);
}

/// A qual foto já existente a nova se junta (nulo = foto nova, sem repetida).
AssinaturaFoto? repetidaDe(AssinaturaFoto nova, Iterable<AssinaturaFoto> existentes) {
  AssinaturaFoto? melhor;
  var menor = limiteRepetida + 1;
  for (final e in existentes) {
    if (e.id == nova.id) continue;
    if (nova.capturadaEm.difference(e.capturadaEm).abs() >= janelaRepetida) continue;
    final d = distancia(nova.hash, e.hash);
    if (d < menor) {
      menor = d;
      melhor = e;
    }
  }
  return melhor;
}

/// Representante do grupo = a mais nítida (empate: a mais antiga).
AssinaturaFoto representante(Iterable<AssinaturaFoto> grupo) => grupo.reduce((a, b) {
      if (b.nitidez > a.nitidez * 1.05) return b;
      if (a.nitidez > b.nitidez * 1.05) return a;
      return a.capturadaEm.isAfter(b.capturadaEm) ? b : a;
    });

/// Nitidez: variância do laplaciano numa miniatura em cinza (foto tremida = baixa).
double nitidez(Uint8List cinza, int largura, int altura) {
  if (largura < 3 || altura < 3) return 0;
  var soma = 0.0, soma2 = 0.0, n = 0;
  for (var y = 1; y < altura - 1; y++) {
    for (var x = 1; x < largura - 1; x++) {
      final i = y * largura + x;
      final l = 4 * cinza[i] - cinza[i - 1] - cinza[i + 1] - cinza[i - largura] - cinza[i + largura];
      soma += l;
      soma2 += l * l;
      n++;
    }
  }
  final media = soma / n;
  return soma2 / n - media * media;
}
