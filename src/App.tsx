// App de campo Renova para iPhone (webapp instalado na Tela de Início). Mesmo servidor e mesmo formato do app Android.
import { useCallback, useEffect, useMemo, useState } from 'react';
import { banco, espacoLivre, pedirArmazenamentoPersistente, sha256, uuid, type Ambiente, type Foto, type Item, type Registro, type Vistoria } from './banco';
import { aceitar, agendarEnvio, baixarOrigem, buscarAgenda, checkin, emailAtual, entrar, enviarTudo, ouvirEnvio, sair, type AgendaItem, type EstadoEnvio } from './servidor';
import { Camera, type Capturada } from './Camera';
import { AMBIENTES, ESTADOS, PINTURA, REPAROS, itensDoAmbiente, nomeNumerado, usaPintura } from './modelos';

type Tela = { t: 'inicio' } | { t: 'agenda'; a: AgendaItem } | { t: 'vistoria'; id: string } | { t: 'ambiente'; id: string; amb: string };

export default function App() {
  const [email, setEmail] = useState<string | null | undefined>(undefined);
  const [tela, setTela] = useState<Tela>({ t: 'inicio' });
  useEffect(() => { emailAtual().then(setEmail); pedirArmazenamentoPersistente(); }, []);
  // envio automático: ao abrir, ao voltar a internet, ao voltar para o app e a cada 2 minutos
  useEffect(() => {
    if (!email) return;
    const ir = () => { if (document.visibilityState === 'visible') enviarTudo(); };
    ir();
    const t = setInterval(ir, 120000);
    window.addEventListener('online', ir); document.addEventListener('visibilitychange', ir);
    return () => { clearInterval(t); window.removeEventListener('online', ir); document.removeEventListener('visibilitychange', ir); };
  }, [email]);
  if (email === undefined) return <div className="carregando">Abrindo…</div>;
  if (!email) return <Login aoEntrar={setEmail} />;
  return (
    <div className="app">
      <BarraEnvio />
      {tela.t === 'inicio' && <Inicio email={email} ir={setTela} sair={async () => { await sair(); setEmail(null); }} />}
      {tela.t === 'agenda' && <DetalheAgenda a={tela.a} ir={setTela} email={email} />}
      {tela.t === 'vistoria' && <TelaVistoria id={tela.id} ir={setTela} />}
      {tela.t === 'ambiente' && <TelaAmbiente id={tela.id} ambId={tela.amb} ir={setTela} />}
    </div>
  );
}

function Login({ aoEntrar }: { aoEntrar: (e: string) => void }) {
  const [u, setU] = useState(''); const [s, setS] = useState(''); const [erro, setErro] = useState(''); const [ok, setOk] = useState(false);
  return (
    <div className="login">
      <img src={`${import.meta.env.BASE_URL}logo_renova_branco.png`} alt="Renova" />
      <h1>Vistorias em campo</h1>
      <input placeholder="Usuário (nome.sobrenome) ou e-mail" autoCapitalize="none" autoCorrect="off" value={u} onChange={(e) => setU(e.target.value)} />
      <input placeholder="Senha" type="password" value={s} onChange={(e) => setS(e.target.value)} />
      {erro && <div className="erro">{erro}</div>}
      <button className="prim" disabled={ok} onClick={async () => { setOk(true); setErro(''); try { aoEntrar(await entrar(u, s)); } catch (e) { setErro((e as Error).message); } finally { setOk(false); } }}>{ok ? 'Entrando…' : 'Entrar'}</button>
      <p className="dica">No iPhone: Safari › Compartilhar › <b>Adicionar à Tela de Início</b>. Abra sempre pelo ícone.</p>
    </div>
  );
}

function BarraEnvio() {
  const [e, setE] = useState<EstadoEnvio | null>(null);
  const [esp, setEsp] = useState<string>('');
  useEffect(() => ouvirEnvio(setE), []);
  useEffect(() => { espacoLivre().then((x) => x && setEsp(`${(x.usado / 1e9).toFixed(2)} GB usados`)); }, [e?.pendentes]);
  if (!e) return null;
  return (
    <div className={`envio ${e.erro ? 'ruim' : e.pendentes ? 'falta' : 'ok'}`} onClick={() => enviarTudo()}>
      {e.enviando ? `Enviando… faltam ${e.pendentes}` : e.erro ? e.erro : e.pendentes ? `${e.pendentes} para enviar · toque para enviar agora` : 'Tudo enviado'}
      {esp && <span>{esp}</span>}
      {e.pendentes > 0 && <small>Mantenha o app aberto enquanto envia: o iPhone pausa o envio com a tela bloqueada.</small>}
    </div>
  );
}

