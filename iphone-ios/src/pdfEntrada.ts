// PDF da vistoria inicial guardado no celular (Tiago, 24/12/2026): o app baixa sozinho com internet, para abrir no imóvel
// mesmo sem sinal. Vale para o PDF de terceiros e para o que o servidor ainda não leu; no padrão da Renova a saída já abre
// montada, e o PDF baixa ao ser aberto pela primeira vez.
import { useEffect, useState } from 'react';
import { banco } from './banco';
import { entradaPdf, linhasDoEnvio, todaNoSistema, type AgendaItem, type EntradaDaAgenda } from './servidor';

interface Info { em: number; bytes: number }
const chaveInfo = 'pdfs-entrada';
const k = (agendaId: string) => `pdf:${agendaId}`;
const lerInfo = async () => (await banco.chave<Record<string, Info>>(chaveInfo)) ?? {};
const VALE = 6 * 3600e3;   // depois disso, com internet, confere de novo: o escritório pode ter trocado o PDF

export async function pdfGuardado(agendaId: string): Promise<Blob | null> {
  try { const b = await banco.arquivo(k(agendaId)); return b && b.size > 100 ? b : null; } catch { return null; }
}
const ehPdf = (b: ArrayBuffer) => { const c = new Uint8Array(b.slice(0, 1024)); let s = ''; for (const x of c) s += String.fromCharCode(x); return s.includes('%PDF'); };

/** Baixa do servidor e guarda. Só troca o que está guardado depois de o novo chegar inteiro. */
export async function baixarPdf(agendaId: string): Promise<Blob | null> {
  const p = await entradaPdf(agendaId); if (!p?.url) return null;
  const r = await fetch(p.url); if (!r.ok) return null;
  const buf = await r.arrayBuffer(); if (!ehPdf(buf)) return null;
  const blob = new Blob([buf], { type: 'application/pdf' });
  try { await banco.guardarBytes(k(agendaId), buf, 'application/pdf'); const i = await lerInfo(); i[agendaId] = { em: Date.now(), bytes: buf.byteLength }; await banco.guardarChave(chaveInfo, i); window.dispatchEvent(new Event('campo-pdf')); } catch { /* sem espaço: abre agora e baixa de novo depois */ }
  return blob;
}
/** O PDF para abrir: o guardado, se é recente ou se não há internet; senão, o do servidor (e o guardado como reserva). */
export async function pegarPdf(agendaId: string): Promise<Blob | null> {
  const g = await pdfGuardado(agendaId); const i = (await lerInfo())[agendaId];
  if (g && (!navigator.onLine || (i && Date.now() - i.em < VALE))) return g;
  try { return (await baixarPdf(agendaId)) ?? g; } catch { return g; }
}
/** Agendas cuja vistoria já está concluída e inteira no servidor (todas as fotos confirmadas e os textos). */
const jaEnviadas = async () => new Set((await linhasDoEnvio()).filter((l) => l.textos && l.ok >= l.total && todaNoSistema(l.r) && l.r.vistoria.agenda_id).map((l) => String(l.r.vistoria.agenda_id)));
/** Regra do Tiago (24/12/2026): a vistoria de saída subiu, o PDF da entrada sai do celular sozinho. Só a cópia do celular: o
 *  original continua no sistema. Com pedido de ajuste do escritório, baixa de novo ao abrir. Devolve as agendas limpas. */
export async function apagarPdfsEnviados(): Promise<string[]> {
  const info = await lerInfo(); const ids = Object.keys(info); if (!ids.length) return [];
  const prontas = await jaEnviadas(); const fora = ids.filter((id) => prontas.has(id)); if (!fora.length) return [];
  for (const id of fora) { await banco.apagarArquivo(k(id)); delete info[id]; }
  await banco.guardarChave(chaveInfo, info); window.dispatchEvent(new Event('campo-pdf'));
  return fora;
}
let rodando = false;
/** Com internet: deixa no celular os PDFs de hoje e de amanhã, um por vez, e apaga os que já não servem. */
export async function prepararPdfs(itens: AgendaItem[], emUso: Set<string>): Promise<void> {
  if (rodando || !navigator.onLine) return; rodando = true;
  try {
    const dia = (d: number) => { const x = new Date(Date.now() + d * 864e5); return `${x.getFullYear()}-${String(x.getMonth() + 1).padStart(2, '0')}-${String(x.getDate()).padStart(2, '0')}`; };
    await apagarPdfsEnviados(); const prontas = await jaEnviadas();
    const alvo = itens.filter((a) => a.minha && !prontas.has(a.id) && a.entrada?.pdf && !a.entrada.montar && (emUso.has(a.id) || a.dia === dia(0) || a.dia === dia(1)));
    const info = await lerInfo(); const vivos = new Set([...itens.map((a) => a.id), ...emUso]);
    for (const id of Object.keys(info)) if (!vivos.has(id)) { await banco.apagarArquivo(k(id)); delete info[id]; }
    await banco.guardarChave(chaveInfo, info);
    for (const a of alvo) if (!info[a.id] || Date.now() - info[a.id].em > VALE) await baixarPdf(a.id).catch(() => null);
    if (alvo.length) await import('./leitorPdf').catch(() => null);   // o leitor também fica guardado para abrir sem internet
  } catch { /* tenta de novo na próxima leitura da agenda */ } finally { rodando = false; }
}
/** Há PDF da vistoria inicial para esta agenda? Olha a agenda salva e o que já está no celular. */
export function usePdfDaEntrada(agendaId: string | null | undefined): { tem: boolean; selo: EntradaDaAgenda['selo']; noCelular: boolean } {
  const [x, setX] = useState<{ tem: boolean; selo: EntradaDaAgenda['selo']; noCelular: boolean }>({ tem: false, selo: null, noCelular: false });
  useEffect(() => {
    if (!agendaId) return;
    const ler = async () => { const c = await banco.chave<{ itens: AgendaItem[] }>('agenda').catch(() => null); const e = c?.itens.find((a) => a.id === agendaId)?.entrada; const g = !!(await lerInfo().catch(() => ({} as Record<string, Info>)))[agendaId]; setX({ tem: !!e?.pdf || g, selo: e?.selo ?? null, noCelular: g }); };
    void ler(); window.addEventListener('campo-pdf', ler); return () => window.removeEventListener('campo-pdf', ler);
  }, [agendaId]);
  return x;
}
/** Salvar fora do app: no iPhone abre a folha de compartilhar ("Salvar em Arquivos"); no computador, baixa. */
export async function salvarPdf(b: Blob, nome: string): Promise<void> {
  const f = new File([b], `${nome.replace(/[^\p{L}\p{N} ._-]+/gu, ' ').replace(/\s+/g, ' ').trim().slice(0, 90) || 'Vistoria de entrada'}.pdf`, { type: 'application/pdf' });
  if (navigator.canShare?.({ files: [f] })) { try { await navigator.share({ files: [f] }); return; } catch (e) { if ((e as Error).name === 'AbortError') return; } }
  const u = URL.createObjectURL(f); const a = document.createElement('a'); a.href = u; a.download = f.name; a.click(); setTimeout(() => URL.revokeObjectURL(u), 60000);
}
