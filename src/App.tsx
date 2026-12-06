// App de campo Renova para iPhone (webapp instalado na Tela de Início).
// Visual copiado do app Android (prints de test_prints/prints_test.dart): mesmas cores, fonte Poppins, telas e textos.
// Mesmo servidor e mesmo formato de dados do app Android.
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { banco, pedirArmazenamentoPersistente, sha256, uuid, type Ambiente, type Foto, type Item, type Registro, type Vistoria } from './banco';
import { aceitar, agendarEnvio, baixarOrigem, buscarAgenda, checkin, emailAtual, entrar, enviarTudo, ouvirEnvio, sair, type AgendaItem, type EstadoEnvio } from './servidor';
import { Camera, type Capturada } from './Camera';
import { Icone } from './Icone';
import { donoDe, ehLider, iniciaisDe, lerEstado, pedir, podeEditar, podePegar, primeiroNome, progressoDosMembros, sincronizarEquipe, juntarAgora } from './equipe';
import { comFatos, ditar, juntarDitado, pedirNova, temDitado, type Alteracao, type RespostaNova } from './nova';
import { Visualizador } from './Fotos';
import { conferir as conferirFotos, nomeCitado, proximaMarcacao } from './dominio/conferencia';
import { AMBIENTES, CLASSIFICACOES, ESTADOS, PINTURA, REPAROS, itensDoAmbiente, nomeNumerado, usaPintura } from './modelos';

type Tela = { t: 'inicio' } | { t: 'vistoria'; id: string; aba?: 'ambientes' | 'geral' } | { t: 'item'; id: string; item: string };

export default function App() {
  const [email, setEmail] = useState<string | null | undefined>(undefined);
  const [tela, setTela] = useState<Tela>({ t: 'inicio' });
  useEffect(() => { emailAtual().then(setEmail); pedirArmazenamentoPersistente(); }, []);
  useEffect(() => {
    if (!email) return;
    const ir = () => { if (document.visibilityState === 'visible') enviarTudo(); };
    ir();
    const t = setInterval(ir, 120000);
    window.addEventListener('online', ir); document.addEventListener('visibilitychange', ir);
    return () => { clearInterval(t); window.removeEventListener('online', ir); document.removeEventListener('visibilitychange', ir); };
  }, [email]);
  useEffect(() => { window.scrollTo(0, 0); }, [tela]);
  if (email === undefined) return <div className="carregando">Abrindo…</div>;
  if (!email) return <Login aoEntrar={setEmail} />;
  if (tela.t === 'vistoria') return <TelaVistoria key={tela.id} id={tela.id} abaInicial={tela.aba} ir={setTela} />;
  if (tela.t === 'item') return <TelaItem key={tela.item} id={tela.id} itemId={tela.item} ir={setTela} />;
  return <Inicio email={email} ir={setTela} sair={async () => { await sair(); setEmail(null); }} />;
}

