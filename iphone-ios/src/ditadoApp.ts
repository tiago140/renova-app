// Ditado do app inteiro (Tiago, 20/12/2026), igual ao Android (lib/dados/ditado_app.dart):
// um microfone só, fora das telas. Segue na troca de tela (item, câmera, grade de fotos) e só para depois de 5 s
// sem fala. Só o toque no microfone liga: abrir a câmera ou tirar foto não liga (Tiago, 24/12/2026).
// O reconhecimento do Safari encerra sozinho de tempos em tempos: aqui ele é religado em laço dentro dos 5 s.
import { ditar, juntarDitado, temDitado } from './nova';
import { anotar } from './medidor';

/** Silêncio que desliga o microfone: 5 segundos. "Essa é a regra." */
export const SILENCIO_MS = 5000;

export interface DestinoDitado {
  /** Item que recebe o texto. */
  chave: string;
  /** Texto atual do item. */
  texto: () => string;
  /** Grava o texto inteiro do item (texto de antes + o que foi falado). */
  aplicar: (t: string) => void;
}

/** Regra pura (testável): deve desligar agora? */
export const deveParar = (ouvindo: boolean, ultimaFala: number, agora: number) => ouvindo && agora - ultimaFala >= SILENCIO_MS;

type Ouvinte = () => void;

class DitadoApp {
  ouvindo = false;
  parcial = '';
  aviso = '';
  paradasPorSilencio = 0;
  /** Quantas vezes o reconhecimento do Safari encerrou sozinho e foi reaberto desde a última parada (telemetria). */
  reaberturas = 0;
  private ultimaFala = 0;
  private destino: DestinoDitado | null = null;
  private encerrar: () => void = () => {};
  private vigia: ReturnType<typeof setInterval> | null = null;
  private ouvintes = new Set<Ouvinte>();

  assinar(f: Ouvinte) { this.ouvintes.add(f); return () => { this.ouvintes.delete(f); }; }
  private avisar() { for (const f of [...this.ouvintes]) { try { f(); } catch { /* tela fechando */ } } }

  get chave() { return this.destino?.chave ?? null; }
  ouvindoPara(chave: string) { return this.ouvindo && this.destino?.chave === chave; }

  definirDestino(d: DestinoDitado) { this.destino = d; this.avisar(); }
  liberar(chave: string) { if (this.destino?.chave === chave) { this.destino = null; this.avisar(); } }

  /** Toque no microfone: liga; ouvindo, desliga. É o único jeito de ligar (Tiago, 24/12/2026). */
  tocar() { if (this.ouvindo) this.desligar(); else this.ligar(); }

  /** Foto tirada com o microfone aberto: dá mais 5 s. Parado, continua parado até o próximo toque. */
  fotoTirada() { if (this.ouvindo) this.ultimaFala = Date.now(); }

  /** Vídeo, câmera de 12 MP do iPhone ou câmera fechada: desliga. O que já foi falado fica no texto. */
  parar() { if (this.ouvindo) this.desligar(); }

  private ligar() {
    if (!temDitado()) { this.aviso = 'Este iPhone não liberou o ditado no app. Use o microfone do teclado.'; this.avisar(); return; }
    this.ouvindo = true; this.ultimaFala = Date.now();
    if (!this.vigia) this.vigia = setInterval(() => {
      if (deveParar(this.ouvindo, this.ultimaFala, Date.now())) { this.paradasPorSilencio++; anotar('ditado_parou_silencio', null, { paradas: this.paradasPorSilencio, reaberturas: this.reaberturas }); this.reaberturas = 0; this.desligar(); }
    }, 500);
    this.abrir();
    this.avisar();
  }

  /** Abre um reconhecimento; quando o Safari encerra sozinho, abre outro (dentro dos 5 s). */
  private abrir() {
    let encerrado = false;
    this.encerrar = ditar((f) => {
      this.ultimaFala = Date.now(); this.parcial = '';
      const d = this.destino;
      if (d) { try { d.aplicar(juntarDitado(d.texto(), f)); } catch { /* tela fechando: o item grava no próximo */ } }
      this.avisar();
    }, (p) => {
      if (p) this.ultimaFala = Date.now();
      this.parcial = p; this.avisar();
    }, (erro) => {
      if (encerrado) return; encerrado = true;
      this.parcial = '';
      if (erro && /Ajustes|não liberou/.test(erro)) { this.ouvindo = false; this.aviso = erro; this.avisar(); return; }
      // Encerrou sozinho (pausa, tempo, erro passageiro): religa se ainda está dentro dos 5 s.
      if (this.ouvindo) { this.reaberturas++; setTimeout(() => { if (this.ouvindo) this.abrir(); }, 250); }
      this.avisar();
    });
  }

  private desligar() {
    this.ouvindo = false; this.parcial = '';
    if (this.vigia) { clearInterval(this.vigia); this.vigia = null; }
    const p = this.encerrar; this.encerrar = () => {}; p();
    this.avisar();
  }
}

export const ditadoApp = new DitadoApp();
