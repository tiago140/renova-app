// Rajada de fotos (Tiago, 21/12/2026: "um clique atrás do outro sem parar").
// Os MESMOS números do app Android (lib/dominio/rajada.dart): mudou lá, muda aqui.

/** Quanto tempo (ms) depois de uma foto o vistoriador ainda está "em rajada". */
export const JANELA_RAJADA = 2500;

/** Toques no disparador guardados enquanto a foto anterior ainda está sendo gravada. */
export const MAXIMO_DISPAROS_GUARDADOS = 8;

/** Meta do "botão livre" (ms): toque → o disparador aceitar o próximo toque. */
export const META_BOTAO_LIVRE = 300;

/**
 * Esperar o aparelho firmar antes de disparar? Só fora da rajada.
 * `desdeUltimaFoto` nulo = nenhuma foto ainda neste item.
 *
 * No iPhone a câmera do navegador não tem estabilizador de disparo (o quadro é
 * copiado do vídeo na hora), então hoje isto entra sempre com
 * `estabilizador: false`. Fica aqui para a regra ser a mesma dos dois apps.
 */
export function esperarFirmar(estabilizador: boolean, desdeUltimaFoto: number | null): boolean {
  return estabilizador && (desdeUltimaFoto == null || desdeUltimaFoto >= JANELA_RAJADA);
}

/** Ainda cabe guardar mais um toque do disparador? */
export function cabeMaisUmDisparo(guardados: number): boolean {
  return guardados < MAXIMO_DISPAROS_GUARDADOS;
}

/** Quantas fotos podem estar sendo gravadas ao mesmo tempo. */
export function fotosEmPreparo(celularRapido: boolean): number {
  return celularRapido ? 2 : 1;
}
