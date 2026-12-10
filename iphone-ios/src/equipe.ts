// Vistoria em equipe (até 3 vistoriadores). Porte de app/lib/dominio/divisao.dart e dados/equipe_vistoria.dart.
import { banco, snapshot, uuid, type Registro } from './banco';
import { sb } from './servidor';
import { itensDoAmbiente } from './modelos';

export interface Membro { email: string; nome: string }
export interface Divisao { chave: string; responsavel: string | null; situacao: 'livre' | 'em_andamento' | 'concluido'; atualizado_em: string | null }
export interface Prog { itens: number; prontos: number; fotos: number }
export interface Parte { membro: string; atualizado_em: string | null; concluida: boolean; ambientes: Record<string, Prog> }
export interface Estrut { chave: string; nome: string; complemento: string; tipo: string; ordem: number }
export interface Pedido { chave: string; acao: 'pegar' | 'liberar'; em: string }
export interface Equipe {
  vistoria_id: string; agenda_id: string; lider: string; membros: Membro[]; estrutura: Estrut[]; divisao: Record<string, Divisao>; partes: Record<string, Parte>;
  juntada_em: string | null; eu: string; pendentes: Pedido[]; parte_concluida: boolean; avisos: string[];
}
const txt = (v: unknown) => (v == null ? '' : String(v).trim());
export const pastaDoMembro = (email: string) => email.trim().toLowerCase().replace(/[^a-z0-9]/g, '_');
export function iniciaisDe(n: string) {
  let t = n.trim(); if (t.includes('@')) t = t.split('@')[0].replace(/[._\-+]+/g, ' ');
  const p = t.split(/\s+/).filter(Boolean); if (!p.length) return '?';
  return (p.length === 1 ? p[0].slice(0, 2) : p[0][0] + p[p.length - 1][0]).toUpperCase();
}
export const primeiroNome = (m: Membro) => { const n = m.nome && m.nome !== m.email ? m.nome : m.email.split('@')[0].split(/[._]/)[0]; const p = n.trim().split(/\s+/)[0]; return p ? p[0].toUpperCase() + p.slice(1) : n; };
const membroDe = (j: unknown): Membro => (j && typeof j === 'object' ? { email: txt((j as Membro).email).toLowerCase(), nome: txt((j as Membro).nome) } : { email: txt(j).toLowerCase(), nome: txt(j).toLowerCase() });

