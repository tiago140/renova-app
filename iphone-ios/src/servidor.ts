// Conversa com o servidor (o mesmo Supabase do app Android e do painel).
import { createClient, type Session } from '@supabase/supabase-js';
import { banco, caminhoNoServidor, copia, hashBytes, hashTexto, pasta, snapshot, type Foto, type Registro } from './banco';
import { ehLider, lerEstado, prepararParte, sincronizarEquipe } from './equipe';
import { saidaLivre } from './estruturaEntrada';
import { textoDePreenchimento } from './qualidade';
import { ligarMedidor, anotar, VERSAO_APP, descricaoAparelho, resumoLocal } from './medidor';
import { esperaDoRefresh, mensagemSemToken, motivoDoErroDeRefresh, motivoParaRegistro, precisaEntrarDeNovo, recusaDefinitiva, semTokenEhTemporario, TENTATIVAS_DO_REFRESH, vaiTentarDeNovo, type MotivoSemToken } from './dominio/sessaoMotivo';

export const URL = (import.meta.env.VITE_SUPABASE_URL as string) || 'https://xzpgufkdhtsyfiljvosi.supabase.co';
const ANON = import.meta.env.VITE_SUPABASE_ANON_KEY as string;
// O pacote de login apaga a sessão salva em resposta que não entende na renovação (sinal fraco, página do roteador,
// 429). Só a recusa definitiva derruba o login; o resto vira falha de rede e tenta depois. Igual ao Android.
const fetchSessao: typeof fetch = async (entrada, opcoes) => {
  const r = await fetch(entrada, opcoes);
  const url = entrada instanceof Request ? entrada.url : String(entrada);
  if (!url.includes('/auth/v1/token') || !url.includes('grant_type=refresh_token') || r.status >= 500) return r;
  const corpo = await r.clone().text();
  if (r.ok && corpo.trimStart().startsWith('{')) return r;
  if (!recusaDefinitiva(r.status, corpo)) throw new TypeError('Failed to fetch');
  return r;
};
export const sb = createClient(URL, ANON, { auth: { persistSession: true, autoRefreshToken: true, storageKey: 'renova-campo-sessao' }, global: { fetch: fetchSessao } });

// Medidor de desempenho: manda as medidas ao servidor (só com alguém logado).
ligarMedidor(async (lote, aparelho, versao) => {
  if (!(await sb.auth.getSession()).data.session) return false;
  const r = await sb.rpc('rv_app_desempenho_registrar', { p_aparelho: aparelho, p_versao: versao, p_medidas: lote });
  return !r.error;
}, async () => {
  const l = await banco.listar();
  return { vistorias: l.length, fotos_no_aparelho: l.reduce((n, r) => n + r.fotos.length, 0), fotos_para_enviar: l.reduce((n, r) => n + r.fotos.filter((f) => !f.enviada_em).length, 0) };
});

export async function entrar(usuario: string, senha: string) {
  let email = usuario.trim().toLowerCase();
  if (!email.includes('@')) {
    const r = await sb.rpc('app_email_do_usuario', { p_usuario: email });
    if (typeof r.data === 'string' && r.data) email = r.data;
  }
  const r = await sb.auth.signInWithPassword({ email, password: senha.trim() });
  if (r.error) throw new Error(/invalid/i.test(r.error.message) ? 'Usuário ou senha incorretos. Confira com o escritório.' : r.error.message);
  return r.data.user?.email ?? email;
}
export { lerEstado };
export async function emailAtual() { return (await sb.auth.getSession()).data.session?.user.email ?? null; }
export const sair = () => sb.auth.signOut({ scope: 'local' });
/** Termo de privacidade em vigor que esta conta ainda não aceitou (null = nada, ou sem internet: nunca segura o trabalho). */
export interface TermoPendente { versao: string; titulo: string; texto: string }
export async function termoPendente(): Promise<TermoPendente | null> {
  try { const r = await sb.rpc('rv_privacidade_pendente'); return r.data?.versao ? (r.data as TermoPendente) : null; } catch { return null; }
}
export async function aceitarTermo(versao: string) { const r = await sb.rpc('rv_privacidade_aceitar', { p_versao: versao }); if (r.error) throw r.error; }

export interface AgendaItem {
  id: string; dia: string; inicio: string; tipo: string; imobiliaria: string; endereco: string; bairro: string; cidade: string; obs: string;
  m2: number | null; tipo_imovel: string; mobiliado: boolean; vistoriador: string; lat: number | null; lng: number | null; codigo: string;
  origem: { id: string; tipo: string; data?: string; endereco?: string } | null; aceite: string; garantia: string; minha: boolean;
  equipe: { vistoria_id: string; lider: string; membros: unknown[] } | null;
  /** Já concluída no sistema, mesmo sem registro neste celular. */
  feita?: boolean;
  /** Vistoria inicial (só saída e revistoria; opcional): quem fez e o que há para abrir. Sem o campo, o cartão fica como antes. */
  entrada?: EntradaDaAgenda | null;
}
export interface EntradaDaAgenda { selo: 'renova' | 'terceiros' | null; fonte: string; montar: boolean; pdf: boolean; fotos: boolean }
export function lerEntrada(x: unknown): EntradaDaAgenda | null {
  if (!x || typeof x !== 'object') return null;
  const e = x as Record<string, unknown>;
  return { selo: e.selo === 'renova' || e.selo === 'terceiros' ? e.selo : null, fonte: String(e.fonte ?? ''), montar: e.montar === true, pdf: e.pdf === true, fotos: e.fotos === true };
}
export interface LaudoLido { ambientes?: { nome?: string; numero?: string; itens?: { nome?: string; numero?: string; texto?: string; subitem?: boolean; pai?: string }[] }[] }
/** Vistoria inicial em PDF: a leitura pronta (só no padrão da Renova) e o link do PDF, que vale 24 h. null = não tem ou sem internet. */
export async function entradaPdf(agendaId: string): Promise<{ laudo: LaudoLido | null; url: string | null; selo: EntradaDaAgenda['selo'] } | null> {
  if (!navigator.onLine) return null;
  try {
    const s = await sessaoOuErro();
    const resp = await fetch(`${URL}/functions/v1/agenda-app`, { method: 'POST', headers: { Authorization: `Bearer ${s.access_token}`, apikey: ANON, 'Content-Type': 'application/json' }, body: JSON.stringify({ modo: 'entrada_pdf', agenda_id: agendaId }) });
    if (!resp.ok) return null;
    const j = await resp.json(); if (j?.tem !== true) return null;
    return { laudo: j.laudo && typeof j.laudo === 'object' ? j.laudo : null, url: typeof j.url === 'string' && j.url ? j.url : null, selo: j.selo === 'renova' || j.selo === 'terceiros' ? j.selo : null };
  } catch { return null; }
}

const anotadoEm: Partial<Record<MotivoSemToken, number>> = {};

/** Erro de "não consegui o acesso agora", já com a mensagem certa e o motivo. */
export class SemAcesso extends Error {
  constructor(readonly motivo: MotivoSemToken) {
    super(mensagemSemToken(motivo));
    this.name = 'SemAcesso';
  }
  /** Rede: vale tentar de novo (a resposta pode ficar guardada no aparelho). */
  get temporario() { return semTokenEhTemporario(this.motivo); }
  /** Só a recusa do servidor manda o vistoriador entrar de novo. */
  get precisaLogin() { return precisaEntrarDeNovo(this.motivo); }
}

/**
 * Sessão com token válido. Renova se estiver vencido e, se faltar rede, tenta de
 * novo (3 vezes, com espera crescente) antes de desistir; se o servidor recusar o
 * refresh token, não repete (é inútil e só atrasa).
 *
 * Nunca apaga nada do aparelho nem desloga: a sessão salva continua, e quem sai da
 * conta é o vistoriador, pelo menu.
 */
