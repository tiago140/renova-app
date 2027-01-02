// Câmera do app de campo. Fica aberta para tirar várias fotos seguidas do mesmo item.
// Lentes: o iPhone (iOS 17+) mostra as câmeras traseiras separadas — "Ultra-angular" é a 0,5.
// Foto: o maior quadro que o iPhone entrega pela câmera do navegador (normalmente 4032×3024 ou 3840×2160).
// "Câmera do iPhone" abre a câmera nativa (12 MP cheios, com a 0,5), um clique a mais por foto.
import { useEffect, useRef, useState } from 'react';
import { ditadoApp } from './ditadoApp';
import { avisarCamera } from './servidor';
import { anotar } from './medidor';
import { giroDaFoto, nitidezMaximaFotoVazia } from './qualidade';
import { girarMp4 } from './giroVideo';
import { decidirTremida, ligarSensores, medir } from './qualidade';
import { cabeMaisUmDisparo, fotosEmPreparo } from './dominio/rajada';

export interface Capturada { blob: Blob; mini: Blob; lente: string; largura: number; altura: number; midia?: 'foto' | 'video'; nitidez?: number; hash?: string }
type Modo = 'foto' | '12mp' | 'video';
/** Cada vídeo tem no máximo 20 segundos (Tiago, 24/12/2026). */
const VIDEO_MAX_S = 20;
// A câmera fica aberta entre uma foto e outra (até 5 min sem uso, ou até o app sair da tela):
// no iPhone, cada abertura nova da câmera pode pedir a permissão de novo.
let guardada: { s: MediaStream; id: string } | null = null; let soltar: ReturnType<typeof setTimeout> | undefined;
/** Gira a foto (graus no sentido horário: 90, -90 ou 180) e devolve um JPEG novo. */
export async function girar(b: Blob, graus: number): Promise<Blob> {
  const img = await createImageBitmap(b); const lado = graus % 180 !== 0;
  const c = document.createElement('canvas'); c.width = lado ? img.height : img.width; c.height = lado ? img.width : img.height;
  const x = c.getContext('2d')!; x.translate(c.width / 2, c.height / 2); x.rotate((graus * Math.PI) / 180); x.drawImage(img, -img.width / 2, -img.height / 2);
  return new Promise((ok, erro) => c.toBlob((r) => (r ? ok(r) : erro(new Error('giro'))), 'image/jpeg', 0.92));
}
/** Nada na câmera pode esperar para sempre: passou do prazo, segue com o plano B. */
function comPrazo<T>(p: Promise<T>, ms: number): Promise<T | null> { return Promise.race([p.catch(() => null), new Promise<null>((ok) => setTimeout(() => ok(null), ms))]); }
function soltarCamera() { clearTimeout(soltar); guardada?.s.getTracks().forEach((t) => t.stop()); guardada = null; }
if (typeof document !== 'undefined') document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden') soltarCamera(); });

/** Foto gravada: lado menor (px) e qualidade JPEG, os mesmos do app Android (perfilFoto). Tiago, 20/12/2026:
 *  "como estava antes mas sem cortar a foto. Leve o suficiente sem perder qualidade". O quadro inteiro da câmera (4:3)
 *  é reduzido na mesma proporção, sem corte: cerca de 350 a 450 KB por foto. */
const LADO_MENOR = 1600; const QUALIDADE = 0.8;
/** Aviso e motivo da foto guardada com alerta (foto direta: nada é recusado, só sinalizado ao revisor). */
const AVISO_ALERTA: Record<string, string> = {
  preta: 'Foto guardada, mas saiu escura. Se quiser, tire outra.',
  vazia: 'Foto guardada, mas saiu sem imagem. Se quiser, tire outra.',
  tremida: 'Foto guardada, mas pode ter saído tremida. Se quiser, tire outra.',
};
const AVISO_SEM_05 = 'Este iPhone não libera a lente 0,5 para o app. Para grande-angular, use o modo 12 MP (câmera do iPhone): as fotos entram sozinhas na vistoria.';
let avisouSem05 = false;
/** Foto da galeria no mesmo padrão das tiradas no app (as do iPhone vêm com 3 a 6 MB): reduz sem cortar. */
async function noPadrao(f: Blob): Promise<Blob> {
  try {
    const img = await createImageBitmap(f); const esc = Math.min(1, LADO_MENOR / Math.min(img.width, img.height));
    if (esc === 1 && f.size < 900_000 && /jpe?g/i.test(f.type)) return f;
    const c = document.createElement('canvas'); c.width = Math.round(img.width * esc); c.height = Math.round(img.height * esc);
    const x = c.getContext('2d')!; x.imageSmoothingQuality = 'high'; x.drawImage(img, 0, 0, c.width, c.height); img.close?.();
    const b = await new Promise<Blob | null>((ok) => c.toBlob((r) => ok(r), 'image/jpeg', QUALIDADE)); c.width = c.height = 0;
    return b && b.size ? b : f;
  } catch { return f; }
}

/** Quadro sem imagem: a câmera às vezes entrega tudo de uma cor só (203 fotos assim entre 09 e 23/12/2026). Cena de verdade,
 *  mesmo escura ou parede lisa, sempre varia um pouco de ponto a ponto. Na dúvida, diz que tem imagem. */