export function lerEstado(j: Record<string, unknown>, anterior?: Equipe, eu = ''): Equipe {
  const div: Record<string, Divisao> = {}; const partes: Record<string, Parte> = {};
  for (const d of (j.divisao as Record<string, unknown>[] | undefined) ?? []) {
    const s = txt(d.situacao); div[txt(d.chave)] = { chave: txt(d.chave), responsavel: txt(d.responsavel).toLowerCase() || null, situacao: s === 'em_andamento' || s === 'concluido' ? s : 'livre', atualizado_em: txt(d.atualizado_em) || null };
  }
  for (const p of (j.partes as Record<string, unknown>[] | undefined) ?? []) {
    const am: Record<string, Prog> = {};
    for (const [k, v] of Object.entries((p.ambientes as Record<string, Partial<Prog>>) ?? {})) am[k] = { itens: Number(v?.itens ?? 0), prontos: Number(v?.prontos ?? 0), fotos: Number(v?.fotos ?? 0) };
    partes[txt(p.membro).toLowerCase()] = { membro: txt(p.membro).toLowerCase(), atualizado_em: txt(p.atualizado_em) || null, concluida: p.concluida === true, ambientes: am };
  }
  return {
    vistoria_id: txt(j.vistoria_id), agenda_id: txt(j.agenda_id), lider: txt(j.lider).toLowerCase(), membros: ((j.membros as unknown[]) ?? []).map(membroDe),
    estrutura: ((j.estrutura as Record<string, unknown>[]) ?? []).map((a) => ({ chave: txt(a.chave), nome: txt(a.nome), complemento: txt(a.complemento), tipo: txt(a.tipo) || txt(a.nome), ordem: Number(a.ordem ?? 0) })),
    divisao: div, partes, juntada_em: txt(j.juntada_em) || null,
    eu: anterior?.eu ?? eu.toLowerCase(), pendentes: anterior?.pendentes ?? [], parte_concluida: anterior?.parte_concluida ?? false, avisos: anterior?.avisos ?? [],
  };
}
export const ehLider = (e: Equipe, email = e.eu) => email.toLowerCase() === e.lider;
export function donoDe(e: Equipe, chave: string): string | null {
  for (let i = e.pendentes.length - 1; i >= 0; i--) { const p = e.pendentes[i]; if (p.chave !== chave) continue; if (p.acao === 'pegar') return e.eu; if (p.acao === 'liberar') return null; }
  const d = e.divisao[chave]; if (!d || d.situacao === 'livre') return null; return d.responsavel;
}
export type PodePegar = 'livre' | 'jaEMeu' | 'abandonado' | 'comOutro' | 'forcarComoLider';
export function podePegar(e: Equipe, chave: string): PodePegar {
  const dono = donoDe(e, chave); if (!dono) return 'livre'; if (dono === e.eu) return 'jaEMeu';
  const d = e.divisao[chave]; const sinais = [d?.atualizado_em, e.partes[dono]?.atualizado_em].filter(Boolean).map((x) => Date.parse(x as string));
  const ult = sinais.length ? Math.max(...sinais) : null;
  if (d?.situacao === 'em_andamento' && (ult == null || Date.now() - ult > 90 * 60000)) return 'abandonado';
  return ehLider(e) ? 'forcarComoLider' : 'comOutro';
}
export const podeEditar = (e: Equipe | undefined | null, chave: string) => !e || donoDe(e, chave) === e.eu;
export function progressoLocal(r: Registro): Record<string, Prog> {
  const out: Record<string, Prog> = {};
  for (const a of r.ambientes) {
    const its = r.itens.filter((i) => i.ambiente_id === a.id);
    out[a.id] = { itens: its.length, prontos: its.filter((i) => i.descricao.trim() || i.situacao).length, fotos: r.fotos.filter((f) => !f.oculta && its.some((i) => i.id === f.item_id)).length };
  }
  return out;
}
export function progressoDosMembros(e: Equipe, r: Registro) {
  const local = progressoLocal(r);
  const chaves = new Set([...e.estrutura.map((a) => a.chave), ...Object.keys(e.divisao), ...r.ambientes.map((a) => a.id)]);
  return e.membros.map((m) => {
    let amb = 0, prontos = 0, itens = 0;
    for (const c of chaves) {
      if (donoDe(e, c) !== m.email) continue; amb++;
      const p = m.email === e.eu && local[c] ? local[c] : e.partes[m.email]?.ambientes[c] ?? { itens: 0, prontos: 0, fotos: 0 };
      prontos += p.prontos; itens += p.itens;
    }
    return { membro: m, ambientes: amb, prontos, itens, concluiu: e.partes[m.email]?.concluida ?? false };
  });
}

/** A parte deste membro, no formato que rv_equipe_enviar_parte espera. */
export function prepararParte(snap: ReturnType<typeof snapshot>, e: Equipe, concluida: boolean) {
  const me = e.eu; const lider = ehLider(e);
  const nFotos = new Map<string, number>(); snap.fotos.forEach((f) => nFotos.set(f.item_id, (nFotos.get(f.item_id) ?? 0) + 1));
  const conteudo = new Set(snap.itens.filter((i) => i.descricao.trim() || i.situacao.trim() || (nFotos.get(i.id) ?? 0) > 0).map((i) => i.ambiente_id));
  const meus = new Set(snap.ambientes.filter((a) => donoDe(e, a.id) === me).map((a) => a.id));
  const inc = new Set(snap.ambientes.filter((a) => lider || meus.has(a.id) || conteudo.has(a.id)).map((a) => a.id));
  const itens = snap.itens.filter((i) => inc.has(i.ambiente_id)).map((i) => ({ ...i, autor_email: me }));
  const ids = new Set(snap.itens.map((i) => i.id)); const idsParte = new Set(itens.map((i) => i.id));
  return { ...snap, ambientes: snap.ambientes.filter((a) => inc.has(a.id)), itens,
    fotos: snap.fotos.filter((f) => idsParte.has(f.item_id) || !ids.has(f.item_id)).map((f) => ({ ...f, autor_email: me })),
    parte: { membro: me, lider, meus: [...meus].sort(), concluida } };
}

