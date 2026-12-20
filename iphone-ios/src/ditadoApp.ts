// Ditado do app inteiro (Tiago, 20/12/2026), igual ao Android (lib/dados/ditado_app.dart):
// um microfone só, fora das telas. Segue na troca de tela (item, câmera, grade de fotos) e só para depois de 5 s
// sem fala. Parado pelo silêncio, volta sozinho na próxima foto. Só o toque no microfone desarma.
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
  armado = false;
  ouvindo = false;
  parcial = '';
  aviso = '';
  reinicios = 0;
  paradasPorSilencio = 0;
  /** Quantas vezes o reconhecimento do Safari encerrou sozinho e foi reaberto desde a última parada (telemetria). */
  reaberturas = 0;
  private ultimaFala = 0;
  private destino: DestinoDitado | null = null;
  private parar: () => void = () => {};
  private vigia: ReturnType<typeof setInterval> | null = null;
  private pausadoVideo = false;
  private ouvintes = new Set<Ouvinte>();

  assinar(f: Ouvinte) { this.ouvintes.add(f); return () => { this.ouvintes.delete(f); }; }
  private avisar() { for (const f of [...this.ouvintes]) { try { f(); } catch { /* tela fechando */ } } }

  get chave() { return this.destino?.chave ?? null; }
  ouvindoPara(chave: string) { return this.ouvindo && this.destino?.chave === chave; }

  definirDestino(d: DestinoDitado) { this.destino = d; this.avisar(); }
  liberar(chave: string) { if (this.destino?.chave === chave) { this.destino = null; this.avisar(); } }

  /** Toque no microfone. [lembrar]: na câmera, lembra a escolha para os próximos itens. */
  tocar(lembrar = false) {
    if (this.armado || this.ouvindo) {
      this.armado = false; this.desligar();
      if (lembrar) guardar(false);
      return;
    }
    if (lembrar) guardar(true);
    this.armado = true; this.ligar();
  }

  /** A câmera abriu: se o vistoriador deixou o ditado ligado na câmera, liga. */
  armarSeLembrado() {
    if (!temDitado() || localStorage.getItem('campo-ditado') !== '1') return;
    this.armado = true; if (!this.ouvindo) this.ligar();
  }

  /** Foto tirada: parado pelo silêncio, liga de novo; ouvindo, dá mais 5 s. */
  fotoTirada() {
    if (!this.armado || this.pausadoVideo) return;
    if (this.ouvindo) { this.ultimaFala = Date.now(); return; }
    // Sem item aberto para receber o texto (câmera de medidor/chaves): não liga, para não perder o que for falado.
    if (!this.destino) return;
    this.reinicios++; anotar('ditado_religou_na_foto', null, { reinicios: this.reinicios }); this.ligar();
  }

  /** O vídeo e a câmera de 12 MP do iPhone tomam o microfone: o ditado pausa (continua armado). */
  pausar() { if (!this.ouvindo) return; this.pausadoVideo = true; this.desligar(); }
  retomar() { if (!this.pausadoVideo) return; this.pausadoVideo = false; if (this.armado) this.ligar(); }
  /** A câmera de 12 MP do iPhone vai abrir e toma o microfone: desliga (armado); a foto que voltar liga de novo. */
  soltarMicrofone() { if (this.ouvindo) this.desligar(); }
  /** Fechou a câmera em modo vídeo: fica parado e a próxima foto liga. */
  cancelarPausa() { this.pausadoVideo = false; }

  private ligar() {
    if (!temDitado()) { this.armado = false; this.aviso = 'Este iPhone não liberou o ditado no app. Use o microfone do teclado.'; this.avisar(); return; }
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
    this.parar = ditar((f) => {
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
      if (erro && /Ajustes|não liberou/.test(erro)) { this.armado = false; this.ouvindo = false; this.aviso = erro; this.avisar(); return; }
      // Encerrou sozinho (pausa, tempo, erro passageiro): religa se ainda está dentro dos 5 s.
      if (this.ouvindo) { this.reaberturas++; setTimeout(() => { if (this.ouvindo) this.abrir(); }, 250); }
      this.avisar();
    });
  }

  private desligar() {
    this.ouvindo = false; this.parcial = '';
    if (this.vigia) { clearInterval(this.vigia); this.vigia = null; }
    const p = this.parar; this.parar = () => {}; p();
    this.avisar();
  }
}

const guardar = (v: boolean) => { try { if (v) localStorage.setItem('campo-ditado', '1'); else localStorage.removeItem('campo-ditado'); } catch { /* sem espaço */ } };

export const ditadoApp = new DitadoApp();