export function quadroVazio(c: HTMLCanvasElement): boolean {
  try {
    const p = document.createElement('canvas'); p.width = 24; p.height = 24; const x = p.getContext('2d', { willReadFrequently: true })!; x.drawImage(c, 0, 0, 24, 24);
    const d = x.getImageData(0, 0, 24, 24).data; p.width = p.height = 0;
    for (let i = 4; i < d.length; i += 4) if (Math.abs(d[i] - d[0]) > 1 || Math.abs(d[i + 1] - d[1]) > 1 || Math.abs(d[i + 2] - d[2]) > 1) return false;
    return true;
  } catch { return false; }
}

/** Zoom que o iPhone libera nesta câmera (só registro: diz se dá para trocar de lente sem fechar a câmera). */
function faixaDeZoom(s: MediaStream): string {
  try { const z = (s.getVideoTracks()[0]?.getCapabilities?.() as { zoom?: { min: number; max: number } } | undefined)?.zoom; return z ? `${z.min}-${z.max}` : ''; } catch { return ''; }
}

interface Lente { id: string; nome: string; rotulo: string }

function rotular(label: string): string {
  const l = label.toLowerCase();
  if (/ultra|ultra-?wide|ultra-angular/.test(l)) return '0,5';
  if (/tele/.test(l)) return '2x';
  if (/dupla|dual|tripla|triple/.test(l)) return 'auto';
  return '1x';
}

async function lentesTraseiras(): Promise<Lente[]> {
  const ds = (await navigator.mediaDevices.enumerateDevices()).filter((d) => d.kind === 'videoinput');
  const tras = ds.filter((d) => !/front|frontal|facetime|dianteira/i.test(d.label));
  const lista = (tras.length ? tras : ds).map((d) => ({ id: d.deviceId, nome: d.label || 'Câmera', rotulo: rotular(d.label) }));
  const ordem = ['0,5', '1x', '2x', 'auto'];
  return lista.filter((l) => l.rotulo !== 'auto' || lista.length === 1).sort((a, b) => ordem.indexOf(a.rotulo) - ordem.indexOf(b.rotulo));
}

export async function miniatura(b: Blob, lado = 360): Promise<Blob> {
  const img = await createImageBitmap(b);
  const k = Math.min(1, lado / Math.max(img.width, img.height));
  const c = new OffscreenCanvas(Math.round(img.width * k), Math.round(img.height * k));
  c.getContext('2d')!.drawImage(img, 0, 0, c.width, c.height);
  return c.convertToBlob({ type: 'image/jpeg', quality: 0.7 });
}