/** Pegar/liberar: fica guardado no aparelho (otimista) e sobe na próxima sincronização. */
export async function pedir(vid: string, chave: string, acao: 'pegar' | 'liberar') {
  await banco.mudar(vid, (r) => { if (!r.equipe) return false; r.equipe.pendentes = [...r.equipe.pendentes.filter((p) => p.chave !== chave), { chave, acao, em: new Date().toISOString() }]; });
  await sincronizarEquipe(vid);
}

/** Sobe pedidos e ambientes, baixa o estado e cria no aparelho os ambientes que os colegas criaram. */
export async function sincronizarEquipe(vid: string): Promise<Equipe | null> {
  const r = await banco.ler(vid); if (!r?.equipe) return null;
  if (!navigator.onLine) return r.equipe;
  const avisos: string[] = [];
  try {
    const feitos: Pedido[] = [];
    for (const p of r.equipe.pendentes) {
      const g = await sb.rpc(p.acao === 'pegar' ? 'rv_equipe_pegar' : 'rv_equipe_liberar', { p_vistoria: vid, p_chave: p.chave });
      if (g.error) { if (/fetch|network|timeout/i.test(g.error.message)) break; }
      const d = (g.data ?? {}) as { ok?: boolean; responsavel?: string };
      if (!g.error && d.ok === false) {
        const nome = r.ambientes.find((a) => a.id === p.chave)?.nome ?? 'O ambiente';
        const quem = primeiroNome(r.equipe.membros.find((m) => m.email === txt(d.responsavel).toLowerCase()) ?? { email: txt(d.responsavel), nome: txt(d.responsavel) });
        avisos.push(p.acao === 'pegar' ? `${nome} ficou com ${quem}. O que você fez lá foi guardado e o painel vê as duas versões.` : `Não deu para liberar ${nome} (está com ${quem}).`);
      }
      feitos.push(p);
    }
    if (r.ambientes.length) {
      await sb.rpc('rv_equipe_publicar_estrutura', { p_vistoria: vid, p_ambientes: r.ambientes.map((a) => ({ chave: a.id, nome: a.nome, complemento: a.complemento ?? '', tipo: a.nome, ordem: a.ordem })) });
    }
    const est = await sb.rpc('rv_equipe_estado', { p_vistoria: vid });
    if (est.error || !est.data) return r.equipe;
    const base = await banco.ler(vid); if (!base?.equipe) return null;
    const prev = lerEstado(est.data as Record<string, unknown>, base.equipe);
    // modelos dos ambientes que os colegas criaram (busca antes: dentro da gravação não pode esperar nada)
    const tem0 = new Set(base.ambientes.map((a) => a.id)); const modelos = new Map<string, { nome: string; cantos?: boolean }[]>();
    for (const a of prev.estrutura.filter((x) => !tem0.has(x.chave))) modelos.set(a.chave, (await itensDoAmbiente(a.tipo || a.nome).catch(() => ({ itens: [] as { nome: string; cantos?: boolean }[] }))).itens);
    let novo: Equipe = prev;
    await banco.mudar(vid, (r) => {
      if (!r.equipe) return false;
      r.equipe.pendentes = r.equipe.pendentes.filter((p) => !feitos.some((f) => f.chave === p.chave && f.em === p.em));
      novo = lerEstado(est.data as Record<string, unknown>, r.equipe);
      novo.avisos = avisos.length ? avisos : r.equipe.avisos;
      const tem = new Set(r.ambientes.map((a) => a.id));
      for (const a of novo.estrutura.filter((x) => !tem.has(x.chave))) {
        r.ambientes.push({ id: a.chave, vistoria_id: vid, nome: a.nome, ordem: a.ordem, observacao: '', complemento: a.complemento, faxina: null, faxina_texto: '' });
        (modelos.get(a.chave) ?? []).forEach((m, k) => r.itens.push({ id: uuid(), ambiente_id: a.chave, nome: m.nome, ordem: k, descricao: '', estado: '', material: '', cor: '', pintura: '', situacao: '', reparo: '', classificacao: '',
          quantidade: 1, cantos: m.cantos ? 1 : 0, subitem: 0, pai_id: null, ficha: '{}', copiloto: '{}', entrada_texto: '', entrada_item_id: null }));
      }
      r.equipe = novo;
    });
    return novo;
  } catch { return r.equipe ?? null; }
}
export async function juntarAgora(vid: string) { const g = await sb.rpc('rv_juntar_vistoria', { p_vistoria: vid }); if (g.error) throw g.error; return g.data; }
