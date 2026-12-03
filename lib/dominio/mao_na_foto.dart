// Mão na foto (Tiago, 03/12/2026): joinha, dedo ou mão na frente da câmera não entram na vistoria. O app
// recusa na hora e o vistoriador tira de novo, como na foto preta.
//
// Quem olha a foto é o reconhecedor de imagens do próprio celular (ML Kit, sem internet), que devolve rótulos
// do mapa do Google com uma confiança de 0 a 1. Usamos "Hand" (mão) e "Nail" (unha, que só aparece com dedo
// perto da lente). As confianças mínimas abaixo são o ponto de partida: se recusar foto boa, sobe; se deixar
// passar joinha, desce.

/// Rótulo do mapa do ML Kit → confiança mínima para recusar.
const confiancaMinimaMao = <String, double>{
  'hand': 0.75,
  'nail': 0.80,
};

/// Puro (testável): algum rótulo indica mão ou dedo na foto? Sem rótulos (detector indisponível), não recusa.
bool maoNaFoto(Iterable<(String, double)> rotulos) {
  for (final (rotulo, confianca) in rotulos) {
    final minimo = confiancaMinimaMao[rotulo.trim().toLowerCase()];
    if (minimo != null && confianca >= minimo) return true;
  }
  return false;
}

const mensagemMaoNaFoto = 'Tem mão ou dedo na foto (joinha, dedo na lente). Tire de novo sem a mão na frente.';

/// Por que a foto não entra na vistoria: título do aviso e o texto.
class RecusaFoto {
  final String titulo;
  final String mensagem;
  const RecusaFoto(this.titulo, this.mensagem);
}