export function Camera({ titulo, aoTirar, aoFechar, contagem, proximo, ditado }: { titulo: string; aoTirar: (c: Capturada) => Promise<void>; aoFechar: () => void; contagem: number; proximo?: () => void;
  /** Ditar enquanto fotografa: texto atual do item e onde gravar o texto novo. Sem isto, o botão do microfone não aparece. */
  ditado?: { texto: string; aoMudar: (t: string) => void } }) {
  // Ditado do app inteiro (ditadoApp, 20/12/2026): só liga no toque do microfone; para com 5 s de silêncio ou ao fechar a câmera.
  const [, redesenhar] = useState(0);
  useEffect(() => ditadoApp.assinar(() => { redesenhar((n) => n + 1); if (ditadoApp.aviso) { avisar(ditadoApp.aviso); ditadoApp.aviso = ''; } setTimeout(() => video.current?.play().catch(() => {}), 600); }), []); // eslint-disable-line react-hooks/exhaustive-deps
  const ouvindo = ditadoApp.ouvindo; const parcial = ditadoApp.parcial; const falado = ditado?.texto ?? '';
  useEffect(() => () => ditadoApp.parar(), []); // fechou a câmera: o microfone desliga
  useEffect(() => { navigator.storage?.estimate?.().then((e) => { const livre = (e.quota ?? 0) - (e.usage ?? 0); if (e.quota && livre < 200 * 1048576) avisar(`Pouco espaço no iPhone para o app (${Math.round(livre / 1048576)} MB). Deixe o app aberto com internet para enviar as fotos e libere espaço no Perfil.`); }).catch(() => {}); }, []); // eslint-disable-line react-hooks/exhaustive-deps
  function alternarDitado() { ditadoApp.tocar(); }
  const [ultima, setUltima] = useState('');
  const video = useRef<HTMLVideoElement>(null);
  const stream = useRef<MediaStream | null>(null);
  const [lentes, setLentes] = useState<Lente[]>([]);
  const [lente, setLente] = useState<string>(() => localStorage.getItem('campo-lente') ?? '');
  const [erro, setErro] = useState('');
  const [flash, setFlash] = useState(false);
  const [ocupado, setOcupado] = useState(false);
  const [res, setRes] = useState('');
  const nativa = useRef<HTMLInputElement>(null);
  const [modo, setModo] = useState<Modo>(() => (localStorage.getItem('campo-modo') as Modo) || 'foto');
  const gravador = useRef<MediaRecorder | null>(null);
  const [gravando, setGravando] = useState(0); // segundos
  const relogio = useRef<ReturnType<typeof setInterval> | undefined>(undefined);
  // Pausa e "zerar" do vídeo (Tiago, 08/12/2026): o tempo só corre fora da pausa; descartar para sem guardar.
  const [pausado, setPausado] = useState(false);
  const acumulado = useRef(0); const retomado = useRef(0); const descartar = useRef(false);
  const aoFim = useRef<(() => void) | null>(null);
  const recusas = useRef(0);
  const [aviso, setAviso] = useState('');
  const avisar = (t: string) => { setAviso(t); setTimeout(() => setAviso((a) => (a === t ? '' : a)), 3500); };

  /** A câmera está mesmo mostrando imagem? (quadro chegando, câmera não muda e não todo preto) */
  async function temImagem(): Promise<boolean> {
    const fim = Date.now() + 1500;
    while (Date.now() < fim) {
      const v = video.current; const tr = stream.current?.getVideoTracks()[0];
      if (!v) return true;
      if (v.videoWidth && v.readyState >= 2 && tr && !tr.muted && tr.readyState === 'live') {
        try {
          const c = document.createElement('canvas'); c.width = 16; c.height = 12; const x = c.getContext('2d')!; x.drawImage(v, 0, 0, 16, 12);
          const d = x.getImageData(0, 0, 16, 12).data; let soma = 0; for (let k = 0; k < d.length; k += 4) soma += d[k] + d[k + 1] + d[k + 2];
          if (soma / (16 * 12 * 3) > 3) return true;
        } catch { return true; }
      }
      await new Promise((ok) => setTimeout(ok, 150));
    }
    return false;
  }
  const trocas = useRef(0); const quedas = useRef(0);
  // Uma abertura por vez: trocar para VÍDEO e o vigia reabrindo ao mesmo tempo deixavam a câmera sem imagem (24/12/2026).
  const abrindo = useRef(0); const vez = useRef<Promise<void>>(Promise.resolve()); const modoAgora = useRef<Modo>(modo); modoAgora.current = modo;
  function abrir(id: string, nova = false): Promise<void> {
    abrindo.current++;
    const p = vez.current.then(() => abrirJa(id, nova));
    vez.current = comPrazo(p, 12000).then(() => { abrindo.current--; }); return p; // o iPhone às vezes não responde: não prende a fila
  }
  /** `nova`: não reaproveita a câmera que ficou aberta do item anterior. */
  async function abrirJa(id: string, nova = false): Promise<void> {
    clearTimeout(soltar);
    setErro('');
    const t0 = performance.now();
    try {
      let s: MediaStream; let reusada = false; let esperou = false;
      const tr0 = guardada?.s.getVideoTracks()[0];
      const viva = !nova && !!tr0 && tr0.readyState === 'live' && !tr0.muted;
      if (viva && (guardada!.id === id || !id)) { s = guardada!.s; reusada = true; }
      else {
        const tinha = !!guardada; soltarCamera();
        const pedir = () => navigator.mediaDevices.getUserMedia({
          video: { ...(id ? { deviceId: { exact: id } } : { facingMode: { ideal: 'environment' } }), width: { ideal: 4032 }, height: { ideal: 3024 } },
        });
        // Troca de lente: pede a outra na hora (24/12/2026: "velocidade sempre"). Só espera se o iPhone recusar ou entregar sem imagem.
        const depois = async () => { esperou = true; await new Promise((ok) => setTimeout(ok, 200)); return pedir(); };
        s = await pedir().catch((e) => { if (!tinha) throw e; return depois(); });
        if (tinha && !esperou && s.getVideoTracks()[0]?.muted) { s.getTracks().forEach((t) => t.stop()); s = await depois(); }
        guardada = { s, id: id || s.getVideoTracks()[0]?.getSettings().deviceId || '' };
      }
      stream.current = s;
      if (video.current) { video.current.srcObject = s; await video.current.play().catch(() => {}); descongelar(); }
      // troca de item: a câmera reaproveitada às vezes volta preta no iPhone. Sem imagem, abre de novo na hora.
      if (reusada && !(await temImagem())) { anotar('camera_preta', performance.now() - t0); return abrirJa(id, true); }
      const st = s.getVideoTracks()[0]?.getSettings();
      setRes(st?.width ? `${st.width}×${st.height}` : '');
      const ls = await lentesTraseiras();
      setLentes(ls);
      // Quais iPhones liberam a 0,5 para o app; sem ela, aviso claro (uma vez por abertura do app).
      const tem05 = ls.some((l) => l.rotulo === '0,5');
      if (!avisouSem05) { avisouSem05 = true; anotar('camera_lentes', null, { traseiras: ls.length, libera_05: tem05, rotulos: ls.map((l) => l.rotulo).join(' ') }); if (!tem05) avisar(AVISO_SEM_05); }
      // A lente é a que o vistoriador escolheu (0,5 enquanto ele não escolher outra). O app nunca fica em outra por conta própria,
      // nem na câmera "automática" do iPhone, que troca de lente sozinha.
      const quer = localStorage.getItem('campo-lente-rotulo') ?? '0,5';
      const pref = ls.find((l) => l.rotulo === quer) ?? (ls.some((l) => l.id === st?.deviceId) ? undefined : ls.find((l) => l.rotulo === '1x'));
      if (pref && pref.id !== st?.deviceId && trocas.current < 2) { trocas.current++; setLente(pref.id); localStorage.setItem('campo-lente', pref.id); return abrirJa(pref.id); }
      anotar('camera_abriu', performance.now() - t0, { reusada, nova, esperou, zoom: faixaDeZoom(s), lente: ls.find((l) => l.id === st?.deviceId)?.rotulo ?? '?', res: st?.width ? `${st.width}x${st.height}` : '' });
      trocas.current = 0; quedas.current = 0;
      if (st?.deviceId) { setLente(st.deviceId); localStorage.setItem('campo-lente', st.deviceId); }
    } catch (e) {
      anotar('camera_erro', performance.now() - t0, { erro: (e as Error).name, id: !!id });
      // NotAllowedError no iPhone (20/12/2026): aparece ao voltar do segundo plano ou logo depois do microfone do ditado trocar;
      // não é recusa do vistoriador. Espera a tela voltar (ou um instante) e tenta de novo antes de mostrar o aviso.
      if ((e as Error).name === 'NotAllowedError' && quedas.current < 2) {
        quedas.current++;
        if (document.visibilityState !== 'visible') {
          await new Promise<void>((ok) => { const f = () => { if (document.visibilityState === 'visible') { document.removeEventListener('visibilitychange', f); ok(); } }; document.addEventListener('visibilitychange', f); });
        } else await new Promise((ok) => setTimeout(ok, 800));
        return abrirJa(id, true);
      }
      if (++quedas.current <= 4) {
        if (id) { localStorage.removeItem('campo-lente'); return abrirJa('', true); }
      }
      quedas.current = 0;
      setErro(`Não consegui abrir a câmera (${(e as Error).name}). Libere a câmera em Ajustes › Safari › Câmera, ou use a "Câmera do iPhone".`);
    }
  }
  useEffect(() => { avisarCamera(true); return () => avisarCamera(false); }, []);
  // Registro de travamento: o relógio de 1 s que atrasa mais de 2 s com o app na frente ficou preso.
  useEffect(() => {
    let antes = Date.now(); const volta = () => { antes = Date.now(); };
    const t = setInterval(() => { const d = Date.now() - antes - 1000; antes = Date.now(); if (d > 2000 && !document.hidden) anotar('travou', d, { onde: 'camera' }); }, 1000);
    document.addEventListener('visibilitychange', volta);
    return () => { clearInterval(t); document.removeEventListener('visibilitychange', volta); };
  }, []);
  useEffect(() => { abrir(lente); return () => { gravador.current?.stop(); clearTimeout(soltar); soltar = setTimeout(soltarCamera, 5 * 60000); }; }, []); // eslint-disable-line react-hooks/exhaustive-deps

  // A última imagem fica na tela até a outra lente aparecer: sem tela preta no meio da troca.
  const parada = useRef<HTMLCanvasElement>(null);
  function congelar() {
    const v = video.current, c = parada.current; if (!v?.videoWidth || !c) return;
    const k = 540 / Math.min(v.videoWidth, v.videoHeight); c.width = Math.round(v.videoWidth * k); c.height = Math.round(v.videoHeight * k);
    try { c.getContext('2d')!.drawImage(v, 0, 0, c.width, c.height); c.hidden = false; setTimeout(() => { c.hidden = true; }, 5000); } catch { /* sem imagem: segue sem ela */ }
  }
  function descongelar() {
    const v = video.current, c = parada.current; if (!v || !c || c.hidden) return;
    const tirar = () => { c.hidden = true; };
    if ('requestVideoFrameCallback' in v) v.requestVideoFrameCallback(tirar); else setTimeout(tirar, 120);
  }
  async function trocar(l: Lente) { if (l.id === lente && !abrindo.current) return; congelar(); setLente(l.id); localStorage.setItem('campo-lente', l.id); localStorage.setItem('campo-lente-rotulo', l.rotulo); await abrir(l.id); }

  // Som do vídeo, separado da câmera: antes, tocar em VÍDEO fechava e abria a câmera só para ligar o microfone.
  const som = useRef<Promise<MediaStream | null> | null>(null);
  function ligarSom(): Promise<MediaStream | null> {
    if (som.current) return som.current;
    const p = comPrazo(navigator.mediaDevices.getUserMedia({ audio: true }), 8000);
    som.current = p; void p.then((x) => { if (!x) { if (som.current === p) som.current = null; } else if (som.current !== p) x.getTracks().forEach((t) => t.stop()); });
    return p;
  }
  function desligarSom() { const p = som.current; som.current = null; void p?.then((x) => x?.getTracks().forEach((t) => t.stop())); }
  useEffect(() => {
    if (modo === 'video') void ligarSom();
    const f = () => { if (document.visibilityState === 'hidden') desligarSom(); else if (modoAgora.current === 'video') void ligarSom(); };
    document.addEventListener('visibilitychange', f);
    return () => { document.removeEventListener('visibilitychange', f); setTimeout(desligarSom, 1500); }; // espera o vídeo em curso terminar de gravar
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  async function mudarModo(m: Modo) {
    if (gravando) return;
    if (m === 'video') ditadoApp.parar(); // o vídeo usa o microfone
    modoAgora.current = m; setModo(m); localStorage.setItem('campo-modo', m);
    if (m === 'video') void ligarSom(); else desligarSom(); // a câmera continua aberta: só o microfone entra e sai (24/12/2026)
  }

  /** Capa do vídeo, já pequena. Sem imagem na hora, devolve nulo: a capa nunca pode derrubar o vídeo. */
  async function quadro(): Promise<Blob | null> {
    const v = video.current; if (!v?.videoWidth) return null;
    try {
      const k = Math.min(1, 720 / Math.max(v.videoWidth, v.videoHeight)); const c = document.createElement('canvas');
      c.width = Math.round(v.videoWidth * k); c.height = Math.round(v.videoHeight * k); c.getContext('2d')!.drawImage(v, 0, 0, c.width, c.height);
      return await comPrazo(new Promise<Blob | null>((ok) => c.toBlob((x) => ok(x?.size ? x : null), 'image/jpeg', 0.85)), 3000);
    } catch { return null; }
  }
  const capaLisa = () => new Promise<Blob>((ok, erro) => { const c = document.createElement('canvas'); c.width = 270; c.height = 360; const x = c.getContext('2d')!; x.fillStyle = '#222'; x.fillRect(0, 0, 270, 360); x.fillStyle = '#fff'; x.font = '600 28px sans-serif'; x.textAlign = 'center'; x.fillText('Vídeo', 135, 190); c.toBlob((b) => (b ? ok(b) : erro(new Error('capa'))), 'image/jpeg', 0.8); });
  /** A câmera está pronta para gravar? Logo depois de tocar em VÍDEO ela ainda está abrindo com o microfone. */
  async function prontaParaGravar(): Promise<boolean> {
    const fim = Date.now() + 6000;
    while (Date.now() < fim) {
      const t = stream.current?.getVideoTracks()[0];
      if (!abrindo.current && video.current?.videoWidth && t?.readyState === 'live' && !t.muted) return true;
      await new Promise((ok) => setTimeout(ok, 100));
    }
    return false;
  }

  const preparando = useRef(false);
  async function video_() {
    if (gravador.current) { gravador.current.stop(); return; }
    if (preparando.current) return;
    if (!window.MediaRecorder) { setErro('Este iPhone não grava vídeo pelo app. Atualize o iOS.'); return; }
    preparando.current = true;
    try { await gravar(); } catch (e) {
      anotar('video_erro', null, { erro: `${(e as Error).name}: ${(e as Error).message}`.slice(0, 120), fase: 'inicio' });
      clearInterval(relogio.current); gravador.current = null; setGravando(0); setErro('Não consegui começar o vídeo. Toque de novo.');
    } finally { preparando.current = false; }
  }
  async function gravar() {
    setErro('');
    if (!(await prontaParaGravar())) { anotar('video_erro', null, { erro: 'camera nao ficou pronta', fase: 'inicio' }); reabrir(); avisar('A câmera ainda está abrindo. Toque de novo para gravar.'); return; }
    let mic = (await ligarSom())?.getAudioTracks()[0];
    if (mic?.readyState === 'ended') { som.current = null; mic = (await ligarSom())?.getAudioTracks()[0]; }
    if (!mic) avisar('Gravando sem som. Libere o microfone nos Ajustes do iPhone.');
    const s = new MediaStream([stream.current!.getVideoTracks()[0], ...(mic ? [mic] : [])]);
    const tipo = ['video/mp4;codecs=avc1', 'video/mp4', 'video/webm;codecs=vp8', 'video/webm'].find((t) => MediaRecorder.isTypeSupported?.(t));
    const capaJa = quadro(); // em paralelo: não atrasa o começo da gravação
    // Como na foto: celular deitado com a tela travada em pé precisa girar. Vale a posição do começo da gravação.
    if (!sensores.current) { sensores.current = true; await comPrazo(ligarSensores(), 1500); if (giroDaFoto() == null) await new Promise((ok) => setTimeout(ok, 150)); }
    const pose = giroDaFoto(); const giro = pose && window.innerHeight >= window.innerWidth ? pose : 0;
    const partes: Blob[] = [];
    const g = new MediaRecorder(s, { ...(tipo ? { mimeType: tipo } : {}), videoBitsPerSecond: 2_500_000 });
    g.ondataavailable = (e) => { if (e.data.size) partes.push(e.data); };
    g.onstop = async () => {
      clearInterval(relogio.current); setGravando(0); setPausado(false); gravador.current = null;
      if (descartar.current) { descartar.current = false; avisar('Vídeo descartado.'); aoFim.current?.(); aoFim.current = null; return; }
      let blob = new Blob(partes, { type: g.mimeType || 'video/mp4' });
      if (!blob.size) { anotar('video_erro', null, { erro: 'vazio', fase: 'fim' }); setErro('O vídeo não gravou. Grave de novo.'); aoFim.current?.(); aoFim.current = null; return; }
      setOcupado(true);
      try {
        // Deitado: grava a rotação no arquivo e gira a capa. Falhou: o vídeo fica como gravou (nunca se perde).
        if (giro && blob.size <= 40 * 1024 * 1024) { try { const b = await blob.arrayBuffer(); if (girarMp4(b, giro)) blob = new Blob([b], { type: blob.type }); } catch { /* segue sem girar */ } }
        const capa = (await capaJa) ?? (await quadro()) ?? (await capaLisa());
        const mini = await miniatura(giro ? await girar(capa, giro).catch(() => capa) : capa).catch(() => capaLisa());
        const rot = lentes.find((x) => x.id === s.getVideoTracks()[0]?.getSettings().deviceId)?.rotulo ?? '1x';
        await aoTirar({ blob, mini, lente: rot, largura: video.current?.videoWidth ?? 0, altura: video.current?.videoHeight ?? 0, midia: 'video' });
        setUltima((u) => { if (u) URL.revokeObjectURL(u); return URL.createObjectURL(mini); });
      } catch (e) { anotar('video_erro', null, { erro: `${(e as Error).name}: ${(e as Error).message}`.slice(0, 120), fase: 'guardar' }); setErro('Não consegui guardar o vídeo. Grave de novo.'); } finally { setOcupado(false); aoFim.current?.(); aoFim.current = null; }
    };
    g.start(1000); gravador.current = g; setGravando(1);
    acumulado.current = 0; retomado.current = Date.now(); descartar.current = false; setPausado(false);
    relogio.current = setInterval(() => { const seg = Math.floor((acumulado.current + (retomado.current ? Date.now() - retomado.current : 0)) / 1000); setGravando(Math.max(1, seg)); if (seg >= VIDEO_MAX_S && g.state !== 'inactive') g.stop(); }, 250);
  }

  function pausarVideo() {
    const g = gravador.current; if (!g) return;
    try {
      if (g.state === 'paused') { g.resume(); retomado.current = Date.now(); setPausado(false); }
      else if (g.state === 'recording') { g.pause(); acumulado.current += Date.now() - retomado.current; retomado.current = 0; setPausado(true); }
    } catch (e) { avisar(`Não deu para pausar: ${(e as Error).message}`); }
  }
  function descartarVideo() { const g = gravador.current; if (!g) return; descartar.current = true; g.stop(); }
  /** Próximo item ou Pronto no meio da gravação: termina, guarda e só então segue. */
  function terminarDepois(seguir: () => void) {
    const g = gravador.current; if (!g) { seguir(); return; }
    aoFim.current = seguir; g.stop();
  }

  async function disparar() {
    if (modo === '12mp') { ditadoApp.parar(); nativa.current?.click(); return; } // a câmera do iPhone toma o microfone
    if (modo === 'video') return video_();
    if (abrindo.current && !(await prontaParaGravar())) return; // tocou durante a troca de lente: a foto sai assim que a câmera abrir
    ditadoApp.fotoTirada(); // com o microfone aberto, mais 5 s para falar da foto
    return tirar();
  }

  // Câmera travada (acontece no iPhone quando o microfone do ditado entra ou sai): retoma a imagem sozinha; se não voltar, reabre.
  const reabrir = () => { if (abrindo.current) return; anotar('camera_reabriu'); abrir(localStorage.getItem('campo-lente') ?? '', true); };
  const parado = useRef({ t: -1, desde: 0 }); const mudo = useRef(0);
  useEffect(() => {
    const v = video.current; if (!v) return;
    const tocar = () => { v.play().catch(() => {}); };
    v.addEventListener('pause', tocar);
    const vigia = setInterval(() => {
      if (document.visibilityState !== 'visible' || !stream.current) return;
      const tr = stream.current.getVideoTracks()[0];
      if (!tr || tr.readyState === 'ended') { reabrir(); return; }
      if (tr.muted) { if (++mudo.current >= 3) { mudo.current = 0; reabrir(); } return; } mudo.current = 0; // câmera muda = tela preta
      if (v.currentTime !== parado.current.t) { parado.current = { t: v.currentTime, desde: Date.now() }; return; }
      const seg = Date.now() - parado.current.desde;
      if (seg > 6000) { parado.current.desde = Date.now(); reabrir(); } else if (seg > 2000) tocar();
    }, 1000);
    return () => { v.removeEventListener('pause', tocar); clearInterval(vigia); };
  }, [lente]); // eslint-disable-line react-hooks/exhaustive-deps

  // Disparo rápido: o quadro é copiado na hora (já na posição certa) e a câmera fica livre para a próxima foto;
  // gravar, medir nitidez e guardar acontecem em segundo plano (até fotosEmPreparo() fotos na fila).
  // Rajada (21/12/2026, paridade com o Android): com a fila cheia o toque NÃO é mais recusado — fica guardado
  // e vira foto assim que uma vaga abrir. O vistoriador pode tocar um clique atrás do outro sem parar.
  const fila = useRef(0); const [naFila, setNaFila] = useState(0); const sensores = useRef(false);
  const guardados = useRef(0); const tirarRef = useRef<() => void>(() => {});
  const paraBlob = (c: HTMLCanvasElement, q: number) => new Promise<Blob | null>((ok) => c.toBlob((b) => ok(b), 'image/jpeg', q));
  async function tirar() {
    const v = video.current; const t = stream.current?.getVideoTracks()[0];
    if (!v || !t || ocupado) return;
    if (fila.current >= fotosEmPreparo(true)) {
      if (cabeMaisUmDisparo(guardados.current)) { guardados.current++; navigator.vibrate?.(15); }
      else { anotar('camera_fila_cheia'); avisar('Gravando as fotos anteriores… Um instante.'); }
      return;
    }
    setOcupado(true); setFlash(true); setTimeout(() => setFlash(false), 120);
    const disparo = Date.now();
    try {
      if (!sensores.current) { sensores.current = true; await comPrazo(ligarSensores(), 1500); if (giroDaFoto() == null) await new Promise((ok) => setTimeout(ok, 150)); }
      const vw = v.videoWidth, vh = v.videoHeight;
      if (!vw || !vh || t.readyState !== 'live') { avisar('A câmera não respondeu. Tente de novo.'); reabrir(); return; }
      // celular deitado com a tela travada em pé: gira pelo sensor para a foto ficar como foi tirada
      const pose = giroDaFoto(); const giro = pose && window.innerHeight >= window.innerWidth ? pose : 0; const lado = giro % 180 !== 0;
      // Mesmo padrão do app Android (20/12/2026): o quadro inteiro da câmera, sem corte, reduzido para o lado menor de 1600 px, JPEG 80.
      const esc = Math.min(1, LADO_MENOR / Math.min(vw, vh)); const sw = Math.round(vw * esc), sh = Math.round(vh * esc);
      // Desenha o quadro que está na tela agora: a foto e a miniatura.
      const copiar = (): [HTMLCanvasElement, HTMLCanvasElement] => {
        const c = document.createElement('canvas'); c.width = lado ? sh : sw; c.height = lado ? sw : sh;
        const x = c.getContext('2d')!; x.imageSmoothingQuality = 'high'; x.translate(c.width / 2, c.height / 2); x.rotate((giro * Math.PI) / 180); x.drawImage(v, -sw / 2, -sh / 2, sw, sh);
        const k = Math.min(1, 360 / Math.max(c.width, c.height)); const m = document.createElement('canvas'); m.width = Math.round(c.width * k); m.height = Math.round(c.height * k);
        m.getContext('2d')!.drawImage(c, 0, 0, m.width, m.height);
        return [c, m];
      };
      let [c, m] = copiar(); const fonte = stream.current;
      const rot = lentes.find((l) => l.id === t.getSettings().deviceId)?.rotulo ?? '1x';
      const largura = c.width, altura = c.height;
      navigator.vibrate?.(30);
      // Daqui em diante nada mais segura o disparador: é o "botão livre" que o Tiago sente.
      const msLivre = Date.now() - disparo;
      fila.current++; setNaFila(fila.current);
      (async () => {
        try {
          // Quadro sem imagem: pega o seguinte sozinho, até 8 vezes (menos de 1 s). A foto boa não passa por espera nenhuma,
          // e a que continuar sem imagem é guardada do mesmo jeito, com o aviso de sempre.
          if (quadroVazio(m)) {
            let n = 0, vazio = true;
            while (vazio && n < 8 && stream.current === fonte && video.current === v && v.videoWidth === vw) {
              n++; await new Promise((ok) => setTimeout(ok, 100));
              if (stream.current !== fonte || v.videoWidth !== vw) break;
              const [c2, m2] = copiar(); vazio = quadroVazio(m2);
              if (vazio) { c2.width = c2.height = 0; m2.width = m2.height = 0; } else { c.width = c.height = 0; m.width = m.height = 0; c = c2; m = m2; }
            }
            anotar('foto_quadro_vazio', Date.now() - disparo, { tentativas: n, salvou: !vazio, lente: rot, mudo: !!t.muted, fila: fila.current });
          }
          const [blob, mini] = await Promise.all([comPrazo(paraBlob(c, QUALIDADE), 10000), comPrazo(paraBlob(m, 0.7), 5000)]);
          const tJpeg = Date.now() - disparo;
          c.width = c.height = 0; m.width = m.height = 0; // devolve a memória já
          if (!blob || !blob.size) { anotar('foto_vazia', Date.now() - disparo); avisar('Não consegui gravar esta foto. Tire de novo.'); return; }
          const mn = mini ?? blob;
          const q = mini ? await comPrazo(medir(mini), 3000) : null;
          const cap: Capturada = { blob, mini: mn, lente: rot, largura, altura, nitidez: q?.nitidez, hash: q?.hash };
          // Foto direta (Tiago, 20/12/2026): preta, vazia ou tremida também é guardada, sem perguntar nada;
          // o vistoriador vê um aviso curto e o revisor recebe o sinal (rv_app_desempenho 'foto_alerta').
          const dec = q ? decidirTremida(q.nitidez, disparo, recusas.current) : 'aceitar';
          const alerta = q?.preta ? 'preta' : q && q.nitidez < nitidezMaximaFotoVazia ? 'vazia' : dec === 'refazer' || dec === 'perguntar' ? 'tremida' : null;
          if (alerta) {
            navigator.vibrate?.([60, 60, 60]); avisar(AVISO_ALERTA[alerta]);
            anotar('foto_alerta', null, { motivo: alerta, nitidez: q?.nitidez, lente: rot });
            if (alerta === 'tremida') recusas.current++;
          } else {
            if (dec === 'avisar') avisar('A foto pode ter saído tremida. Se quiser, tire outra.');
            recusas.current = 0;
          }
          // gravar não pode segurar a câmera para sempre: passou de 25 s, libera a câmera e avisa
          const fim = await Promise.race([aoTirar(cap).then(() => 'ok' as const), new Promise<'prazo'>((ok) => setTimeout(() => ok('prazo'), 25000))]);
          // `ms` é o serviço inteiro (roda atrás); `ms_livre` é só até o botão ficar livre (meta: META_BOTAO_LIVRE).
          anotar(fim === 'prazo' ? 'foto_prazo' : 'foto_gravada', Date.now() - disparo, { jpeg_ms: tJpeg, ms_livre: msLivre, kb: Math.round(blob.size / 1024), fila: fila.current, lente: rot });
          if (fim === 'prazo') { setErro('O aparelho demorou para gravar a última foto. Confira se ela entrou; se não, tire de novo.'); return; }
          setUltima((u) => { if (u) URL.revokeObjectURL(u); return URL.createObjectURL(mn); });
        } catch (e) { setErro(`Não gravei a foto: ${(e as Error).message}`); } finally {
          fila.current--; setNaFila(fila.current);
          // Abriu vaga: o toque que ficou guardado vira foto agora (nenhum se perde).
          if (guardados.current > 0) { guardados.current--; setTimeout(() => tirarRef.current(), 0); }
        }
      })();
    } catch (e) { setErro(`Não gravei a foto: ${(e as Error).message}`); } finally { setOcupado(false); }
  }
  tirarRef.current = () => { void tirar(); };

  async function daNativa(fs: FileList | null, reduzir = false) {
    if (!fs?.length) return;
    setOcupado(true);
    try {
      for (const f0 of Array.from(fs)) {
        const f = reduzir ? await noPadrao(f0) : f0;
        const img = await createImageBitmap(f); const mini = await miniatura(f); const q = await medir(mini).catch(() => null);
        // Foto direta (20/12/2026), mesma regra do Android: preta ou vazia também entra, com aviso e sinal ao revisor.
        const alerta = q?.preta ? 'preta' : q && q.nitidez < nitidezMaximaFotoVazia ? 'vazia' : null;
        if (alerta) { avisar(AVISO_ALERTA[alerta]); anotar('foto_alerta', null, { motivo: alerta, nitidez: q?.nitidez, via: 'nativa' }); }
        else if (q && q.nitidez > 0 && q.nitidez < 25) avisar('A foto pode ter saído tremida. Se quiser, tire outra.');
        await aoTirar({ blob: f, mini, lente: 'iPhone', largura: img.width, altura: img.height, nitidez: q?.nitidez, hash: q?.hash });
        setUltima((u) => { if (u) URL.revokeObjectURL(u); return URL.createObjectURL(mini); });
      }
    } finally { setOcupado(false); if (nativa.current) nativa.current.value = ''; }
  }

  const atual = stream.current?.getVideoTracks()[0]?.getSettings().deviceId ?? lente;
  return (
    <div className="cam">
      <video ref={video} playsInline muted autoPlay className="cam-video" />
      <canvas ref={parada} className="cam-video" hidden />
      <div className="cam-grade" />
      <div className="cam-topo">
        <button className="cam-circ" onClick={aoFechar} aria-label="Fechar">✕</button>
        <div className="cam-tit"><b>{titulo}</b><span>Fotos: {contagem}{res ? ` · ${res}` : ''}</span></div>
        {ditado ? <button className={`cam-circ ${ouvindo ? 'rec' : ''}`} onClick={() => alternarDitado()} aria-label={ouvindo ? 'Parar o ditado' : 'Ditar enquanto fotografa'}>🎙</button> : <span className="cam-esp" />}
      </div>
      {ditado && (ouvindo || falado) && <div className="cam-ditado">{ouvindo && <b>● Ouvindo… </b>}{falado.slice(-160)}{parcial && <i> {parcial}…</i>}</div>}
      {flash && <div className="cam-flash" />}
      {erro && <div className="cam-erro">{erro}</div>}
      {aviso && <div className="cam-erro aviso">{aviso}</div>}
      <div className="cam-baixo">
        {lentes.length > 1 && <div className="cam-lentes">
          {lentes.map((l) => <button key={l.id} className={l.id === atual ? 'sel' : ''} onClick={() => trocar(l)}>{l.id === atual && l.rotulo === '1x' ? '1×' : l.rotulo}</button>)}
        </div>}
        <div className="cam-modos">
          {(['foto', '12mp', 'video'] as Modo[]).map((m) => <button key={m} className={modo === m ? 'sel' : ''} disabled={!!gravando && m === modo} onClick={() => { if (gravando) terminarDepois(() => mudarModo(m)); else mudarModo(m); }}>{m === 'foto' ? 'FOTO' : m === '12mp' ? '12 MP' : 'VÍDEO'}</button>)}
          <input ref={nativa} type="file" accept="image/*" capture="environment" hidden onChange={(e) => daNativa(e.target.files)} />
          <label className="cam-gal">GALERIA<input type="file" accept="image/*" multiple hidden onChange={(e) => { daNativa(e.target.files, true); e.target.value = ''; }} /></label>
          {proximo && <button onClick={() => terminarDepois(proximo)}>Próximo item ›</button>}
        </div>
        {modo === '12mp' && <p className="cam-dica">Abre a câmera do iPhone: 12 MP e 0,5 de verdade. Um toque a mais por foto.</p>}
        {gravando > 0 && <p className="cam-rec">{pausado ? '❚❚ PAUSADO' : '● REC'} {String(Math.floor(gravando / 60)).padStart(2, '0')}:{String(gravando % 60).padStart(2, '0')} · até {VIDEO_MAX_S} s
          <button className="cam-mini" onClick={pausarVideo}>{pausado ? 'Continuar' : 'Pausar'}</button>
          <button className="cam-mini" onClick={descartarVideo}>Descartar</button></p>}
        <div className="cam-acoes">
          <span className="cam-ult">{ultima && <img src={ultima} alt="" />}</span>
          <button className={`cam-disparo ${modo === 'video' ? 'video' : ''} ${gravando ? 'rec' : ''}`} disabled={ocupado} onClick={disparar} aria-label={modo === 'video' ? (gravando ? 'Parar vídeo' : 'Gravar vídeo') : 'Tirar foto'} />
          <button className="cam-pronto" disabled={naFila > 0} onClick={() => terminarDepois(aoFechar)}>{naFila > 0 ? 'Salvando…' : `Pronto (${contagem})`}</button>
        </div>
      </div>
    </div>
  );
}