export async function sessaoValida(): Promise<{ sessao: Session | null; motivo: MotivoSemToken | null }> {
  let motivo: MotivoSemToken = 'rede';
  for (let tentativa = 0; tentativa < TENTATIVAS_DO_REFRESH; tentativa++) {
    if (tentativa > 0) await new Promise((ok) => setTimeout(ok, esperaDoRefresh(tentativa)));
    const r = await sb.auth.getSession();
    if (r.data.session) return { sessao: r.data.session, motivo: null };
    // Sem sessão e sem erro = ninguém entrou neste aparelho (ou saiu da conta).
    if (!r.error) { motivo = 'sem_sessao'; break; }
    motivo = motivoDoErroDeRefresh(r.error);
    if (!vaiTentarDeNovo(motivo)) break;
  }
  // Vai para o medidor (rv_app_desempenho) só com o motivo: nada de token, senha ou dado de cliente.
  // No máximo uma anotação por motivo a cada 10 minutos (sem login a Agenda chama isto seguidas vezes).
  const agora = Date.now();
  if (agora - (anotadoEm[motivo] ?? 0) >= 10 * 60 * 1000) {
    anotadoEm[motivo] = agora;
    anotar('sem_token', null, { motivo: motivoParaRegistro(motivo) });
  }
  return { sessao: null, motivo };
}

/** A sessão, ou o erro com a mensagem certa (rede ≠ sessão expirada ≠ sem login). */
export async function sessaoOuErro(): Promise<Session> {
  const r = await sessaoValida();
  if (!r.sessao) throw new SemAcesso(r.motivo ?? 'sem_sessao');
  return r.sessao;
}

/** Agenda do vistoriador (Edge Function agenda-app). Sem internet: a última cópia salva no aparelho. */
export async function buscarAgenda(): Promise<{ itens: AgendaItem[]; doCache: boolean; em: string | null }> {
  const cache = async (motivo?: string) => {
    const c = await banco.chave<{ itens: AgendaItem[]; em: string }>('agenda');
    if (!c) throw new Error(motivo ?? 'Sem internet e sem agenda salva.');
    return { itens: c.itens, doCache: true, em: c.em };
  };
  const r0 = await sessaoValida();
  const s = r0.sessao;
  if (!s) {
    const motivo = r0.motivo ?? 'sem_sessao';
    // Rede: a agenda salva continua valendo. Só a recusa do servidor (ou nenhuma
    // sessão) leva à tela de entrar de novo.
    if (precisaEntrarDeNovo(motivo) || motivo === 'sem_sessao') throw new SemAcesso(motivo);
    return cache(mensagemSemToken(motivo));
  }
  if (!navigator.onLine) return cache();
  try {
    const r = await fetch(`${URL}/functions/v1/agenda-app`, { headers: { Authorization: `Bearer ${s.access_token}`, apikey: ANON } });
    if (!r.ok) return cache(`Servidor da agenda respondeu ${r.status}.`);
    const j = await r.json();
    const lista = (Array.isArray(j) ? j : j.itens ?? j.agenda ?? []) as Record<string, unknown>[];
    const itens: AgendaItem[] = lista.map((x) => ({
      id: String(x.id ?? ''), dia: String(x.dia ?? '').slice(0, 10), inicio: String(x.inicio ?? ''), tipo: String(x.tipo ?? 'ENTRADA').toUpperCase(),
      imobiliaria: String(x.imobiliaria ?? x.empresa ?? ''), endereco: String(x.endereco ?? x.imovel ?? ''), bairro: String(x.bairro ?? ''),
      cidade: String(x.cidade ?? ''), obs: String(x.obs ?? ''), m2: x.m2 == null || x.m2 === '' ? null : Number(x.m2), tipo_imovel: String(x.tipo_imovel ?? ''),
      mobiliado: x.mobiliado === true || x.mobiliado === 'true', vistoriador: String(x.vistoriador ?? x.vist_nome ?? ''),
      lat: x.lat ?? x.geo_lat ? Number(x.lat ?? x.geo_lat) : null, lng: x.lng ?? x.geo_lng ? Number(x.lng ?? x.geo_lng) : null,
      codigo: String(x.codigo ?? x.codigo_rv ?? ''), origem: (x.origem as AgendaItem['origem']) ?? null,
      aceite: String(x.aceite ?? '').toLowerCase() === 'pendente' ? 'pendente' : 'aceita', garantia: String(x.garantia ?? '').toLowerCase(), minha: x.minha !== false,
      equipe: x.equipe && typeof x.equipe === 'object' && (x.equipe as { vistoria_id?: string }).vistoria_id ? (x.equipe as AgendaItem['equipe']) : null,
      entrada: lerEntrada(x.entrada),
      feita: x.feita === true,
    })).filter((x) => x.id && x.dia);
    const em = new Date().toISOString();
    await banco.guardarChave('agenda', { itens, em });
    return { itens, doCache: false, em };
  } catch { return cache(); }
}

// Garante o acesso antes de falar com o painel: assim a falta de rede na renovação
// do token aparece como "Sem internet para renovar o acesso", e não como perda de acesso.
export async function aceitar(agendaId: string) { await sessaoOuErro(); const r = await sb.rpc('rv_app_aceitar', { agenda_id: agendaId }); if (r.error) throw r.error; }

export async function checkin(agendaId: string, tipo: 'inicio' | 'fim') {
  const pos = await posicao();
  try {
    await sb.rpc('rv_app_checkin_v2', { p_agenda_id: agendaId, p_tipo: tipo, p_lat: pos?.lat ?? null, p_lng: pos?.lng ?? null, p_acc: pos?.acc ?? null, p_bateria: null, p_em: new Date().toISOString() });
  } catch { /* sem internet: segue */ }
  return pos;
}
export function posicao(): Promise<{ lat: number; lng: number; acc: number } | null> {
  return new Promise((ok) => {
    if (!navigator.geolocation) return ok(null);
    navigator.geolocation.getCurrentPosition((p) => ok({ lat: p.coords.latitude, lng: p.coords.longitude, acc: p.coords.accuracy }), () => ok(null), { enableHighAccuracy: true, timeout: 8000, maximumAge: 60000 });
  });
}

/** Saída/revistoria: baixa a vistoria de origem (entrada) para comparar item a item. */
export async function baixarOrigem(id: string): Promise<Record<string, unknown> | null> {
  const r = await sb.rpc('app_baixar_vistoria', { p_id: id });
  if (r.error) throw r.error;
  return (r.data as Record<string, unknown>) ?? null;
}

/** Entrada enviada como arquivo (ZIP + JSON + PDF): o índice ambiente → item → texto e fotos (links de 24 h). null = não tem. */
export async function baixarIndiceEntrada(agendaId: string): Promise<import('./estruturaEntrada').IndiceEntrada | null> {
  const s = (await sb.auth.getSession()).data.session;
  if (!s || !agendaId || !navigator.onLine) return null;
  try {
    const r = await fetch(`${URL}/functions/v1/agenda-app`, { method: 'POST', headers: { Authorization: `Bearer ${s.access_token}`, apikey: ANON, 'Content-Type': 'application/json' }, body: JSON.stringify({ modo: 'entrada_fotos', agenda_id: agendaId }) });
    if (!r.ok) return null;
    const j = await r.json();
    return j?.tem === true && Array.isArray(j.ambientes) ? (j as import('./estruturaEntrada').IndiceEntrada) : null;
  } catch { return null; }
}

// ===================== Envio =====================
export interface EstadoEnvio { pendentes: number; enviando: boolean; erro: string | null; ultima: string | null; total: number; bytesSeg: number }
let estado: EstadoEnvio = { pendentes: 0, enviando: false, erro: null, ultima: null, total: 0, bytesSeg: 0 };
const ouvintes = new Set<(e: EstadoEnvio) => void>();
export const ouvirEnvio = (f: (e: EstadoEnvio) => void) => { ouvintes.add(f); f(estado); return () => { ouvintes.delete(f); }; };
const avisar = (p: Partial<EstadoEnvio>) => { estado = { ...estado, ...p }; ouvintes.forEach((f) => f(estado)); };

