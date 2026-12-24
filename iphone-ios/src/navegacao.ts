// Voltar vai para a ÚLTIMA tela, no ponto em que ela estava (Tiago, 24/12/2026), e não para a inicial.
import { useCallback, useEffect, useRef, useState } from 'react';
import type { Tela } from './comum';

interface Passo { tela: Tela; y: number }
/** Item para item (setas, arrastar) é a mesma tela; cada aba da vistoria conta como uma. */
export const chaveDaTela = (t: Tela) => (t.t === 'inicio' ? 'inicio' : t.t === 'vistoria' ? `vistoria:${t.id}:${t.aba ?? 'ambientes'}` : `${t.t}:${t.id}`);

/** Caminho depois de ir de [atual] para [nova]. Tela que já estava no caminho não se repete: o caminho volta até ela. */
export function caminho(antes: Passo[], atual: Passo, nova: Tela): Passo[] {
  if (nova.t === 'inicio') return [];
  const k = chaveDaTela(nova); if (k === chaveDaTela(atual.tela)) return antes;
  const i = antes.findIndex((p) => chaveDaTela(p.tela) === k);
  return i >= 0 ? antes.slice(0, i) : [...antes, atual];
}

export function useNavegacao() {
  const [tela, setTela] = useState<Tela>({ t: 'inicio' });
  const atual = useRef<Tela>(tela); const passos = useRef<Passo[]>([]); const altura = useRef(0);
  const mostrar = useCallback((t: Tela, y: number) => { atual.current = t; altura.current = y; setTela(t); }, []);
  const ir = useCallback((t: Tela) => { passos.current = caminho(passos.current, { tela: atual.current, y: window.scrollY }, t); mostrar(t, 0); }, [mostrar]);
  const voltar = useCallback(() => { const p = passos.current.at(-1); passos.current = passos.current.slice(0, -1); mostrar(p?.tela ?? { t: 'inicio' }, p?.y ?? 0); }, [mostrar]);
  /** A aba do Início (Vistorias ou Envio) também volta como estava. */
  const lembrarInicio = useCallback((aba: 'vistorias' | 'envio') => { if (atual.current.t === 'inicio') atual.current = { t: 'inicio', aba }; }, []);
  // a tela lê os dados do aparelho antes de ter altura: insiste até chegar ao ponto, e para se o dedo tocar a tela
  useEffect(() => {
    const y = altura.current; window.scrollTo(0, y); if (!y) return;
    let vivo = true; const fim = performance.now() + 2000; const parar = () => { vivo = false; };
    const passo = () => { if (!vivo) return; if (Math.abs(window.scrollY - y) > 1) window.scrollTo(0, y); if (performance.now() < fim) requestAnimationFrame(passo); };
    requestAnimationFrame(passo); window.addEventListener('touchstart', parar, { passive: true }); window.addEventListener('wheel', parar, { passive: true });
    return () => { parar(); window.removeEventListener('touchstart', parar); window.removeEventListener('wheel', parar); };
  }, [tela]);
  return { tela, ir, voltar, lembrarInicio };
}