const ROT_TIPO: Record<string, string> = { ENTRADA: 'Entrada', SAIDA: 'Saída', 'SAÍDA': 'Saída', REVISTORIA: 'Revistoria', CONSTATACAO: 'Constatação' };
const hoje = () => new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 10);

function Inicio({ email, ir, sair: sairApp }: { email: string; ir: (t: Tela) => void; sair: () => void }) {
  const [ag, setAg] = useState<{ itens: AgendaItem[]; doCache: boolean; em: string | null } | null>(null);
  const [erro, setErro] = useState('');
  const [locais, setLocais] = useState<Registro[]>([]);
  const carregar = useCallback(async () => {
    setErro('');
    banco.listar().then(setLocais);
    try { setAg(await buscarAgenda()); } catch (e) { setErro((e as Error).message); }
  }, []);
  useEffect(() => { carregar(); }, [carregar]);
  const minhas = useMemo(() => (ag?.itens ?? []).filter((a) => a.minha && a.dia >= hoje()).sort((a, b) => (a.dia + a.inicio).localeCompare(b.dia + b.inicio)), [ag]);
  return (
    <div className="pag">
      <header className="topo"><div><b>Renova</b><span>{email}</span></div><button className="lnk" onClick={sairApp}>Sair</button></header>
      {locais.length > 0 && (
        <section><h2>No aparelho</h2>
          {locais.map((r) => {
            const falta = r.fotos.filter((f) => !f.enviada_em).length;
            return (
              <button key={r.vistoria.id} className="card" onClick={() => ir({ t: 'vistoria', id: r.vistoria.id })}>
                <b>{r.vistoria.endereco}</b>
                <span>{r.vistoria.tipo === 'saida' ? 'Saída' : r.vistoria.tipo === 'entrada' ? 'Entrada' : r.vistoria.tipo} · {r.vistoria.status === 'emAndamento' ? 'em andamento' : 'concluída'} · {r.fotos.length} fotos{falta ? ` · ${falta} para enviar` : ' · tudo enviado'}</span>
              </button>
            );
          })}
        </section>
      )}
      <section>
        <div className="linha"><h2>Agenda</h2><button className="lnk" onClick={carregar}>Atualizar</button></div>
        {ag?.doCache && <p className="aviso">Sem internet: agenda salva em {ag.em ? new Date(ag.em).toLocaleString('pt-BR') : '—'}.</p>}
        {erro && <p className="erro">{erro}</p>}
        {!ag && !erro && <p className="suave">Carregando…</p>}
        {ag && !minhas.length && <p className="suave">Nada agendado para você.</p>}
        {minhas.map((a) => (
          <button key={a.id} className={`card ${a.aceite === 'pendente' ? 'pend' : ''}`} onClick={() => ir({ t: 'agenda', a })}>
            <span className="tag">{a.dia === hoje() ? 'Hoje' : a.dia.split('-').reverse().slice(0, 2).join('/')} · {(a.inicio.match(/\d{1,2}:\d{2}/) ?? [''])[0]} · {ROT_TIPO[a.tipo] ?? a.tipo}{a.aceite === 'pendente' ? ' · ACEITAR' : ''}</span>
            <b>{a.endereco}</b><span>{[a.bairro, a.cidade].filter(Boolean).join(' · ')}{a.m2 ? ` · ${a.m2} m²` : ''}{a.mobiliado ? ' · mobiliado' : ''}</span>
          </button>
        ))}
      </section>
    </div>
  );
}