/** Fotos e dados de vistoria ainda por enviar (separados, para o resumo de gerência). */
async function contagens() {
  let fotos = 0; let dados = 0;
  for (const r of await banco.listar()) { fotos += r.fotos.filter((f) => !f.enviada_em).length; if (await precisaDados(r)) dados++; }
  return { fotos, dados };
}
/** Quanto de uma vistoria (ou do aparelho todo) já está no servidor, para a faixa de envio. */
export async function resumoDoEnvio(id?: string) {
  const logado = !!(await sb.auth.getSession()).data.session;
  const l = id ? [await banco.ler(id)].filter((r): r is Registro => !!r) : await banco.listar();
  let total = 0; let ok = 0; let textos = true;
  for (const r of l) { total += r.fotos.length; ok += r.fotos.filter((f) => f.enviada_em).length; if (textos && (await precisaDados(r))) textos = false; }
  return { logado, total, ok, textos, tem: l.length > 0 };
}
/** O mesmo, vistoria por vistoria, para a tela de Envio. `faltamBytes` serve para estimar o tempo. */
export interface LinhaEnvio { r: Registro; total: number; ok: number; textos: boolean; faltamBytes: number }
export async function linhasDoEnvio(): Promise<LinhaEnvio[]> {
  const l: LinhaEnvio[] = [];
  for (const r of await banco.listar()) {
    const falta = r.fotos.filter((f) => !f.enviada_em);
    l.push({ r, total: r.fotos.length, ok: r.fotos.length - falta.length, textos: !(await precisaDados(r)), faltamBytes: falta.reduce((s, f) => s + (f.bytes || 0), 0) });
  }
  return l;
}
/** Concluída e 100% no servidor (fotos e textos): some da tela do vistoriador na hora (Tiago, 22/12/2026). */
export const todaNoSistema = (r: Registro) => r.vistoria.status !== 'emAndamento' && !!r.enviado_hash && r.fotos.every((f) => !!f.enviada_em)
  && !Object.keys(r.refazer?.liberados ?? {}).length;
/** Fotos que o servidor tem e conferiu, perguntando agora. */
async function fotosConfirmadas(vid: string): Promise<Set<string>> {
  const ids = new Set<string>();
  for (let de = 0; ; de += 1000) {
    const { data, error } = await sb.from('app_fotos').select('id').eq('vistoria_id', vid).eq('confirmada', true).order('id').range(de, de + 999);
    if (error) throw error;
    for (const f of data ?? []) ids.add(String(f.id));
    if ((data ?? []).length < 1000) return ids;
  }
}
export const TEMPO_BACKUP = 24 * 3600e3;
/** Última confirmação do servidor (fotos e textos), em ms; 0 = não dá para saber. */
export const confirmadaEm = (r: Registro) => Math.max(0, ...[r.enviado_em, ...r.fotos.map((f) => f.enviada_em)].map((x) => (x ? Date.parse(x) || 0 : 0)));
/** Fim do backup invisível de 24 h: apaga as fotos conferindo cada uma no servidor; se faltar alguma lá, reenvia em vez de apagar.
 *  Os textos ficam escondidos até a liberação, para um pedido de ajuste. Igual ao Android (limpeza_local.dart). */
export async function encerrarBackups(): Promise<void> {
  if (!navigator.onLine) return;
  for (const r of await banco.listar()) {
    if (r.fotos_fora || !r.fotos.length || !todaNoSistema(r) || r.fotos.some((f) => f.mini_enviada === false) || (await precisaDados(r))) continue;
    const em = confirmadaEm(r); if (!em || Date.now() - em < TEMPO_BACKUP) continue;
    try {
      const la = await fotosConfirmadas(r.vistoria.id);
      const faltam = new Set(r.fotos.filter((f) => !la.has(f.id)).map((f) => f.id));
      if (faltam.size) {
        anotar('backup_reenviou');
        await banco.mudar(r.vistoria.id, (x) => { for (const f of x.fotos) if (faltam.has(f.id)) f.enviada_em = null; x.enviado_hash = null; });
        continue;
      }
      await banco.mudar(r.vistoria.id, (x) => { x.fotos_fora = new Date().toISOString(); }); // marca antes de apagar
      for (const f of r.fotos) { await banco.apagarArquivo(f.id); await banco.apagarArquivo(`${f.id}.mini`); }
    } catch { return; } // sem resposta do servidor: fica guardada e tenta depois
  }
}
export async function contarPendentes() {
  const l = await banco.listar();
  let n = 0;
  for (const r of l) { n += r.fotos.filter((f) => !f.enviada_em).length; if (await precisaDados(r)) n++; }
  return n;
}
// O resumo (hash) de cada vistoria só é refeito quando ela muda: refazer o de todas a cada foto deixava o aparelho lento.
const hashes = new Map<string, { em: string; hash: string }>();
async function hashDe(r: Registro): Promise<string> {
  const id = r.vistoria.id; const g = hashes.get(id);
  if (g && g.em === r.atualizado_em) return g.hash;
  const hash = await hashTexto(JSON.stringify(snapshot(r)));
  hashes.set(id, { em: r.atualizado_em, hash });
  return hash;
}
async function precisaDados(r: Registro) { return r.enviado_hash !== (await hashDe(r)); }
/** Câmera aberta: o envio fica com duas fotos por vez, para não disputar o aparelho com quem está fotografando. */
let fotografando = false;
export function avisarCamera(aberta: boolean) { fotografando = aberta; if (!aberta) agendarEnvio(); }

let timer: ReturnType<typeof setTimeout> | undefined;
let ultimoDisparo = 0;
let falhasSeguidas = 0;
/** Tentativa seguinte depois de uma falha: espera curta e crescente (5, 10, 20 e 30 s), enquanto houver internet. */
const ESPERA_FALHA = [5000, 10000, 20000, 30000];
function tentarDeNovo() {
  const espera = ESPERA_FALHA[Math.min(falhasSeguidas, ESPERA_FALHA.length - 1)]; falhasSeguidas++;
  clearTimeout(timer); timer = setTimeout(() => { enviarTudo(); }, espera);
}
/** Depois de cada mudança: atualiza o contador e envia. O 1º envio sai na hora; as mudanças seguintes se juntam numa janela de ~1 s. */
let timerConta: ReturnType<typeof setTimeout> | undefined;
export function agendarEnvio() {
  clearTimeout(timerConta); timerConta = setTimeout(() => { contarPendentes().then((n) => avisar({ pendentes: n })).catch(() => {}); }, 800);
  const agora = Date.now();
  if (!rodando && falhasSeguidas === 0 && agora - ultimoDisparo > 1000) { clearTimeout(timer); ultimoDisparo = agora; enviarTudo(); return; }
  clearTimeout(timer);
  timer = setTimeout(() => { ultimoDisparo = Date.now(); enviarTudo(); }, 1000);
}
/** Grava as confirmações das fotos (app_fotos) em lote por vistoria; se o lote falhar, tenta foto a foto e cada uma recebe o seu próprio erro. */
type LinhaFoto = Record<string, unknown>;
function criarLote() {
  let fila: { linha: LinhaFoto; ok: () => void; erro: (e: unknown) => void }[] = []; let t: ReturnType<typeof setTimeout> | undefined;
  const descarregar = async () => {
    clearTimeout(t); const grupo = fila; fila = []; if (!grupo.length) return;
    let falhou = false;
    try { const g = await sb.from('app_fotos').upsert(grupo.map((x) => x.linha)); if (g.error) falhou = true; } catch { falhou = true; }
    if (!falhou) { grupo.forEach((x) => x.ok()); return; }
    for (const x of grupo) { try { const g = await sb.from('app_fotos').upsert(x.linha); if (g.error) x.erro(g.error); else x.ok(); } catch (e) { x.erro(e); } }
  };
  return { confirmar: (linha: LinhaFoto) => new Promise<void>((ok, erro) => {
    fila.push({ linha, ok, erro });
    if (fila.length >= 10) void descarregar(); else { clearTimeout(t); t = setTimeout(() => { void descarregar(); }, 300); }
  }) };
}
/** Fotos cujo arquivo no aparelho o servidor recebeu vazio ("No content provided"). Nas próximas rodadas sobe a miniatura no lugar
 *  (ou a foto sai da vistoria), em vez de tentar de novo para sempre (4.414 tentativas em 31 vistorias entre 07 e 18/12/2026). */
