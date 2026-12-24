// "Detalhes" do item numa lista só: campos da ficha, componentes (tomadas, luminárias, peças…), quantidade e subitens.
// As perguntas, as opções e a frase vêm das regras do Android (dominio.ts).
import { useEffect, useState, type ReactNode } from 'react';
import { dominio, type CampoF, type Componente, type FichaVM, type PerfilPeca } from './dominio';
import { Icone } from './Icone';

const vazio = (v: unknown) => v == null || v === '' || (Array.isArray(v) && !v.length);
const maius = (s: string) => (s ? s[0].toUpperCase() + s.slice(1) : s);

function Digitar({ titulo, dica, aoUsar, aoFechar }: { titulo: string; dica?: string; aoUsar: (t: string) => void; aoFechar: () => void }) {
  const [t, setT] = useState('');
  return (
    <div className="folha-fundo centro" onClick={aoFechar}><div className="dialogo" onClick={(e) => e.stopPropagation()}>
      <h2>{titulo}</h2>
      <input autoFocus value={t} placeholder={dica} onChange={(e) => setT(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter' && t.trim()) aoUsar(t.trim()); }} />
      <div className="linha"><button className="bt-lar" onClick={aoFechar}>Cancelar</button><button className="bt-lar" disabled={!t.trim()} onClick={() => aoUsar(t.trim())}>Usar</button></div>
    </div></div>
  );
}

function CampoCor({ c, definir }: { c: CampoF; definir: (v: unknown) => void }) {
  const v = (c.valor && typeof c.valor === 'object' ? c.valor : null) as { marca?: string; nome?: string; hex?: string } | null;
  const marcas = Object.keys(c.paletas ?? {});
  const [marca, setMarca] = useState(v?.marca && marcas.includes(v.marca) ? v.marca : marcas[0] ?? '');
  const [digitar, setDigitar] = useState(false);
  const cores = c.paletas?.[marca] ?? [];
  return (<>
    {c.comMarcas && <div className="rolagem">{marcas.map((m) => <button key={m} className={`chip ${m === marca ? 'sel' : ''}`} onClick={() => setMarca(m)}>{m}</button>)}</div>}
    <div className="rolagem cores">
      {cores.map((k) => { const sel = v?.nome === k.nome && (!c.comMarcas || v?.marca === marca); return (
        <button key={k.nome} className={`cor ${sel ? 'sel' : ''}`} onClick={() => definir(sel ? null : { marca: c.comMarcas ? marca : '', nome: k.nome, hex: k.hex })}>
          <i style={{ background: k.hex }}>{sel ? '✓' : ''}</i><span>{k.nome}</span></button>); })}
      {v?.nome && !cores.some((k) => k.nome === v.nome) && <button className="cor sel" onClick={() => definir(null)}><i style={{ background: v.hex || '#ccc' }}>✓</i><span>{v.nome}</span></button>}
      <button className="cor" onClick={() => setDigitar(true)}><i className="mais">+</i><span>outra</span></button>
    </div>
    {digitar && <Digitar titulo="Cor" dica="Ex.: verde-água" aoFechar={() => setDigitar(false)} aoUsar={(t) => { setDigitar(false); definir({ marca: '', nome: t.toLowerCase(), hex: '' }); }} />}
  </>);
}

export function Campo({ c, fichaId, item, definir }: { c: CampoF; fichaId: string; item: string; definir: (v: unknown) => void }) {
  const [digitar, setDigitar] = useState(false);
  const [txt, setTxt] = useState(c.valor == null ? '' : String(c.valor));
  const [sug, setSug] = useState<string[]>([]);
  useEffect(() => { setTxt(c.valor == null ? '' : String(c.valor)); }, [c.valor]);
  const v = c.valor;
  if (c.tipo === 'escolha') {
    const ops = c.opcoes ?? []; const fora = typeof v === 'string' && v && !ops.some((o) => o.valor === v);
    return (<><div className="rolagem">
      {fora && <button className={`chip sel ${(c.conhecidas ?? []).includes(v as string) ? 'ruim' : ''}`} onClick={() => definir(null)}>{v as string}</button>}
      {ops.map((o) => <button key={o.valor} className={`chip ${v === o.valor ? (o.negativo ? 'sel ruim' : 'sel') : ''}`} onClick={() => definir(v === o.valor ? null : o.valor)}>{o.valor}</button>)}
      {c.outro && <button className="chip azul" onClick={() => setDigitar(true)}>+ Outro</button>}
    </div>{digitar && <Digitar titulo={c.rotulo} aoFechar={() => setDigitar(false)} aoUsar={(t) => { setDigitar(false); definir(t); }} />}</>);
  }
  if (c.tipo === 'multi') {
    const lista = Array.isArray(v) ? (v as unknown[]).map(String) : []; const ops = c.opcoes ?? [];
    const alt = (x: string) => definir(lista.includes(x) ? lista.filter((y) => y !== x) : [...lista, x]);
    return (<><div className="chips">
      {ops.map((o) => <button key={o.valor} className={`chip ${lista.includes(o.valor) ? (o.negativo || c.defeito ? 'sel ruim' : 'sel') : ''}`} onClick={() => alt(o.valor)}>{o.valor}</button>)}
      {lista.filter((x) => !ops.some((o) => o.valor === x)).map((x) => <button key={x} className={`chip sel ${c.defeito ? 'ruim' : ''}`} onClick={() => alt(x)}>{x}</button>)}
      {c.outro && <button className="chip azul" onClick={() => setDigitar(true)}>+ Outro</button>}
    </div>{digitar && <Digitar titulo={c.rotulo} aoFechar={() => setDigitar(false)} aoUsar={(t) => { setDigitar(false); definir([...lista, t]); }} />}</>);
  }
  if (c.tipo === 'simnao') {
    const atual = typeof v === 'boolean' ? (v ? 'sim' : 'não') : v == null ? null : String(v);
    return <div className="rolagem">{['sim', 'não', ...(c.semTeste ? ['sem teste'] : [])].map((o) => <button key={o} className={`chip ${atual === o ? (o === 'não' ? 'sel ruim' : 'sel') : ''}`} onClick={() => definir(atual === o ? null : o)}>{maius(o)}</button>)}</div>;
  }
  if (c.tipo === 'contagem') {
    const mapa = (v && typeof v === 'object' ? v : {}) as Record<string, number>;
    const mudar = (k: string, n: number) => { const m = { ...mapa, [k]: n }; if (n <= 0) delete m[k]; definir(m); };
    return <div className="chips">{(c.opcoes ?? []).map((o) => <span key={o.valor} className={`contador ${mapa[o.valor] ? 'sel' : ''}`}><button onClick={() => mudar(o.valor, (mapa[o.valor] ?? 0) - 1)} disabled={!mapa[o.valor]}>−</button><b>{o.valor}{mapa[o.valor] ? ` ×${mapa[o.valor]}` : ''}</b><button onClick={() => mudar(o.valor, (mapa[o.valor] ?? 0) + 1)}>+</button></span>)}</div>;
  }
  if (c.tipo === 'cor') return <CampoCor c={c} definir={definir} />;
  const gravar = (t: string) => definir(c.tipo === 'numero' ? (t.trim() === '' ? null : Number(t.replace(',', '.'))) : t.trim());
  return (<div className="campo-txt">
    <input value={txt} inputMode={c.tipo === 'numero' ? 'decimal' : 'text'} placeholder={c.unidade ?? ''} onChange={(e) => { setTxt(e.target.value); if (c.marcas) dominio<string[]>('marcas', { fichaId, item, texto: e.target.value }).then(setSug).catch(() => {}); }} onBlur={() => gravar(txt)} />
    {c.unidade && <span className="sufixo">{c.unidade}</span>}
    {c.marcas && sug.length > 0 && <div className="rolagem">{sug.map((m) => <button key={m} className="chip" onClick={() => { setTxt(m); setSug([]); definir(m); }}>{m}</button>)}</div>}
  </div>);
}

const lugaresDaPeca = (nome: string, ilum: boolean) => {
  const n = nome.toLowerCase();
  if (n.startsWith('tomada') || n.startsWith('interruptor') || n.startsWith('ponto')) return ['ao lado da cama', 'atrás da TV', 'na bancada', 'ao lado da porta', 'próxima à pia', 'atrás da geladeira', 'no rodapé'];
  if (ilum) return ['no centro', 'sobre a bancada', 'sobre a mesa', 'na sanca', 'na parede', 'sobre o espelho'];
  return [];
};

export function ComponenteSheet({ inicial, nomeInicial, sugestoes, fichaId, nomeItem, aoSalvar, aoExcluir, aoDuplicar, aoFechar }: {
  inicial?: Componente; nomeInicial?: string; sugestoes: string[]; fichaId: string; nomeItem: string;
  aoSalvar: (c: Componente) => void; aoExcluir?: () => void; aoDuplicar?: (c: Componente) => void; aoFechar: () => void;
}) {
  const [c, setC] = useState<Componente>(() => inicial ? { ...inicial, por_tipo: { ...(inicial.por_tipo ?? {}) }, excecoes: [...(inicial.excecoes ?? [])] } : { nome: nomeInicial ?? '', quantidade: 1, estado: 'em bom estado', por_tipo: {}, excecoes: [] });
  const [p, setP] = useState<PerfilPeca | null>(null);
  const [varios, setVarios] = useState(Object.keys(inicial?.por_tipo ?? {}).length > 0);
  const [dig, setDig] = useState<null | 'nome' | 'tipo' | 'marca' | 'material'>(null);
  const [exc, setExc] = useState<{ q: number; t: string } | null>(null);
  const [todasMarcas, setTodasMarcas] = useState(false);
  useEffect(() => { if (c.nome) dominio<PerfilPeca>('peca', { nome: c.nome, ficha: fichaId, item: nomeItem, texto: '' }).then(setP).catch(() => setP(null)); else setP(null); }, [c.nome, fichaId, nomeItem]);
  const m = (x: Partial<Componente>) => setC((a) => ({ ...a, ...x }));
  const porTipo = c.por_tipo ?? {}; const soma = Object.values(porTipo).reduce((a, b) => a + b, 0);
  const usadas = (c.excecoes ?? []).reduce((a, e) => a + e.quantidade, 0);
  const mudarTipo = (t: string, n: number) => { const pt = { ...porTipo, [t]: n }; if (n <= 0) delete pt[t]; const s = Object.values(pt).reduce((a, b) => a + b, 0); m({ por_tipo: pt, ...(s > 0 ? { quantidade: s } : {}) }); };
  const chips = (ops: string[], atual: string | undefined, usar: (v: string) => void, ruim?: (o: string) => boolean) => <div className="chips">{[...new Set(ops)].map((o) => <button key={o} className={`chip ${atual === o ? (ruim?.(o) ? 'sel ruim' : 'sel') : ''}`} onClick={() => usar(atual === o ? '' : o)}>{o}</button>)}</div>;
  const cont = (rot: string, val: number, mudar: (n: number) => void, max = 99) => <div className="linha cont-l"><b>{rot}</b><span className="qtd pq"><button disabled={val <= 0} onClick={() => mudar(val - 1)}>−</button><b>{val || '–'}</b><button disabled={val >= max} onClick={() => mudar(val + 1)}>+</button></span></div>;
  const semLamp = p?.semLampada ?? 'sem lâmpada'; const totalLamp = (c.lampadas ?? 0) * c.quantidade;
  const ruimEstado = (o: string) => /danific|quebr|não func|faltando|incompleto|vaz|emperr|trav|queim|não ac/i.test(o);
  function salvar() {
    if (!c.nome.trim()) return;
    const limpo: Componente = { ...c, nome: c.nome.trim(), por_tipo: varios ? porTipo : {}, tipo: varios ? '' : c.tipo, obs: (c.obs ?? '').trim() };
    aoSalvar(limpo);
  }
  return (
    <div className="folha-fundo" onClick={aoFechar}>
      <div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" />
        <div className="linha"><h3>{c.nome ? maius(c.nome) : 'Componente'}</h3>
          <span className="qtd"><button disabled={varios || c.quantidade <= 1 || c.quantidade <= usadas} onClick={() => m({ quantidade: c.quantidade - 1 })}>−</button><b>{c.quantidade}</b><button disabled={varios} onClick={() => m({ quantidade: c.quantidade + 1 })}>+</button></span></div>
        {(!inicial || !c.nome) && <><h4 className="rot">O QUÊ</h4><div className="chips">{sugestoes.map((o) => <button key={o} className={`chip ${c.nome === o ? 'sel' : ''}`} onClick={() => m({ nome: o, tipo: '' })}>{o}</button>)}<button className="chip azul" onClick={() => setDig('nome')}>+ Outro</button></div></>}
        {p && p.tipos.length > 0 && <>
          <div className="linha"><h4 className="rot">{p.rotuloTipo.toUpperCase()}</h4><button className={`chip ${varios ? 'sel' : ''}`} onClick={() => { const v = !varios; setVarios(v); if (v && c.tipo && !soma) m({ por_tipo: { [c.tipo]: c.quantidade } }); if (!v) m({ por_tipo: {} }); }}>Vários tipos</button></div>
          {varios ? [...new Set([...p.tipos, ...Object.keys(porTipo)])].map((t) => <div key={t}>{cont(t, porTipo[t] ?? 0, (n) => mudarTipo(t, n))}</div>)
            : chips([...p.tipos, ...(c.tipo ? [c.tipo] : [])], c.tipo, (v) => m({ tipo: v }))}
          <button className="lnk" onClick={() => setDig('tipo')}>+ Outro tipo</button>
        </>}
        {p && p.variantes.length > 0 && <><h4 className="rot">{p.rotuloVariante.toUpperCase()}</h4>{chips([...p.variantes, ...(c.variante ? [c.variante] : [])], c.variante, (v) => m({ variante: v }))}</>}
        {p && p.materiais.length > 0 && <><h4 className="rot">MATERIAL</h4>{chips([...p.materiais, ...(c.material ? [c.material] : [])], c.material, (v) => m({ material: v }))}</>}
        {p && p.marcas.length >= 0 && c.nome && <><h4 className="rot">MARCA (OPCIONAL, SÓ A VISÍVEL)</h4><div className="chips">
          {[...new Set([...(todasMarcas ? p.marcas : p.marcas.slice(0, 8)), ...(c.marca ? [c.marca] : [])])].map((x) => <button key={x} className={`chip ${c.marca === x ? 'sel' : ''}`} onClick={() => m({ marca: c.marca === x ? '' : x })}>{x}</button>)}
          {!todasMarcas && p.marcas.length >= 8 && <button className="chip" onClick={() => { setTodasMarcas(true); dominio<PerfilPeca>('peca', { nome: c.nome, ficha: fichaId, item: nomeItem, texto: '', todas: true }).then(setP).catch(() => {}); }}>Mais marcas</button>}
          <button className="chip azul" onClick={() => setDig('marca')}>✎ Digitar</button></div></>}
        <h4 className="rot">CONSERVAÇÃO</h4>
        {chips((p?.conservacoes ?? ['novo', 'em bom estado', 'com desgastes', 'danificado']).filter((o) => o !== 'novo' || !(c.excecoes ?? []).length || c.estado === 'novo'), c.estado, (v) => m({ estado: v }), ruimEstado)}
        {p?.iluminacao && <><h4 className="rot">LÂMPADA</h4>
          {chips(p.lampadas, c.lampada, (v) => m(v === semLamp ? { lampada: v, lampadas: 0, queimadas: 0, funcionamento: '' } : { lampada: v, lampadas: v && !(c.lampadas ?? 0) ? 1 : c.lampadas }))}
          {c.lampada !== semLamp && <>{cont(c.quantidade > 1 ? 'Lâmpadas em cada peça' : 'Quantas lâmpadas', c.lampadas ?? 0, (n) => m({ lampadas: n, queimadas: Math.min(c.queimadas ?? 0, n * c.quantidade) }))}
            {cont('Queimadas (opcional)', c.queimadas ?? 0, (n) => m({ queimadas: n }), Math.max(totalLamp, 0) || 99)}</>}</>}
        {p && !p.estruturaFixa && <>
          {p.completo && <><h4 className="rot">COMPLETO? (OPCIONAL)</h4>{chips(p.completudes, c.completude, (v) => m({ completude: v }), ruimEstado)}</>}
          {c.lampada !== semLamp && p.funciona && <><h4 className="rot">FUNCIONAMENTO (OPCIONAL)</h4>{chips([...p.funcionamentos, ...(c.funcionamento ? [c.funcionamento] : [])], c.funcionamento, (v) => m({ funcionamento: v }), ruimEstado)}</>}
        </>}
        <h4 className="rot">PROBLEMA EM PARTE DAS UNIDADES (OPCIONAL)</h4>
        {(c.excecoes ?? []).map((e, i) => <div key={i} className="linha exc"><span><Icone n="alerta" t={16} cor="var(--pendente)" /> {e.quantidade} de {c.quantidade} · {e.problema}</span><button className="lnk" onClick={() => m({ excecoes: c.excecoes!.filter((_, k) => k !== i) })}>remover</button></div>)}
        {c.nome && c.quantidade > usadas && <button className="chip" onClick={() => setExc({ q: 1, t: '' })}>{c.quantidade > 1 ? 'Alguma(s) com problema' : 'Informar problema'}</button>}
        {lugaresDaPeca(c.nome, !!p?.iluminacao).length > 0 && <><h4 className="rot">ONDE FICA (OPCIONAL)</h4>{chips(lugaresDaPeca(c.nome, !!p?.iluminacao), c.obs, (v) => m({ obs: v }))}</>}
        <h4 className="rot">OBSERVAÇÃO (OPCIONAL)</h4>
        <input value={c.obs ?? ''} placeholder="Ex.: espelho quebrado" onChange={(e) => m({ obs: e.target.value })} />
        <button className="grande laranja" disabled={!c.nome.trim()} onClick={salvar}>Salvar</button>
        {inicial && <div className="linha">{aoDuplicar && <button className="lnk" onClick={() => aoDuplicar(c)}>Duplicar</button>}{aoExcluir && <button className="lnk c-ruim" onClick={aoExcluir}>Excluir</button>}</div>}
        {dig && <Digitar titulo={dig === 'nome' ? 'Componente' : dig === 'tipo' ? p?.rotuloTipo ?? 'Tipo' : dig === 'marca' ? 'Marca' : 'Material'} dica={dig === 'marca' ? 'Ex.: Deca' : ''} aoFechar={() => setDig(null)}
          aoUsar={(t) => { if (dig === 'nome') m({ nome: t.toLowerCase(), tipo: '' }); else if (dig === 'tipo') { if (varios) mudarTipo(t, 1); else m({ tipo: t }); } else if (dig === 'marca') m({ marca: t }); else m({ material: t }); setDig(null); }} />}
        {exc && <div className="folha-fundo centro" onClick={() => setExc(null)}><div className="dialogo" onClick={(e) => e.stopPropagation()}>
          <h2>Problema em parte de {c.nome || 'componente'}</h2>
          {c.quantidade - usadas > 1 && <div className="linha"><span>Quantas?</span><span className="qtd pq"><button disabled={exc.q <= 1} onClick={() => setExc({ ...exc, q: exc.q - 1 })}>−</button><b>{exc.q} de {c.quantidade}</b><button disabled={exc.q >= c.quantidade - usadas} onClick={() => setExc({ ...exc, q: exc.q + 1 })}>+</button></span></div>}
          <input autoFocus value={exc.t} placeholder="Qual o problema" onChange={(e) => setExc({ ...exc, t: e.target.value })} />
          <div className="chips">{(p?.problemas ?? []).map((x) => <button key={x} className="chip" onClick={() => setExc({ ...exc, t: x })}>{x}</button>)}</div>
          <div className="linha"><button className="bt-lar" onClick={() => setExc(null)}>Cancelar</button><button className="bt-lar" disabled={!exc.t.trim()} onClick={() => { m({ excecoes: [...(c.excecoes ?? []), { quantidade: exc.q, problema: exc.t.trim() }], ...(c.estado === 'novo' ? { estado: 'em bom estado' } : {}) }); setExc(null); }}>Adicionar</button></div>
        </div></div>}
      </div>
    </div>
  );
}

const resumoComp = (c: Componente) => [`${c.quantidade} ${c.nome}`, c.tipo, c.material, c.marca, c.estado, c.completude, c.funcionamento, c.lampada, c.obs, ...(c.excecoes ?? []).map((e) => `${e.quantidade} com ${e.problema}`)].filter(Boolean).join(' · ');
const compRuim = (c: Componente) => /danific|quebr|não func|faltando|incompleto/i.test(`${c.estado} ${c.completude} ${c.funcionamento}`) || (c.excecoes ?? []).length > 0 || (c.queimadas ?? 0) > 0;

/** O que já foi escolhido num campo, em poucas palavras (a linha fechada da lista). */
function valorCurto(c: CampoF): string {
  const v = c.valor; if (vazio(v)) return '';
  if (typeof v === 'boolean') return v ? 'sim' : 'não';
  if (Array.isArray(v)) return v.map(String).join(', ');
  if (typeof v === 'object') { const o = v as Record<string, unknown>; if (c.tipo === 'cor') return [o.marca, o.nome].filter(Boolean).join(' '); return Object.entries(o).map(([k, n]) => `${n} ${k}`).join(', '); }
  return `${v}${c.unidade ? ` ${c.unidade}` : ''}`;
}

/** Detalhes (Tiago, 24/12/2026): uma lista só, sem abas. Em cima, o texto como fica; a pintura vem aberta; o resto é uma
 *  linha cada, com o que já foi escolhido. A explicação das opções abre no "?". */
export function DetalhesSheet({ vm, nomeItem, quantidade, mudarQtd, definir, mudarComponentes, aoFechar, abaInicial, texto, subitens }: {
  vm: FichaVM; nomeItem: string; quantidade: number; mudarQtd: (n: number) => void; definir: (id: string, v: unknown) => void;
  mudarComponentes: (l: Componente[]) => void; aoFechar: () => void; abaInicial?: 'campos' | 'componentes' | 'dicas'; texto?: string;
  subitens?: { sugestoes: string[]; adicionar: (n: string) => void; outro: () => void };
}) {
  const pint = vm.campos.find((c) => c.id === 'pintura');
  const [aberto, setAberto] = useState<string | null>(abaInicial === 'componentes' ? '@comp' : pint?.id ?? vm.campos[0]?.id ?? '@comp');
  const [ajuda, setAjuda] = useState<string | null>(null);
  const [ed, setEd] = useState<{ i: number | null; nome?: string; copia?: Componente } | null>(null);
  const comps = vm.componentes;
  const campos = pint ? [pint, ...vm.campos.filter((c) => c !== pint)] : vm.campos;
  const dicasDe = (c: CampoF) => [...(c.ajuda ? [c.ajuda] : []), ...(c.opcoes ?? []).filter((o) => o.dica).map((o) => `${o.valor}: ${o.dica}`)];
  const linha = (id: string, rot: string, valor: string, dicas: string[], corpo: ReactNode) => { const ab = aberto === id; return (
    <div key={id} className={`det-l ${ab ? 'ab' : ''}`}>
      <div className="det-c"><button className="det-b" aria-expanded={ab} onClick={() => setAberto(ab ? null : id)}><span>{rot}</span>{!ab && <b className={valor ? '' : 'apagado'}>{valor || 'escolher'}</b>}{!ab && <Icone n="dir" t={16} cor="var(--apagado)" />}</button>
        {ab && dicas.length > 0 && <button className="det-q" aria-label={`Ajuda sobre ${rot}`} aria-expanded={ajuda === id} onClick={() => setAjuda(ajuda === id ? null : id)}>?</button>}</div>
      {ab && ajuda === id && <div className="det-aj">{dicas.map((d) => <p key={d}>{d}</p>)}</div>}
      {ab && corpo}
    </div>); };
  async function salvarComp(c: Componente) {
    const nova = [...comps]; const i = ed?.i ?? null;
    if (i != null) nova[i] = c;
    else {
      let igual = -1;
      for (let k = 0; k < nova.length; k++) if (await dominio<boolean>('igual', { a: nova[k], b: c }).catch(() => false)) { igual = k; break; }
      if (igual >= 0 && window.confirm(`Já tem ${nova[igual].quantidade} ${nova[igual].nome} igual. Somar?`)) nova[igual] = { ...nova[igual], quantidade: nova[igual].quantidade + c.quantidade };
      else nova.push(c);
    }
    setEd(null); mudarComponentes(nova);
  }
  return (
    <div className="folha-fundo" onClick={aoFechar}>
      <div className="folha alta det" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" />
        <div className="linha"><h3>{nomeItem}<small className="det-s">Detalhes</small></h3><button className="bt-pronto" onClick={aoFechar}>Pronto</button></div>
        {!!texto?.trim() && <div className="det-txt"><small>O texto fica assim</small><p>{texto}</p></div>}
        {vm.coerencia.map((a) => <div key={a} className="aviso-l">{a}</div>)}
        <div className="det-lista">
          {campos.map((c) => linha(c.id, c.rotulo, valorCurto(c), dicasDe(c), <Campo c={c} fichaId={vm.fichaId} item={nomeItem} definir={(v) => definir(c.id, vazio(v) || (v && typeof v === 'object' && !Array.isArray(v) && !Object.keys(v as object).length) ? null : v)} />))}
          {linha('@comp', 'Componentes', comps.map((c) => `${c.quantidade} ${c.nome}`).join(', '), ['Toque no que o item tem. O que não tem, deixe sem marcar.'], (<>
            {comps.map((c, i) => <button key={i} className={`comp-l ${compRuim(c) ? 'ruim' : ''}`} onClick={() => setEd({ i })}><Icone n={compRuim(c) ? 'alerta' : 'ok'} t={20} cor={compRuim(c) ? 'var(--pendente)' : 'var(--ok)'} /><b>{resumoComp(c)}</b><Icone n="lapis" t={18} cor="var(--apagado)" /></button>)}
            <div className="chips">{vm.sugestoesComponentes.map((s) => { const tem = comps.filter((c) => c.nome === s); const q = tem.reduce((a, c) => a + c.quantidade, 0); return (
              <button key={s} className={`chip ${q ? 'sel' : ''}`} onClick={() => (q ? setEd({ i: comps.findIndex((c) => c.nome === s) }) : setEd({ i: null, nome: s }))}>{q ? '✓ ' : ''}{s}{q > 1 ? ` ×${q}` : ''}</button>); })}
              <button className="chip azul" onClick={() => setEd({ i: null })}>+ Outro</button></div></>))}
          {linha('@qtd', 'Quantidade', String(quantidade), [], <span className="qtd"><button disabled={quantidade <= 1} onClick={() => mudarQtd(quantidade - 1)} aria-label="Menos">−</button><b>{quantidade}</b><button onClick={() => mudarQtd(quantidade + 1)} aria-label="Mais">+</button></span>)}
          {subitens && linha('@sub', 'Subitens', 'adicionar', ['Um subitem é descrito e fotografado à parte, logo abaixo deste item.'], <div className="chips">{subitens.sugestoes.map((n) => <button key={n} className="chip" onClick={() => subitens.adicionar(n)}>{n}</button>)}<button className="chip azul" onClick={subitens.outro}>+ Outro</button></div>)}
        </div>
        {ed && <ComponenteSheet inicial={ed.copia ?? (ed.i != null ? comps[ed.i] : undefined)} nomeInicial={ed.nome} sugestoes={vm.sugestoesComponentes} fichaId={vm.fichaId} nomeItem={nomeItem}
          aoFechar={() => setEd(null)} aoSalvar={salvarComp}
          aoExcluir={ed.i != null ? () => { const n = comps.filter((_, k) => k !== ed.i); setEd(null); mudarComponentes(n); } : undefined}
          aoDuplicar={ed.i != null ? (c) => { mudarComponentes([...comps, { ...c }]); setEd(null); } : undefined} />}
      </div>
    </div>
  );
}