// ---------- comuns ----------
const TIPO_ROT: Record<string, string> = { entrada: 'Entrada', saida: 'Saída', revistoria: 'Revistoria', constatacao: 'Constatação' };
const tipoDe = (t: string): Vistoria['tipo'] => (/SA[IÍ]DA/i.test(t) ? 'saida' : /REVIST/i.test(t) ? 'revistoria' : /CONSTAT/i.test(t) ? 'constatacao' : 'entrada');
const Tipo = ({ t }: { t: string }) => <span className={`selo t-${t}`}>{(TIPO_ROT[t] ?? t).toUpperCase()}</span>;
const hojeIso = () => new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 10);
const hhmm = (s: string) => { const m = s.match(/(\d{1,2}):(\d{2})/); return m ? `${m[1].padStart(2, '0')}:${m[2]}` : ''; };
const ddmm = (iso: string) => iso.slice(0, 10).split('-').reverse().slice(0, 2).join('/');
function useTempo(inicio: string | null, fim: string | null) {
  const [, set] = useState(0);
  useEffect(() => { if (fim) return; const t = setInterval(() => set((x) => x + 1), 30000); return () => clearInterval(t); }, [fim]);
  if (!inicio) return '00:00';
  const m = Math.max(0, Math.floor(((fim ? new Date(fim) : new Date()).getTime() - new Date(inicio).getTime()) / 60000));
  return `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
}
function BotaoBaixo({ children, onClick, cor = 'laranja', disabled }: { children: React.ReactNode; onClick: () => void; cor?: 'laranja' | 'marinho'; disabled?: boolean }) {
  return <div className="baixo"><button className={`grande ${cor}`} disabled={disabled} onClick={onClick}>{children}</button></div>;
}
function useEnvio() { const [e, setE] = useState<EstadoEnvio | null>(null); useEffect(() => ouvirEnvio(setE), []); return e; }

function Login({ aoEntrar }: { aoEntrar: (e: string) => void }) {
  const [u, setU] = useState(''); const [s, setS] = useState(''); const [ver, setVer] = useState(false);
  const [erro, setErro] = useState(''); const [ok, setOk] = useState(false);
  async function ir() { setOk(true); setErro(''); try { aoEntrar(await entrar(u, s)); } catch (e) { setErro((e as Error).message); } finally { setOk(false); } }
  return (
    <div className="pag login">
      <div className="login-topo">
        <div className="login-marca"><span className="tile laranja"><Icone n="casa" t={24} cor="#fff" /></span><b>Renova Vistoria</b></div>
        <h1>Entre para ver sua agenda</h1>
        <p>Tipo, imobiliária, endereço, horário e observações de cada vistoria, direto do painel.</p>
      </div>
      <div className="cartao login-form">
        <div className="passo"><span className="num">1</span><div><b>Entrar</b><p>Usuário: seu nome.sobrenome (ex.: carlos.miguel). Senha: a que o escritório passou.</p></div></div>
        <label className="campo-ic"><Icone n="pessoa" /><input placeholder="nome.sobrenome" autoCapitalize="none" autoCorrect="off" value={u} onChange={(e) => setU(e.target.value)} /></label>
        <label className="campo-ic"><Icone n="cadeado" /><input placeholder="Senha" type={ver ? 'text' : 'password'} value={s} onChange={(e) => setS(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && ir()} />
          <button type="button" className="ic" onClick={() => setVer(!ver)} aria-label="Mostrar senha"><Icone n="olho" /></button></label>
        {erro && <div className="faixa ruim">{erro}</div>}
        <button className="grande laranja" disabled={ok} onClick={ir}><Icone n="entrar" />{ok ? 'Entrando…' : 'Entrar'}</button>
        <div className="faixa azul"><Icone n="escudo" t={18} />Você só entra uma vez: depois o app lembra de você, mesmo sem internet.</div>
      </div>
      <p className="nota-baixo">No iPhone: Safari › Compartilhar › <b>Adicionar à Tela de Início</b>. Abra sempre pelo ícone.</p>
    </div>
  );
}

// ---------- Início: No celular / Agenda ----------
function Inicio({ email, ir, sair: sairApp }: { email: string; ir: (t: Tela) => void; sair: () => void }) {
  const [aba, setAba] = useState<'celular' | 'agenda'>(() => (localStorage.getItem('campo-aba') as 'celular' | 'agenda') ?? 'agenda');
  const [ag, setAg] = useState<{ itens: AgendaItem[]; doCache: boolean; em: string | null } | null>(null);
  const [erro, setErro] = useState('');
  const [locais, setLocais] = useState<Registro[]>([]);
  const [busca, setBusca] = useState('');
  const [perfil, setPerfil] = useState(false);
  const envio = useEnvio();
  const carregar = useCallback(async () => {
    setErro('');
    banco.listar().then(setLocais);
    try { setAg(await buscarAgenda()); } catch (e) { setErro((e as Error).message); }
  }, []);
  useEffect(() => { carregar(); }, [carregar]);
  useEffect(() => { localStorage.setItem('campo-aba', aba); }, [aba]);
  const andamento = locais.filter((r) => r.vistoria.status === 'emAndamento').sort((a, b) => b.atualizado_em.localeCompare(a.atualizado_em));
  const q = busca.trim().toLowerCase();
  const filtra = (s: string) => !q || s.toLowerCase().includes(q);
  const dias = useMemo(() => {
    const m = new Map<string, AgendaItem[]>();
    for (const a of (ag?.itens ?? []).filter((x) => x.minha && x.dia >= hojeIso()).sort((a, b) => (a.dia + hhmm(a.inicio)).localeCompare(b.dia + hhmm(b.inicio)))) {
      m.set(a.dia, [...(m.get(a.dia) ?? []), a]);
    }
    return [...m.entries()];
  }, [ag]);
  async function iniciar(a: AgendaItem) {
    const existe = locais.find((r) => r.vistoria.agenda_id === a.id);
    if (existe) return ir({ t: 'vistoria', id: existe.vistoria.id });
    const id = await criarVistoria(a, email);
    ir({ t: 'vistoria', id });
  }
  return (
    <div className="pag com-baixo">
      <header className="cab-inicio">
        <span className="tile marinho"><Icone n="predio" t={22} cor="#fff" /></span>
        <div><small>RENOVA</small><h1>{aba === 'agenda' ? 'Agenda do painel' : 'Suas vistorias'}</h1></div>
        <button className="redondo" onClick={() => setPerfil(true)} aria-label="Perfil"><Icone n="pessoa" /></button>
      </header>
      <div className="segmento">
        <button className={aba === 'celular' ? 'sel' : ''} onClick={() => setAba('celular')}><Icone n="celular" t={18} />No celular</button>
        <button className={aba === 'agenda' ? 'sel' : ''} onClick={() => setAba('agenda')}><Icone n="agenda" t={18} />Agenda</button>
      </div>
      {aba === 'celular' && (<>
        <label className="busca"><Icone n="busca" /><input placeholder="Buscar pelo endereço" value={busca} onChange={(e) => setBusca(e.target.value)} /></label>
        {andamento[0] && filtra(andamento[0].vistoria.endereco) && <Hero r={andamento[0]} abrir={() => ir({ t: 'vistoria', id: andamento[0].vistoria.id })} />}
        {andamento.length > 1 && <h3 className="sec">TAMBÉM EM ANDAMENTO · {andamento.length - 1}</h3>}
        {andamento.slice(1).filter((r) => filtra(r.vistoria.endereco)).map((r) => <LinhaLocal key={r.vistoria.id} r={r} abrir={() => ir({ t: 'vistoria', id: r.vistoria.id })} />)}
        {locais.some((r) => r.vistoria.status !== 'emAndamento') && <h3 className="sec">CONCLUÍDAS NO CELULAR</h3>}
        {locais.filter((r) => r.vistoria.status !== 'emAndamento' && filtra(r.vistoria.endereco)).map((r) => <LinhaLocal key={r.vistoria.id} r={r} abrir={() => ir({ t: 'vistoria', id: r.vistoria.id })} />)}
        {!locais.length && <div className="cartao vazio"><b>Nenhuma vistoria no celular</b><p>Abra a Agenda e toque em Iniciar vistoria.</p></div>}
      </>)}
      {aba === 'agenda' && (<>
        {ag?.doCache && <div className="faixa aviso"><Icone n="nuvem" t={16} />Sem internet. — agenda salva em {ag.em ? new Date(ag.em).toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }).replace(',', ' às') : '—'}</div>}
        {erro && <div className="faixa ruim">{erro}</div>}
        {!ag && !erro && <p className="apagado">Carregando a agenda…</p>}
        {ag && !dias.length && <div className="cartao vazio"><b>Nada agendado para você</b><p>Quando o escritório agendar, aparece aqui.</p></div>}
        {dias.map(([dia, lista]) => (
          <div key={dia} className="pilha">
            <h3 className="sec">{dia === hojeIso() ? 'HOJE' : ddmm(dia)} · {lista.length}</h3>
            {lista.map((a) => <CartaoAgenda key={a.id} a={a} local={locais.find((r) => r.vistoria.agenda_id === a.id)} iniciar={() => iniciar(a)} aceitou={carregar} />)}
          </div>
        ))}
      </>)}
      <BotaoBaixo cor="marinho" onClick={() => { carregar(); enviarTudo(); }}><Icone n="sync" />{envio?.enviando ? `Enviando · faltam ${envio.pendentes}` : envio?.pendentes ? `Sincronizar · ${envio.pendentes} para enviar` : 'Sincronizar'}</BotaoBaixo>
      {perfil && (
        <div className="folha-fundo" onClick={() => setPerfil(false)}>
          <div className="folha" onClick={(e) => e.stopPropagation()}>
            <span className="puxador" />
            <h3>{email}</h3>
            <EnvioCard />
            <button className="linha-menu" onClick={sairApp}><Icone n="entrar" />Sair</button>
          </div>
        </div>
      )}
    </div>
  );
}

function Hero({ r, abrir }: { r: Registro; abrir: () => void }) {
  const tempo = useTempo(r.vistoria.inicio, r.vistoria.fim);
  return (
    <div className="hero">
      <div className="linha"><small>EM ANDAMENTO</small><b>Tempo {tempo}</b></div>
      <h2>{r.vistoria.endereco}</h2>
      <p>{TIPO_ROT[r.vistoria.tipo]} · {r.fotos.length} fotos no celular</p>
      <button className="grande laranja" onClick={abrir}><Icone n="play" />Continuar de onde parei</button>
    </div>
  );
}
function LinhaLocal({ r, abrir }: { r: Registro; abrir: () => void }) {
  const falta = r.fotos.filter((f) => !f.enviada_em).length;
  const quando = r.vistoria.inicio;
  return (
    <button className={`cartao linha-vist b-${r.vistoria.tipo}`} onClick={abrir}>
      <span className={`hora h-${r.vistoria.tipo}`}><b>{new Date(quando).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' })}</b><small>{ddmm(quando)}</small></span>
      <span className="meio"><b>{r.vistoria.endereco}</b>
        <span className="selos"><Tipo t={r.vistoria.tipo} /><span className="selo cinza">{r.vistoria.status === 'emAndamento' ? 'EM ANDAMENTO' : 'CONCLUÍDA'}</span>
          {falta > 0 ? <span className="selo cinza"><Icone n="nuvem" t={13} />{falta} para enviar</span> : <span className="selo verde">ENVIADA</span>}</span></span>
      <Icone n="dir" />
    </button>
  );
}
function CartaoAgenda({ a, local, iniciar, aceitou }: { a: AgendaItem; local?: Registro; iniciar: () => Promise<void>; aceitou: () => void }) {
  const t = tipoDe(a.tipo);
  const [ocupado, setOcupado] = useState(false);
  const mapa = a.lat && a.lng ? `https://maps.apple.com/?daddr=${a.lat},${a.lng}` : `https://maps.apple.com/?daddr=${encodeURIComponent([a.endereco, a.bairro, a.cidade].join(', '))}`;
  const grande = (a.m2 ?? 0) >= 200;
  return (
    <div className={`cartao agenda f-${t}`}>
      <div className="linha"><span className="selos"><Tipo t={t} /><b className={`hora-t c-${t}`}>{hhmm(a.inicio)}</b></span><span className="imob">{a.imobiliaria}</span></div>
      {a.codigo && <span className="codigo">{a.codigo}</span>}
      <b className="end">{a.endereco}</b>
      <span className="apagado">{[a.bairro, a.cidade].filter(Boolean).join(' · ')}</span>
      {grande ? <span className="faixa laranja-s">Imóvel grande: {a.m2} m²{a.mobiliado ? ' · mobiliado' : ''} — reserve mais tempo</span>
        : (a.m2 || a.mobiliado) ? <span className="apagado">{a.m2 ? `${a.m2} m² · ` : ''}{a.mobiliado ? 'mobiliado' : 'sem móveis'}</span> : null}
      {a.obs && <div className="obs">{a.obs}</div>}
      <div className="dois-bt">
        <a className="bt-cl" href={mapa}><Icone n="mapa" />Mapa</a>
        {a.aceite === 'pendente'
          ? <button className="bt-lar" disabled={ocupado} onClick={async () => { setOcupado(true); try { await aceitar(a.id); aceitou(); } finally { setOcupado(false); } }}><Icone n="ok" />Aceitar</button>
          : <button className="bt-lar" disabled={ocupado} onClick={async () => { setOcupado(true); try { await iniciar(); } finally { setOcupado(false); } }}><Icone n="play" />{local ? 'Continuar' : ocupado ? 'Preparando…' : 'Iniciar vistoria'}</button>}
      </div>
    </div>
  );
}
function EnvioCard() {
  const e = useEnvio();
  return (
    <div className="cartao envio-card">
      <div className="linha-ic"><Icone n="nuvem" t={24} />{e?.enviando ? `Enviando… faltam ${e.pendentes}` : e?.pendentes ? `${e.pendentes} para enviar` : 'Nada para enviar'}</div>
      {e?.erro && <div className="faixa ruim">{e.erro}</div>}
      <button className="grande cinza" onClick={() => enviarTudo()}><Icone n="sync" />Enviar agora</button>
      <p className="apagado pq">No iPhone o envio só anda com o app aberto na tela. Ao abrir o app, recomeça de onde parou.</p>
    </div>
  );
}