const arquivoRuim = new Set<string>();
/** O arquivo guardado, só se dá para ler (o iPhone às vezes devolve um arquivo vazio ou ilegível).
 *  `completo` (fotos): lê o arquivo inteiro e devolve uma cópia na memória. O iPhone às vezes guarda o arquivo no banco do aparelho com
 *  o tamanho certo, mas sem o conteúdo; ler só o primeiro byte não pega isso e o envio chegava vazio ao servidor. */
async function inteiro(b: Blob | undefined, completo = false): Promise<Blob | null> {
  if (!b || !b.size) return null;
  try {
    if (!completo) return (await b.slice(0, 1).arrayBuffer()).byteLength === 1 ? b : null;
    const buf = await b.arrayBuffer();
    return buf.byteLength === b.size ? new Blob([buf], { type: b.type }) : null;
  } catch { return null; }
}
const falhasFoto = new Map<string, number>();
/** Quantos envios de foto ao mesmo tempo. Começa em 3; a cada 8 fotos sem falha sobe um (até 5) e cada falha baixa um (até 2).
 *  Em 18/12/2026 eram 12 fotos com 3 arquivos cada (36 pedidos juntos) e o iPhone perdia fotos; aqui nunca passa de 5. */
let vias = 3; let boasSeguidas = 0; const VIAS_MAX = 5;
function ajustarVias(deuCerto: boolean) { if (!deuCerto) { vias = Math.max(2, vias - 1); boasSeguidas = 0; } else if (++boasSeguidas >= 8) { vias = Math.min(VIAS_MAX, vias + 1); boasSeguidas = 0; } }
export const ENVIOS_SIMULTANEOS = (comVideo: boolean) => (comVideo ? 2 : vias);
/** Erro passageiro (rede, servidor ocupado, pedido chegou vazio): vale tentar de novo na hora, com espera. */
export const erroPassageiro = (msg: string) => /No content provided|Load failed|network|timed? ?out|Too many connections|Internal Server Error|schema cache|50[234]|fetch/i.test(msg);
/** Espera o app voltar para a frente. Com o app escondido (câmera de 12 MP, outra tela, tela apagada) o iPhone congela a página
 *  no meio do envio e, ao voltar, o pedido sai sem o corpo ("No content provided") ou cai ("Load failed"). */
const esperarVisivel = () => new Promise<void>((ok) => {
  if (typeof document === 'undefined' || document.visibilityState === 'visible') return ok();
  const f = () => { if (document.visibilityState === 'visible') { document.removeEventListener('visibilitychange', f); ok(); } };
  document.addEventListener('visibilitychange', f);
});
/** Sobe o arquivo principal com até 3 tentativas (1 s, 3 s) e uma cópia nova dos bytes a cada vez. */
async function subirComNovaTentativa(caminho: string, corpo: ArrayBuffer | Blob, tipo: string) {
  let ultimo: { data: unknown; error: { message: string } | null } = { data: null, error: null }; let interrompidas = 0;
  for (let vez = 0; vez < 3; vez++) {
    await esperarVisivel();
    let escondeu = false; const viu = () => { if (document.visibilityState !== 'visible') escondeu = true; };
    document.addEventListener('visibilitychange', viu);
    const bytes = corpo instanceof Blob ? corpo : corpo.slice(0);
    if (!(bytes instanceof Blob) && bytes.byteLength === 0) return { data: null, error: { message: 'No content provided' } };
    try { ultimo = await sb.storage.from('vistorias').upload(caminho, bytes, { contentType: tipo, upsert: true }); }
    catch (e) { ultimo = { data: null, error: { message: String((e as Error)?.message ?? e) } }; }
    finally { document.removeEventListener('visibilitychange', viu); }
    // O app foi escondido durante o envio: a tentativa não conta (o iPhone congelou o pedido no meio).
    if (ultimo.error && escondeu && erroPassageiro(ultimo.error.message) && interrompidas++ < 5) { anotar('foto_envio_interrompido', null, { erro: ultimo.error.message.slice(0, 80) }); vez--; continue; }
    if (!ultimo.error || /exists/i.test(ultimo.error.message) || !erroPassageiro(ultimo.error.message) || !navigator.onLine) return ultimo;
    ajustarVias(false); anotar('foto_nova_tentativa', null, { vez: vez + 1, erro: ultimo.error.message.slice(0, 80), conexoes: ENVIOS_SIMULTANEOS(false) });
    await new Promise((ok) => setTimeout(ok, vez === 0 ? 1000 : 3000));
  }
  return ultimo;
}
/** A foto lida do aparelho com o conteúdo conferido contra o hash de quando foi tirada. Estragada no arquivo principal: volta da
 *  cópia de segurança e o arquivo principal é refeito. Nenhum dos dois serve: nulo. */
async function fotoIntegra(f: Foto): Promise<ArrayBuffer | null> {
  const bate = async (b: ArrayBuffer | null) => (b && b.byteLength > 0 && (!f.bytes || b.byteLength === f.bytes) && (!f.sha256 || (await hashBytes(b)) === f.sha256) ? b : null);
  const principal = await bate(await banco.bytes(f.id).catch(() => null)); if (principal) return principal;
  const reserva = await bate(await copia.ler(f.id)); if (!reserva) return null;
  try { await banco.guardarBytes(f.id, reserva, 'image/jpeg'); } catch { /* sobe da cópia mesmo assim */ }
  anotar('foto_curada_pela_copia');
  return reserva;
}
/** Confere as fotos que ainda não subiram (até 60 por vez): enquanto o vistoriador está no imóvel, ele é avisado de qual foto
 *  estragou no aparelho e pode tirar de novo, em vez de descobrir só no envio. Conserta sozinho o que tem cópia. */
let ultimaConferencia = 0;
export async function conferirFotosDoAparelho(forcar = false): Promise<string[]> {
  if (!forcar && Date.now() - ultimaConferencia < 5 * 60000) return []; ultimaConferencia = Date.now();
  const ruins: string[] = []; let vistas = 0;
  try {
    for (const r of await banco.listar()) for (const f of r.fotos) {
      if (f.enviada_em || f.midia === 'video' || arquivoRuim.has(f.id)) continue; if (++vistas > 60) break;
      if (!(await fotoIntegra(f))) { const mini = await inteiro(await banco.arquivo(`${f.id}.mini`), true); if (!mini) ruins.push(`${f.ambiente} · ${f.item}`); else anotar('foto_so_miniatura'); }
      await new Promise((ok) => setTimeout(ok, 0));
    }
  } catch { /* conferir nunca atrapalha o app */ }
  if (ruins.length) { anotar('foto_danificada', null, { n: ruins.length }); avisar({ erro: `${ruins.length} foto(s) estragaram no aparelho e não dá para recuperar: ${[...new Set(ruins)].join('; ')}. Tire de novo enquanto está no imóvel.` }); }
  return ruins;
}
/** Cópia da foto com 1024 px no lado maior, JPEG 80 (mesmos números do Android). Falhou: segue sem ela. */
async function versaoIa(b: Blob): Promise<Blob | null> {
  try {
    const img = await createImageBitmap(b); const k = Math.min(1, 1024 / Math.max(img.width, img.height));
    const c = document.createElement('canvas'); c.width = Math.round(img.width * k); c.height = Math.round(img.height * k);
    const x = c.getContext('2d')!; x.imageSmoothingQuality = 'high'; x.drawImage(img, 0, 0, c.width, c.height); img.close?.();
    const r = await new Promise<Blob | null>((ok) => c.toBlob((y) => ok(y), 'image/jpeg', 0.8)); c.width = c.height = 0;
    return r && r.size ? r : null;
  } catch { return null; }
}
/** Miniatura e versão da IA das fotos que já subiram: vão depois das originais. Até 150 por rodada, 3 por vez; falha não
 *  atrapalha o envio (tenta na próxima). Chegou foto nova para subir: para na hora e dá a vez à original. */