function DetalheAgenda({ a, ir, email }: { a: AgendaItem; ir: (t: Tela) => void; email: string }) {
  const [ocupado, setOcupado] = useState(''); const [erro, setErro] = useState('');
  const [existente, setExistente] = useState<Registro | null>(null);
  useEffect(() => { banco.listar().then((l) => setExistente(l.find((r) => r.vistoria.agenda_id === a.id) ?? null)); }, [a.id]);
  async function iniciar() {
    setOcupado('iniciar'); setErro('');
    try {
      const id = uuid();
      const tipo = (/SA[IÍ]DA/.test(a.tipo) ? 'saida' : a.tipo === 'REVISTORIA' ? 'revistoria' : a.tipo === 'CONSTATACAO' ? 'constatacao' : 'entrada') as Vistoria['tipo'];
      const pos = await checkin(a.id, 'inicio');
      const v: Vistoria = {
        id, tipo, status: 'emAndamento', endereco: [a.endereco, a.bairro, a.cidade].filter(Boolean).join(', '), agenda_id: a.id,
        agendada_para: new Date(`${a.dia}T${(a.inicio.match(/\d{1,2}:\d{2}/) ?? ['09:00'])[0].padStart(5, '0')}:00`).toISOString(),
        solicitante: a.imobiliaria, vistoriador: email, codigo_rv: a.codigo || null, tipo_imovel: a.tipo_imovel.toLowerCase(), metragem: a.m2,
        garantia: a.garantia, observacoes: a.obs, inicio: new Date().toISOString(), fim: null, latitude: a.lat ?? pos?.lat ?? null, longitude: a.lng ?? pos?.lng ?? null,
        raio_m: 300, excecao_local: 0, com_chaves: null, qtd_chaves: 0, desc_chaves: '', motivo_sem_chaves: '', local_chaves: '', faxinado: null,
        entrada_id: a.origem?.id ?? null, origem_remota: a.origem ? JSON.stringify(a.origem) : null, entrada_resumo: '', distancia_conclusao: null,
      };
      const r: Registro = { vistoria: v, ambientes: [], itens: [], medidores: (['agua', 'energia', 'gas'] as const).map((t) => ({ vistoria_id: id, tipo: t, numero: '', leitura: '', ligado: 1, nao_possui: 0 })), fotos: [], atualizado_em: '', dono: email };
      // Saída/revistoria: monta pela vistoria de origem (mesmos ambientes e itens, com o texto da entrada para comparar).
      if (a.origem?.id && tipo !== 'entrada' && navigator.onLine) {
        try {
          const o = await baixarOrigem(a.origem.id);
          const amb = (o?.ambientes as Ambiente[] | undefined) ?? [];
          const its = (o?.itens as Item[] | undefined) ?? [];
          const mapa = new Map<string, string>();
          amb.forEach((x, i) => { const nid = uuid(); mapa.set(x.id, nid); r.ambientes.push({ id: nid, vistoria_id: id, nome: x.nome, ordem: i, observacao: '', complemento: x.complemento ?? '', faxina: null, faxina_texto: '' }); });
          for (const x of its) {
            const am = mapa.get(x.ambiente_id); if (!am) continue;
            r.itens.push(novoItem(am, x.nome, x.ordem, { entrada_texto: x.descricao ?? '', entrada_item_id: x.id, subitem: x.subitem ?? 0, cantos: x.cantos ?? 0 }));
          }
        } catch { /* sem a origem: monta vazio */ }
      }
      if (!r.ambientes.length) r.ambientes.push({ id: uuid(), vistoria_id: id, nome: 'Fachada', ordem: 0, observacao: '', complemento: '', faxina: null, faxina_texto: '' });
      for (const am of r.ambientes) if (!r.itens.some((i) => i.ambiente_id === am.id)) {
        const { itens } = await itensDoAmbiente(am.nome);
        itens.forEach((it, k) => r.itens.push(novoItem(am.id, it.nome, k, { cantos: it.cantos ? 1 : 0 })));
      }
      await banco.gravar(r);
      ir({ t: 'vistoria', id });
    } catch (e) { setErro((e as Error).message); } finally { setOcupado(''); }
  }
  return (
    <div className="pag">
      <header className="topo"><button className="lnk" onClick={() => ir({ t: 'inicio' })}>‹ Agenda</button></header>
      <h1 className="tit">{a.endereco}</h1>
      <p className="suave">{[a.bairro, a.cidade].filter(Boolean).join(' · ')}</p>
      <dl className="dl">
        <dt>Tipo</dt><dd>{ROT_TIPO[a.tipo] ?? a.tipo}</dd><dt>Quando</dt><dd>{a.dia.split('-').reverse().join('/')} {a.inicio.match(/\d{1,2}:\d{2}/)?.[0] ?? ''}</dd>
        <dt>Imobiliária</dt><dd>{a.imobiliaria}</dd>{a.codigo && <><dt>Código</dt><dd>{a.codigo}</dd></>}
        {a.m2 && <><dt>Área</dt><dd>{a.m2} m²{a.mobiliado ? ' · mobiliado' : ''}</dd></>}
        {a.origem && <><dt>Comparar com</dt><dd>vistoria de {a.origem.tipo || 'entrada'}{a.origem.data ? ` de ${new Date(a.origem.data).toLocaleDateString('pt-BR')}` : ''}</dd></>}
      </dl>
      {a.obs && <p className="obs">{a.obs}</p>}
      {(a.lat && a.lng) ? <a className="btn" href={`https://maps.apple.com/?daddr=${a.lat},${a.lng}`}>Abrir no mapa</a> : <a className="btn" href={`https://maps.apple.com/?daddr=${encodeURIComponent([a.endereco, a.cidade].join(', '))}`}>Abrir no mapa</a>}
      {erro && <p className="erro">{erro}</p>}
      {a.aceite === 'pendente'
        ? <button className="prim" disabled={!!ocupado} onClick={async () => { setOcupado('aceitar'); try { await aceitar(a.id); a.aceite = 'aceita'; setErro(''); } catch (e) { setErro((e as Error).message); } finally { setOcupado(''); } }}>Aceitar vistoria</button>
        : existente ? <button className="prim" onClick={() => ir({ t: 'vistoria', id: existente.vistoria.id })}>Continuar vistoria</button>
          : <button className="prim" disabled={!!ocupado} onClick={iniciar}>{ocupado ? 'Preparando…' : 'Iniciar vistoria'}</button>}
    </div>
  );
}