// ---------- criar vistoria a partir da agenda ----------
function novoItem(ambiente_id: string, nome: string, ordem: number, extra: Partial<Item> = {}): Item {
  return { id: uuid(), ambiente_id, nome, ordem, descricao: '', estado: '', material: '', cor: '', pintura: '', situacao: '', reparo: '', classificacao: '',
    quantidade: 1, cantos: 0, subitem: 0, pai_id: null, ficha: '{}', copiloto: '{}', entrada_texto: '', entrada_item_id: null, ...extra };
}
async function criarVistoria(a: AgendaItem, email: string) {
  const id = a.equipe?.vistoria_id || uuid();
  if (a.equipe && (await banco.ler(id))) return id; // já comecei esta vistoria de equipe neste aparelho
  const tipo = tipoDe(a.tipo);
  const pos = await checkin(a.id, 'inicio');
  const v: Vistoria = {
    id, tipo, status: 'emAndamento', endereco: [a.endereco, a.bairro, a.cidade].filter(Boolean).join(', '), agenda_id: a.id,
    agendada_para: new Date(`${a.dia}T${hhmm(a.inicio) || '09:00'}:00`).toISOString(), solicitante: a.imobiliaria, vistoriador: email,
    codigo_rv: a.codigo || null, tipo_imovel: a.tipo_imovel.toLowerCase(), metragem: a.m2, garantia: a.garantia, observacoes: a.obs,
    inicio: new Date().toISOString(), fim: null, latitude: a.lat ?? pos?.lat ?? null, longitude: a.lng ?? pos?.lng ?? null, raio_m: 300, excecao_local: 0,
    com_chaves: null, qtd_chaves: 0, desc_chaves: '', motivo_sem_chaves: '', local_chaves: '', faxinado: null,
    entrada_id: a.origem?.id ?? null, origem_remota: a.origem ? JSON.stringify(a.origem) : null, entrada_resumo: '', distancia_conclusao: null,
  };
  const r: Registro = { vistoria: v, ambientes: [], itens: [], medidores: (['energia', 'agua', 'gas'] as const).map((t) => ({ vistoria_id: id, tipo: t, numero: '', leitura: '', ligado: 1, nao_possui: 0 })), fotos: [], atualizado_em: '', dono: email,
    equipe: a.equipe ? lerEstado({ vistoria_id: id, agenda_id: a.id, lider: a.equipe.lider, membros: a.equipe.membros }, undefined, email) : null };
  if (a.origem?.id && tipo !== 'entrada' && navigator.onLine) {
    try {
      const o = await baixarOrigem(a.origem.id);
      const mapa = new Map<string, string>();
      ((o?.ambientes as Ambiente[]) ?? []).forEach((x, i) => { const nid = uuid(); mapa.set(x.id, nid); r.ambientes.push({ id: nid, vistoria_id: id, nome: x.nome, ordem: i, observacao: '', complemento: x.complemento ?? '', faxina: null, faxina_texto: '' }); });
      for (const x of ((o?.itens as Item[]) ?? [])) { const am = mapa.get(x.ambiente_id); if (am) r.itens.push(novoItem(am, x.nome, x.ordem, { entrada_texto: x.descricao ?? '', entrada_item_id: x.id, subitem: x.subitem ?? 0, cantos: x.cantos ?? 0 })); }
    } catch { /* sem a origem: monta vazio */ }
  }
  await banco.gravar(r);
  return id;
}

function useRegistro(id: string) {
  const [r, setR] = useState<Registro | null>(null);
  useEffect(() => { banco.ler(id).then((x) => setR(x ?? null)); }, [id]);
  const salvar = useCallback(async (f: (r: Registro) => void) => {
    const atual = await banco.ler(id); if (!atual) return;
    f(atual); await banco.gravar(atual); setR({ ...atual }); agendarEnvio();
  }, [id]);
  const recarregar = useCallback(async () => { const x = await banco.ler(id); if (x) setR(x); }, [id]);
  return { r, salvar, recarregar };
}
async function guardarFoto(vid: string, itemId: string, item: string, ambiente: string, c: Capturada): Promise<Foto> {
  const id = uuid();
  await banco.guardarArquivo(id, c.blob);
  await banco.guardarArquivo(`${id}.mini`, c.mini);
  return { id, vistoria_id: vid, item_id: itemId, item, ambiente, midia: c.midia ?? 'foto', lente: c.lente, bytes: c.blob.size, sha256: await sha256(c.blob),
    capturada_em: new Date().toISOString(), oculta: 0, origem: 'app', marcacao: null, enviada_em: null };
}
function Mini({ id, f, abrir }: { id: string; f?: Foto; abrir?: () => void }) {
  const [u, setU] = useState('');
  useEffect(() => { let url = ''; banco.arquivo(`${id}.mini`).then((b) => { if (b) { url = URL.createObjectURL(b); setU(url); } }); return () => { if (url) URL.revokeObjectURL(url); }; }, [id]);
  return <span className={`mini ${f?.midia === 'video' ? 'video' : ''}`} onClick={abrir} role={abrir ? 'button' : undefined}>{u ? <img src={u} alt="" /> : null}{f?.marcacao && <i className="marca">{nomeCitado(f.marcacao)}</i>}</span>;
}

function Barra({ r, voltar }: { r: Registro; voltar: () => void }) {
  const tempo = useTempo(r.vistoria.inicio, r.vistoria.fim);
  const v = r.vistoria;
  return (
    <header className="barra">
      <button className="redondo" onClick={voltar} aria-label="Voltar"><Icone n="voltar" /></button>
      <div className="barra-t"><b>{v.endereco}</b><span><Tipo t={v.tipo} /> Tempo {tempo}</span></div>
      <a className="redondo" href={v.latitude ? `https://maps.apple.com/?daddr=${v.latitude},${v.longitude}` : `https://maps.apple.com/?daddr=${encodeURIComponent(v.endereco)}`} aria-label="Mapa"><Icone n="mapa" /></a>
    </header>
  );
}