let chegouMais = false;
async function completarVersoesIa() {
  try {
    let feitas = 0;
    for (const r of await banco.listar()) {
      if (r.fotos_fora) continue;
      const faltam = r.fotos.filter((f) => f.enviada_em && ((!f.ia && f.midia !== 'video') || f.mini_enviada === false)); if (!faltam.length) continue;
      const comIa = new Set<string>(); const comMini = new Set<string>(); let i = 0;
      const subir = async (f: Foto, fim: string, b: ArrayBuffer) => { const up = await sb.storage.from('vistorias').upload(caminhoNoServidor(f, pasta(r)).replace(/\.(jpg|mp4)$/, fim), b, { contentType: 'image/jpeg', upsert: true }); return !up.error || /exists/i.test(up.error.message); };
      const um = async () => { while (i < faltam.length && feitas < 150 && !chegouMais) { const f = faltam[i++]; feitas++;
        try {
          if (f.mini_enviada === false) { const m = await inteiro(await banco.arquivo(`${f.id}.mini`), true); if (!m || (await subir(f, '.mini.jpg', await m.arrayBuffer()))) comMini.add(f.id); }
          if (!f.ia && f.midia !== 'video') { const b = await banco.arquivo(f.id); if (!b || !b.size) { comIa.add(f.id); continue; }
            const ia = await versaoIa(b); if (ia && (await subir(f, '.ia.jpg', await ia.arrayBuffer()))) comIa.add(f.id); }
        } catch { /* tenta na próxima rodada */ } } };
      await Promise.all([um(), um(), um()]);
      if (comIa.size || comMini.size) await banco.mudar(r.vistoria.id, (x) => { for (const f of x.fotos) { if (comIa.has(f.id)) f.ia = true; if (comMini.has(f.id)) f.mini_enviada = true; } });
      if (chegouMais) break;
      if (feitas >= 150) { clearTimeout(timer); timer = setTimeout(() => { enviarTudo(); }, 20000); break; }
    }
  } catch { /* */ }
}
/** Conferência durante a vistoria (Tiago, 24/12/2026): a cada 30 fotos que sobem, e ao finalizar, pergunta ao servidor quais ele
 *  tem mesmo. A que faltar volta para a fila com o vistoriador ainda no imóvel. Cada foto volta no máximo uma vez por sessão. */
export const CONFERIR_A_CADA = 30;
const desdeConferencia = new Map<string, number>(); const conferidaFechada = new Set<string>(); const voltouFila = new Set<string>();
async function conferirNoServidor(vid: string): Promise<number> {
  const r = await banco.ler(vid); if (!r || r.fotos_fora) return 0;
  const fechada = r.vistoria.status !== 'emAndamento' && r.fotos.every((f) => !!f.enviada_em);
  if ((desdeConferencia.get(vid) ?? 0) < CONFERIR_A_CADA && !(fechada && !conferidaFechada.has(vid))) return 0;
  const antes = r.fotos.filter((f) => f.enviada_em).map((f) => f.id); if (!antes.length) return 0;
  const la = await fotosConfirmadas(vid); const faltam = new Set<string>();
  if (!la.size) { anotar('conferencia_sem_resposta', null, { conferidas: antes.length }); return 0; } // lista vazia é sinal de acesso vencido, não de foto perdida
  // só volta para a fila a foto que ainda está inteira no aparelho: sem o arquivo, reenviar tiraria a foto da vistoria
  for (const id of antes) if (!la.has(id) && !voltouFila.has(id)) { if ((await banco.bytes(id).catch(() => null))?.byteLength) faltam.add(id); else anotar('conferencia_sem_arquivo'); }
  desdeConferencia.set(vid, 0); if (fechada && !faltam.size) conferidaFechada.add(vid);
  anotar('conferencia_fotos', null, { conferidas: antes.length, faltavam: faltam.size, fechada });
  if (faltam.size) { faltam.forEach((id) => voltouFila.add(id)); await banco.mudar(vid, (x) => { for (const f of x.fotos) if (faltam.has(f.id)) f.enviada_em = null; x.enviado_hash = null; }); }
  return faltam.size;
}
/**
 * Lê de volta a linha da vistoria no servidor e confere que é a mesma que subiu
 * (id, retrato e nº de fotos). Falso = o servidor não tem a vistoria, ou tem outra
 * coisa: nunca pode contar como enviada (21/12/2026). Mesma regra do Android.
 */
async function vistoriaConfere(vid: string, hash: string, totalFotos: number, enviadoEm: string): Promise<'ok' | 'diferente' | 'travada'> {
  const { data, error } = await sb.from('app_vistorias').select('id,snapshot_hash,total_fotos,atualizado_em').eq('id', vid).maybeSingle();
  if (error) throw error;
  if (data && data.id === vid && data.snapshot_hash === hash && data.total_fotos === totalFotos) return 'ok';
  // O servidor respondeu "gravado" mas manteve a linha antiga: trava do escritório. Mesma regra do Android.
  return data && Math.abs(Date.parse(String(data.atualizado_em)) - Date.parse(enviadoEm)) > 60e3 ? 'travada' : 'diferente';
}

/** Vistorias travadas pelo escritório: até quando não vale subir de novo (30 min, como no Android). */
const travadas = new Map<string, number>();
export const AVISO_TRAVADA = 'O escritório travou esta vistoria no sistema. O que mudou depois está guardado no iPhone: fale com o escritório.';

/** Envia os dados da vistoria (sem as fotos), se mudaram desde o último envio. 'travada' = o escritório travou. */
async function enviarDados(vid: string, agora = false): Promise<'travada' | void> {
  const r = await banco.ler(vid); if (!r) return;
  // Fotografando, a vistoria inteira sobe no máximo 1 vez por minuto (02/01/2027: com 2.000 fotos, refazer a cada rodada pesava na câmera).
  if (!agora && fotografando && r.vistoria.status === 'emAndamento' && r.enviado_em && Date.now() - Date.parse(r.enviado_em) < 60000) return;
  const hash = await hashDe(r);
  if (r.enviado_hash === hash) return;
  if (!agora && (travadas.get(vid) ?? 0) > Date.now()) return 'travada';
  if (r.equipe) {
    await sincronizarEquipe(vid);
    const r2 = (await banco.ler(vid)) ?? r; const e = r2.equipe!;
    const concluida = e.parte_concluida || (ehLider(e) && r2.vistoria.status !== 'emAndamento');
    const g = await sb.rpc('rv_equipe_enviar_parte', { p_vistoria: vid, p_snapshot: prepararParte(snapshot(r2), e, concluida), p_hash: hash, p_concluida: concluida });
    if (g.error) throw g.error;
  } else {
    const snap = snapshot(r);
    const enviadoEm = new Date().toISOString();
    const g = await sb.from('app_vistorias').upsert({ id: vid, tipo: r.vistoria.tipo, status: r.vistoria.status, endereco: r.vistoria.endereco, agenda_id: r.vistoria.agenda_id,
      entrada_id: r.vistoria.entrada_id, snapshot: snap, snapshot_hash: hash, total_fotos: snap.fotos.length, atualizado_em: enviadoEm });
    if (g.error) throw g.error;
    // CONFERE no servidor antes de dar a vistoria por enviada (21/12/2026, REVIST-2026-00461:
    // as fotos subiram, a vistoria não, e o app mostrou "na nuvem"). O "sem erro" do upsert
    // não é prova: só a linha lida de volta é. Não bateu → erro, e o envio tenta de novo sozinho.
    const c = await vistoriaConfere(vid, hash, snap.fotos.length, enviadoEm);
    if (c === 'travada') { travadas.set(vid, Date.now() + 30 * 60e3); return 'travada'; }
    if (c !== 'ok') throw new Error('O servidor não confirmou a vistoria; enviando de novo.');
    travadas.delete(vid);
  }
  await banco.mudar(vid, (x) => { x.enviado_hash = hash; x.enviado_em = new Date().toISOString(); });
}
/** Vistorias já reconferidas nesta sessão (não repete a pergunta ao servidor). */
const reconferidas = new Set<string>();

