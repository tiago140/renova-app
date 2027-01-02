// Tela do item (uma por item, como no Android): texto, detalhes (ficha e componentes), fotos, subitens,
// ditado, Nova, frases favoritas e, na saída/revistoria, comparação com a entrada, reparo e classificação.
import { useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { banco, type Foto, type Item } from './banco';
import { Camera } from './Camera';
import { BotaoBaixo, Mini, itemPronto, registroDe, ultimoAmbiente, guardarFoto, novoItem, useRegistro, type Tela } from './comum';
import { Campo, DetalhesSheet } from './Detalhes';
import { FalarAmbiente } from './Extras';
import { dominio, type Componente, type FichaVM } from './dominio';
import { tipoSemReparoNoTexto, tirarReparoDaEntrada } from './dominio/semReparoEntrada';
import { conferir as conferirFotos, nomeCitado, proximaMarcacao } from './dominio/conferencia';
import { donoDe, ehLider, podeEditar } from './equipe';
import { Visualizador } from './Fotos';
import { Icone } from './Icone';
import { CLASSIFICACOES, REPAROS, nomeNumerado } from './modelos';
import { comFatos, compararNova, juntarDitado, pedirNova, temDitado, type Alteracao, type RespostaComparacao, type RespostaNova } from './nova';
import { PdfInicial } from './VistoriaInicial';
import { pdfAcompanha } from './VisorPdf';
import { usePdfDaEntrada } from './pdfEntrada';
import { ditadoApp } from './ditadoApp';
import { gruposRepetidas, representante, palavraDePreenchimento } from './qualidade';
import { sb } from './servidor';
import { frasesDoTermo } from './dominio/informativo';
import { ambienteDaEntrada, ambienteNovoSemReparo, itemDaEntrada, tipoEf } from './estruturaEntrada';

/** Os três reparos que respondem por quase todos (87% em dezembro de 2026) ficam à mão; os outros, em "Outros". */
const REPAROS_COMUNS = ['Fazer pintura', 'Fazer reparo', 'Fazer faxina'];
const RESPONSAVEL: Record<string, [string, string]> = { dano: ['Locatário', 'dano, para cobrar'], alteracao: ['Locatário', 'alteração, para verificar'], faxina: ['Locatário', 'faxina'], manutencao: ['Locador', 'estrutura'], desgaste: ['Ninguém', 'desgaste natural, não cobrável'] };
const ARTIGO: Record<string, string> = { dano: 'Lei 8.245/91, art. 23, III', desgaste: 'Lei 8.245/91, art. 23, III', alteracao: 'Lei 8.245/91, art. 23, VI; art. 36', manutencao: 'Lei 8.245/91, art. 22, I e IV', faxina: 'Lei 8.245/91, art. 23, III' };

/** Link de cada foto da entrada: o que já é link (entrada por arquivo) fica; o caminho vira link assinado. */
async function assinar(caminhos: string[]): Promise<string[]> {
  const diretos = caminhos.map((c) => (/^https?:/.test(c) ? c : ''));
  const falta = caminhos.filter((_, i) => !diretos[i]);
  let assinados: string[] = [];
  if (falta.length) {
    const r = await sb.storage.from('vistorias').createSignedUrls(falta, 3600, { download: false });
    if (r.error) throw r.error;
    assinados = (r.data ?? []).map((x) => x.signedUrl).filter(Boolean) as string[];
  }
  let k = 0;
  return caminhos.map((_, i) => diretos[i] || assinados[k++]).filter(Boolean);
}

/** Miniaturas das fotos da entrada, à vista no próprio item (sem precisar abrir a comparação). */
function TiraEntrada({ caminhos, abrir }: { caminhos: string[]; abrir: () => void }) {
  const [urls, setUrls] = useState<string[]>([]); const [estado, setEstado] = useState<'carregando' | 'ok' | 'erro'>('carregando');
  const chave = caminhos.join('|');
  useEffect(() => {
    let vivo = true; setUrls([]); setEstado('carregando');
    if (!caminhos.length) return;
    if (!navigator.onLine) { setEstado('erro'); return; }
    assinar(caminhos.slice(0, 12))
      .then((u) => { if (!vivo) return; setUrls(u); setEstado(u.length ? 'ok' : 'erro'); })
      .catch(() => { if (vivo) setEstado('erro'); });
    return () => { vivo = false; };
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [chave]);
  if (!caminhos.length) return null;
  if (estado === 'erro') return <button className="lnk" onClick={abrir}>Fotos da entrada: toque para tentar abrir (precisa de internet)</button>;
  return (
    <div className="tira tira-entrada" data-sem-arrasto>
      {estado === 'carregando' ? caminhos.slice(0, 4).map((_, k) => <span key={k} className="mini-ent vazia" />)
        : urls.map((u, k) => <button key={k} className="mini-ent" onClick={abrir} aria-label={`Foto ${k + 1} da entrada`}><img src={u} alt="" loading="lazy" decoding="async" /></button>)}
      {caminhos.length > 12 && estado === 'ok' && <button className="mini-ent mais" onClick={abrir}>+{caminhos.length - 12}</button>}
    </div>
  );
}

/** Foto com zoom por pinça e pelos botões − e +; ampliada, arrasta-se com o dedo para qualquer lado. Só a foto se mexe: a tela do app fica travada. Toque simples (sem zoom) vai para a próxima. */
function ImgZoom({ src, aoToque }: { src: string; aoToque: () => void }) {
  const [t, setT] = useState({ z: 1, x: 0, y: 0 });
  const area = useRef<HTMLDivElement>(null);
  const g = useRef<{ x: number; y: number; d: number; z: number; ox: number; oy: number; moveu: boolean } | null>(null);
  useEffect(() => { setT({ z: 1, x: 0, y: 0 }); }, [src]);
  const limitar = (z: number, x: number, y: number) => {
    const w = area.current?.clientWidth ?? 0, h = area.current?.clientHeight ?? 0;
    const mx = ((z - 1) * w) / 2, my = ((z - 1) * h) / 2;
    return { z, x: Math.max(-mx, Math.min(mx, x)), y: Math.max(-my, Math.min(my, y)) };
  };
  const dist = (e: React.TouchEvent) => Math.hypot(e.touches[0].clientX - e.touches[1].clientX, e.touches[0].clientY - e.touches[1].clientY);
  const inicio = (e: React.TouchEvent, moveu: boolean) => { const p = e.touches[0]; g.current = { x: p.clientX, y: p.clientY, d: e.touches.length > 1 ? dist(e) : 0, z: t.z, ox: t.x, oy: t.y, moveu: moveu || e.touches.length > 1 }; };
  const mover = (e: React.TouchEvent) => {
    const s = g.current; if (!s) return;
    if (e.touches.length > 1) {
      if (!s.d) { s.d = dist(e); s.z = t.z; }
      s.moveu = true; setT(limitar(Math.max(1, Math.min(5, (s.z * dist(e)) / s.d)), t.x, t.y));
    } else if (t.z > 1) {
      const p = e.touches[0]; const dx = p.clientX - s.x, dy = p.clientY - s.y;
      if (Math.abs(dx) + Math.abs(dy) > 6) s.moveu = true;
      setT(limitar(t.z, s.ox + dx, s.oy + dy));
    } else if (Math.abs(e.touches[0].clientX - s.x) + Math.abs(e.touches[0].clientY - s.y) > 10) s.moveu = true;
  };
  const fim = (e: React.TouchEvent) => {
    const s = g.current; if (!s) return;
    if (e.touches.length) { inicio(e, true); return; }
    g.current = null;
    if (!s.moveu && t.z === 1) aoToque();
  };
  const passo = (d: number) => setT(limitar(Math.max(1, Math.min(5, Math.round(t.z) + d)), t.x, t.y));
  return (
    <div className="zoomimg">
      <div ref={area} className="zoomimg-area" onTouchStart={(e) => inicio(e, false)} onTouchMove={mover} onTouchEnd={fim} onTouchCancel={() => { g.current = null; }}>
        <img src={src} alt="" draggable={false} style={{ transform: `translate(${t.x}px, ${t.y}px) scale(${t.z})` }} />
      </div>
      <div className="zoomimg-bt">
        <button aria-label="Diminuir o zoom" onClick={() => passo(-1)}>−</button>
        <span className="nivel" aria-label="Zoom">🔍 {Math.round(t.z * 10) / 10}×</span>
        <button aria-label="Aumentar o zoom" onClick={() => passo(1)}>+</button>
      </div>
    </div>
  );
}

/** "09/05/2025" (vazio se a data não veio). */
const dataBr = (iso?: string) => (iso && !isNaN(Date.parse(iso)) ? new Date(iso).toLocaleDateString('pt-BR') : '');
/** Selo da foto, compacto: nome em negrito e contador ("1/3") na primeira linha, a data embaixo. */
function SeloFoto({ nome, data, k, n, cls, aoToque }: { nome: string; data?: string; k: number; n: number; cls: 'ent' | 'sai'; aoToque?: () => void }) {
  const corpo = <><b>{nome}</b>{n > 1 && <i>{k + 1}/{n}</i>}<span>{dataBr(data)}</span></>;
  return aoToque ? <button className={`selo-c ${cls}`} onPointerDown={(e) => e.stopPropagation()} onClick={aoToque}>{corpo}</button> : <span className={`selo-c ${cls}`}>{corpo}</span>;
}

function FotosEntrada({ caminhos, datas, saida, aoFechar }: { caminhos: string[]; datas: string[]; saida: Foto[]; aoFechar: () => void }) {
  const [urls, setUrls] = useState<string[]>([]); const [erro, setErro] = useState('');
  const [i, setI] = useState(0); const [j, setJ] = useState(0); const [su, setSu] = useState('');
  // Cortina (antes e depois): a saída aparece à direita da linha; arrastar revela uma ou outra.
  const [cortina, setCortina] = useState(false); const [x, setX] = useState(50);
  useEffect(() => {
    if (!caminhos.length) return;
    assinar(caminhos).then((u) => setUrls(u)).catch(() => setErro('Sem internet ou sem acesso às fotos da entrada agora.'));
  }, [caminhos]);
  useEffect(() => { let u = ''; const f = saida[j]; if (f) banco.arquivo(f.id).then((b) => { if (b) { u = URL.createObjectURL(b); setSu(u); } }); else setSu(''); return () => { if (u) URL.revokeObjectURL(u); }; }, [j, saida]);
  const arrastar = (e: React.PointerEvent<HTMLDivElement>) => { if (e.type === 'pointerdown') e.currentTarget.setPointerCapture(e.pointerId); else if (!(e.buttons & 1)) return; const r = e.currentTarget.getBoundingClientRect(); setX(Math.max(0, Math.min(100, ((e.clientX - r.left) / r.width) * 100))); };
  return (
    <div className="visu" data-sem-arrasto>
      <div className="visu-topo"><button className="cam-circ" onClick={aoFechar} aria-label="Fechar">✕</button><div className="cam-tit"><b>Entrada × saída</b><span>Tire a foto da saída no mesmo ângulo</span></div>{urls[i] && su ? <button className="cam-circ" onClick={() => setCortina(!cortina)} aria-label={cortina ? 'Lado a lado' : 'Cortina'} title={cortina ? 'Lado a lado' : 'Cortina'}>{cortina ? '▤' : '◧'}</button> : <span className="cam-esp" />}</div>
      {cortina && urls[i] && su ? (
        <div className="cortina" onPointerDown={arrastar} onPointerMove={arrastar}>
          {x > 0 && <div className="camada" style={{ clipPath: `inset(0 ${100 - x}% 0 0)` }}><img src={urls[i]} alt="" draggable={false} /><div className="selo-e"><SeloFoto nome="ENTRADA" data={datas[i]} k={i} n={urls.length} cls="ent" aoToque={urls.length > 1 ? () => setI((i + 1) % urls.length) : undefined} /></div></div>}
          {x < 100 && <div className="camada" style={{ clipPath: `inset(0 0 0 ${x}%)` }}><img src={su} alt="" draggable={false} /><div className="selo-s"><SeloFoto nome="SAÍDA" data={saida[j]?.capturada_em} k={j} n={saida.length} cls="sai" aoToque={saida.length > 1 ? () => setJ((j + 1) % saida.length) : undefined} /></div></div>}
          <span className="linha-c" style={{ left: `${x}%` }} /><span className="puxa" style={{ left: `${x}%` }}>‹ ›</span>
        </div>
      ) : (
      <div className="comparar">
        <div><SeloFoto nome="ENTRADA" data={datas[i]} k={i} n={urls.length} cls="ent" />{urls[i] ? <ImgZoom src={urls[i]} aoToque={() => setI((i + 1) % urls.length)} /> : <p>{erro || (caminhos.length ? 'Carregando…' : 'A entrada não tem foto deste item.')}</p>}</div>
        <div><SeloFoto nome="SAÍDA" data={saida[j]?.capturada_em} k={j} n={saida.length} cls="sai" />{su ? <ImgZoom src={su} aoToque={() => setJ((j + 1) % saida.length)} /> : <p>Sem foto da saída ainda.</p>}</div>
      </div>
      )}
      <p className="cam-dica" style={{ padding: 12 }}>{cortina ? 'Arraste a linha para comparar. Toque no selo para ver outra foto.' : 'Toque na foto para ver a próxima. Abra os dedos ou use + e − para dar zoom; arraste a foto para ver outro canto.'}</p>
    </div>
  );
}

/** Altura do texto aberto ("Ver mais"): o que o texto pede, entre 5 e 14 linhas. */
/** Texto da entrada: até 6 linhas; maior que isso, "Ver mais" abre tudo e o cartão cresce (nada cortado, nada por cima). */
function TextoQueAbre({ rotulo, texto }: { rotulo: string; texto: string }) {
  const el = useRef<HTMLParagraphElement>(null); const [aberto, setAberto] = useState(false); const [longo, setLongo] = useState(false);
  useLayoutEffect(() => { const e = el.current; if (!e) return; const ver = () => { if (!e.classList.contains('todo')) setLongo(e.scrollHeight > e.clientHeight + 2); }; ver(); const o = new ResizeObserver(ver); o.observe(e); return () => o.disconnect(); }, [texto, aberto]);
  return <><p ref={el} className={`ent-t ${aberto ? 'todo' : ''}`}><b className="ent-r">{rotulo}:</b> {texto}</p>{(longo || aberto) && <button className="ver-mais-c" aria-expanded={aberto} onClick={() => setAberto(!aberto)}>{aberto ? 'Ver menos' : 'Ver mais'}</button>}</>;
}

export function TelaItem({ id, itemId, ir, voltar }: { id: string; itemId: string; ir: (t: Tela) => void; voltar: () => void }) {
  const { r, salvar } = useRegistro(id);
  const [cam, setCam] = useState(false);
  const [falar, setFalar] = useState(false);
  const [subs, setSubs] = useState<string[]>([]);
  const [detalhes, setDetalhes] = useState<null | 'campos' | 'componentes' | 'dicas'>(null);
  const [txt, setTxt] = useState<string | null>(null);
  const [ver, setVer] = useState<string | null>(null);
  const [vm, setVm] = useState<FichaVM | null>(null);
  const [numeros, setNumeros] = useState<Record<string, string>>({});
  const [menu, setMenu] = useState(false);
  const [folha, setFolha] = useState<null | 'favoritas' | 'renomear' | 'reordenar-sub' | 'reordenar' | 'excluir' | 'entrada' | 'pecas' | 'repetidas' | 'copiar'>(null);
  const [favs, setFavs] = useState<string[]>([]);
  // Ditado do app inteiro (ditadoApp, 20/12/2026): o microfone segue na troca de tela e para só com 5 s de silêncio.
  const [, redesenharDitado] = useState(0);
  const refTexto = useRef(''); const refMuda = useRef<(p: Partial<Item>) => void>(() => {});
  const [nova, setNova] = useState<{ carregando?: string; erro?: string; res?: RespostaNova; cmp?: RespostaComparacao; modo?: 'descrever' | 'corrigir'; aceitas?: Alteracao[]; marc?: number[] } | null>(null);
  const [sugCl, setSugCl] = useState<{ classificacao: string | null; estrutura: boolean; avaliarFissura?: boolean; reparoLocador: string | null; reparo: string } | null>(null);
  const [pecas, setPecas] = useState<{ entrada: Componente[]; apontamentos: string[]; atuais: { presentes: number; queimadas: number; estado: string; marca: string }[] } | null>(null);
  const [nomeNovo, setNomeNovo] = useState(''); const [subNovo, setSubNovo] = useState(false);
  const pdfE = usePdfDaEntrada(r && r.vistoria.tipo !== 'entrada' ? r.vistoria.agenda_id : null);
  const [maisTexto, setMaisTexto] = useState(false); const [verReparos, setVerReparos] = useState(false); const [verResp, setVerResp] = useState(false);
  const toque = useRef<{ x: number; y: number; h: number } | null>(null);
  useEffect(() => ditadoApp.assinar(() => { redesenharDitado((n) => n + 1); if (ditadoApp.aviso) { setNova({ erro: ditadoApp.aviso }); ditadoApp.aviso = ''; } }), []);
  useEffect(() => {
    ditadoApp.definirDestino({ chave: itemId, texto: () => refTexto.current, aplicar: (t) => { refTexto.current = t; setTxt(t); refMuda.current({ descricao: t }); } });
    return () => ditadoApp.liberar(itemId);
  }, [itemId]);
  const ouvindo = ditadoApp.ouvindoPara(itemId); const parcial = ouvindo ? ditadoApp.parcial : '';
  useEffect(() => { setTxt(null); setVm(null); setSugCl(null); setVerReparos(false); setVerResp(false); window.scrollTo(0, 0); }, [itemId]);
  const it = r?.itens.find((i) => i.id === itemId);
  const am = r?.ambientes.find((a) => a.id === it?.ambiente_id);
  useEffect(() => { if (it && am && r) pdfAcompanha(r.vistoria.agenda_id, am.nome, it.nome); }, [it?.id, am?.nome]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => { if (it) ultimoAmbiente.set(id, it.ambiente_id); }, [id, it?.ambiente_id]); // eslint-disable-line react-hooks/exhaustive-deps
  // Observação do imóvel e termo de comparecimento: só texto e foto, sem comparar com a entrada e sem reparo.
  const registro = r && it ? registroDe(r, it) : null;
  const saida = !!r && tipoEf(r) !== 'entrada' && !registro;
  const estrutura = useMemo(() => (r ? JSON.stringify([r.ambientes.map((a) => [a.id, a.ordem]), r.itens.map((i) => [i.id, i.ordem, i.pai_id])]) : ''), [r]);
  // ficha do item pelas regras do Android
  useEffect(() => {
    if (!it || !am || !r) return;
    dominio<FichaVM>('ficha', { item: it.nome, ambiente: am.nome, ficha: it.ficha, saida, garantia: r.vistoria.garantia, carregar: true, subitem: !!it.pai_id, itemJson: it }).then(setVm).catch(() => setVm(null));
    dominio<{ subitens: string[] }>('ambiente', { nome: am.nome, principal: it.pai_id ? null : it.nome }).then((x) => setSubs(x.subitens)).catch(() => setSubs([]));
  }, [it?.id, it?.nome, am?.nome]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => { if (r) dominio<Record<string, string>>('numeracao', { ambientes: r.ambientes, itens: r.itens }).then(setNumeros).catch(() => {}); }, [estrutura]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => { if (vm) banco.chave<string[]>(`favoritas.${vm.fichaId}`).then((f) => setFavs(f ?? [])); }, [vm?.fichaId]); // eslint-disable-line react-hooks/exhaustive-deps
  if (!r || !it || !am) return <div className="carregando">Abrindo…</div>;
  const texto = txt ?? it.descricao;
  const v = r.vistoria; const eq = r.equipe ?? null; const meuAmb = podeEditar(eq, am.id); const revist = v.tipo === 'revistoria';
  const reaberto = r.refazer?.liberados?.[it.id];
  const aberta = (v.status === 'emAndamento' || !!reaberto) && meuAmb && !(eq && !ehLider(eq) && eq.parte_concluida);
  const ambs = [...r.ambientes].sort((a, b) => a.ordem - b.ordem); const ai = ambs.findIndex((a) => a.id === am.id);
  const doAmb = r.itens.filter((i) => i.ambiente_id === am.id).sort((a, b) => a.ordem - b.ordem); const ii = doAmb.findIndex((i) => i.id === it.id);
  const todos = ambs.flatMap((a) => r.itens.filter((i) => i.ambiente_id === a.id).sort((x, y) => x.ordem - y.ordem)); const ti = todos.findIndex((i) => i.id === it.id);
  const fotos = r.fotos.filter((f) => f.item_id === it.id && !f.oculta);
  const conf = conferirFotos(registro ? '' : texto, fotos.map((f) => f.marcacao), !!it.cantos && !saida);
  const repetidas = gruposRepetidas(fotos.filter((f) => f.midia === 'foto'));
  const fotosEntrada = (it.entrada_item_id && r.entrada_fotos?.[it.entrada_item_id]) || [];
  const datasEntrada = (it.entrada_item_id && r.entrada_fotos_em?.[it.entrada_item_id]) || [];
  const auto = !saida && !!vm && (it.descricao.trim() === '' || it.descricao === vm.frase);
  const cop = (() => { try { return JSON.parse(it.copiloto || '{}') as Record<string, unknown>; } catch { return {}; } })();
  const escritoNova = !!cop.escrito_nova && cop.escrito_nova === it.descricao;
  // ENTRADA nunca leva reparo no texto do item (Tiago, 14/12/2026): o defeito fica, a ordem de reparo sai.
  const muda = (p: Partial<Item>) => {
    if (semReparo && ('reparo' in p || 'classificacao' in p)) { const { reparo: _r, classificacao: _c, ...resto } = p; p = resto; } // ambiente novo: sem reparo
    if (typeof p.descricao === 'string' && tipoSemReparoNoTexto(v.tipo)) {
      const sem = tirarReparoDaEntrada(p.descricao);
      if (sem.removidos.length) { p = { ...p, descricao: sem.texto }; setTxt(sem.texto); }
    }
    return salvar((x) => { Object.assign(x.itens.find((i) => i.id === itemId)!, p); });
  };
  const salvarTexto = async () => { if (txt != null && txt !== it.descricao) await muda({ descricao: txt }); };
  const irPara = async (alvo?: Item) => { await salvarTexto(); if (alvo) ir({ t: 'item', id, item: alvo.id }); };
  const num = (x: Item, k: number) => numeros[x.id] ?? `${ai + 1}.${k + 1}`;

  async function aplicarFicha(novo: FichaVM, eraAuto: boolean) {
    setVm(novo);
    const p: Partial<Item> = { ficha: novo.ficha };
    if (eraAuto && !saida) { p.descricao = novo.frase; setTxt(novo.frase); }
    await muda(p);
  }
  async function definir(campo: string, valor: unknown) {
    const eraAuto = auto || (txt ?? it!.descricao).trim() === '';
    const novo = await dominio<FichaVM>('ficha', { item: it!.nome, ambiente: am!.nome, ficha: vm?.ficha ?? it!.ficha, saida, garantia: v.garantia, subitem: !!it!.pai_id, itemJson: it, definir: { id: campo, valor } });
    await aplicarFicha(novo, eraAuto);
  }
  refTexto.current = texto; refMuda.current = muda;
  async function mudarComponentes(lista: Componente[]) {
    const eraAuto = auto || texto.trim() === '';
    const c = await dominio<{ ficha: string; texto: string | null }>('componentes', { ficha: vm?.ficha ?? it!.ficha, lista, texto });
    const novo = await dominio<FichaVM>('ficha', { item: it!.nome, ambiente: am!.nome, ficha: c.ficha, saida, garantia: v.garantia, subitem: !!it!.pai_id, itemJson: it });
    setVm(novo);
    const t = eraAuto ? novo.frase : c.texto ?? texto;
    if (!saida) setTxt(t);
    await muda({ ficha: novo.ficha, ...(saida ? {} : { descricao: t }) });
  }
  async function addSub(nome: string) {
    const novo = novoItem(am!.id, nomeNumerado(nome, doAmb.map((i) => i.nome)), it!.ordem + 0.5, { subitem: 1, pai_id: it!.pai_id ?? it!.id, extra: 1 });
    await salvarTexto();
    await salvar((x) => { x.itens.push(novo); x.itens.filter((i) => i.ambiente_id === am!.id).sort((a, b) => a.ordem - b.ordem).forEach((i, k) => { i.ordem = k; }); });
    ir({ t: 'item', id, item: novo.id });
  }
  function alternarDitado() {
    ditadoApp.definirDestino({ chave: itemId, texto: () => refTexto.current, aplicar: (t) => { refTexto.current = t; setTxt(t); refMuda.current({ descricao: t }); } });
    ditadoApp.tocar();
  }
  async function chamarNova(modo: 'descrever' | 'corrigir') {
    await salvarTexto(); setNova({ carregando: modo === 'descrever' ? 'A Nova está olhando as fotos…' : 'A Nova está revisando o texto…', modo });
    try {
      const res = await pedirNova({ modo, tipoVistoria: v.tipo, ambiente: am!.nome, item: it!.nome, quantidade: it!.quantidade, pintura: it!.pintura, estado: it!.estado, textoAtual: texto, fotos, agendaId: v.agenda_id, garantia: v.garantia,
        fichaId: vm?.fichaId, camposEsperados: vm?.campos.map((c) => c.rotulo), ficha: vm?.respostas });
      setNova({ res, modo, aceitas: [] });
    } catch (e) {
      // sem internet: o corretor do próprio app (mesmas regras do Android)
      if (modo === 'corrigir') { try { const l = await dominio<{ texto: string; alteracoes: string[]; avisos: string[] }>('corrigir', { texto }); setNova({ res: { texto: l.texto, alteracoes: l.alteracoes.map((a) => ({ de: a, para: '', motivo: 'correção do app (sem internet)', tipo: 'escrita' })), avisos: [...l.avisos, `${(e as Error).message} Usei o corretor do app.`] }, modo, aceitas: [] }); return; } catch { /* segue */ } }
      setNova({ erro: (e as Error).message });
    }
  }
  async function comparar() {
    await salvarTexto(); setNova({ carregando: 'A Nova está comparando a entrada com a saída…' });
    try {
      const cmp = await compararNova({ ambiente: am!.nome, item: it!.nome, textoEntrada: it!.entrada_texto, textoSaida: texto, situacao: it!.situacao, fotosSaida: fotos });
      setNova({ cmp, marc: cmp.pendencias.map((_, k) => k) });
    } catch (e) { setNova({ erro: (e as Error).message }); }
  }
  async function sugerirClassificacao(t: string) {
    if (!saida || !t.trim()) { setSugCl(null); return; }
    // Responsável (Tiago, 24/12/2026): o sistema sugere pelo texto e já deixa marcado; o vistoriador troca se precisar.
    // Nunca passa por cima do que ele escolheu, e fissura em alvenaria continua só como aviso, para ele avaliar.
    try {
      const x = await dominio<NonNullable<typeof sugCl>>('classificar', { texto: t, item: it!.nome }); setSugCl(x);
      const alterado = it!.situacao === 'alterado' || it!.situacao === 'reprovado';
      if (alterado && !it!.classificacao && x.classificacao && !x.avaliarFissura && !semReparo) await muda({ classificacao: x.classificacao });
    } catch { /* */ }
  }
  async function abrirPecas() {
    const ent = todosEntrada();
    const x = await dominio<{ entrada: Componente[]; apontamentos: string[] }>('pecasSaida', { fichaEntrada: ent, pecas: [], item: it!.nome });
    setPecas({ ...x, atuais: x.entrada.map((c) => ({ presentes: c.quantidade, queimadas: c.queimadas ?? 0, estado: c.estado ?? '', marca: c.marca ?? '' })) }); setFolha('pecas');
  }
  const todosEntrada = () => { try { return (JSON.parse(it!.copiloto || '{}') as { ficha_entrada?: string }).ficha_entrada ?? '{}'; } catch { return '{}'; } };
  async function mudarPeca(k: number, p: Partial<{ presentes: number; queimadas: number; estado: string; marca: string }>) {
    if (!pecas) return; const atuais = pecas.atuais.map((a, i) => (i === k ? { ...a, ...p } : a));
    const x = await dominio<{ entrada: Componente[]; apontamentos: string[] }>('pecasSaida', { fichaEntrada: todosEntrada(), pecas: atuais, item: it!.nome });
    setPecas({ ...x, atuais });
  }
  async function guardarFav(lista: string[]) { setFavs(lista); if (vm) await banco.guardarChave(`favoritas.${vm.fichaId}`, lista); }
  async function mover(lista: Item[], k: number, d: number) {
    const n = [...lista]; const [x] = n.splice(k, 1); n.splice(k + d, 0, x); const ordem = new Map(n.map((y, i) => [y.id, i]));
    await salvar((reg) => {
      const doA = reg.itens.filter((i) => i.ambiente_id === am!.id).sort((a, b) => a.ordem - b.ordem);
      const pos = (i: Item) => (ordem.has(i.id) ? ordem.get(i.id)! : -1);
      // principais na nova ordem, cada um seguido dos seus subitens
      const princ = doA.filter((i) => !i.pai_id); const subsDe = (pid: string) => doA.filter((i) => i.pai_id === pid);
      const principais = lista[0]?.pai_id ? princ : [...princ].sort((a, b) => pos(a) - pos(b));
      let o = 0; for (const pr of principais) { pr.ordem = o++; const ss = subsDe(pr.id); const ord = lista[0]?.pai_id === pr.id ? [...ss].sort((a, b) => pos(a) - pos(b)) : ss; for (const sx of ord) sx.ordem = o++; }
    });
  }
  const travado = itemDaEntrada(r, it);
  // Item da entrada que veio em branco (sem texto e sem foto) pode ser excluído na saída (Tiago, 27/12/2026).
  const entradaEmBranco = travado && !(it.entrada_texto ?? '').trim() && !fotosEntrada.length;
  /** Sem alteração (ou aprovado) encerra o item num toque e vai ao próximo. Sem foto ainda, fica: a foto comprova. */
  async function encerrar(situacao: 'igual' | 'aprovado') {
    await muda({ situacao, reparo: '', classificacao: '' });
    if (fotos.length && todos[ti + 1]) ir({ t: 'item', id, item: todos[ti + 1].id });
  }
  const subsLivres = subs.filter((n) => !doAmb.some((i) => i.nome === n)).slice(0, 12);
  const campoPintura = !saida ? vm?.campos.find((c) => c.id === 'pintura' && c.tipo === 'escolha') : undefined;
  const semReparo = !!am && ambienteNovoSemReparo(r, am);
  const principais = doAmb.filter((i) => !i.pai_id); const meusSubs = doAmb.filter((i) => i.pai_id === (it.pai_id ?? it.id));
  const outrosIguais = r.itens.filter((i) => i.id !== it.id && i.nome.replace(/\s+\d+$/, '') === it.nome.replace(/\s+\d+$/, '') && i.ficha && i.ficha !== '{}');
  // Arrastar para o lado troca de item (e de ambiente, no fim da lista), como no Android.
  const aoTocar = (e: React.TouchEvent) => {
    const t = e.touches[0]; const el = e.target as HTMLElement;
    const preso = e.touches.length > 1 || !!el.closest('textarea, input, select, canvas, video, .folha, .folha-fundo, .dialogo, .cam, .tira, .chips, .rolar-x, [data-sem-arrasto]');
    let rola = false; for (let n: HTMLElement | null = el; n && n !== e.currentTarget; n = n.parentElement) if (n.scrollWidth > n.clientWidth + 4 && /(auto|scroll)/.test(getComputedStyle(n).overflowX)) { rola = true; break; }
    toque.current = preso || rola ? null : { x: t.clientX, y: t.clientY, h: Date.now() };
  };
  const aoSoltar = (e: React.TouchEvent) => {
    const i = toque.current; toque.current = null; if (!i) return;
    const t = e.changedTouches[0]; const dx = t.clientX - i.x; const dy = t.clientY - i.y;
    if (Math.abs(dx) < 70 || Math.abs(dx) < Math.abs(dy) * 2 || Date.now() - i.h > 700) return;
    const alvo = dx < 0 ? todos[ti + 1] : todos[ti - 1]; if (alvo) irPara(alvo);
  };
  return (
    <div className="pag com-baixo" onTouchStart={aoTocar} onTouchEnd={aoSoltar}>
      <header className="barra">
        <button className="redondo" onClick={async () => { await salvarTexto(); voltar(); }} aria-label="Voltar"><Icone n="voltar" /></button>
        <div className="barra-t"><b>{it.nome}</b><span className="c-azul">{num(it, ii)} · {am.nome}{registro ? '' : ` · ${ii + 1} de ${doAmb.length}`}</span></div>
        <span className="nav2"><button disabled={ti <= 0} onClick={() => irPara(todos[ti - 1])} aria-label="Item anterior"><Icone n="esq" /></button><button disabled={ti >= todos.length - 1} onClick={() => irPara(todos[ti + 1])} aria-label="Próximo item"><Icone n="dir" /></button>
          {aberta && <button className="tres" onClick={() => setMenu(true)} aria-label="Mais opções"><Icone n="pontos" /></button>}</span>
      </header>
      <div className="pontos">{doAmb.map((x, k) => <span key={x.id} className={k === ii ? 'at' : r.fotos.some((f) => f.item_id === x.id && !f.oculta) || x.descricao ? 'ok' : ''} />)}</div>
      {reaberto && <div className="faixa aviso"><b>O escritório pediu para refazer:</b> {reaberto}</div>}
      {saida && <div className="cartao entrada"><TextoQueAbre key={it.id} rotulo={revist ? 'Origem' : 'Entrada'} texto={it.entrada_texto || (pdfE.tem ? 'está no PDF.' : it.extra ? 'não consta. Item adicionado na vistoria.' : `sem texto na ${revist ? 'origem' : 'entrada'}.`)} />
        {(fotosEntrada.length > 0 || pdfE.tem || !it.extra) && <span className="ent-l">
          {(fotosEntrada.length > 0 || (!pdfE.tem && !it.extra)) && <button className="lnk ent-f" onClick={() => setFolha('entrada')}>{fotosEntrada.length ? `${fotosEntrada.length} ${fotosEntrada.length === 1 ? 'foto' : 'fotos'} ›` : 'sem fotos'}</button>}
          {pdfE.tem && v.agenda_id && <PdfInicial agendaId={v.agenda_id} tipo={v.tipo} endereco={v.endereco} className="lnk ent-f" rotulo="Ver no PDF ›" icone={false} ambiente={am.nome} item={it.nome} />}</span>}
        <TiraEntrada caminhos={fotosEntrada} abrir={() => setFolha('entrada')} /></div>}
      <div className="texto-item">
        {saida && <div className="seg-saida">
          {revist ? <>
            <button disabled={!aberta} className={it.situacao === 'aprovado' ? 'sel igual' : ''} onClick={() => encerrar('aprovado')}><Icone n="ok" t={18} />Aprovado</button>
            <button disabled={!aberta} className={it.situacao === 'reprovado' ? 'sel alterado' : ''} onClick={() => muda({ situacao: 'reprovado' })}><Icone n="alerta" t={18} />Reprovado</button>
          </> : <>
            <button disabled={!aberta} className={it.situacao === 'igual' ? 'sel igual' : ''} onClick={() => encerrar('igual')}><Icone n="ok" t={18} />Sem alteração</button>
            <button disabled={!aberta} className={it.situacao === 'alterado' ? 'sel alterado' : ''} onClick={() => muda({ situacao: 'alterado' })}><Icone n="alerta" t={18} />Com alteração</button>
          </>}
        </div>}
        {(!saida || it.situacao === 'alterado' || it.situacao === 'reprovado' || it.situacao === 'novo') && <div className="txt-caixa">
          <div className="cresce" data-v={`${texto} `}><textarea rows={2} disabled={!aberta} value={texto} onChange={(e) => setTxt(e.target.value)} onBlur={async () => { await salvarTexto(); sugerirClassificacao(texto); }}
            placeholder={registro === 'termo' ? 'Quem compareceu à vistoria: nome e em nome de quem' : registro ? 'O que precisa ficar registrado sobre o imóvel' : revist ? 'O que ainda falta? Ex.: pintura com manchas, refazer a pintura' : saida ? 'O que mudou? Ex.: com manchas de sujeira, fazer pintura' : 'Material, cor, estado e o que tem neste item'} /></div>
          {palavraDePreenchimento(texto) && <p className="faixa ruim" style={{ margin: '6px 0 0' }}>"{texto.trim()}" não descreve o item. Escreva material, cor e estado: com esse texto a vistoria não conclui.</p>}
          {registro === 'termo' && aberta && !texto.trim() && <div className="chips" style={{ marginTop: 8 }}>{frasesDoTermo(new Date()).map(([k, t]) => <button key={k} className="chip" onClick={async () => { setTxt(t); await muda({ descricao: t }); }}>{k}</button>)}</div>}
          {parcial && <p className="parcial">{parcial}…</p>}
          {aberta && <div className="txt-ferr">
            <button className={ouvindo ? 'ouvindo' : ''} onClick={alternarDitado}><Icone n="mic" t={16} cor={ouvindo ? '#fff' : undefined} />{ouvindo ? 'Parar' : 'Ditar'}</button>
            <button className="nova" title="Nova: corrigir o texto" onClick={() => (texto.trim() ? chamarNova('corrigir') : setNova({ erro: 'Escreva ou dite o texto primeiro. A Nova corrige a escrita e confere com as fotos.' }))}>Corrigir</button>
            {!saida && !registro && <button onClick={async () => { await salvarTexto(); setDetalhes('campos'); }}>Detalhes</button>}
            {saida && <button className="nova" title="Nova: comparar com a entrada" onClick={comparar}>Comparar</button>}
            {!registro && <button onClick={() => setMaisTexto(true)}>Mais</button>}
          </div>}
        </div>}
        {escritoNova && aberta && <div className="faixa-nova"><span><Icone n="brilho" t={16} cor="var(--laranja)" /> Escrito pela Nova. Confira o texto.</span>
          <span><button onClick={() => muda({ copiloto: JSON.stringify({ ...cop, escrito_nova: '' }) })}>Conferi</button><button onClick={async () => { setTxt(''); await muda({ descricao: '', copiloto: JSON.stringify({ ...cop, escrito_nova: '' }) }); }}>Apagar</button></span></div>}
        {saida && (it.situacao === 'igual' || it.situacao === 'aprovado') && <p className="pq claro">{it.situacao === 'igual' ? 'Devolvido conforme a entrada.' : 'Reparo feito: APROVADO.'} Fotografe para comprovar.</p>}
        {maisTexto && <div className="folha-fundo" onClick={() => setMaisTexto(false)}><div className="folha" onClick={(e) => { e.stopPropagation(); }} data-sem-arrasto>
          <span className="puxador" /><h3>{it.nome}</h3>
          {!saida && <button className="linha-op" onClick={() => { setMaisTexto(false); if (fotos.some((f) => f.midia === 'foto')) chamarNova('descrever'); else setNova({ erro: 'Tire ao menos uma foto do item: a Nova descreve pelo que aparece nas fotos.' }); }}><Icone n="brilho" />Descrever pelas fotos</button>}
          {saida && todosEntrada() !== '{}' && <button className="linha-op" onClick={() => { setMaisTexto(false); abrirPecas(); }}><Icone n="ok" />Conferir peças</button>}
          <button className="linha-op" onClick={() => { setMaisTexto(false); setFolha('favoritas'); }}><Icone n="etiqueta" />Frases favoritas{favs.length ? ` · ${favs.length}` : ''}</button>
          {!saida && !auto && vm?.frase && texto.trim() !== vm.frase && <button className="linha-op" onClick={async () => { setMaisTexto(false); setTxt(vm.frase); await muda({ descricao: vm.frase }); }}><Icone n="sync" />Voltar ao texto dos campos</button>}
          {<button className="linha-op" onClick={() => { setMaisTexto(false); setNomeNovo(''); setSubNovo(true); setFolha('renomear'); }}><Icone n="mais" />Adicionar subitem</button>}
          {saida && subsLivres.length > 0 && <><h4 className="rot">SUBITENS COMUNS</h4><div className="chips">{subsLivres.map((n) => <button key={n} className="chip" onClick={() => { setMaisTexto(false); addSub(n); }}>{n}</button>)}</div></>}
        </div></div>}
        {semReparo && !registro && <p className="pq claro">Ambiente novo, criado só para descrever a alteração. Não leva reparo.</p>}
        {saida && !it.situacao && <p className="pq claro">Compare com a {revist ? 'origem' : 'entrada'} e escolha.</p>}
        {saida && it.classificacao && <p className="mono claro pq">{ARTIGO[it.classificacao]}</p>}
        {eq && !meuAmb && <div className="faixa aviso">Este ambiente {donoDe(eq, am.id) ? 'está com outro colega' : 'está livre: pegue-o na lista de ambientes'}. Aqui é só para ver.</div>}
      </div>
      {registro === 'termo' && <p className="pq apagado">Fotografe o termo assinado. O texto e a foto saem na vistoria.</p>}
      {campoPintura && !registro && aberta && <div className="cartao pint"><span className="rot-l">{campoPintura.rotulo}</span><Campo c={campoPintura} fichaId={vm!.fichaId} item={it.nome} definir={(x) => definir('pintura', x)} /></div>}
      {saida && !semReparo && (it.situacao === 'alterado' || it.situacao === 'reprovado') && (<>
        <div className="cartao pint"><span className="rot-l">{it.classificacao === 'manutencao' ? 'Reparo · a cargo do locador' : 'Reparo'}</span>
          {sugCl?.reparo && !it.reparo && aberta && !REPAROS_COMUNS.includes(sugCl.reparo) && <button className="chip azul" onClick={() => muda({ reparo: sugCl.reparoLocador ?? sugCl.reparo })}>Sugestão: {sugCl.reparoLocador ?? sugCl.reparo}</button>}
          <div className="chips">{[...REPAROS_COMUNS, ...(it.reparo && !REPAROS_COMUNS.includes(it.reparo) && !verReparos ? [it.reparo] : []), ...(verReparos ? [...new Set([...REPAROS, ...(it.reparo ? [it.reparo] : [])])].filter((e) => !REPAROS_COMUNS.includes(e)) : [])].map((e) => <button key={e} disabled={!aberta} className={`chip ${it.reparo === e ? 'sel' : ''}`} onClick={() => muda({ reparo: it.reparo === e ? '' : e })}>{REPAROS_COMUNS.includes(e) ? e.replace('Fazer ', '').replace(/^./, (c) => c.toUpperCase()) : e}</button>)}
            <button className="chip azul" aria-expanded={verReparos} onClick={() => setVerReparos(!verReparos)}>{verReparos ? 'Menos' : 'Outros ›'}</button></div></div>
        <div className="cartao pint">
          <div className="linha"><span><b>Responsável: {RESPONSAVEL[it.classificacao]?.[0] ?? 'a definir'}</b><small className="apagado resp-a">{it.classificacao ? `${RESPONSAVEL[it.classificacao]?.[1] ?? it.classificacao}${sugCl?.classificacao === it.classificacao ? ' · sugerido pelo texto' : ''}` : 'escolha quem responde pelo reparo'}</small></span>
            {aberta && <button className="lnk" aria-expanded={verResp} onClick={() => setVerResp(!verResp)}>{verResp ? 'Fechar' : it.classificacao ? 'Trocar' : 'Escolher'}</button>}</div>
          {verResp && <div className="chips">{CLASSIFICACOES.map(([k, e]) => <button key={k} disabled={!aberta} className={`chip ${it.classificacao === k ? (k === 'dano' ? 'sel ruim' : 'sel') : ''}`} onClick={() => { setVerResp(false); muda({ classificacao: it.classificacao === k ? '' : k }); }}>{e}</button>)}</div>}
          {sugCl?.avaliarFissura && !it.classificacao && aberta && <div className="aviso-l"><Icone n="alerta" t={16} /> A avaliar: fissura em alvenaria. Veja a entrada e as fotos: se for movimentação da construção, escolha "A cargo do locador"; se foi causada no uso, escolha "Dano · cobrar".</div>}
        </div>
      </>)}
      <div className="cartao fotos-item2">
        {fotos.length ? <div className="tira">{fotos.map((f) => <Mini key={f.id} id={f.id} f={f} abrir={() => setVer(f.id)} />)}</div>
          : <span className="linha-ic apagado"><Icone n="camera" t={18} cor="var(--laranja)" />{saida ? 'Nenhuma foto da saída ainda' : 'Nenhuma foto ainda'}</span>}
        <div className="avisos-f">
          {conf.exigeCantos && fotos.length > 0 && conf.cantosFeitos < 4 && <div>Fotos em X: {conf.cantosFeitos} de 4 cantos</div>}
          {conf.faltamFotos.length > 0 && <div>Falta a foto: <b>{conf.faltamFotos.map(nomeCitado).join(', ')}</b></div>}
          {conf.faltaNoTexto.length > 0 && <div>Falta no texto: <b>{conf.faltaNoTexto.map(nomeCitado).join(', ')}</b></div>}
          {repetidas.length > 0 && <button onClick={() => setFolha('repetidas')}>{repetidas.reduce((a, g) => a + g.length - 1, 0)} foto(s) repetida(s): ver ›</button>}
          {(vm?.coerencia ?? []).map((a) => <div key={a}>{a}</div>)}
        </div>
      </div>
      <div className="cartao amb aberto-a lista-i">
        <h4>{am.nome}</h4>
        {doAmb.map((x, k) => {
          const nf = r.fotos.filter((f) => f.item_id === x.id && !f.oculta).length;
          return (
            <button key={x.id} className={`linha-item ${x.id === it.id ? 'at' : ''} ${x.pai_id ? 'sub' : ''}`} onClick={() => irPara(x)}>
              <i className={`ponto ${itemPronto(r, x) ? 'ok' : nf || x.descricao ? 'meio-p' : ''}`} /><span className="mono">{num(x, k)}</span><b>{x.nome}</b>
              {saida && x.situacao ? <span className={x.situacao === 'alterado' || x.situacao === 'reprovado' ? 'c-ruim' : 'c-ok'}>{{ alterado: 'com alteração', igual: 'sem alteração', aprovado: 'aprovado', reprovado: 'reprovado', novo: 'item novo' }[x.situacao] ?? x.situacao}</span>
                : x.descricao ? <span className="txt">{x.descricao}</span> : <i className="falta">{registroDe(r, x) ? 'em branco' : tipoEf(r) !== 'entrada' ? 'a verificar' : 'falta descrever'}</i>}
              {nf > 0 && <span className="nf"><Icone n="camera" t={13} />{nf}</span>}
            </button>
          );
        })}
        {/* Fala o ambiente inteiro sem voltar à tela Vistoria (Tiago, 01/01/2027). */}
        {aberta && !['saida', 'revistoria'].includes(tipoEf(r)) && doAmb.some((x) => !registroDe(r, x)) && <button className="lnk mais-item" onClick={() => { ditadoApp.parar(); setFalar(true); void salvarTexto().then(() => setTxt(null)); }}><Icone n="mic" t={18} />Falar o ambiente</button>}
      </div>
      {falar && <FalarAmbiente r={r} am={am} salvar={salvar} aoFechar={() => setFalar(false)} />}
      {aberta && <BotaoBaixo onClick={async () => { await salvarTexto(); setCam(true); }}><Icone n="camera" />Fotografar{fotos.length ? ` (${fotos.length})` : ''}</BotaoBaixo>}

      {menu && <div className="folha-fundo" onClick={() => setMenu(false)}><div className="menu-pop" onClick={(e) => e.stopPropagation()}>
        <button onClick={() => { setMenu(false); setFolha('favoritas'); }}>Frases favoritas</button>
        {!travado && <button onClick={() => { setMenu(false); setNomeNovo(it.nome); setSubNovo(false); setFolha('renomear'); }}>Renomear item</button>}
        {outrosIguais.length > 0 && !saida && <button onClick={() => { setMenu(false); setFolha('copiar'); }}>Copiar de outro ambiente</button>}
        {meusSubs.length > 1 && <button onClick={() => { setMenu(false); setFolha('reordenar-sub'); }}>Reordenar subitens</button>}
        {!travado && !ambienteDaEntrada(r, am) && <button onClick={() => { setMenu(false); setFolha('reordenar'); }}>Reordenar itens do ambiente</button>}
        {(!travado || entradaEmBranco) && <button className="c-ruim" onClick={() => { setMenu(false); setFolha('excluir'); }}>Excluir item</button>}
        {travado && <p className="pq apagado" style={{ padding: '8px 12px' }}>Este item vem da entrada e não pode ser renomeado, reordenado nem apagado. Registre a alteração nele ou adicione um subitem.</p>}
      </div></div>}

      {folha === 'favoritas' && <div className="folha-fundo" onClick={() => setFolha(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>Frases favoritas · {it.nome}</h3><p className="pq apagado">Toque para usar. Use o ✕ para apagar.</p>
        {favs.map((f) => <div key={f} className="fav"><button onClick={async () => { setTxt(f); await muda({ descricao: f }); setFolha(null); }}>{f}</button><button className="lnk" onClick={() => guardarFav(favs.filter((x) => x !== f))} aria-label="Apagar frase">✕</button></div>)}
        <button className="grande claro" disabled={!texto.trim() || favs.includes(texto.trim())} onClick={() => guardarFav([texto.trim(), ...favs].slice(0, 20))}>☆ Guardar texto atual</button>
      </div></div>}
      {folha === 'renomear' && <div className="folha-fundo centro" onClick={() => setFolha(null)}><div className="dialogo" onClick={(e) => e.stopPropagation()}>
        {(() => { const sub = subNovo; return (<>
          <h2>{sub ? 'Nome do subitem' : 'Renomear item'}</h2>
          <input autoFocus value={nomeNovo} onChange={(e) => setNomeNovo(e.target.value)} />
          <div className="linha"><button className="bt-lar" onClick={() => setFolha(null)}>Cancelar</button><button className="bt-lar" disabled={!nomeNovo.trim()} onClick={async () => {
            const n = await dominio<string>('nome', { nome: nomeNovo.trim() }).catch(() => nomeNovo.trim()); setFolha(null);
            if (sub) await addSub(n); else await salvar((x) => { x.itens.find((i) => i.id === itemId)!.nome = n; x.fotos.forEach((f) => { if (f.item_id === itemId) f.item = n; }); }, `Renomear ${it.nome}`);
          }}>{sub ? 'Adicionar' : 'Renomear'}</button></div></>); })()}
      </div></div>}
      {(folha === 'reordenar' || folha === 'reordenar-sub') && (() => { const lista = folha === 'reordenar' ? principais : meusSubs; return (
        <div className="folha-fundo" onClick={() => setFolha(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
          <span className="puxador" /><h3>{folha === 'reordenar' ? `Itens de ${am.nome}` : 'Subitens'}</h3>
          {lista.map((x, k) => <div key={x.id} className="linha ordem"><b>{x.nome}</b><span><button disabled={k === 0} onClick={() => mover(lista, k, -1)} aria-label="Subir">↑</button><button disabled={k === lista.length - 1} onClick={() => mover(lista, k, 1)} aria-label="Descer">↓</button></span></div>)}
          <button className="grande marinho" onClick={() => setFolha(null)}>Pronto</button>
        </div></div>); })()}
      {folha === 'excluir' && <div className="folha-fundo centro" onClick={() => setFolha(null)}><div className="dialogo" onClick={(e) => e.stopPropagation()}>
        <h2>Excluir {it.nome}?</h2><p>O texto{fotos.length ? ` e ${fotos.length} foto(s)` : ''} deste item{meusSubs.length && !it.pai_id ? ' e os subitens dele' : ''} saem da vistoria. Dá para desfazer na tela dos ambientes.</p>
        <div className="linha"><button className="bt-lar" onClick={() => setFolha(null)}>Cancelar</button><button className="bt-lar c-ruim" onClick={async () => {
          const ids = new Set([it.id, ...(it.pai_id ? [] : r.itens.filter((i) => i.pai_id === it.id).map((i) => i.id))]);
          await salvar((x) => { x.itens = x.itens.filter((i) => !ids.has(i.id)); x.fotos.forEach((f) => { if (ids.has(f.item_id)) f.oculta = 1; }); }, `Excluir ${it.nome}`);
          voltar();
        }}>Excluir</button></div>
      </div></div>}
      {folha === 'copiar' && <div className="folha-fundo" onClick={() => setFolha(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>Copiar de outro ambiente</h3><p className="pq apagado">Copia material, pintura, cor e acabamento. Defeitos e componentes ficam de fora.</p>
        {outrosIguais.map((o) => <button key={o.id} className="comp-l" onClick={async () => {
          const f = await dominio<string>('copiar', { ficha: vm?.ficha ?? it.ficha, origem: o.ficha });
          const novo = await dominio<FichaVM>('ficha', { item: it.nome, ambiente: am.nome, ficha: f, saida, garantia: v.garantia, subitem: !!it.pai_id, itemJson: it });
          await aplicarFicha(novo, true); setFolha(null);
        }}><b>{r.ambientes.find((a) => a.id === o.ambiente_id)?.nome} › {o.nome}</b><span className="txt">{o.descricao}</span></button>)}
      </div></div>}
      {folha === 'entrada' && <FotosEntrada caminhos={fotosEntrada} datas={datasEntrada} saida={fotos.filter((f) => f.midia === 'foto')} aoFechar={() => setFolha(null)} />}
      {folha === 'repetidas' && <div className="folha-fundo" onClick={() => setFolha(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>Fotos iguais</h3><p className="pq apagado">Mesmo ângulo, quase a mesma imagem. Fica a mais nítida de cada grupo.</p>
        {repetidas.map((g, k) => { const melhor = representante(g); return <div key={k} className="tira">{g.map((f) => <span key={f.id} className={f.id === melhor.id ? 'melhor' : 'pior'}><Mini id={f.id} f={f} abrir={() => { setFolha(null); setVer(f.id); }} /></span>)}</div>; })}
        {aberta && <button className="grande laranja" onClick={async () => { const fora = new Set(repetidas.flatMap((g) => { const m = representante(g); return g.filter((f) => f.id !== m.id).map((f) => f.id); })); await salvar((x) => { x.fotos.forEach((f) => { if (fora.has(f.id)) f.oculta = 1; }); }, 'Tirar fotos repetidas'); setFolha(null); }}>Ficar só com a melhor de cada</button>}
        <button className="grande claro" onClick={() => setFolha(null)}>Manter todas</button>
      </div></div>}
      {folha === 'pecas' && pecas && <div className="folha-fundo" onClick={() => setFolha(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>Conferir peças · {it.nome}</h3><p className="pq apagado">O que a entrada registrou. Ajuste o que está diferente na saída.</p>
        {!pecas.entrada.length && <p className="pq">A entrada não registrou peças neste item.</p>}
        {pecas.entrada.map((c, k) => <div key={k} className="cartao pq">
          <b>{c.quantidade} {c.nome}{c.estado ? ` · ${c.estado}` : ''}{c.marca ? ` · ${c.marca}` : ''}</b>
          <div className="linha cont-l"><span>Presentes</span><span className="qtd pq"><button disabled={pecas.atuais[k].presentes <= 0} onClick={() => mudarPeca(k, { presentes: pecas.atuais[k].presentes - 1 })}>−</button><b>{pecas.atuais[k].presentes}</b><button disabled={pecas.atuais[k].presentes >= c.quantidade} onClick={() => mudarPeca(k, { presentes: pecas.atuais[k].presentes + 1 })}>+</button></span></div>
          {(c.lampadas ?? 0) > 0 && <div className="linha cont-l"><span>Lâmpadas queimadas</span><span className="qtd pq"><button disabled={pecas.atuais[k].queimadas <= 0} onClick={() => mudarPeca(k, { queimadas: pecas.atuais[k].queimadas - 1 })}>−</button><b>{pecas.atuais[k].queimadas}</b><button onClick={() => mudarPeca(k, { queimadas: pecas.atuais[k].queimadas + 1 })}>+</button></span></div>}
          <div className="chips">{['novo', 'em bom estado', 'com desgastes', 'danificado'].map((e) => <button key={e} className={`chip ${pecas.atuais[k].estado === e ? (e === 'danificado' ? 'sel ruim' : 'sel') : ''}`} onClick={() => mudarPeca(k, { estado: e })}>{e}</button>)}</div>
        </div>)}
        {pecas.apontamentos.length > 0 && <><h4 className="rot">APONTAMENTOS</h4>{pecas.apontamentos.map((a) => <div key={a} className="aviso-l">{a}</div>)}
          {aberta && <button className="grande laranja" onClick={async () => { const t = juntarDitado(texto, pecas.apontamentos.join('; ')); setTxt(t); await muda({ descricao: t, situacao: revist ? 'reprovado' : 'alterado' }); setFolha(null); sugerirClassificacao(t); }}>Levar para o texto</button>}</>}
        <button className="grande claro" onClick={() => setFolha(null)}>Fechar</button>
      </div></div>}

      {detalhes && vm && <DetalhesSheet vm={vm} nomeItem={it.nome} quantidade={it.quantidade} abaInicial={detalhes} mudarQtd={(n) => muda({ quantidade: n })} definir={definir} mudarComponentes={mudarComponentes} aoFechar={() => setDetalhes(null)}
        texto={texto} subitens={aberta ? { sugestoes: subsLivres, adicionar: (n) => { setDetalhes(null); addSub(n); }, outro: () => { setDetalhes(null); setNomeNovo(''); setSubNovo(true); setFolha('renomear'); } } : undefined} />}
      {ver && <Visualizador fotos={fotos} inicial={ver} texto={texto} exigeCantos={!!it.cantos && !saida} editavel={aberta} aoFechar={() => setVer(null)}
        aoMarcar={(f, m) => salvar((x) => { const y = x.fotos.find((z) => z.id === f.id); if (y) y.marcacao = m; x.enviado_hash = null; })}
        aoApagar={(f) => salvar((x) => { const y = x.fotos.find((z) => z.id === f.id); if (y) y.oculta = 1; }, `Apagar foto de ${it.nome}`)}
        aoEditar={async (f, jpeg, mini) => {
          const nf = await guardarFoto(id, it.id, it.nome, am.nome, { blob: jpeg, mini, lente: f.lente, largura: 0, altura: 0 });
          nf.origem = 'edicao'; nf.origem_id = f.id; nf.marcacao = f.marcacao; nf.capturada_em = f.capturada_em; nf.nitidez = f.nitidez; nf.hash = f.hash;
          await salvar((x) => { x.fotos.push(nf); const y = x.fotos.find((z) => z.id === f.id); if (y) y.oculta = 1; }); setVer(nf.id);
        }} />}
      {nova && (
        <div className="folha-fundo" onClick={() => !nova.carregando && setNova(null)}>
          <div className="folha alta" onClick={(e) => e.stopPropagation()}>
            <span className="puxador" /><h3><Icone n="brilho" cor="var(--laranja)" /> Nova{nova.cmp ? ' · entrada × saída' : ''}</h3>
            {nova.carregando && <p className="carregando">{nova.carregando}</p>}
            {nova.erro && <><div className="faixa ruim">{nova.erro}</div><button className="grande marinho" onClick={() => setNova(null)}>Fechar</button></>}
            {nova.cmp && (() => { const c = nova.cmp!; const marc = nova.marc ?? []; return (<>
              {!c.pendencias.length && <p className="c-ok">Nenhuma diferença encontrada em relação à entrada.</p>}
              {c.pendencias.map((p, k) => { const sel = marc.includes(k); return (
                <button key={k} className="nova-alt" style={{ width: '100%', textAlign: 'left', background: sel ? 'var(--ok-suave)' : 'var(--painel)' }} onClick={() => setNova({ ...nova, marc: sel ? marc.filter((x) => x !== k) : [...marc, k] })}>
                  {sel ? '☑' : '☐'} <b>{p.descricao}</b>{p.reparo && <> · {p.reparo}</>}<br /><span className="apagado">{CLASSIFICACOES.find(([x]) => x === p.classificacao)?.[1] ?? p.classificacao} · certeza {p.certeza}{p.artigo ? ` · ${p.artigo}` : ''}</span></button>); })}
              {c.avisos.map((a) => <div key={a} className="aviso-l">{a}</div>)}
              {aberta && c.pendencias.length > 0 && <button className="grande laranja" disabled={!marc.length} onClick={async () => {
                const ps = c.pendencias.filter((_, k) => marc.includes(k)); const t = ps.map((p) => p.descricao).join('; ');
                const novoT = juntarDitado(texto, t); setTxt(novoT);
                await muda({ descricao: novoT, situacao: revist ? 'reprovado' : 'alterado', reparo: it.reparo || ps.find((p) => p.reparo)?.reparo || '', classificacao: it.classificacao || ps[0].classificacao,
                  copiloto: JSON.stringify({ ...JSON.parse(it.copiloto || '{}'), nova: { em: new Date().toISOString(), pendencias: c.pendencias, aplicadas: marc } }) });
                setNova(null);
              }}>Aplicar {marc.length}</button>}
              {aberta && !c.pendencias.length && !it.situacao && <button className="grande laranja" onClick={async () => { await muda({ situacao: revist ? 'aprovado' : 'igual' }); setNova(null); }}>Marcar {revist ? 'aprovado' : 'sem alteração'}</button>}
              <button className="grande claro" onClick={() => setNova(null)}>{c.pendencias.length ? 'Ignorar' : 'Fechar'}</button>
            </>); })()}
            {nova.res && (() => { const res = nova.res!; const fatos = res.alteracoes.filter((a) => a.tipo === 'fato'); const escrita = res.alteracoes.filter((a) => a.tipo !== 'fato'); const final = comFatos(res.texto, nova.aceitas ?? []); return (<>
              <h4 className="rot">{nova.modo === 'descrever' ? 'TEXTO SUGERIDO PELAS FOTOS' : 'TEXTO REVISADO'}</h4>
              <div className="nova-res">{final || 'A Nova não devolveu texto.'}</div>
              {escrita.length > 0 && <><h4 className="rot">O QUE MUDOU</h4>{escrita.slice(0, 8).map((a, k) => <div key={k} className="nova-alt">{a.para ? <><s>{a.de}</s> → <ins>{a.para}</ins></> : a.de}{a.motivo && <span className="apagado"> · {a.motivo}</span>}</div>)}</>}
              {fatos.length > 0 && <><h4 className="rot">CONFIRA: MUDA O FATO</h4>{fatos.map((a, k) => { const sel = (nova.aceitas ?? []).includes(a); return (
                <button key={k} className="nova-alt" style={{ width: '100%', textAlign: 'left', background: sel ? 'var(--ok-suave)' : 'var(--painel)' }} onClick={() => setNova({ ...nova, aceitas: sel ? nova.aceitas!.filter((x) => x !== a) : [...(nova.aceitas ?? []), a] })}>
                  {sel ? '☑' : '☐'} Trocar <s>{a.de}</s> por <ins>{a.para}</ins>{a.motivo && <span className="apagado"> · {a.motivo}</span>}</button>); })}</>}
              {res.avisos.map((a) => <div key={a} className="aviso-l">{a}</div>)}
              {aberta && final && <button className="grande laranja" onClick={async () => { setTxt(final); await muda({ descricao: final }); setNova(null); sugerirClassificacao(final); }}>Usar este texto</button>}
              <button className="grande claro" onClick={() => setNova(null)}>Manter o meu</button>
            </>); })()}
          </div>
        </div>
      )}
      {cam && <Camera titulo={it.nome} contagem={fotos.length} aoFechar={() => setCam(false)}
        aoTirar={async (c) => { const f = await guardarFoto(id, it.id, it.nome, am.nome, c); if (!c.midia || c.midia === 'foto') f.marcacao = proximaMarcacao(conf, fotos.map((y) => y.marcacao)); await salvar((x) => { x.fotos.push(f); }); }}
        proximo={ti < todos.length - 1 ? () => { setCam(false); irPara(todos[ti + 1]); } : undefined}
        ditado={{ texto, aoMudar: (t) => { setTxt(t); muda({ descricao: t }); } }} />}
    </div>
  );
}
