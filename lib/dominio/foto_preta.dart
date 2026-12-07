// Foto preta (Tiago, 03/12/2026): câmera tapada, celular virado ou no bolso. Ela não mostra nada no laudo e,
// numa contestação, parece que a Renova escondeu o item. O app recusa na hora, em qualquer caminho (câmera do
// app, câmera do celular e galeria); o servidor também confere a cada 10 minutos e tira do laudo o que passar.
//
// Medida na miniatura: brilho médio (0–255) e o "claro" (percentil 95). Parede branca lisa tem miniatura pequena,
// mas é clara: não cai aqui. Foto de ambiente escuro de verdade costuma ter algum ponto claro (janela, luz):
// também não cai. Só cai a imagem praticamente toda preta.

/// Brilho médio abaixo disto e quase nenhum ponto claro = foto preta.
const brilhoMaximoFotoPreta = 12.0;
const claroMaximoFotoPreta = 30;

/// Puro (testável): a foto está preta? Sem medida (null), não recusa.
bool fotoPreta({double? media, int? p95}) =>
    media != null && p95 != null && media < brilhoMaximoFotoPreta && p95 < claroMaximoFotoPreta;

/// Foto vazia (07/12/2026, caso Rua dos Jatobás): imagem lisa, sem nada (20 fotos de ~19 KB passaram assim). Medida:
/// nitidez da miniatura quase zero. Em 15 mil fotos de 12 dias, só 16 ficaram abaixo disto, 12 delas as do caso.
const nitidezMaximaFotoVazia = 0.5;
const mensagemFotoVazia = 'A foto saiu vazia, sem imagem. Tire de novo.';

const mensagemFotoPreta = 'Foto saiu preta: a câmera estava tapada ou no escuro. Tire de novo.';

/// Puro (testável): (brilho médio, percentil 95) da luminância de pixels RGB(A) já decodificados.
(double, int) medirBrilho(Iterable<(int, int, int)> pixels) {
  final hist = List<int>.filled(256, 0);
  var soma = 0, n = 0;
  for (final (r, g, b) in pixels) {
    final y = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
    hist[y]++;
    soma += y;
    n++;
  }
  if (n == 0) return (0.0, 0);
  final alvo = n * 0.95;
  var acc = 0;
  for (var v = 0; v < 256; v++) {
    acc += hist[v];
    if (acc >= alvo) return (soma / n, v);
  }
  return (soma / n, 255);
}