/**
 * Reconfere no servidor as vistorias que este aparelho dá por ENVIADAS (21/12/2026).
 * Versões antigas marcavam enviada só porque o upsert não deu erro, então pode haver
 * vistoria marcada como enviada que nunca chegou. Sem a vistoria no servidor, limpa o
 * `enviado_hash`: o próprio ciclo de envio manda de novo. Melhor esforço: erro aqui
 * não atrapalha o envio e tenta de novo na próxima sessão. Mesma regra do Android.
 */
async function reconferirEnviadas() {
  for (const r of await banco.listar()) {
    const vid = r.vistoria.id;
    if (!r.enviado_hash || r.equipe || reconferidas.has(vid)) continue;
    reconferidas.add(vid);
    try {
      const { data, error } = await sb.from('app_vistorias').select('id').eq('id', vid).maybeSingle();
      if (error) throw error;
      if (data?.id === vid) continue;        // está lá: nada a fazer
      await banco.mudar(vid, (x) => { x.enviado_hash = null; });   // some do servidor → volta para a fila
    } catch {
      reconferidas.delete(vid);
      return;                                // sem internet: tenta na próxima
    }
  }
}

let rodando = false;
let wake: { release: () => Promise<void> } | null = null;
/** Envia tudo o que falta (fotos primeiro, depois os dados de cada vistoria). Só com o app aberto (limite do iPhone). */
let forcarDados = false;
let ultimoKbps = 0;
export async function enviarTudo(opcoes?: { dadosAgora?: boolean }) {
  if (opcoes?.dadosAgora) forcarDados = true;
  if (rodando) { chegouMais = true; clearTimeout(timer); timer = setTimeout(() => { enviarTudo(); }, 1500); return; }
  if (!navigator.onLine) { avisar({ erro: 'Sem internet: as fotos ficam guardadas no aparelho.', pendentes: await contarPendentes() }); return; }
  if (!(await sb.auth.getSession()).data.session) return;
  rodando = true; chegouMais = false; let voltaram = 0; const dadosAgora = forcarDados; forcarDados = false; let rodadaFalhou = false;
  ultimoDisparo = Date.now(); { const n = await contarPendentes(); avisar({ enviando: true, erro: null, pendentes: n, total: Math.max(n, 1) }); }
  let bytes = 0; const t0 = Date.now(); const avisos: string[] = [];
  let subiram = 0; let falharam = 0;
  try { wake = await (navigator as unknown as { wakeLock?: { request: (t: string) => Promise<typeof wake> } }).wakeLock?.request('screen') ?? null; } catch { wake = null; }
  // Antes de tudo: vistoria dada por enviada que não está no servidor volta para a fila.
  try { await reconferirEnviadas(); } catch { /* melhor esforço */ }
  try {
    // a vistoria mexida por último sobe primeiro
    for (const r0 of (await banco.listar()).sort((a, b) => (b.atualizado_em ?? '').localeCompare(a.atualizado_em ?? ''))) {
      const vid = r0.vistoria.id;
      // Os dados (textos, itens, lista de fotos) sobem antes das fotos quando faz mais de 15 s que não sobem, na hora ao
      // finalizar/concluir a vistoria e ao tocar em Sincronizar: com muita foto na fila, o escritório não fica sem ver a vistoria andar.
      if (dadosAgora || r0.vistoria.status !== 'emAndamento' || !r0.enviado_em || Date.now() - Date.parse(r0.enviado_em) > 15000) { try { await enviarDados(vid, dadosAgora); } catch { /* tenta de novo depois das fotos */ } }
      // fotos, 3 por vez
      const faltam = r0.fotos.filter((f) => !f.enviada_em).sort((a, b) => (a.oculta ?? 0) - (b.oculta ?? 0)); let falhas = 0; let ultimoErro = ''; const lote = criarLote(); const perdidas: string[] = []; const reduzidas: string[] = [];
      let i = 0; const comVideo = faltam.some((f) => f.midia === 'video');
      const trabalhador = async (n: number) => {
        while (i < faltam.length) {
          if (n >= ENVIOS_SIMULTANEOS(comVideo)) { await new Promise((ok) => setTimeout(ok, 400)); continue; }
          if (n > 1 && fotografando) { await new Promise((ok) => setTimeout(ok, 1500)); continue; }
          const f = faltam[i++];
          try {
          const ehVideo = f.midia === 'video';
          // Fotos: lidas do aparelho com o hash conferido (se o arquivo principal estragou, volta da cópia de segurança).
          // Vídeo: como antes. O corpo sobe como bytes puros (não como Blob/multipart, que no iPhone às vezes chegava vazio).
          let corpo: ArrayBuffer | Blob | null = null; let tam = 0;
          if (!arquivoRuim.has(f.id)) {
            if (ehVideo) { const b = await inteiro(await banco.arquivo(f.id)); if (b) { corpo = b; tam = b.size; } }
            else { const ok = await fotoIntegra(f); if (ok) { corpo = ok; tam = ok.byteLength; } }
          }
          const mini = await inteiro(await banco.arquivo(`${f.id}.mini`), true);
          if (!corpo) {
            // o arquivo sumiu ou ficou vazio no aparelho (e a cópia também): sobe a miniatura no lugar; sem ela, a foto sai da vistoria (senão o envio nunca termina)
            if (!ehVideo && mini) { corpo = await mini.arrayBuffer(); tam = mini.size; reduzidas.push(`${f.ambiente} · ${f.item}`); anotar('foto_subiu_miniatura'); }
            else if (r0.fotos_fora) { await banco.mudar(vid, (r) => { const x = r.fotos.find((y) => y.id === f.id); if (x) x.enviada_em = r0.fotos_fora; }); continue; }
            else { await banco.mudar(vid, (r) => { r.fotos = r.fotos.filter((y) => y.id !== f.id); }); perdidas.push(`${f.ambiente} · ${f.item}`); anotar('foto_perdida'); continue; }
          }
          const caminho = caminhoNoServidor(f, pasta(r0));
          // 20/12/2026: a foto principal sobe sozinha e com nova tentativa (cópia nova dos bytes a cada vez); a miniatura e a versão
          // da IA vão depois de todas as originais (completarVersoesIa, 24/12/2026): a original fica a salvo mais cedo. Antes eram 12 fotos x 3 envios ao mesmo tempo: o iPhone mandava pedidos vazios ("No content provided"),
          // caía a conexão ("Load failed") e o banco recusava ("Too many connections").
          const up = await subirComNovaTentativa(caminho, corpo, ehVideo ? 'video/mp4' : 'image/jpeg');
          if (up.error && !/exists/i.test(up.error.message)) throw up.error;
          // o servidor guardou o tamanho que saiu daqui? (sem resposta do servidor sobre isso, segue)
          const noServidor = await sb.storage.from('vistorias').info(caminho).then((x) => (x.data as { size?: number } | null)?.size, () => undefined);
          if (typeof noServidor === 'number' && noServidor !== tam) throw new Error(`tamanho diferente no servidor (${noServidor} de ${tam} bytes)`);
          bytes += tam;
          ajustarVias(true); subiram++; desdeConferencia.set(vid, (desdeConferencia.get(vid) ?? 0) + 1);
          const agora = new Date().toISOString();
          // só vira "enviada" depois que o servidor confirmou a gravação (em lote; se o lote falhar, foto a foto)
          await lote.confirmar({ id: f.id, vistoria_id: vid, item_id: f.item_id, storage_path: caminho, sha256: f.sha256, bytes: tam,
            midia: f.midia, marcacao: f.marcacao, origem: f.origem, capturada_em: f.capturada_em, confirmada: true, confirmada_em: agora });
          await banco.mudar(vid, (r) => { const x = r.fotos.find((y) => y.id === f.id); if (x) { x.enviada_em = agora; if (mini) x.mini_enviada = false; } });
          if (!ehVideo) void copia.apagar(f.id); // já está no servidor: a cópia de segurança não é mais necessária
          falhasFoto.delete(f.id);
          avisar({ pendentes: Math.max(0, estado.pendentes - 1), bytesSeg: Math.round(bytes / Math.max(1, (Date.now() - t0) / 1000)) });
          } catch (e) {
            // o servidor recebeu a foto vazia: na volta seguinte dela usa a miniatura (ou tira a foto da vistoria), sem contar como falha de rede
            const msg = (e as Error).message; const n = (falhasFoto.get(f.id) ?? 0) + 1; falhasFoto.set(f.id, n);
            if ((/No content provided/i.test(msg) || (/tamanho diferente/.test(msg) && n >= 3)) && !arquivoRuim.has(f.id)) { arquivoRuim.add(f.id); anotar('foto_arquivo_ruim', null, { midia: f.midia ?? 'foto', n }); faltam.push(f); continue; }
            ajustarVias(false); falhas++; falharam++; ultimoErro = (e as Error).message; anotar('foto_nao_subiu', null, { erro: ultimoErro.slice(0, 120) }); if (!navigator.onLine || falhas >= 6) throw e;
          }
        }
      };
      // De 2 a 5 envios ao mesmo tempo, conforme a internet (com vídeo na fila, 2). Com 12 o iPhone perdia o corpo dos pedidos e o banco recusava conexões.
      await Promise.all(Array.from({ length: Math.min(VIAS_MAX, faltam.length) }, (_, n) => trabalhador(n)));
      if (falhas) { rodadaFalhou = true; avisar({ erro: `${falhas} foto(s) não subiram agora (${ultimoErro}). Tento de novo sozinho.` }); tentarDeNovo(); }
      if (perdidas.length) avisos.push(`${perdidas.length} foto(s) ficaram vazias no aparelho e saíram da vistoria: ${[...new Set(perdidas)].join('; ')}. Tire de novo se precisar.`);
      if (reduzidas.length) avisos.push(`${reduzidas.length} foto(s) subiram em tamanho menor (o original se perdeu no aparelho): ${[...new Set(reduzidas)].join('; ')}.`);
      if (await enviarDados(vid) === 'travada') avisos.push(AVISO_TRAVADA);
      try { voltaram += await conferirNoServidor(vid); } catch { /* sem resposta: confere na próxima */ }
    }
    if (voltaram) { clearTimeout(timer); timer = setTimeout(() => { enviarTudo(); }, 1000); }
    await completarVersoesIa();
    await conferirPedidosDoPainel();
    avisar({ ultima: new Date().toISOString() });
    if (avisos.length && !estado.erro) avisar({ erro: avisos.join(' ') });
  } catch (e) {
    rodadaFalhou = true;
    avisar({ erro: `Não consegui enviar agora: ${(e as Error).message}. Tento de novo sozinho.` });
    tentarDeNovo();
  } finally {
    const kbps = Math.round(bytes / 1024 / Math.max(1, (Date.now() - t0) / 1000));
    if (subiram || falharam) anotar('envio_rodada', Date.now() - t0, { fotos: subiram, falhas: falharam, mb: Math.round(bytes / 104857.6) / 10, kbps, fotografando, vias });
    if (bytes > 0) ultimoKbps = kbps;
    if (!rodadaFalhou) falhasSeguidas = 0;
    rodando = false;
    try { await wake?.release(); } catch { /* */ }
    avisar({ enviando: false, pendentes: await contarPendentes() });
    void gravarResumo();
  }
}

