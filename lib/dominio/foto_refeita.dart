// Foto sem imagem refeita sozinha (pedido do Tiago, 24/12/2026; o iPhone já fazia desde a v42).
//
// A câmera às vezes entrega um arquivo válido, mas todo de uma cor só. O app tira outra na hora, sem perguntar:
// saiu boa, ela entra no lugar da vazia (que fica guardada, escondida); não saiu, tudo fica como antes (a primeira
// guardada, com o aviso). Foto apenas escura não conta. Não é etapa de aprovação: ninguém espera nem responde nada.
library;

/// Quantas vezes o app tenta de novo por conta própria, por toque no disparador.
const maximoNovasTentativas = 2;

/// Passou disto desde o toque, não refaz: o vistoriador já pode estar apontando para outra coisa, e a foto nova
/// entraria no lugar errado. Num celular lento ou no fim de uma rajada longa, o aviso continua valendo.
const prazoParaRefazer = Duration(seconds: 5);

/// Diferença máxima (0–255), em cada canal, para a foto inteira contar como uma cor só. É só a folga do JPEG.
const variacaoDeUmaCorSo = 2;

/// Puro (testável): a imagem inteira é de uma cor só? Um único ponto diferente já é imagem. Sem pixels: não.
bool umaCorSo(Iterable<(int, int, int)> pixels) {
  var rMin = 255, rMax = 0, gMin = 255, gMax = 0, bMin = 255, bMax = 0;
  var temPixel = false;
  for (final (r, g, b) in pixels) {
    temPixel = true;
    if (r < rMin) rMin = r;
    if (r > rMax) rMax = r;
    if (g < gMin) gMin = g;
    if (g > gMax) gMax = g;
    if (b < bMin) bMin = b;
    if (b > bMax) bMax = b;
    if (rMax - rMin > variacaoDeUmaCorSo ||
        gMax - gMin > variacaoDeUmaCorSo ||
        bMax - bMin > variacaoDeUmaCorSo) {
      return false;
    }
  }
  return temPixel;
}

/// Puro (testável): tirar outra agora? [tentativasFeitas] = quantas novas já saíram deste toque.
bool deveRefazer({
  required int tentativasFeitas,
  required Duration desdeOToque,
  required bool cameraAberta,
  required bool mesmoItem,
  required bool mesmaLente,
  required bool modoVideo,
  required bool trocandoDeLente,
}) =>
    tentativasFeitas < maximoNovasTentativas &&
    desdeOToque < prazoParaRefazer &&
    cameraAberta &&
    mesmoItem &&
    mesmaLente &&
    !modoVideo &&
    !trocandoDeLente;

/// Espera a vez da nova tentativa: as fotos que o vistoriador pediu passam na frente. Verdadeiro = pode disparar já
/// (sem `await` no meio); falso = a condição caiu enquanto esperava.
Future<bool> esperarVezDeRefazer({
  required bool Function() pode,
  required bool Function() ocupada,
  Duration passo = const Duration(milliseconds: 30),
}) async {
  while (pode()) {
    if (!ocupada()) return true;
    await Future<void>.delayed(passo);
  }
  return false;
}