function novoItem(ambiente_id: string, nome: string, ordem: number, extra: Partial<Item> = {}): Item {
  return { id: uuid(), ambiente_id, nome, ordem, descricao: '', estado: '', material: '', cor: '', pintura: '', situacao: '', reparo: '', classificacao: '',
    quantidade: 1, cantos: 0, subitem: 0, pai_id: null, ficha: '{}', copiloto: '{}', entrada_texto: '', entrada_item_id: null, ...extra };
}

function useRegistro(id: string) {
  const [r, setR] = useState<Registro | null>(null);
  useEffect(() => { banco.ler(id).then((x) => setR(x ?? null)); }, [id]);
  const salvar = useCallback(async (f: (r: Registro) => void) => {
    const atual = await banco.ler(id); if (!atual) return;
    f(atual); await banco.gravar(atual); setR({ ...atual }); agendarEnvio();
  }, [id]);
  return { r, salvar };
}

async function guardarFoto(vid: string, itemId: string, item: string, ambiente: string, c: Capturada): Promise<Foto> {
  const id = uuid();
  await banco.guardarArquivo(id, c.blob);
  await banco.guardarArquivo(`${id}.mini`, c.mini);
  return { id, vistoria_id: vid, item_id: itemId, item, ambiente, midia: 'foto', lente: c.lente, bytes: c.blob.size, sha256: await sha256(c.blob),
    capturada_em: new Date().toISOString(), oculta: 0, origem: 'webapp', marcacao: null, enviada_em: null };
}

function Mini({ id }: { id: string }) {
  const [u, setU] = useState('');
  useEffect(() => { let url = ''; banco.arquivo(`${id}.mini`).then((b) => { if (b) { url = URL.createObjectURL(b); setU(url); } }); return () => { if (url) URL.revokeObjectURL(url); }; }, [id]);
  return u ? <img src={u} alt="" /> : <span className="mini-vazia" />;
}