/** Resumo de gerência (tabela app_sync_estado): no máximo 1 vez por minuto, só tentativa. Qualquer erro (inclusive a tabela
 *  ainda não existir) é ignorado: não aparece para o vistoriador e não mexe no envio. */
let resumoEm = 0;
function idDoAparelho(): string {
  try { let v = localStorage.getItem('renova-aparelho-id'); if (!v) { v = (crypto.randomUUID?.() ?? `${Date.now()}-${Math.random().toString(36).slice(2)}`); localStorage.setItem('renova-aparelho-id', v); } return v; }
  catch { return 'sem-armazenamento'; }
}
async function gravarResumo() {
  try {
    if (Date.now() - resumoEm < 60000) return; resumoEm = Date.now();
    const sessao = (await sb.auth.getSession()).data.session; const usuario = sessao?.user.email ?? await emailAtual(); const uid = sessao?.user.id; if (!usuario || !uid) return;
    const c = await contagens(); const l = resumoLocal();
    const con = (navigator as unknown as { connection?: { type?: string } }).connection;
    const rede = con?.type === 'wifi' ? 'wifi' : con?.type === 'cellular' ? 'movel' : 'desconhecida'; // o Safari não informa o tipo de rede: fica 'desconhecida'
    // Mesmas colunas do Android (docs/SYNC_ESTADO.md), mais `plataforma`.
    await sb.from('app_sync_estado').upsert({ id: `${uid}:${idDoAparelho()}`, user_id: uid, email: usuario, aparelho_id: idDoAparelho(), plataforma: 'iphone', versao_app: `iphone-${VERSAO_APP}`,
      fotos_pendentes: c.fotos, dados_pendentes: c.dados, ultima_sync_em: l.ultimoSucesso, kbps_medio: Math.round(l.kbps), kbps_ultima: ultimoKbps || 0, rede,
      fotos_enviadas_total: l.fotos, bytes_enviados_total: Math.round(l.mb * 1048576), falhas_total: l.falhas,
      erro_recente: estado.erro ?? l.recentes[0]?.texto ?? null, erro_em: l.recentes[0]?.em ?? null, atualizado_em: new Date().toISOString() });
  } catch { /* best-effort */ }
}

