// Telas de apoio: sugestão de reparos, assinatura desenhada, visita frustrada, pedidos de refazer, menu do ambiente.
import { useEffect, useRef, useState } from 'react';
import { type Ambiente, type Registro } from './banco';
import { BotaoBaixo, registroDe, novoItem, useRegistro, type Tela } from './comum';
import { dominio, type ReparoL } from './dominio';
import { distribuirFala, paiDoNovo } from './dominio/falaAmbiente';
import { ambienteDaEntrada, itemDaEntrada, tipoEf } from './estruturaEntrada';
import { separarFala } from './nova';
import { cadastrarAssinatura, enviarAjustes, motivosFrustrada, registrarFrustrada, termoAssinatura } from './extras';
import { Icone } from './Icone';
import { REPAROS } from './modelos';
import { miniatura } from './Camera';
import { enviarTudo } from './servidor';

const marcacoesDe = (r: Registro) => { const m: Record<string, (string | null)[]> = {}; for (const f of r.fotos) if (!f.oculta) (m[f.item_id] ??= []).push(f.marcacao); return m; };
export const estruturaDe = (r: Registro) => ({ ambientes: r.ambientes, itens: r.itens, marcacoes: marcacoesDe(r) });

// ---------- Sugestão de reparos ----------
export function TelaReparos({ id, ir, voltar }: { id: string; ir: (t: Tela) => void; voltar: () => void }) {
  const { r, salvar } = useRegistro(id);
  const [lista, setLista] = useState<ReparoL[]>([]);
  const [removidos, setRemovidos] = useState(false);
  const [ed, setEd] = useState<ReparoL | null>(null);
  const [novo, setNovo] = useState<{ item: string; descricao: string; reparo: string } | null>(null);
  const [txt, setTxt] = useState('');
  useEffect(() => { if (r) dominio<ReparoL[]>('reparos', { ...estruturaDe(r), incluirRemovidos: removidos }).then(setLista).catch(() => setLista([])); }, [r, removidos]);
  if (!r) return <div className="carregando">Abrindo…</div>;
  const aberta = r.vistoria.status === 'emAndamento';
  const ajustar = async (x: ReparoL, p: { reparo?: string; removido?: boolean }) => {
    const it = r.itens.find((i) => i.id === x.item_id); if (!it) return;
    const ficha = await dominio<string>('ajustarReparo', { ficha: it.ficha, chave: x.chave, ...p });
    await salvar((reg) => { reg.itens.find((i) => i.id === x.item_id)!.ficha = ficha; });
  };
  return (
    <div className="pag com-baixo">
      <header className="barra">
        <button className="redondo" onClick={voltar} aria-label="Voltar"><Icone n="voltar" /></button>
        <div className="barra-t"><b>Sugestão de reparos</b><span><span className="selo laranja-s">{lista.filter((x) => !x.removido).length} REPAROS</span> {r.vistoria.endereco}</span></div>
        <button className={`redondo ${removidos ? 'sel' : ''}`} onClick={() => setRemovidos(!removidos)} aria-label="Mostrar os removidos"><Icone n="olho" /></button>
      </header>
      <p className="pq apagado" style={{ padding: '0 16px' }}>Defeitos constatados nesta vistoria, um a um. Toque para trocar o reparo ou tirar o que não é defeito.</p>
      {!lista.length && <div className="cartao vazio"><b>Nenhum defeito encontrado</b><p>Os defeitos escritos no texto, marcados nas fotos ou nos componentes aparecem aqui.</p></div>}
      {lista.map((x) => (
        <div key={x.chave + x.numero} className={`cartao reparo ${x.removido ? 'removido' : ''}`}>
          <span className="mono c-azul">{x.numero}</span>
          <div><b>{x.ambiente} › {x.item}</b><p>{x.defeito}</p>
            <button className="chip-rep" disabled={!aberta} onClick={() => { setEd(x); setTxt(x.reparo); }}>→ {x.reparo}</button>
            <span className="origem">{{ texto: 'do texto', foto: 'da foto', ficha: 'dos detalhes', componente: 'componente', ia: 'Nova', manual: 'acrescentado', revistoria: 'revistoria' }[x.origem] ?? x.origem}{x.editado ? ' · editado' : ''}{x.removido ? ' · removido' : ''}</span></div>
          <button className="redondo pq" onClick={() => ir({ t: 'item', id, item: x.item_id })} aria-label="Abrir o item">↗</button>
        </div>))}
      {aberta && <BotaoBaixo onClick={() => setNovo({ item: r.itens[0]?.id ?? '', descricao: '', reparo: 'Fazer reparo' })}><Icone n="mais" />Acrescentar reparo</BotaoBaixo>}
      {ed && <div className="folha-fundo" onClick={() => setEd(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>{ed.ambiente} › {ed.item}</h3><p className="pq">{ed.defeito}</p>
        <h4 className="rot">REPARO</h4><input value={txt} onChange={(e) => setTxt(e.target.value)} />
        <div className="chips">{REPAROS.map((o) => <button key={o} className={`chip ${txt === o ? 'sel' : ''}`} onClick={() => setTxt(o)}>{o}</button>)}</div>
        {ed.editado && <p className="pq apagado">Sugestão original: {ed.reparoSugerido}</p>}
        <button className="grande laranja" disabled={!txt.trim()} onClick={async () => { await ajustar(ed, { reparo: txt.trim(), removido: false }); setEd(null); }}>Salvar</button>
        <button className="grande claro" onClick={async () => { await ajustar(ed, { removido: !ed.removido }); setEd(null); }}>{ed.removido ? 'Voltar a sugerir' : 'Não é defeito: tirar da lista'}</button>
      </div></div>}
      {novo && <div className="folha-fundo" onClick={() => setNovo(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>Acrescentar reparo</h3>
        <h4 className="rot">ITEM</h4>
        <select value={novo.item} onChange={(e) => setNovo({ ...novo, item: e.target.value })}>{r.ambientes.map((a) => <optgroup key={a.id} label={a.nome}>{r.itens.filter((i) => i.ambiente_id === a.id).map((i) => <option key={i.id} value={i.id}>{i.nome}</option>)}</optgroup>)}</select>
        <h4 className="rot">DEFEITO</h4><input value={novo.descricao} placeholder="Ex.: mancha próxima ao rodapé" onChange={(e) => setNovo({ ...novo, descricao: e.target.value })} />
        <h4 className="rot">REPARO</h4><div className="chips">{REPAROS.map((o) => <button key={o} className={`chip ${novo.reparo === o ? 'sel' : ''}`} onClick={() => setNovo({ ...novo, reparo: o })}>{o}</button>)}</div>
        <button className="grande laranja" disabled={!novo.descricao.trim() || !novo.item} onClick={async () => {
          const it = r.itens.find((i) => i.id === novo.item)!; const ficha = await dominio<string>('reparoManual', { ficha: it.ficha, descricao: novo.descricao.trim(), reparo: novo.reparo });
          await salvar((reg) => { reg.itens.find((i) => i.id === novo.item)!.ficha = ficha; }); setNovo(null);
        }}>Acrescentar</button>
      </div></div>}
    </div>
  );
}

// ---------- Assinatura desenhada ----------
export function AssinaturaDesenho({ aoSalvar, aoFechar }: { aoSalvar: () => void; aoFechar: () => void }) {
  const cv = useRef<HTMLCanvasElement>(null); const tracos = useRef<number[][][]>([]); const [n, setN] = useState(0); const [salvando, setSalvando] = useState(false);
  const redesenhar = () => { const c = cv.current!; const x = c.getContext('2d')!; x.clearRect(0, 0, c.width, c.height); x.strokeStyle = '#0B1650'; x.lineWidth = 4; x.lineCap = 'round'; x.lineJoin = 'round';
    for (const t of tracos.current) { x.beginPath(); t.forEach((p, i) => (i ? x.lineTo(p[0] * c.width, p[1] * c.height) : x.moveTo(p[0] * c.width, p[1] * c.height))); x.stroke(); } };
  const pt = (e: React.PointerEvent) => { const b = cv.current!.getBoundingClientRect(); return [Math.min(1, Math.max(0, (e.clientX - b.left) / b.width)), Math.min(1, Math.max(0, (e.clientY - b.top) / b.height))].map((v) => Number(v.toFixed(3))); };
  return (
    <div className="folha-fundo" onClick={aoFechar}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
      <span className="puxador" /><h3>Sua assinatura</h3><p className="pq">{termoAssinatura}</p>
      <canvas ref={cv} width={700} height={300} className="assinatura" onPointerDown={(e) => { (e.target as Element).setPointerCapture(e.pointerId); tracos.current.push([pt(e)]); }}
        onPointerMove={(e) => { if (e.buttons || e.pointerType === 'touch') { const t = tracos.current[tracos.current.length - 1]; if (t) { t.push(pt(e)); redesenhar(); setN((x) => x + 1); } } }} />
      <div className="linha"><button className="lnk" disabled={!n} onClick={() => { tracos.current = []; redesenhar(); setN(0); }}>Limpar</button><span className="pq apagado">Assine com o dedo</span></div>
      <button className="grande laranja" disabled={n < 10 || salvando} onClick={async () => { setSalvando(true); await cadastrarAssinatura(tracos.current); aoSalvar(); }}>Aceito e salvar assinatura</button>
    </div></div>
  );
}

// ---------- Visita frustrada ----------
export function FolhaFrustrada({ agendaId, endereco, aoFechar, aoRegistrar }: { agendaId: string; endereco: string; aoFechar: () => void; aoRegistrar: () => void }) {
  const [motivo, setMotivo] = useState(''); const [obs, setObs] = useState(''); const [foto, setFoto] = useState<Blob | null>(null); const [u, setU] = useState(''); const [ocupado, setOcupado] = useState(false);
  return (
    <div className="folha-fundo" onClick={aoFechar}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
      <span className="puxador" /><h3>Visita frustrada</h3><p className="pq apagado">{endereco}. Registre o motivo e uma foto do local (fachada ou portão): o escritório é avisado e reagenda.</p>
      <h4 className="rot">MOTIVO</h4>
      {Object.entries(motivosFrustrada).map(([k, t]) => <button key={k} className={`comp-l ${motivo === k ? 'ruim' : ''}`} onClick={() => setMotivo(k)}><span>{motivo === k ? '◉' : '○'}</span><b>{t}</b></button>)}
      <h4 className="rot">FOTO DO LOCAL (OBRIGATÓRIA)</h4>
      {u && <img src={u} alt="" style={{ width: '100%', borderRadius: 12 }} />}
      <label className="grande claro" style={{ display: 'block', textAlign: 'center' }}><Icone n="camera" /> {foto ? 'Tirar outra' : 'Fotografar'}<input type="file" accept="image/*" capture="environment" hidden onChange={async (e) => { const f = e.target.files?.[0]; if (!f) return; const b = await miniatura(f, 1600); setFoto(b); setU(URL.createObjectURL(b)); }} /></label>
      <h4 className="rot">OBSERVAÇÃO (OPCIONAL)</h4><input value={obs} onChange={(e) => setObs(e.target.value)} placeholder="Ex.: aguardei 20 minutos" />
      <button className="grande vermelho" disabled={!motivo || !foto || ocupado} onClick={async () => { setOcupado(true); await registrarFrustrada(agendaId, motivo, obs.trim(), foto!); aoRegistrar(); }}>Registrar visita frustrada</button>
    </div></div>
  );
}

// ---------- Em ajuste (pedidos de refazer do escritório) ----------
export function CartaoAjuste({ r, ir, recarregar }: { r: Registro; ir: (t: Tela) => void; recarregar: () => void }) {
  const [msg, setMsg] = useState('');
  const ped = (r.refazer?.pedidos ?? []) as { id: string; ambiente?: string; item?: string; item_id?: string | null; ambiente_id?: string; motivo?: string; estado?: string }[];
  const abertos = ped.filter((p) => p.estado === 'pendente' || p.estado === 'aberto');
  if (!abertos.length) return null;
  return (
    <div className="cartao ajuste">
      <h3><Icone n="sync" cor="var(--pendente)" />Em ajuste · {abertos.length} {abertos.length === 1 ? 'pedido' : 'pedidos'}</h3>
      <p className="pq">Refaça só o que o escritório pediu. Os outros itens ficam como foram enviados.</p>
      {abertos.map((p) => { const alvo = p.item_id ?? r.itens.find((i) => i.ambiente_id === p.ambiente_id)?.id; return (
        <button key={p.id} className="comp-l" onClick={() => alvo && ir({ t: 'item', id: r.vistoria.id, item: alvo })}><span>↳</span><b>{p.ambiente}{p.item ? ` › ${p.item}` : ''}<br /><span className="txt" style={{ whiteSpace: 'normal' }}>{p.motivo}</span></b><Icone n="dir" t={18} /></button>); })}
      <button className="grande laranja" onClick={async () => { setMsg('Enviando…'); try { await enviarTudo(); const n = await enviarAjustes(r.vistoria.id); setMsg(`${n} ajuste(s) enviado(s) ao escritório.`); recarregar(); } catch (e) { setMsg(`Não deu para enviar agora: ${(e as Error).message}`); } }}><Icone n="nuvem" cor="#fff" />Enviar ajustes</button>
      {msg && <p className="pq">{msg}</p>}
    </div>
  );
}

// ---------- Menu do ambiente: renomear, complemento, duplicar, mover, excluir ----------
export function MenuAmbiente({ r, am, aoFechar, salvar }: { r: Registro; am: Ambiente; aoFechar: () => void; salvar: (f: (r: Registro) => void, desfazer?: string) => Promise<void> }) {
  const [nome, setNome] = useState(am.nome); const [comp, setComp] = useState(am.complemento ?? ''); const [obs, setObs] = useState(am.observacao ?? ''); const [excluir, setExcluir] = useState(false);
  const ord = [...r.ambientes].sort((a, b) => a.ordem - b.ordem); const k = ord.findIndex((a) => a.id === am.id);
  const mover = (d: number) => salvar((x) => { const l = [...x.ambientes].sort((a, b) => a.ordem - b.ordem); const i = l.findIndex((a) => a.id === am.id); const [y] = l.splice(i, 1); l.splice(i + d, 0, y); l.forEach((a, n) => { a.ordem = n; }); });
  const travado = ambienteDaEntrada(r, am);
  // Atalhos para quem escolhe a ordem no local (Tiago, 27/12/2026). Os dois dão para desfazer na tela dos ambientes.
  const aberta = r.vistoria.status === 'emAndamento'; const doAmb = r.itens.filter((i) => i.ambiente_id === am.id && !registroDe(r, i));
  const semMarca = r.vistoria.tipo === 'saida' && aberta ? doAmb.filter((i) => !i.situacao) : [];
  const temFoto = (i: { id: string }) => r.fotos.some((f) => f.item_id === i.id && !f.oculta);
  const brancos = !aberta ? [] : doAmb.filter((i) => !i.descricao.trim() && !temFoto(i)
    && (!itemDaEntrada(r, i) || (!(i.entrada_texto ?? '').trim() && !(i.entrada_item_id && r.entrada_fotos?.[i.entrada_item_id]?.length))));
  const [fazer, setFazer] = useState<null | 'igual' | 'brancos'>(null);
  // Fala livre (31/12/2026): só onde o item é descrito (na saída com entrada, vale a marcação).
  const [falar, setFalar] = useState(false);
  const tipo = tipoEf(r); const podeFalar = aberta && doAmb.length > 0 && tipo !== 'saida' && tipo !== 'revistoria';
  const nItens = r.itens.filter((i) => i.ambiente_id === am.id).length; const nFotos = r.fotos.filter((f) => !f.oculta && r.itens.some((i) => i.id === f.item_id && i.ambiente_id === am.id)).length;
  return (
    <div className="folha-fundo" onClick={aoFechar}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
      <span className="puxador" /><h3>Ambiente · {am.nome}</h3>
      {travado && <p className="pq apagado">Este ambiente vem da entrada: o nome e os itens da entrada não mudam. Dá para adicionar itens, complemento e observação.</p>}
      <h4 className="rot">NOME</h4><input value={nome} disabled={travado} onChange={(e) => setNome(e.target.value)} />
      <h4 className="rot">COMPLEMENTO (OPCIONAL)</h4><input value={comp} placeholder="Ex.: suíte do casal, fundos" onChange={(e) => setComp(e.target.value)} />
      <h4 className="rot">OBSERVAÇÃO DO AMBIENTE (OPCIONAL)</h4><input value={obs} onChange={(e) => setObs(e.target.value)} />
      <button className="grande marinho" disabled={!nome.trim()} onClick={async () => { const n = await dominio<string>('nome', { nome: nome.trim() }).catch(() => nome.trim()); await salvar((x) => { const a = x.ambientes.find((y) => y.id === am.id)!; if (!travado) a.nome = n; a.complemento = comp.trim(); a.observacao = obs.trim(); if (!travado) x.fotos.forEach((f) => { if (x.itens.some((i) => i.id === f.item_id && i.ambiente_id === am.id)) f.ambiente = n; }); }, `Editar ${am.nome}`); aoFechar(); }}>Salvar</button>
      {podeFalar && <button className="grande" onClick={() => setFalar(true)}>Falar o ambiente</button>}
      {falar && <FalarAmbiente r={r} am={am} salvar={salvar} aoFechar={() => setFalar(false)} aoAplicar={aoFechar} />}
      {(semMarca.length > 0 || brancos.length > 0) && <div className="linha">
        {semMarca.length > 0 && <button className="chip" onClick={() => setFazer('igual')}>Tudo sem alteração ({semMarca.length})</button>}
        {brancos.length > 0 && <button className="chip c-ruim" onClick={() => setFazer('brancos')}>Excluir itens em branco ({brancos.length})</button>}</div>}
      {!travado && <div className="linha"><button className="chip" disabled={k <= 0} onClick={() => mover(-1)}>↑ Subir</button><button className="chip" disabled={k >= ord.length - 1} onClick={() => mover(1)}>↓ Descer</button>
        <button className="chip" onClick={async () => {
          await salvar((x) => { const nid = crypto.randomUUID(); let n = 2; const base = am.nome.replace(/\s+\d+$/, ''); while (x.ambientes.some((a) => a.nome === `${base} ${n}`)) n++;
            x.ambientes.push({ ...am, id: nid, nome: `${base} ${n}`, ordem: x.ambientes.length }); const mapa = new Map<string, string>();
            const its = x.itens.filter((i) => i.ambiente_id === am.id); its.forEach((i) => mapa.set(i.id, crypto.randomUUID()));
            its.forEach((i) => x.itens.push({ ...i, id: mapa.get(i.id)!, ambiente_id: nid, pai_id: i.pai_id ? mapa.get(i.pai_id) ?? null : null, situacao: '', reparo: '', classificacao: '', entrada_item_id: null, entrada_texto: '' }));
            if (x.equipe) x.equipe.pendentes.push({ chave: nid, acao: 'pegar', em: new Date().toISOString() }); }, `Duplicar ${am.nome}`); aoFechar(); }}>Duplicar</button>
        <button className="chip c-ruim" onClick={() => setExcluir(true)}>Excluir</button></div>}
      {fazer && <div className="folha-fundo centro" onClick={() => setFazer(null)}><div className="dialogo" onClick={(e) => e.stopPropagation()}>
        {fazer === 'igual'
          ? <><h2>Tudo sem alteração?</h2><p>{semMarca.length} {semMarca.length === 1 ? 'item de' : 'itens de'} {am.nome} ainda sem marcação ficam como sem alteração. Os que já têm marcação não mudam. Falta fotografar cada um.</p></>
          : <><h2>Excluir {brancos.length} {brancos.length === 1 ? 'item em branco' : 'itens em branco'}?</h2><p>{brancos.slice(0, 6).map((i) => i.nome).join(', ')}{brancos.length > 6 ? '…' : ''}. Sem texto e sem foto. Item da entrada só sai se a entrada também veio em branco. Dá para desfazer.</p></>}
        <div className="linha"><button className="bt-lar" onClick={() => setFazer(null)}>Cancelar</button><button className={`bt-lar ${fazer === 'brancos' ? 'c-ruim' : ''}`} onClick={async () => {
          if (fazer === 'igual') { const ids = new Set(semMarca.map((i) => i.id)); await salvar((x) => { x.itens.forEach((i) => { if (ids.has(i.id)) { i.situacao = 'igual'; i.reparo = ''; i.classificacao = ''; } }); }, `Tudo sem alteração em ${am.nome}`); }
          else { const ids = new Set(brancos.map((i) => i.id)); await salvar((x) => { const sai = new Set([...ids, ...x.itens.filter((i) => i.pai_id && ids.has(i.pai_id)).map((i) => i.id)]); x.itens = x.itens.filter((i) => !sai.has(i.id)); }, `Excluir itens em branco de ${am.nome}`); }
          setFazer(null); aoFechar(); }}>{fazer === 'igual' ? 'Marcar' : 'Excluir'}</button></div>
      </div></div>}
      {excluir && <div className="folha-fundo centro" onClick={() => setExcluir(false)}><div className="dialogo" onClick={(e) => e.stopPropagation()}>
        <h2>Excluir {am.nome}?</h2><p>Saem da vistoria {nItens} itens e {nFotos} fotos. Dá para desfazer.</p>
        <div className="linha"><button className="bt-lar" onClick={() => setExcluir(false)}>Cancelar</button><button className="bt-lar c-ruim" onClick={async () => { await salvar((x) => { const ids = new Set(x.itens.filter((i) => i.ambiente_id === am.id).map((i) => i.id)); x.ambientes = x.ambientes.filter((a) => a.id !== am.id); x.itens = x.itens.filter((i) => !ids.has(i.id)); x.fotos.forEach((f) => { if (ids.has(f.item_id)) f.oculta = 1; }); x.ambientes.sort((a, b) => a.ordem - b.ordem).forEach((a, n) => { a.ordem = n; }); }, `Excluir ${am.nome}`); aoFechar(); }}>Excluir</button></div>
      </div></div>}
    </div></div>
  );
}

/** A folha da fala de um ambiente: aberta pelo atalho do cartão ou pelo menu. O texto conferido SOMA ao que já havia. */
export function FalarAmbiente({ r, am, salvar, aoFechar, aoAplicar }: { r: Registro; am: Ambiente; salvar: (f: (r: Registro) => void, desfazer?: string) => Promise<void>; aoFechar: () => void; aoAplicar?: () => void }) {
  const doAmb = r.itens.filter((i) => i.ambiente_id === am.id && !registroDe(r, i));
  return <FolhaFala ambiente={am.nome} tipo={r.vistoria.tipo} itens={doAmb.map((i) => i.nome)} aoFechar={aoFechar} aplicar={async (textos, novos) => {
    await salvar((x) => {
      const nomes = [...doAmb.map((i) => i.nome), ...novos]; const ids: string[] = doAmb.map((i) => i.id);
      // Primeiro os principais (Paredes, Piso…), depois os subitens que entram neles.
      const ordemK = Object.keys(textos).map(Number).sort((a, b) => Number(paiDoNovo(nomes[a], nomes) >= 0) - Number(paiDoNovo(nomes[b], nomes) >= 0) || a - b);
      for (const n of ordemK) {
        const t = textos[n];
        if (n < doAmb.length) { const i = x.itens.find((y) => y.id === doAmb[n].id); if (i) i.descricao = i.descricao.trim() ? `${i.descricao.trim()} ${t}` : t; continue; }
        // O item que o ambiente não tinha é criado; "Desfazer" volta o registro inteiro.
        const l = x.itens.filter((y) => y.ambiente_id === am.id).sort((a, b) => a.ordem - b.ordem);
        const p = paiDoNovo(nomes[n], nomes); const pai = p >= 0 ? l.find((y) => y.id === ids[p]) : undefined;
        const ultimo = pai ? l.filter((y) => y.id === pai.id || y.pai_id === pai.id).pop() : undefined;
        const it = novoItem(am.id, nomes[n], ultimo ? ultimo.ordem + 0.5 : l.length, { extra: 1, descricao: t, ...(pai ? { subitem: 1, pai_id: pai.id } : {}) });
        ids[n] = it.id; [...l, it].sort((a, b) => a.ordem - b.ordem).forEach((y, k) => { y.ordem = k; }); x.itens.push(it);
      }
    }, `Fala em ${am.nome}`);
    aoFechar(); aoAplicar?.(); }} />;
}

/** Fala o ambiente inteiro, confere item por item e aplica. */
function FolhaFala({ ambiente, tipo, itens, aoFechar, aplicar }: { ambiente: string; tipo: string; itens: string[]; aoFechar: () => void; aplicar: (t: Record<number, string>, novos: string[]) => void }) {
  const [texto, setTexto] = useState(''); const [fora, setFora] = useState<Set<number>>(new Set()); const [criar, setCriar] = useState<Set<string>>(new Set()); // item novo só se marcado
  const [nova, setNova] = useState<{ de: string; porItem: Record<number, string>; sobra: string; novos: string[] } | null>(null);
  const [pensando, setPensando] = useState(false); const [falha, setFalha] = useState('');
  const daNova = nova && nova.de === texto ? nova : null; const res = daNova ?? distribuirFala(texto, itens);
  const chaves = Object.keys(res.porItem).map(Number).sort((a, b) => a - b); const marcado = (i: number) => (i < itens.length ? !fora.has(i) : criar.has(res.novos[i - itens.length])); const marcados = chaves.filter(marcado);
  const alternar = <T,>(s: Set<T>, v: T) => { const n = new Set(s); if (!n.delete(v)) n.add(v); return n; };
  async function comANova(sozinha = false) {
    if (pensando) return;
    setPensando(true); setFalha('');
    try { setNova({ de: texto, ...await separarFala(tipo, ambiente, itens, texto) }); }
    catch (e) { if (!sozinha) setFalha(`${(e as Error).message} Valendo a separação do celular.`); }
    finally { setPensando(false); }
  }
  // 3 s sem mudar o texto: a Nova separa sozinha (Tiago, 02/01/2027). Sem internet, segue a separação do celular.
  useEffect(() => { if (texto.trim().length < 20 || !navigator.onLine) return; const t = setTimeout(() => void comANova(true), 3000); return () => clearTimeout(t); }, [texto]); // eslint-disable-line react-hooks/exhaustive-deps
  const aplicarMarcados = () => aplicar(Object.fromEntries(marcados.map((i) => [i, res.porItem[i]])), res.novos);
  return (
    <div className="folha-fundo" onClick={(e) => { e.stopPropagation(); aoFechar(); }}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
      <span className="puxador" /><h3>Falar {ambiente}</h3>
      <p className="pq apagado">Diga o nome do item e como ele está. Use o microfone do teclado.</p>
      <textarea rows={5} value={texto} autoFocus enterKeyHint="done" onChange={(e) => { setTexto(e.target.value); setFalha(''); }}
        // "OK" do teclado: tudo reconhecido em item que já existe = aplica direto (há Desfazer).
        onKeyDown={(e) => { if (e.key !== 'Enter') return; e.preventDefault(); if (!pensando && !res.sobra && chaves.every((i) => i < itens.length) && marcados.length) aplicarMarcados(); }} />
      <button className="grande" disabled={pensando || !!daNova || !texto.trim()} onClick={() => comANova()}>{pensando ? 'A Nova está separando…' : daNova ? 'Separado pela Nova' : 'Separar com a Nova'}</button>
      {falha && <p className="pq c-aviso">{falha}</p>}
      {chaves.map((i) => <label key={i} className="fala-item"><input type="checkbox" checked={marcado(i)} onChange={() => (i < itens.length ? setFora((f) => alternar(f, i)) : setCriar((c) => alternar(c, res.novos[i - itens.length])))} /><span><b>{i < itens.length ? itens[i] : `${res.novos[i - itens.length]} (novo: marque para criar)`}</b><br />{res.porItem[i]}</span></label>)}
      {res.sobra && <p className="pq c-aviso">Sem item (não será aplicado): {res.sobra}</p>}
      <button className="grande marinho" disabled={!marcados.length} onClick={aplicarMarcados}>{marcados.length === 1 ? 'Aplicar em 1 item' : `Aplicar em ${marcados.length} itens`}</button>
    </div></div>
  );
}