function TelaVistoria({ id, ir }: { id: string; ir: (t: Tela) => void }) {
  const { r, salvar } = useRegistro(id);
  const [novoAmb, setNovoAmb] = useState(false);
  const [cam, setCam] = useState<{ itemId: string; titulo: string } | null>(null);
  const [erros, setErros] = useState<string[]>([]);
  if (!r) return <div className="carregando">Abrindo…</div>;
  const v = r.vistoria; const aberta = v.status === 'emAndamento';
  const fotosDe = (itemId: string) => r.fotos.filter((f) => f.item_id === itemId);
  async function addAmbiente(tipo: string) {
    const nome = nomeNumerado(tipo, r!.ambientes.map((a) => a.nome));
    const am: Ambiente = { id: uuid(), vistoria_id: id, nome, ordem: r!.ambientes.length, observacao: '', complemento: '', faxina: null, faxina_texto: '' };
    const { itens } = await itensDoAmbiente(nome);
    await salvar((x) => { x.ambientes.push(am); itens.forEach((it, k) => x.itens.push(novoItem(am.id, it.nome, k, { cantos: it.cantos ? 1 : 0 }))); });
    setNovoAmb(false); ir({ t: 'ambiente', id, amb: am.id });
  }
  function conferir(): string[] {
    const e: string[] = [];
    for (const am of r!.ambientes) for (const it of r!.itens.filter((i) => i.ambiente_id === am.id)) {
      if (!fotosDe(it.id).length && !it.descricao.trim()) e.push(`${am.nome} › ${it.nome}: sem foto e sem texto`);
      if (v.tipo === 'saida' && !it.situacao) e.push(`${am.nome} › ${it.nome}: marque igual ou alterado`);
      if (it.situacao === 'alterado' && !it.reparo) e.push(`${am.nome} › ${it.nome}: alterado sem o reparo`);
      if (/\bteste\b/i.test(it.nome)) e.push(`${am.nome} › ${it.nome}: nome de teste no item`);
    }
    if (v.com_chaves == null) e.push('Chaves: informe se recebeu chaves');
    if (v.com_chaves === 1 && (!v.qtd_chaves || !v.local_chaves)) e.push('Chaves: quantidade e onde ficaram');
    if (v.com_chaves === 0 && !v.motivo_sem_chaves.trim()) e.push('Chaves: motivo de estar sem chaves');
    return e;
  }
  async function concluir() {
    const e = conferir(); setErros(e); if (e.length) return;
    await checkin(v.agenda_id ?? '', 'fim');
    await salvar((x) => { x.vistoria.status = 'finalizadaAguardandoEnvio'; x.vistoria.fim = new Date().toISOString(); });
    enviarTudo();
  }
  const med = (t: 'agua' | 'energia' | 'gas') => r.medidores.find((m) => m.tipo === t)!;
  const ROT = { agua: 'Água', energia: 'Energia', gas: 'Gás' } as const;
  return (
    <div className="pag">
      <header className="topo"><button className="lnk" onClick={() => ir({ t: 'inicio' })}>‹ Início</button><span className="tag">{v.codigo_rv ?? ''}</span></header>
      <h1 className="tit">{v.endereco}</h1>
      <p className="suave">{v.tipo === 'saida' ? 'Saída' : v.tipo === 'entrada' ? 'Entrada' : v.tipo} · {r.fotos.length} fotos · {aberta ? 'em andamento' : 'concluída'}</p>
      <section><div className="linha"><h2>Ambientes</h2>{aberta && <button className="lnk" onClick={() => setNovoAmb(!novoAmb)}>+ Ambiente</button>}</div>
        {novoAmb && <div className="grade-amb">{AMBIENTES.map((n) => <button key={n} onClick={() => addAmbiente(n)}>{n}</button>)}</div>}
        {[...r.ambientes].sort((a, b) => a.ordem - b.ordem).map((am) => {
          const its = r.itens.filter((i) => i.ambiente_id === am.id);
          const feitos = its.filter((i) => fotosDe(i.id).length || i.descricao.trim()).length;
          return <button key={am.id} className="card" onClick={() => ir({ t: 'ambiente', id, amb: am.id })}><b>{am.nome}</b><span>{feitos} de {its.length} itens · {its.reduce((s, i) => s + fotosDe(i.id).length, 0)} fotos</span></button>;
        })}
      </section>
      <section><h2>Medidores</h2>
        {(['agua', 'energia', 'gas'] as const).map((t) => {
          const m = med(t); const fid = `medidor:${id}:${t}`;
          return (
            <div key={t} className="bloco">
              <div className="linha"><b>{ROT[t]}</b><label className="chk"><input type="checkbox" checked={!!m.nao_possui} disabled={!aberta} onChange={(e) => salvar((x) => { x.medidores.find((y) => y.tipo === t)!.nao_possui = e.target.checked ? 1 : 0; })} /> não possui</label></div>
              {!m.nao_possui && <div className="dois">
                <input placeholder="Nº do medidor" value={m.numero} disabled={!aberta} onChange={(e) => salvar((x) => { x.medidores.find((y) => y.tipo === t)!.numero = e.target.value; })} />
                <input placeholder="Leitura" inputMode="numeric" value={m.leitura} disabled={!aberta} onChange={(e) => salvar((x) => { x.medidores.find((y) => y.tipo === t)!.leitura = e.target.value; })} />
              </div>}
              <div className="fotos">{fotosDe(fid).map((f) => <Mini key={f.id} id={f.id} />)}{aberta && <button className="add-foto" onClick={() => setCam({ itemId: fid, titulo: `Medidor de ${ROT[t].toLowerCase()}` })}>+ Foto</button>}</div>
            </div>
          );
        })}
      </section>
      <section><h2>Chaves</h2>
        <div className="seg">{[[1, 'Com chaves'], [0, 'Sem chaves']].map(([k, t]) => <button key={k} disabled={!aberta} className={v.com_chaves === k ? 'sel' : ''} onClick={() => salvar((x) => { x.vistoria.com_chaves = k as number; })}>{t}</button>)}</div>
        {v.com_chaves === 1 && <div className="pilha">
          <input inputMode="numeric" placeholder="Quantidade" value={v.qtd_chaves || ''} disabled={!aberta} onChange={(e) => salvar((x) => { x.vistoria.qtd_chaves = Number(e.target.value) || 0; })} />
          <input placeholder="Descrição (ex.: 3 simples e 1 tetra)" value={v.desc_chaves} disabled={!aberta} onChange={(e) => salvar((x) => { x.vistoria.desc_chaves = e.target.value; })} />
          <select value={v.local_chaves} disabled={!aberta} onChange={(e) => salvar((x) => { x.vistoria.local_chaves = e.target.value; })}>
            <option value="">Onde ficaram?</option>{['Com a imobiliária', 'Ficaram no imóvel', 'Com o proprietário', 'Com o locatário', 'Na portaria'].map((o) => <option key={o}>{o}</option>)}
          </select>
          <div className="fotos">{fotosDe(`chaves:${id}`).map((f) => <Mini key={f.id} id={f.id} />)}{aberta && <button className="add-foto" onClick={() => setCam({ itemId: `chaves:${id}`, titulo: 'Chaves' })}>+ Foto</button>}</div>
        </div>}
        {v.com_chaves === 0 && <input placeholder="Motivo (fechadura com senha, portaria…)" value={v.motivo_sem_chaves} disabled={!aberta} onChange={(e) => salvar((x) => { x.vistoria.motivo_sem_chaves = e.target.value; })} />}
      </section>
      {aberta ? (
        <section>
          {erros.length > 0 && <div className="erro"><b>Falta antes de concluir:</b><ul>{erros.slice(0, 12).map((e) => <li key={e}>{e}</li>)}</ul>{erros.length > 12 && <p>e mais {erros.length - 12}.</p>}</div>}
          <button className="prim" onClick={concluir}>Concluir vistoria</button>
        </section>
      ) : <p className="ok">Vistoria concluída. Ela sobe sozinha com o app aberto e internet.</p>}
      {cam && <Camera titulo={cam.titulo} contagem={fotosDe(cam.itemId).length} aoFechar={() => setCam(null)}
        aoTirar={async (c) => { const f = await guardarFoto(id, cam.itemId, cam.titulo, cam.itemId.startsWith('chaves') ? 'Geral' : 'Medidores', c); await salvar((x) => { x.fotos.push(f); }); }} />}
    </div>
  );
}