/** Pedidos do escritório cujo resumo já foi reenviado nesta sessão (o reenvio acontece uma vez por pedido). */
const resumoReenviado = new Set<string>();
/** Controle do escritório: "forçar envio" e "tirar do celular" (rv_app_reenvios). */
export async function conferirPedidosDoPainel() {
  const r = await sb.rpc('rv_app_reenvios');
  if (r.error || !Array.isArray(r.data)) return;
  for (const p of r.data as { id: string; vistoria_id: string; forcar?: boolean; remover?: boolean; fotos?: string[] }[]) {
    const reg = await banco.ler(p.vistoria_id);
    if (!reg) continue;
    const noServidor = new Set((p.fotos ?? []).map(String));
    let reabriu = false;
    // Fotos que saíram depois do backup de 24 h: não há de onde reenviar, e o servidor já as conferiu.
    if (!reg.fotos_fora) for (const f of reg.fotos) if (f.enviada_em && !noServidor.has(f.id) && p.fotos) { f.enviada_em = null; reabriu = true; }
    if (reabriu) { await banco.mudar(p.vistoria_id, (x) => { x.enviado_hash = null; }); continue; }  // o próximo ciclo reenvia
    // O resumo (itens, textos, lista de fotos) sobe de novo uma vez por pedido, mesmo igual ao que o aparelho acha que já enviou:
    // o servidor pode ter ficado só com as fotos (caso Rio das Pedras, 11/12/2026). Igual ao Android, que reabre os dados em todo pedido.
    if (!resumoReenviado.has(p.id)) {
      resumoReenviado.add(p.id);
      await banco.mudar(p.vistoria_id, (x) => { x.enviado_hash = null; });
      clearTimeout(timer); timer = setTimeout(() => { enviarTudo(); }, 1500);
      continue;
    }
    if (reg.fotos.every((f) => f.enviada_em) && reg.enviado_hash) {
      await sb.rpc('rv_app_reenvio_feito', { p_pedido: p.id, p_resultado: { fotos: reg.fotos.length, origem: 'webapp' } });
      if (p.remover) {
        for (const f of reg.fotos) { await banco.apagarArquivo(f.id); await banco.apagarArquivo(`${f.id}.mini`); }
        await banco.apagar(reg.vistoria.id);
        await sb.rpc('rv_app_reenvio_removido', { p_pedido: p.id });
      }
    }
  }
}

// ---------- Regras de início da vistoria (Tiago, 17/12/2026) ----------
// A equipe liga, por vistoriador, a trava de GPS (só inicia a até 150 m do endereço) e o medidor obrigatório
// (foto do medidor, ou da comprovação de que não há leitura). Igual ao Android (dominio/geofence.dart, verificarInicio).
export interface RegrasInicio { medidor: boolean; gps: boolean; raio_m: number }
const CHAVE_REGRAS = 'regras_inicio';
export async function regrasInicio(): Promise<RegrasInicio> {
  const guardada = (): RegrasInicio => { try { const j = JSON.parse(localStorage.getItem(CHAVE_REGRAS) ?? 'null'); if (j && typeof j === 'object') return { medidor: !!j.medidor, gps: !!j.gps, raio_m: Number(j.raio_m) || 150 }; } catch { /* sem regra guardada */ } return { medidor: false, gps: false, raio_m: 150 }; };
  if (!navigator.onLine) return guardada();
  try {
    const r = await sb.rpc('rv_app_inicio_regras', {});
    if (r.error || !r.data) return guardada();
    const j = r.data as Record<string, unknown>; const x: RegrasInicio = { medidor: j.medidor === true, gps: j.gps === true, raio_m: Number(j.raio_m) || 150 };
    try { localStorage.setItem(CHAVE_REGRAS, JSON.stringify(x)); } catch { /* sem espaço */ }
    return x;
  } catch { return guardada(); }
}
/** Distância em metros (haversine). */
export function distanciaM(lat1: number, lng1: number, lat2: number, lng2: number) {
  const R = 6371000, rad = Math.PI / 180; const dLat = (lat2 - lat1) * rad, dLon = (lng2 - lng1) * rad;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(lat1 * rad) * Math.cos(lat2 * rad) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.min(1, Math.sqrt(h)));
}
export type ResultadoInicio = { ok: true; metros?: number } | { ok: false; motivo: 'sem_gps' | 'fora'; metros?: number };
/** Trava de GPS ao iniciar: a precisão do GPS é descontada (no máximo 100 m), como na trava de conclusão. */
export async function conferirInicio(a: AgendaItem, raio: number): Promise<ResultadoInicio> {
  try { if (await sb.rpc('rv_app_inicio_liberado', { p_agenda: a.id }).then((r) => r.data === true)) return { ok: true }; } catch { /* sem internet: confere pelo GPS */ }
  if (a.lat == null || a.lng == null) return { ok: true }; // sem coordenadas do endereço: o servidor ainda vai localizar; não trava
  const pos = await posicao();
  if (!pos) return { ok: false, motivo: 'sem_gps' };
  const d = distanciaM(pos.lat, pos.lng, a.lat, a.lng);
  return d - Math.min(pos.acc || 0, 100) <= raio ? { ok: true, metros: Math.round(d) } : { ok: false, motivo: 'fora', metros: Math.round(d) };
}
// ---------- Só começa a próxima com a anterior finalizada (Tiago, 22/12/2026) ----------
// Igual ao Android (dominio/trava_conclusao.dart e telas/trava_anterior.dart). Só o Tiago libera exceção.
const CHAVE_DESDE = 'trava_anterior_desde';
/** Começo da regra neste aparelho: as vistorias antigas que ficaram abertas não travam ninguém. */
function regraDesde(): string {
  try { let d = localStorage.getItem(CHAVE_DESDE); if (!d) { d = new Date().toISOString(); localStorage.setItem(CHAVE_DESDE, d); } return d; } catch { return new Date().toISOString(); }
}
/** Item pronto: entrada e constatação com descrição de verdade; saída e revistoria com a situação e, se mudou, o que mudou. */
export const itemDescrito = (i: { descricao: string; situacao?: string | null }, saida: boolean) => {
  const t = (i.descricao ?? '').trim(); const escrito = !!t && !textoDePreenchimento(t);
  return !saida ? escrito : i.situacao === 'igual' || i.situacao === 'aprovado' || (['alterado', 'novo', 'reprovado'].includes(i.situacao ?? '') && escrito);
};
export interface Anterior { id: string; endereco: string; sem: number }
/** A vistoria a finalizar antes de começar outra (`alvo` = a nova, se já existe). null = pode começar. */
export async function vistoriaSemFinalizar(agendaId: string | null, alvo?: string): Promise<Anterior | null> {
  try {
    const desde = regraDesde();
    if ((agendaId ?? '').startsWith('treino-')) return null;
    const abertas = (await banco.listar()).filter((r) => r.vistoria.id !== alvo && r.vistoria.status === 'emAndamento' && r.fotos.length > 0
      && String(r.vistoria.inicio) >= desde && !(r.vistoria.agenda_id ?? '').startsWith('treino-') && !(r.equipe && !ehLider(r.equipe) && r.equipe.parte_concluida))
      .sort((a, b) => String(a.vistoria.inicio).localeCompare(String(b.vistoria.inicio)));
    if (!abertas.length) return null;
    let liberadas = new Set<string>();
    try { const g = await sb.rpc('rv_app_situacoes', { p_ids: abertas.map((r) => r.vistoria.id) }); if (Array.isArray(g.data)) liberadas = new Set((g.data as { vistoria_id: string; situacao: string }[]).filter((s) => ['liberada', 'em_contestacao', 'encerrada'].includes(s.situacao)).map((s) => s.vistoria_id)); } catch { /* sem internet */ }
    const r = abertas.find((x) => !liberadas.has(x.vistoria.id)); if (!r) return null;
    if (agendaId) { try { if ((await sb.rpc('rv_app_proxima_liberada', { p_agenda: agendaId })).data === true) return null; } catch { /* sem internet: não liberada */ } }
    const saida = (r.vistoria.tipo === 'saida' && !saidaLivre(r)) || r.vistoria.tipo === 'revistoria';
    return { id: r.vistoria.id, endereco: r.vistoria.endereco, sem: r.itens.filter((i) => !itemDescrito(i, saida)).length };
  } catch { return null; } // erro do app nunca segura o vistoriador
}
export async function pedirProxima(agendaId: string, anterior: string) {
  const r = await sb.rpc('rv_app_proxima_pedir', { p_agenda: agendaId, p_anterior: anterior }); if (r.error) throw r.error;
}
export async function avisarInicioFora(agendaId: string, metros?: number) {
  const r = await sb.rpc('rv_app_inicio_pedir', { p_agenda: agendaId, p_metros: metros ?? null });
  if (r.error) throw r.error;
}