// ---------- Vistoria: Ambientes / Geral e medidores ----------
const MED: Record<string, { nome: string; ic: string }> = { energia: { nome: 'Energia', ic: 'raio' }, agua: { nome: 'Água', ic: 'gota' }, gas: { nome: 'Gás', ic: 'chama' } };
function TelaVistoria({ id, abaInicial, ir }: { id: string; abaInicial?: 'ambientes' | 'geral'; ir: (t: Tela) => void }) {
  const { r, salvar, recarregar } = useRegistro(id);
  const [aba, setAba] = useState<'ambientes' | 'geral'>(abaInicial ?? 'geral');
  const [verEquipe, setVerEquipe] = useState(false);
  const temEquipe = !!r?.equipe;
  useEffect(() => {
    if (!temEquipe) return;
    const rodar = () => sincronizarEquipe(id).then(recarregar);
    rodar(); const t = setInterval(rodar, 30000); return () => clearInterval(t);
  }, [temEquipe, id, recarregar]);
  const [novoAmb, setNovoAmb] = useState(false);
  const [cam, setCam] = useState<{ itemId: string; titulo: string } | null>(null);
  const [faltas, setFaltas] = useState<string[] | null>(null);
  useEffect(() => { if (r && !abaInicial && r.ambientes.length) setAba('ambientes'); }, [r?.vistoria.id]); // eslint-disable-line react-hooks/exhaustive-deps
  if (!r) return <div className="carregando">Abrindo…</div>;
  const v = r.vistoria; const eq = r.equipe ?? null; const lider = !eq || ehLider(eq);
  const aberta = v.status === 'emAndamento' && !(eq && !lider && eq.parte_concluida);
  const fotosDe = (itemId: string) => r.fotos.filter((f) => f.item_id === itemId && !f.oculta);
  const faltaMed = (t: string) => { const m = r.medidores.find((x) => x.tipo === t)!; const f = fotosDe(`medidor:${id}:${t}`).length;
    return m.nao_possui ? (f ? '' : 'falta a foto do local') : !f ? 'falta a foto' : !m.numero && !m.leitura ? 'falta o nº ou a leitura' : ''; };
  const medPend = lider ? (['energia', 'agua', 'gas'] as const).filter((t) => faltaMed(t)) : [];
  async function addAmbiente(tipo: string) {
    const nome = nomeNumerado(tipo, r!.ambientes.map((a) => a.nome));
    const am: Ambiente = { id: uuid(), vistoria_id: id, nome, ordem: r!.ambientes.length, observacao: '', complemento: '', faxina: null, faxina_texto: '' };
    const { itens } = await itensDoAmbiente(nome);
    const novos = itens.map((it, k) => novoItem(am.id, it.nome, k, { cantos: it.cantos ? 1 : 0 }));
    await salvar((x) => { x.ambientes.push(am); x.itens.push(...novos); if (x.equipe) x.equipe.pendentes.push({ chave: am.id, acao: 'pegar', em: new Date().toISOString() }); });
    if (eq) sincronizarEquipe(id);
    setNovoAmb(false); if (novos[0]) ir({ t: 'item', id, item: novos[0].id });
  }
  function conferir(): string[] {
    const e: string[] = [];
    for (const t of medPend) e.push(`Medidor de ${MED[t].nome.toLowerCase()}: ${faltaMed(t)}`);
    for (const am of r!.ambientes.filter((a) => !eq || donoDe(eq, a.id) === eq.eu)) for (const it of r!.itens.filter((i) => i.ambiente_id === am.id)) {
      const igual = v.tipo !== 'entrada' && it.situacao === 'igual';
      if (!fotosDe(it.id).length && !it.descricao.trim() && !igual) e.push(`${am.nome} › ${it.nome}: sem foto e sem texto`);
      else if (!it.descricao.trim() && !igual) e.push(`${am.nome} › ${it.nome}: sem texto`);
      if (v.tipo !== 'entrada' && !it.situacao) e.push(`${am.nome} › ${it.nome}: marque Sem alteração ou Com alteração`);
      if (it.situacao === 'alterado' && !it.reparo) e.push(`${am.nome} › ${it.nome}: com alteração e sem o reparo`);
      if (/\bteste\b/i.test(it.nome)) e.push(`${am.nome} › ${it.nome}: nome de teste no item`);
    }
    if (eq) for (const am of r!.ambientes) if (!donoDe(eq, am.id) && lider) e.push(`${am.nome}: ninguém pegou este ambiente`);
    if (!lider) { if (!r!.ambientes.some((a) => donoDe(eq!, a.id) === eq!.eu)) e.push('Você ainda não pegou nenhum ambiente'); return e; }
    if (!r!.ambientes.length) e.push('Nenhum ambiente');
    if (v.com_chaves == null) e.push('Chaves: dizer se tem chaves');
    if (v.com_chaves === 1 && (!v.qtd_chaves || !v.local_chaves || !fotosDe(`chaves:${id}`).length)) e.push('Chaves: quantidade, foto e onde estão');
    if (v.com_chaves === 0 && !v.motivo_sem_chaves.trim()) e.push('Chaves: motivo de estar sem chaves');
    return e;
  }
  async function concluir() {
    const e = conferir(); if (e.length) { setFaltas(e); return false; }
    if (!lider) { await salvar((x) => { if (x.equipe) x.equipe.parte_concluida = true; x.enviado_hash = null; }); enviarTudo(); return true; }
    await checkin(v.agenda_id ?? '', 'fim');
    await salvar((x) => { x.vistoria.status = 'finalizadaAguardandoEnvio'; x.vistoria.fim = new Date().toISOString(); });
    enviarTudo(); return true;
  }
  return (
    <div className="pag com-baixo">
      <Barra r={r} voltar={() => ir({ t: 'inicio' })} />
      <div className="segmento suave">
        <button className={aba === 'ambientes' ? 'sel' : ''} onClick={() => setAba('ambientes')}>Ambientes</button>
        <button className={aba === 'geral' ? 'sel' : ''} onClick={() => setAba('geral')}>Geral e medidores</button>
      </div>
      {aba === 'ambientes' && (<>
        {medPend.length > 0 && aberta && <div className="cartao etapa"><h3><Icone n="velocimetro" cor="var(--laranja)" />Primeira etapa: medidores</h3><p>Obrigatório em cada medidor: 2 fotos, o nº e a leitura (ou marque "Não possui"). Depois disso os ambientes abrem.</p><button className="lnk" onClick={() => setAba('geral')}>Ir aos medidores ›</button></div>}
        {!r.ambientes.length && <div className="cartao vazio"><b>Nenhum ambiente ainda</b><p>Toque em <b>Ambiente</b> lá embaixo para começar pela Fachada.</p></div>}
        {eq && <button className="cartao faixa-eq" onClick={() => setVerEquipe(true)}>
          <span className="linha-ic"><Icone n="grupo" cor="var(--azul)" /><b>Vistoria em equipe · {eq.membros.length} vistoriadores</b></span>
          <span className="eq-membros">{progressoDosMembros(eq, r).map((p, k) => <span key={p.membro.email} className={`eq-m c${k}`}><i>{iniciaisDe(p.membro.nome || p.membro.email)}</i>{p.ambientes} amb · {p.prontos}/{p.itens}{p.concluiu ? ' ✓' : ''}</span>)}</span>
          {eq.avisos.map((a) => <span key={a} className="aviso-l">{a}</span>)}
        </button>}
        {[...r.ambientes].sort((a, b) => a.ordem - b.ordem).map((am, ai) => { const dono = eq ? donoDe(eq, am.id) : null; const meu = !eq || dono === eq.eu; const pp = eq ? podePegar(eq, am.id) : 'jaEMeu'; const mk = eq ? eq.membros.findIndex((m) => m.email === dono) : -1; return (
          <div key={am.id} className={`lista-amb ${meu ? '' : 'travado'}`}>
            <h4>Ambiente: {am.nome}{eq && <span className="eq-dono">
              {dono ? <span className={`eq-m c${mk}`}><i>{iniciaisDe(eq.membros[mk]?.nome || dono)}</i>{meu ? 'comigo' : `com ${primeiroNome(eq.membros[mk] ?? { email: dono, nome: dono })}`}</span> : <span className="apagado">livre</span>}
              {aberta && (meu ? <button className="lnk" onClick={() => pedir(id, am.id, 'liberar').then(recarregar)}>Liberar</button>
                : pp === 'comOutro' ? null : <button className="lnk" onClick={() => pedir(id, am.id, 'pegar').then(recarregar)}>{pp === 'livre' ? 'Pegar' : pp === 'abandonado' ? 'Pegar (sem sinal há 90 min)' : 'Pegar para mim'}</button>)}
            </span>}</h4>
            {r.itens.filter((i) => i.ambiente_id === am.id).sort((a, b) => a.ordem - b.ordem).map((it, ii) => {
              const nf = fotosDe(it.id).length;
              return (
                <button key={it.id} className={`linha-item ${it.subitem ? 'sub' : ''}`} onClick={() => ir({ t: 'item', id, item: it.id })}>
                  <span className="mono">{ai + 1}.{ii + 1}</span><b>{it.nome}</b>
                  {v.tipo !== 'entrada' && it.situacao ? <span className={it.situacao === 'alterado' ? 'c-ruim' : 'c-ok'}>{it.situacao === 'alterado' ? 'com alteração' : 'sem alteração'}</span>
                    : it.descricao ? <span className="txt">{it.descricao}</span> : <i className="falta">{v.tipo !== 'entrada' ? 'a verificar' : 'sem texto'}</i>}
                  {nf > 0 && <span className="nf"><Icone n="camera" t={13} />{nf}</span>}
                </button>
              );
            })}
          </div>
        ); })}
      </>)}
      {aba === 'geral' && (<>
        <div className="cartao info">
          <div><Icone n="relogio" t={18} /><span>Início</span><b>{new Date(v.inicio).toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' }).replace(',', '')}</b></div>
          <div><Icone n="pessoa" t={18} /><span>Vistoriador</span><b>{v.vistoriador.split('@')[0]}</b></div>
          <div><Icone n="predio" t={18} /><span>Solicitante</span><b>{v.solicitante || '—'}</b></div>
          <div><Icone n="escudo" t={18} /><span>Garantia</span><b>{v.garantia || 'não informada'}</b></div>
          {v.codigo_rv && <div><Icone n="info" t={18} /><span>Código</span><b>{v.codigo_rv}</b></div>}
        </div>
        {eq && !lider && <div className="faixa aviso">Medidores, chaves e a conclusão da vistoria são do líder ({primeiroNome(eq.membros.find((m) => m.email === eq.lider) ?? { email: eq.lider, nome: eq.lider })}). Você conclui a sua parte.</div>}
        {medPend.length > 0 && aberta && <div className="cartao etapa"><h3><Icone n="velocimetro" cor="var(--laranja)" />Primeira etapa: medidores</h3>
          <p>Obrigatório em cada medidor: 2 fotos, o nº e a leitura (ou marque "Não possui"). Depois disso os ambientes abrem.</p>
          <div className="chips">{medPend.map((t) => <span key={t} className="chip-falta"><Icone n="camera" t={13} />{MED[t].nome} · {faltaMed(t)}</span>)}</div></div>}
        {(['energia', 'agua', 'gas'] as const).map((t) => {
          const m = r.medidores.find((x) => x.tipo === t)!; const fid = `medidor:${id}:${t}`; const fs = fotosDe(fid); const falta = faltaMed(t);
          const set = (p: Partial<typeof m>) => salvar((x) => { Object.assign(x.medidores.find((y) => y.tipo === t)!, p); });
          return (
            <div key={t} className="cartao medidor">
              <div className="linha"><h3><Icone n={MED[t].ic} cor="var(--laranja)" />{MED[t].nome}</h3>{falta.includes('foto') && <span className="selo vermelho-s"><Icone n="camera" t={13} />FALTA A FOTO</span>}</div>
              <div className="chips">
                {[['ligado', 'Ligado'], ['desligado', 'Desligado'], ['nao', 'Não possui']].map(([k, rot]) => {
                  const sel = k === 'nao' ? !!m.nao_possui : !m.nao_possui && (k === 'ligado' ? m.ligado === 1 : m.ligado === 0);
                  return <button key={k} disabled={!aberta || !lider} className={`chip ${sel ? 'sel' : ''}`} onClick={() => set(k === 'nao' ? { nao_possui: m.nao_possui ? 0 : 1 } : { nao_possui: 0, ligado: k === 'ligado' ? 1 : 0 })}>{rot}</button>;
                })}
              </div>
              {m.nao_possui ? <p className="apagado pq">Fotografe o local comprovando que não há medidor (quadro, cavalete ou área do gás).</p> : (
                <div className="dois"><input placeholder="Nº do medidor" value={m.numero} disabled={!aberta || !lider} onChange={(e) => set({ numero: e.target.value })} />
                  <input placeholder="Leitura" inputMode="numeric" value={m.leitura} disabled={!aberta || !lider} onChange={(e) => set({ leitura: e.target.value })} /></div>)}
              {fs.length > 0 && <div className="tira">{fs.map((f) => <Mini key={f.id} id={f.id} f={f} />)}</div>}
              {aberta && lider && <button className="grande laranja" onClick={() => setCam({ itemId: fid, titulo: `Medidor de ${MED[t].nome.toLowerCase()}` })}><Icone n="camera" />{m.nao_possui ? 'Fotografar o local (obrigatório)' : fs.length ? `Fotografar (${fs.length})` : 'Fotografar o medidor'}</button>}
            </div>
          );
        })}
        <h3 className="sec">CHAVES</h3>
        <div className={`cartao chaves ${v.com_chaves == null && lider ? 'pend' : ''}`} style={lider ? undefined : { pointerEvents: 'none', opacity: .6 }}>
          <div className="linha-ic"><Icone n="chave" t={24} cor="var(--laranja)" /><div><b>{v.com_chaves == null ? 'Ainda não informado' : v.com_chaves ? `${v.qtd_chaves || '?'} chaves${v.desc_chaves ? ' · ' + v.desc_chaves : ''} · ${fotosDe(`chaves:${id}`).length} fotos` : 'Sem chaves'}</b>
            {v.com_chaves == null && <p className="c-ruim pq">Falta: dizer se tem chaves. Sem isso, a conclusão fica com divergência.</p>}</div></div>
          <div className="chips">{[[1, 'Com chaves'], [0, 'Sem chaves']].map(([k, t]) => <button key={k} disabled={!aberta} className={`chip ${v.com_chaves === k ? 'sel' : ''}`} onClick={() => salvar((x) => { x.vistoria.com_chaves = k as number; })}>{t}</button>)}</div>
          {v.com_chaves === 1 && <>
            <div className="dois"><input inputMode="numeric" placeholder="Quantidade" value={v.qtd_chaves || ''} disabled={!aberta} onChange={(e) => salvar((x) => { x.vistoria.qtd_chaves = Number(e.target.value) || 0; })} />
              <input placeholder="Ex.: simples e tetra" value={v.desc_chaves} disabled={!aberta} onChange={(e) => salvar((x) => { x.vistoria.desc_chaves = e.target.value; })} /></div>
            <div className="chips">{['Com a imobiliária', 'Ficaram no imóvel', 'Com o proprietário', 'Com o locatário', 'Na portaria'].map((o) => <button key={o} disabled={!aberta} className={`chip ${v.local_chaves === o ? 'sel' : ''}`} onClick={() => salvar((x) => { x.vistoria.local_chaves = o; })}>{o}</button>)}</div>
            {fotosDe(`chaves:${id}`).length > 0 && <div className="tira">{fotosDe(`chaves:${id}`).map((f) => <Mini key={f.id} id={f.id} />)}</div>}
            {aberta && <button className="grande laranja" onClick={() => setCam({ itemId: `chaves:${id}`, titulo: 'Chaves' })}><Icone n="camera" />Fotografar as chaves</button>}
          </>}
          {v.com_chaves === 0 && <input placeholder="Motivo (fechadura com senha, portaria…)" value={v.motivo_sem_chaves} disabled={!aberta} onChange={(e) => salvar((x) => { x.vistoria.motivo_sem_chaves = e.target.value; })} />}
        </div>
        <div className="cartao finalizar">
          <h3><Icone n="bandeira" />{lider ? 'Finalizar vistoria' : 'Concluir minha parte'}</h3>
          {!lider ? (eq!.parte_concluida ? <p className="c-ok">Sua parte foi concluída. O líder fecha a vistoria.</p> : <>
            <p>Quando terminar os seus ambientes, conclua a sua parte. O líder conclui a vistoria inteira.</p>
            <Deslizar texto="Deslize para concluir minha parte" aoConcluir={concluir} /></>)
          : aberta ? <>
            <p>{medPend.length ? 'Faltam dados dos medidores (fotos, nº ou leitura): sem eles a vistoria não pode ser enviada.' : 'Confira os itens e conclua. Ela sobe sozinha com internet e o app aberto.'}</p>
            <Deslizar texto="Deslize para concluir" aoConcluir={concluir} />
          </> : <p className="c-ok">Vistoria concluída em {v.fim ? new Date(v.fim).toLocaleString('pt-BR') : ''}.</p>}
          <EnvioLinha />
          {eq && lider && <button className="lnk" onClick={async () => { try { await juntarAgora(id); alert('Vistoria juntada. O painel já vê a vistoria inteira.'); } catch (e) { alert(`Não deu para juntar agora: ${(e as Error).message}`); } }}>Juntar as partes agora</button>}
        </div>
      </>)}
      {aberta && <BotaoBaixo onClick={() => setNovoAmb(true)}><Icone n="casa" />Ambiente</BotaoBaixo>}
      {novoAmb && (
        <div className="folha-fundo" onClick={() => setNovoAmb(false)}>
          <div className="folha" onClick={(e) => e.stopPropagation()}>
            <span className="puxador" /><h3>Adicionar ambiente</h3>
            <div className="grade-amb">{AMBIENTES.map((n) => <button key={n} onClick={() => addAmbiente(n)}>{n}</button>)}</div>
          </div>
        </div>
      )}
 {verEquipe && eq && (
        <div className="folha-fundo" onClick={() => setVerEquipe(false)}>
          <div className="folha" onClick={(e) => e.stopPropagation()}>
            <span className="puxador" /><h3>Equipe desta vistoria</h3>
            {progressoDosMembros(eq, r).map((p, k) => (
              <div key={p.membro.email} className="eq-linha"><span className={`eq-m c${k}`}><i>{iniciaisDe(p.membro.nome || p.membro.email)}</i></span>
                <div><b>{p.membro.nome || p.membro.email}{p.membro.email === eq.lider ? ' · líder' : ''}{p.membro.email === eq.eu ? ' (você)' : ''}</b>
                  <span className="apagado pq">{p.ambientes} ambientes · {p.prontos} de {p.itens} itens prontos{p.concluiu ? ' · concluiu' : ''}</span>
                  <span className="barra-prog"><i style={{ width: `${p.itens ? Math.round((p.prontos / p.itens) * 100) : 0}%` }} /></span></div></div>))}
            <p className="pq apagado">Cada um pega os seus ambientes. O que é de outro colega fica só para ver. Atualiza sozinho a cada 30 segundos com internet.</p>
            <button className="grande marinho" onClick={() => setVerEquipe(false)}>Fechar</button>
          </div>
        </div>
      )}
      {faltas && (
        <div className="folha-fundo centro" onClick={() => setFaltas(null)}>
          <div className="dialogo" onClick={(e) => e.stopPropagation()}>
            <Icone n="velocimetro" t={34} cor="var(--laranja-escuro)" />
            <h2>Falta resolver antes de concluir</h2>
            <p>A vistoria fica salva, mas só pode ser enviada completa. Resolva:</p>
            <ul>{faltas.slice(0, 10).map((f) => <li key={f}><Icone n="info" t={18} cor="var(--pendente)" />{f}</li>)}</ul>
            {faltas.length > 10 && <p className="apagado">e mais {faltas.length - 10}.</p>}
            <div className="linha"><span /><button className="bt-lar" onClick={() => setFaltas(null)}>Voltar</button></div>
          </div>
        </div>
      )}
      {cam && <Camera titulo={cam.titulo} contagem={fotosDe(cam.itemId).length} aoFechar={() => setCam(null)}
        aoTirar={async (c) => { const f = await guardarFoto(id, cam.itemId, cam.titulo, cam.itemId.startsWith('chaves') ? 'Geral' : 'Medidores', c); await salvar((x) => { x.fotos.push(f); }); }} />}
    </div>
  );
}
function EnvioLinha() {
  const e = useEnvio();
  return <div className="envio-linha"><Icone n="nuvem" cor="var(--azul)" /><span className="selo cinza">{e?.enviando ? `Enviando · ${e.pendentes}` : e?.pendentes ? `${e.pendentes} para enviar` : 'Tudo enviado'}</span><button className="lnk" onClick={() => enviarTudo()}><Icone n="nuvem" t={18} />Enviar agora</button></div>;
}
function Deslizar({ texto, aoConcluir }: { texto: string; aoConcluir: () => Promise<boolean> }) {
  const trilho = useRef<HTMLDivElement>(null); const [x, setX] = useState(0); const ini = useRef<number | null>(null);
  const max = () => (trilho.current?.clientWidth ?? 300) - 62;
  return (
    <div className="deslizar" ref={trilho}
      onPointerMove={(e) => { if (ini.current != null) setX(Math.max(0, Math.min(max(), e.clientX - ini.current))); }}
      onPointerUp={async () => { if (ini.current == null) return; ini.current = null; if (x >= max() * 0.8) { setX(max()); if (!(await aoConcluir())) setX(0); } else setX(0); }}>
      <span className="deslizar-t">{texto}</span>
      <span className="deslizar-b" style={{ transform: `translateX(${x}px)` }} onPointerDown={(e) => { ini.current = e.clientX - x; (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId); }}><Icone n="dir" t={28} cor="#fff" /></span>
    </div>
  );
}

// ---------- Item (uma tela por item, como no Android) ----------
function TelaItem({ id, itemId, ir }: { id: string; itemId: string; ir: (t: Tela) => void }) {
  const { r, salvar } = useRegistro(id);
  const [cam, setCam] = useState(false);
  const [subs, setSubs] = useState<string[]>([]);
  const [detalhes, setDetalhes] = useState(false);
  const [txt, setTxt] = useState<string | null>(null);
  const [ver, setVer] = useState<string | null>(null);
  const [ouvindo, setOuvindo] = useState(false); const [parcial, setParcial] = useState(''); const parar = useRef<() => void>(() => {});
  const [nova, setNova] = useState<{ carregando?: string; erro?: string; res?: RespostaNova; modo?: 'descrever' | 'corrigir'; aceitas?: Alteracao[] } | null>(null);
  useEffect(() => () => parar.current(), [itemId]);
  const it = r?.itens.find((i) => i.id === itemId);
  const am = r?.ambientes.find((a) => a.id === it?.ambiente_id);
  useEffect(() => { if (am) itensDoAmbiente(am.nome).then((x) => setSubs(x.subitens)); }, [am?.nome]); // eslint-disable-line react-hooks/exhaustive-deps
  if (!r || !it || !am) return <div className="carregando">Abrindo…</div>;
  const texto = txt ?? it.descricao;
  const v = r.vistoria; const eq = r.equipe ?? null; const meuAmb = podeEditar(eq, am.id);
  const aberta = v.status === 'emAndamento' && meuAmb && !(eq && !ehLider(eq) && eq.parte_concluida); const saida = v.tipo !== 'entrada';
  const ambs = [...r.ambientes].sort((a, b) => a.ordem - b.ordem); const ai = ambs.findIndex((a) => a.id === am.id);
  const doAmb = r.itens.filter((i) => i.ambiente_id === am.id).sort((a, b) => a.ordem - b.ordem); const ii = doAmb.findIndex((i) => i.id === it.id);
  const todos = ambs.flatMap((a) => r.itens.filter((i) => i.ambiente_id === a.id).sort((x, y) => x.ordem - y.ordem)); const ti = todos.findIndex((i) => i.id === it.id);
  const fotos = r.fotos.filter((f) => f.item_id === it.id && !f.oculta);
  const conf = conferirFotos(texto, fotos.map((f) => f.marcacao), !!it.cantos && !saida);
  const muda = (p: Partial<Item>) => salvar((x) => { Object.assign(x.itens.find((i) => i.id === itemId)!, p); });
  const salvarTexto = async () => { if (txt != null && txt !== it.descricao) await muda({ descricao: txt }); };
  const irPara = async (alvo?: Item) => { await salvarTexto(); if (alvo) ir({ t: 'item', id, item: alvo.id }); };
  const pint = usaPintura(it.nome);
  function alternarDitado() {
    if (ouvindo) { parar.current(); return; }
    let base = texto; setOuvindo(true);
    parar.current = ditar((f) => { base = juntarDitado(base, f); setTxt(base); setParcial(''); }, setParcial,
      (erro) => { setOuvindo(false); setParcial(''); if (erro) setNova({ erro }); muda({ descricao: base }); });
  }
  async function chamarNova(modo: 'descrever' | 'corrigir') {
    await salvarTexto(); setNova({ carregando: modo === 'descrever' ? 'A Nova está olhando as fotos…' : 'A Nova está revisando o texto…', modo });
    try {
      const res = await pedirNova({ modo, tipoVistoria: v.tipo, ambiente: am!.nome, item: it!.nome, quantidade: it!.quantidade, pintura: it!.pintura, estado: it!.estado, textoAtual: texto, fotos, agendaId: v.agenda_id, garantia: v.garantia });
      setNova({ res, modo, aceitas: [] });
    } catch (e) { setNova({ erro: (e as Error).message }); }
  }
  async function addSub(nome: string) {
    const novo = novoItem(am!.id, nomeNumerado(nome, doAmb.map((i) => i.nome)), it!.ordem + 0.5, { subitem: 1, pai_id: it!.id });
    await salvarTexto();
    await salvar((x) => { x.itens.push(novo); x.itens.filter((i) => i.ambiente_id === am!.id).sort((a, b) => a.ordem - b.ordem).forEach((i, k) => { i.ordem = k; }); });
    ir({ t: 'item', id, item: novo.id });
  }
  return (
    <div className="pag com-baixo">
      <header className="barra">
        <button className="redondo" onClick={async () => { await salvarTexto(); ir({ t: 'vistoria', id, aba: 'ambientes' }); }} aria-label="Voltar"><Icone n="voltar" /></button>
        <div className="barra-t"><b>{it.nome}</b><span className="c-azul">{ai + 1}.{ii + 1} · {am.nome} · {ii + 1} de {doAmb.length}</span></div>
        <span className="nav2"><button disabled={ti <= 0} onClick={() => irPara(todos[ti - 1])}><Icone n="esq" /></button><button disabled={ti >= todos.length - 1} onClick={() => irPara(todos[ti + 1])}><Icone n="dir" /></button></span>
      </header>
      <div className="pontos">{doAmb.map((x, k) => <span key={x.id} className={k === ii ? 'at' : r.fotos.some((f) => f.item_id === x.id && !f.oculta) || x.descricao ? 'ok' : ''} />)}</div>
      {saida && <div className="cartao entrada"><div className="linha-ic pq"><Icone n="relogio" t={16} /><b>ENTRADA</b></div><p>{it.entrada_texto || 'Sem texto na entrada.'}</p></div>}
      <div className="texto-item">
        {saida && <div className="seg-saida">
          <button disabled={!aberta} className={it.situacao === 'igual' ? 'sel igual' : ''} onClick={() => muda({ situacao: 'igual', reparo: '', classificacao: '' })}><Icone n="ok" t={18} />Sem alteração</button>
          <button disabled={!aberta} className={it.situacao === 'alterado' ? 'sel alterado' : ''} onClick={() => muda({ situacao: 'alterado' })}><Icone n="alerta" t={18} />Com alteração</button>
        </div>}
        {(!saida || it.situacao === 'alterado') && <div className="txt-caixa">
          {!saida && <b className="txt-rot">{it.nome}:</b>}
          <textarea rows={saida ? 3 : 5} disabled={!aberta} value={texto} onChange={(e) => setTxt(e.target.value)} onBlur={salvarTexto}
            placeholder={saida ? 'O que mudou, onde, e o que fazer (um problema por item)' : 'Material, cor, estado e o que tem neste item'} />
          {parcial && <p className="parcial">{parcial}…</p>}
          {aberta && <div className="txt-ferr">
            <button className={ouvindo ? 'ouvindo' : ''} onClick={alternarDitado}><Icone n="mic" t={16} cor={ouvindo ? '#fff' : undefined} />{ouvindo ? 'Parar' : temDitado() ? 'Ditar' : 'Ditar (teclado)'}</button>
            {texto.trim() && <button className="nova" onClick={() => chamarNova('corrigir')}><Icone n="brilho" t={16} cor="#fff" />Corrigir</button>}
            {fotos.some((f) => f.midia === 'foto') && <button className="nova" onClick={() => chamarNova('descrever')}><Icone n="brilho" t={16} cor="#fff" />Descrever pela foto</button>}
          </div>}
          {(conf.faltamFotos.length > 0 || conf.faltaNoTexto.length > 0) && <div className="aviso-l">
            {conf.faltamFotos.length > 0 && <>O texto cita e falta foto marcada: <b>{conf.faltamFotos.map(nomeCitado).join(', ')}</b>. </>}
            {conf.faltaNoTexto.length > 0 && <>Foto marcada e sem citar no texto: <b>{conf.faltaNoTexto.map(nomeCitado).join(', ')}</b>.</>}
          </div>}
          {conf.exigeCantos && conf.cantosFeitos < 4 && <p className="pq claro">Fotos em X: {conf.cantosFeitos} de 4 cantos.</p>}
        </div>}
        {eq && !meuAmb && <div className="faixa aviso">Este ambiente {donoDe(eq, am.id) ? 'está com outro colega' : 'está livre: pegue-o na lista de ambientes'}. Aqui é só para ver.</div>}
        {saida && it.situacao === 'igual' && <p className="pq claro">Igual à entrada. Fotografe para comprovar.</p>}
        {saida && !it.situacao && <p className="pq claro">Compare com a entrada e escolha.</p>}
        {!saida && <div className="chips-esc"><button onClick={() => setDetalhes(true)}><Icone n="ajustes" t={16} />Detalhes</button></div>}
      </div>
      <div className="cartao fotos-item">
        {fotos.length ? <div className="tira">{fotos.map((f) => <Mini key={f.id} id={f.id} f={f} abrir={() => setVer(f.id)} />)}</div>
          : <span className="linha-ic"><span className="ic-cam"><Icone n="camera" t={18} cor="var(--laranja)" /></span><b>{saida ? 'Fotos da saída · 0' : 'Fotos · nenhuma ainda'}</b></span>}
        {aberta && <button className="cam-redonda" onClick={async () => { await salvarTexto(); setCam(true); }} aria-label="Fotografar"><Icone n="camera" cor="#fff" /></button>}
      </div>
      {saida && it.situacao === 'alterado' && <div className="cartao">
        <h4 className="rot">REPARO</h4>
        <div className="chips">{REPAROS.map((e) => <button key={e} disabled={!aberta} className={`chip ${it.reparo === e ? 'sel' : ''}`} onClick={() => muda({ reparo: e })}>{e}</button>)}</div>
        <h4 className="rot">CLASSIFICAÇÃO</h4>
        <div className="chips">{CLASSIFICACOES.map(([k, e]) => <button key={k} disabled={!aberta} className={`chip ${it.classificacao === k ? (k === 'dano' ? 'sel ruim' : 'sel') : ''}`} onClick={() => muda({ classificacao: it.classificacao === k ? '' : k })}>{e}</button>)}</div>
      </div>}
      {aberta && <div className="subitens"><span className="seta">↳</span>{subs.slice(0, 10).map((n) => <button key={n} className="chip" onClick={() => addSub(n)}>○ {n}</button>)}
        <button className="chip azul" onClick={() => { const n = prompt('Nome do subitem'); if (n?.trim()) addSub(n.trim()); }}>+ Subitem</button></div>}
      <div className="lista-amb">
        <h4>Ambiente: {am.nome}</h4>
        {doAmb.map((x, k) => {
          const nf = r.fotos.filter((f) => f.item_id === x.id && !f.oculta).length;
          return (
            <button key={x.id} className={`linha-item ${x.id === it.id ? 'at' : ''} ${x.subitem ? 'sub' : ''}`} onClick={() => irPara(x)}>
              <span className="mono">{ai + 1}.{k + 1}</span><b>{x.nome}</b>
              {saida && x.situacao ? <span className={x.situacao === 'alterado' ? 'c-ruim' : 'c-ok'}>{x.situacao === 'alterado' ? 'com alteração' : 'sem alteração'}</span>
                : x.descricao ? <span className="txt">{x.descricao}</span> : <i className="falta">{saida ? 'a verificar' : 'sem texto'}</i>}
              {nf > 0 && <span className="nf"><Icone n="camera" t={13} />{nf}</span>}
            </button>
          );
        })}
      </div>
      {aberta && <BotaoBaixo onClick={async () => { await salvarTexto(); setCam(true); }}><Icone n="camera" />Fotografar{fotos.length ? ` (${fotos.length})` : ''}</BotaoBaixo>}
      {detalhes && (
        <div className="folha-fundo" onClick={() => setDetalhes(false)}>
          <div className="folha" onClick={(e) => e.stopPropagation()}>
            <span className="puxador" /><h3>Detalhes · {it.nome}</h3>
            <h4 className="rot">{pint ? 'ESTADO DA PINTURA' : 'ESTADO'}</h4>
            <div className="chips">{(pint ? PINTURA : ESTADOS).map((e) => <button key={e} className={`chip ${(pint ? it.pintura : it.estado) === e ? 'sel' : ''}`} onClick={() => muda(pint ? { pintura: e } : { estado: e })}>{e}</button>)}</div>
            <h4 className="rot">QUANTIDADE</h4>
            <div className="qtd"><button onClick={() => muda({ quantidade: Math.max(1, it.quantidade - 1) })}>−</button><b>{it.quantidade}</b><button onClick={() => muda({ quantidade: it.quantidade + 1 })}>+</button></div>
            <button className="grande marinho" onClick={() => setDetalhes(false)}>Pronto</button>
          </div>
        </div>
      )}
      {ver && <Visualizador fotos={fotos} inicial={ver} texto={texto} exigeCantos={!!it.cantos && !saida} editavel={aberta} aoFechar={() => setVer(null)}
        aoMarcar={(f, m) => salvar((x) => { const y = x.fotos.find((z) => z.id === f.id); if (y) y.marcacao = m; x.enviado_hash = null; })}
        aoApagar={(f) => salvar((x) => { const y = x.fotos.find((z) => z.id === f.id); if (y) y.oculta = 1; })}
        aoEditar={async (f, jpeg, mini) => {
          const nf = await guardarFoto(id, it.id, it.nome, am.nome, { blob: jpeg, mini, lente: f.lente, largura: 0, altura: 0 });
          nf.origem = 'edicao'; nf.origem_id = f.id; nf.marcacao = f.marcacao; nf.capturada_em = f.capturada_em;
          await salvar((x) => { x.fotos.push(nf); const y = x.fotos.find((z) => z.id === f.id); if (y) y.oculta = 1; }); setVer(nf.id);
        }} />}
      {nova && (
        <div className="folha-fundo" onClick={() => !nova.carregando && setNova(null)}>
          <div className="folha alta" onClick={(e) => e.stopPropagation()}>
            <span className="puxador" /><h3><Icone n="brilho" cor="var(--laranja)" /> Nova</h3>
            {nova.carregando && <p className="carregando">{nova.carregando}</p>}
            {nova.erro && <><div className="faixa ruim">{nova.erro}</div><button className="grande marinho" onClick={() => setNova(null)}>Fechar</button></>}
            {nova.res && (() => { const res = nova.res!; const fatos = res.alteracoes.filter((a) => a.tipo === 'fato'); const escrita = res.alteracoes.filter((a) => a.tipo !== 'fato'); const final = comFatos(res.texto, nova.aceitas ?? []); return (<>
              <h4 className="rot">{nova.modo === 'descrever' ? 'TEXTO SUGERIDO PELAS FOTOS' : 'TEXTO REVISADO'}</h4>
              <div className="nova-res">{final || 'A Nova não devolveu texto.'}</div>
              {escrita.length > 0 && <><h4 className="rot">O QUE MUDOU</h4>{escrita.slice(0, 8).map((a, k) => <div key={k} className="nova-alt"><s>{a.de}</s> → <ins>{a.para}</ins>{a.motivo && <span className="apagado"> · {a.motivo}</span>}</div>)}</>}
              {fatos.length > 0 && <><h4 className="rot">CONFIRA: MUDA O FATO</h4>{fatos.map((a, k) => { const sel = (nova.aceitas ?? []).includes(a); return (
                <button key={k} className={`nova-alt ${sel ? 'sel' : ''}`} style={{ width: '100%', textAlign: 'left', background: sel ? 'var(--ok-suave)' : '#fff' }} onClick={() => setNova({ ...nova, aceitas: sel ? nova.aceitas!.filter((x) => x !== a) : [...(nova.aceitas ?? []), a] })}>
                  {sel ? '☑' : '☐'} Trocar <s>{a.de}</s> por <ins>{a.para}</ins>{a.motivo && <span className="apagado"> · {a.motivo}</span>}</button>); })}</>}
              {res.avisos.map((a) => <div key={a} className="aviso-l">{a}</div>)}
              {aberta && final && <button className="grande laranja" onClick={async () => { setTxt(final); await muda({ descricao: final }); setNova(null); }}>Usar este texto</button>}
              <button className="grande claro" onClick={() => setNova(null)}>Manter o meu</button>
            </>); })()}
          </div>
        </div>
      )}
      {cam && <Camera titulo={it.nome} contagem={fotos.length} aoFechar={() => setCam(false)}
        aoTirar={async (c) => { const f = await guardarFoto(id, it.id, it.nome, am.nome, c); if (!c.midia || c.midia === 'foto') f.marcacao = proximaMarcacao(conf, fotos.map((y) => y.marcacao)); await salvar((x) => { x.fotos.push(f); }); }}
        proximo={ti < todos.length - 1 ? () => { setCam(false); irPara(todos[ti + 1]); } : undefined} />}
    </div>
  );
}