function TelaAmbiente({ id, ambId, ir }: { id: string; ambId: string; ir: (t: Tela) => void }) {
  const { r, salvar } = useRegistro(id);
  const [cam, setCam] = useState<Item | null>(null);
  const [subs, setSubs] = useState<string[]>([]);
  const [mostrarSubs, setMostrarSubs] = useState(false);
  const am = r?.ambientes.find((a) => a.id === ambId);
  useEffect(() => { if (am) itensDoAmbiente(am.nome).then((x) => setSubs(x.subitens)); }, [am?.nome]); // eslint-disable-line react-hooks/exhaustive-deps
  if (!r || !am) return <div className="carregando">Abrindo…</div>;
  const v = r.vistoria; const aberta = v.status === 'emAndamento'; const saida = v.tipo !== 'entrada';
  const itens = r.itens.filter((i) => i.ambiente_id === ambId).sort((a, b) => a.ordem - b.ordem);
  const muda = (itemId: string, p: Partial<Item>) => salvar((x) => { Object.assign(x.itens.find((i) => i.id === itemId)!, p); });
  return (
    <div className="pag">
      <header className="topo"><button className="lnk" onClick={() => ir({ t: 'vistoria', id })}>‹ Ambientes</button><b>{am.nome}</b></header>
      {itens.map((it) => {
        const fotos = r.fotos.filter((f) => f.item_id === it.id);
        return (
          <section key={it.id} className="item">
            <div className="linha"><b>{it.nome}</b><span className="suave">{fotos.length} fotos</span></div>
            {saida && it.entrada_texto && <p className="entrada"><span>Na entrada:</span> {it.entrada_texto}</p>}
            {saida && <div className="seg">{[['igual', 'Igual à entrada'], ['alterado', 'Alterado']].map(([k, t]) => <button key={k} disabled={!aberta} className={it.situacao === k ? `sel ${k}` : ''} onClick={() => muda(it.id, { situacao: k, ...(k === 'igual' ? { reparo: '' } : {}) })}>{t}</button>)}</div>}
            {!saida && <div className="chips">{(usaPintura(it.nome) ? PINTURA : ESTADOS).map((e) => <button key={e} disabled={!aberta} className={(usaPintura(it.nome) ? it.pintura : it.estado) === e ? 'sel' : ''} onClick={() => muda(it.id, usaPintura(it.nome) ? { pintura: e } : { estado: e })}>{e}</button>)}</div>}
            {saida && it.situacao === 'alterado' && <div className="chips">{REPAROS.map((e) => <button key={e} disabled={!aberta} className={it.reparo === e ? 'sel' : ''} onClick={() => muda(it.id, { reparo: e })}>{e}</button>)}</div>}
            <textarea rows={3} disabled={!aberta} placeholder={saida ? 'O que mudou, onde, e o que fazer (um problema por item)' : 'Material, cor, estado e o que tem neste item'} defaultValue={it.descricao} onBlur={(e) => e.target.value !== it.descricao && muda(it.id, { descricao: e.target.value })} />
            <div className="fotos">{fotos.map((f) => <Mini key={f.id} id={f.id} />)}{aberta && <button className="add-foto" onClick={() => setCam(it)}>+ Fotos</button>}</div>
          </section>
        );
      })}
      {aberta && <section>
        <button className="btn" onClick={() => setMostrarSubs(!mostrarSubs)}>+ Item neste ambiente</button>
        {mostrarSubs && <div className="grade-amb">{subs.map((n) => <button key={n} onClick={async () => { await salvar((x) => { x.itens.push(novoItem(ambId, nomeNumerado(n, itens.map((i) => i.nome)), itens.length, { subitem: 1 })); }); setMostrarSubs(false); }}>{n}</button>)}
          <button onClick={async () => { const n = prompt('Nome do item'); if (n?.trim()) await salvar((x) => { x.itens.push(novoItem(ambId, n.trim(), itens.length, { subitem: 1 })); }); setMostrarSubs(false); }}>Outro…</button></div>}
      </section>}
      {cam && <Camera titulo={`${am.nome} › ${cam.nome}`} contagem={r.fotos.filter((f) => f.item_id === cam.id).length} aoFechar={() => setCam(null)}
        aoTirar={async (c) => { const f = await guardarFoto(id, cam.id, cam.nome, am.nome, c); await salvar((x) => { x.fotos.push(f); }); }} />}
    </div>
  );
}
