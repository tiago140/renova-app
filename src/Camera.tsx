// Câmera do app de campo. Fica aberta para tirar várias fotos seguidas do mesmo item.
// Lentes: o iPhone (iOS 17+) mostra as câmeras traseiras separadas — "Ultra-angular" é a 0,5.
// Foto: o maior quadro que o iPhone entrega pela câmera do navegador (normalmente 4032×3024 ou 3840×2160).
// "Câmera do iPhone" abre a câmera nativa (12 MP cheios, com a 0,5), um clique a mais por foto.
import { useEffect, useRef, useState } from 'react';

export interface Capturada { blob: Blob; mini: Blob; lente: string; largura: number; altura: number }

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

export function Camera({ titulo, aoTirar, aoFechar, contagem, proximo }: { titulo: string; aoTirar: (c: Capturada) => Promise<void>; aoFechar: () => void; contagem: number; proximo?: () => void }) {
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

  async function abrir(id: string) {
    stream.current?.getTracks().forEach((t) => t.stop());
    setErro('');
    try {
      const s = await navigator.mediaDevices.getUserMedia({
        audio: false,
        video: { ...(id ? { deviceId: { exact: id } } : { facingMode: { ideal: 'environment' } }), width: { ideal: 4032 }, height: { ideal: 3024 } },
      });
      stream.current = s;
      if (video.current) { video.current.srcObject = s; await video.current.play().catch(() => {}); }
      const st = s.getVideoTracks()[0]?.getSettings();
      setRes(st?.width ? `${st.width}×${st.height}` : '');
      const ls = await lentesTraseiras();
      setLentes(ls);
      if (!id) {
        const pref = ls.find((l) => l.rotulo === (localStorage.getItem('campo-lente-rotulo') ?? '0,5')) ?? ls.find((l) => l.rotulo === '1x');
        if (pref && pref.id !== st?.deviceId) { setLente(pref.id); return abrir(pref.id); }
      }
    } catch (e) {
      if (id) { localStorage.removeItem('campo-lente'); return abrir(''); }
      setErro(`Não consegui abrir a câmera (${(e as Error).name}). Libere a câmera em Ajustes › Safari › Câmera, ou use a "Câmera do iPhone".`);
    }
  }
  useEffect(() => { abrir(lente); return () => stream.current?.getTracks().forEach((t) => t.stop()); }, []); // eslint-disable-line react-hooks/exhaustive-deps

  async function trocar(l: Lente) { setLente(l.id); localStorage.setItem('campo-lente', l.id); localStorage.setItem('campo-lente-rotulo', l.rotulo); await abrir(l.id); }

  async function tirar() {
    const v = video.current; const t = stream.current?.getVideoTracks()[0];
    if (!v || !t || ocupado) return;
    setOcupado(true); setFlash(true); setTimeout(() => setFlash(false), 120);
    try {
      let blob: Blob | null = null;
      const IC = (window as unknown as { ImageCapture?: new (t: MediaStreamTrack) => { takePhoto: () => Promise<Blob> } }).ImageCapture;
      if (IC) { try { blob = await new IC(t).takePhoto(); } catch { blob = null; } }
      if (!blob) {
        const c = document.createElement('canvas');
        c.width = v.videoWidth; c.height = v.videoHeight;
        c.getContext('2d')!.drawImage(v, 0, 0);
        blob = await new Promise<Blob>((ok) => c.toBlob((b) => ok(b!), 'image/jpeg', 0.92));
      }
      const rot = lentes.find((x) => x.id === t.getSettings().deviceId)?.rotulo ?? '1x';
      const mini = await miniatura(blob);
      await aoTirar({ blob, mini, lente: rot, largura: v.videoWidth, altura: v.videoHeight });
      setUltima((u) => { if (u) URL.revokeObjectURL(u); return URL.createObjectURL(mini); });
      navigator.vibrate?.(30);
    } catch (e) { setErro(`Não gravei a foto: ${(e as Error).message}`); } finally { setOcupado(false); }
  }

  async function daNativa(fs: FileList | null) {
    if (!fs?.length) return;
    setOcupado(true);
    try {
      for (const f of Array.from(fs)) {
        const img = await createImageBitmap(f);
        await aoTirar({ blob: f, mini: await miniatura(f), lente: 'iPhone', largura: img.width, altura: img.height });
      }
    } finally { setOcupado(false); if (nativa.current) nativa.current.value = ''; }
  }

  const atual = stream.current?.getVideoTracks()[0]?.getSettings().deviceId ?? lente;
  return (
    <div className="cam">
      <video ref={video} playsInline muted autoPlay className="cam-video" />
      <div className="cam-grade" />
      <div className="cam-topo">
        <button className="cam-circ" onClick={aoFechar} aria-label="Fechar">✕</button>
        <div className="cam-tit"><b>{titulo}</b><span>Fotos: {contagem}{res ? ` · ${res}` : ''}</span></div>
        <span className="cam-esp" />
      </div>
      {flash && <div className="cam-flash" />}
      {erro && <div className="cam-erro">{erro}</div>}
      <div className="cam-baixo">
        {lentes.length > 1 && <div className="cam-lentes">
          {lentes.map((l) => <button key={l.id} className={l.id === atual ? 'sel' : ''} onClick={() => trocar(l)}>{l.id === atual && l.rotulo === '1x' ? '1×' : l.rotulo}</button>)}
        </div>}
        <div className="cam-modos"><b>FOTO</b><label>CÂMERA DO IPHONE<input ref={nativa} type="file" accept="image/*" capture="environment" hidden onChange={(e) => daNativa(e.target.files)} /></label>{proximo && <button onClick={proximo}>Próximo item ›</button>}</div>
        <div className="cam-acoes">
          <span className="cam-ult">{ultima && <img src={ultima} alt="" />}</span>
          <button className="cam-disparo" disabled={ocupado} onClick={tirar} aria-label="Tirar foto" />
          <button className="cam-pronto" onClick={aoFechar}>Pronto ({contagem})</button>
        </div>
      </div>
    </div>
  );
}
