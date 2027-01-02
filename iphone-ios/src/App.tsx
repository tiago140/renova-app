// App de campo Renova para iPhone (webapp instalado na Tela de Início).
// Visual copiado do app Android (prints de test_prints/prints_test.dart): mesmas cores, fonte Poppins, telas e textos.
// Mesmo servidor e mesmo formato de dados do app Android.
import { Fragment, useCallback, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { banco, pedirArmazenamentoPersistente, sha256, uuid, type Ambiente, type Foto, type Item, type Registro, type Vistoria } from './banco';
import { aceitar, avisarInicioFora, conferirInicio, regrasInicio, agendarEnvio, baixarIndiceEntrada, baixarOrigem, buscarAgenda, checkin, emailAtual, entrar, conferirFotosDoAparelho, enviarTudo, itemDescrito, ouvirEnvio, pedirProxima, resumoDoEnvio, todaNoSistema, vistoriaSemFinalizar, type Anterior, sair, sb, type AgendaItem, type EstadoEnvio } from './servidor';
import { Camera } from './Camera';
import { TextoCurto, BotaoMapa, contarProntos, itemPronto, registroDe, ultimoAmbiente, esquecerMapa, mapaPreferido, nomeMapa, Entrada, Barra, BotaoBaixo, Mini, Tipo, TIPO_ROT, guardarFoto, novoItem, useRegistro, useTempo, type Tela } from './comum';
import { TelaItem } from './Item';
import { faixaEnvio } from './dominio/faixaEnvio';
import { Icone } from './Icone';
import { donoDe, ehLider, iniciaisDe, lerEstado, pedir, podeEditar, podePegar, primeiroNome, progressoDosMembros, sincronizarEquipe, juntarAgora } from './equipe';
import { comFatos, ditar, juntarDitado, pedirNova, temDitado, type Alteracao, type RespostaNova } from './nova';
import { Visualizador } from './Fotos';
import { conferir as conferirFotos, nomeCitado, proximaMarcacao } from './dominio/conferencia';
import { AssinaturaDesenho, CartaoAjuste, FalarAmbiente, FolhaFrustrada, MenuAmbiente, TelaReparos, estruturaDe } from './Extras';
import { descreverLote, lerFoto } from './nova';
import { inscreverPush, sairPush } from './extras';
import { avisosRenova, notificacoes, novasNaAgenda, pedirNotificacoes, tirarSeloNovo, type AvisoRenova } from './extras';
import { alertaFornecimento, pararRastreio, rastrear, rastreioLigado } from './extras';
import { baixarTrocas, buscarRefazer, enviarAssinaturas, enviarFrustradas, frustradasPendentes, historicoImovel, limparAparelho, recusarAgenda, registrarAssinatura, situacoes, tenhoAssinatura, type Situacao } from './extras';
import { adaptarEmAndamento, ambienteDaEntrada, estruturaTravada, montarDoIndice, tipoEf } from './estruturaEntrada';
import { aquecerDominio, dominio, type Pendencia, type ReparoL } from './dominio';
import { espacoLivre } from './banco';
import { AbaEnvio, useDadosEnvio } from './Envio';
import { TermoFolha } from './Termo';
import { resumoDoTermo } from './dominio/termo';
import { REGISTROS, type TipoRegistro } from './dominio/informativo';
import { CartaoPdfInicial, PdfInicial, SeloEntrada } from './VistoriaInicial';
import { apagarPdfsEnviados, prepararPdfs, usePdfDaEntrada } from './pdfEntrada';
import { PdfDaVistoria, fecharPdf } from './VisorPdf';
import { useNavegacao } from './navegacao';
import { montarDoLaudo } from './estruturaEntrada';
import { aceitarTermo, entradaPdf, termoPendente, type TermoPendente } from './servidor';
import { textoDePreenchimento } from './qualidade';
import { AMBIENTES, CLASSIFICACOES, ESTADOS, PINTURA, REPAROS, itensDoAmbiente, nomeNumerado, usaPintura } from './modelos';



export default function App() {
  const [email, setEmail] = useState<string | null | undefined>(undefined);
  const { tela, ir: setTela, voltar, lembrarInicio } = useNavegacao();
  useEffect(() => { emailAtual().then(setEmail); pedirArmazenamentoPersistente(); aplicarAparencia(); }, []);
  useEffect(() => { if (!email) return; aquecerDominio(); baixarTrocas(); enviarAssinaturas(); enviarFrustradas(); conferirFotosDoAparelho(true); limparAparelho().catch(() => {}); setInterval(() => { limparAparelho().catch(() => {}); }, 3600e3); rastrear(); if (notificacoes() === 'granted') inscreverPush(); return () => pararRastreio(); }, [email]);
  useEffect(() => {
    if (!email) return;
    const ir = () => { if (document.visibilityState === 'visible') { conferirFotosDoAparelho(); enviarTudo().then(() => { enviarAssinaturas(); enviarFrustradas(); }); } };
    ir();
    const t = setInterval(ir, 120000);
    window.addEventListener('online', ir); document.addEventListener('visibilitychange', ir);
    return () => { clearInterval(t); window.removeEventListener('online', ir); document.removeEventListener('visibilitychange', ir); };
  }, [email]);
  useEffect(() => { if (tela.t === 'inicio') { fecharPdf(); comoEstava.clear(); } }, [tela]);
  // terminou de subir: o PDF da entrada das vistorias já completas no servidor sai do celular
  useEffect(() => { let antes = -1; return ouvirEnvio((e) => { const n = e.enviando ? e.pendentes + 1 : e.pendentes; if (n === 0 && antes !== 0) apagarPdfsEnviados().catch(() => {}); antes = n; }); }, []);
  if (email === undefined) return <div className="carregando">Abrindo…</div>;
  if (!email) return <Login aoEntrar={setEmail} />;
  return (<>
    {tela.t === 'vistoria' ? <TelaVistoria key={tela.id} id={tela.id} aba={tela.aba ?? 'ambientes'} ir={setTela} voltar={voltar} />
      : tela.t === 'reparos' ? <TelaReparos key={tela.id} id={tela.id} ir={setTela} voltar={voltar} />
      : tela.t === 'item' ? <TelaItem key={tela.item} id={tela.id} itemId={tela.item} ir={setTela} voltar={voltar} />
      : <Inicio email={email} abaInicial={tela.aba} aoTrocarAba={lembrarInicio} ir={setTela} sair={async () => { await sair(); setEmail(null); }} />}
    <PdfDaVistoria />
    {tela.t === 'inicio' && <TermoPrivacidade />}
  </>);
}

/** Termo de privacidade (Tiago, 27/12/2026): só na tela inicial e com internet. "Ler depois" fecha até a próxima abertura do app. */
let termoVisto = false;
function TermoPrivacidade() {
  const [t, setT] = useState<TermoPendente | null>(null); const [li, setLi] = useState(false); const [ok, setOk] = useState(false); const [erro, setErro] = useState('');
  useEffect(() => { let vivo = true; if (!termoVisto && navigator.onLine) termoPendente().then((x) => { if (vivo) setT(x); }); return () => { vivo = false; }; }, []);
  if (!t) return null;
  const fechar = () => { termoVisto = true; setT(null); };
  const aceitar = async () => { setOk(true); setErro(''); try { await aceitarTermo(t.versao); fechar(); } catch { setErro('Não consegui registrar agora. Confira a internet e tente de novo.'); setOk(false); } };
  return <div className="folha-fundo"><div className="folha alta" role="dialog" aria-modal="true" aria-label={t.titulo}>
    <h3>{t.titulo}</h3>
    <p tabIndex={0} style={{ whiteSpace: 'pre-line', overflowY: 'auto', minHeight: 0, lineHeight: 1.45 }}>{t.texto}</p>
    <label style={{ display: 'flex', alignItems: 'center', gap: 10 }}><input type="checkbox" checked={li} onChange={(e) => setLi(e.target.checked)} style={{ width: 22, height: 22, flex: 'none', margin: 0 }} />Li e aceito</label>
    {erro && <p role="alert">{erro}</p>}
    <button className="grande laranja" disabled={!li || ok} onClick={aceitar}>Continuar</button>
    <button className="lnk" disabled={ok} onClick={fechar}>Ler depois</button>
  </div></div>;
}

// ---------- aparência (Perfil): tema, alto contraste, letras ----------
export function aplicarAparencia() {
  const d = document.documentElement; const tema = localStorage.getItem('campo-tema') ?? 'claro';
  const escuro = tema === 'escuro' || (tema === 'sistema' && matchMedia('(prefers-color-scheme: dark)').matches);
  d.dataset.tema = escuro ? 'escuro' : 'claro'; d.dataset.contraste = localStorage.getItem('campo-contraste') === '1' ? 'alto' : '';
  // todo tamanho do estilo.css multiplica por --letra (antes só mudava o que estava em rem, e quase nada estava)
  d.dataset.letras = localStorage.getItem('campo-letras') ?? 'normal';
  d.style.setProperty('--letra', { normal: '1', grande: '1.12', extra: '1.25' }[localStorage.getItem('campo-letras') ?? 'normal'] ?? '1');
}
// ---------- comuns ----------

const tipoDe = (t: string): Vistoria['tipo'] => (/SA[IÍ]DA/i.test(t) ? 'saida' : /REVIST/i.test(t) ? 'revistoria' : /CONSTAT/i.test(t) ? 'constatacao' : 'entrada');

const hojeIso = () => new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 10);
const hhmm = (s: string) => { const m = s.match(/(\d{1,2}):(\d{2})/); return m ? `${m[1].padStart(2, '0')}:${m[2]}` : ''; };
/** Horário do cartão: "09:00" ou o texto do painel quando não é hora ("Manhã", "Tarde"); antes, "Manhã" sumia. */
export const horarioDe = (s: string) => hhmm(s) || (/[a-zà-ú]/i.test(s) && !/^\d{4}-\d{2}-\d{2}/.test(s.trim()) ? s.trim() : '');
const ddmm = (iso: string) => iso.slice(0, 10).split('-').reverse().slice(0, 2).join('/');
/** "Finalize a vistoria anterior" (Tiago, 22/12/2026): só ele libera começar outra sem finalizar. */
function TravaAnterior({ x, agendaId, abrir, tentar, voltar }: { x: Anterior; agendaId: string | null; abrir: () => void; tentar: () => void; voltar: () => void }) {
  const [msg, setMsg] = useState('');
  return <div className="folha-fundo centro"><div className="dialogo">
    <h2>Finalize a vistoria anterior</h2>
    <p>{x.endereco} ainda não foi finalizada{x.sem ? `: ${x.sem === 1 ? 'falta 1 item' : `faltam ${x.sem} itens`} sem texto e concluir.` : ': falta concluir.'}</p>
    <p>A próxima só começa depois disso. Precisa de uma exceção? Peça a liberação: só o Tiago libera.</p>
    {msg && <p className="pq">{msg}</p>}
    <button className="grande laranja" onClick={abrir}>Finalizar a anterior</button>
    <div className="linha">{agendaId ? <button className="bt-cl" onClick={async () => { try { await pedirProxima(agendaId, x.id); setMsg('Pedido enviado ao Tiago. Quando ele liberar, toque em Tentar de novo.'); } catch { setMsg('Sem internet para pedir agora. Tente de novo com sinal.'); } }}>Pedir liberação</button> : <span />}
      <button className="bt-cl" onClick={tentar}>Tentar de novo</button></div>
    <div className="linha"><span /><button className="lnk" onClick={voltar}>Voltar</button></div>
  </div></div>;
}
/** Faixa de envio (Tiago, 22/12/2026), igual à do Android: subindo, tudo no sistema ou parado, e por quê. `id` vazio = o aparelho todo. */
function FaixaDeEnvio({ id, aoEntrar, soProblema, aoTocar }: { id?: string; aoEntrar?: () => void; /** Só aparece parado ou sem login: o andamento normal está na aba Envio. */ soProblema?: boolean; aoTocar?: () => void }) {
  const e = useEnvio(); const [c, setC] = useState<{ logado: boolean; total: number; ok: number; textos: boolean; tem: boolean } | null>(null);
  const [rede, setRede] = useState(navigator.onLine);
  useEffect(() => { const f = () => setRede(navigator.onLine); window.addEventListener('online', f); window.addEventListener('offline', f); return () => { window.removeEventListener('online', f); window.removeEventListener('offline', f); }; }, []);
  const ler = useRef<() => void>(() => {});
  ler.current = () => { resumoDoEnvio(id).then(setC).catch(() => {}); };
  // relê quando o envio anda e a cada 5 s (texto digitado também conta como pendente)
  useEffect(() => { ler.current(); }, [e?.pendentes, e?.enviando, id]);
  useEffect(() => { const t = setInterval(() => { if (!document.hidden) ler.current(); }, 5000); return () => clearInterval(t); }, []);
  if (!c) return null;
  const completo = c.tem && c.ok >= c.total && c.textos;
  const f = faixaEnvio({ logado: c.logado, registrada: c.tem, total: c.total, confirmadas: c.ok, textosNoSistema: c.textos, completo, semRede: !rede, falhou: !!e?.erro && !e.enviando });
  if (!f || (soProblema && (f.tom === 'subindo' || f.tom === 'noSistema'))) return null;
  const tocar = () => { if (aoTocar && f.acao !== 'entrar') return aoTocar(); if (f.acao === 'entrar') { if (aoEntrar) aoEntrar(); else location.reload(); } else void enviarTudo({ dadosAgora: true }); };
  // Terminou: uma linha discreta. Cor cheia só quando está subindo ou precisa do vistoriador (docs/VISUAL.md).
  if (f.tom === 'noSistema' || f.tom === 'semSinal') return <button className={`envio-ok ${f.tom}`} onClick={tocar} aria-live="polite"><Icone n="nuvem" t={17} cor={f.tom === 'semSinal' ? 'var(--apagado)' : 'var(--ok)'} /><span><b>{f.titulo}</b> · {f.apoio}</span></button>;
  return <button className={`faixa-envio ${f.tom}`} onClick={tocar} aria-live="polite">
    <span className="fe-linha">{f.tom === 'subindo' ? <i className="fe-gira" /> : <Icone n="nuvem" t={22} cor="#fff" />}<span><b>{f.titulo}</b><small>{f.apoio}</small></span></span>
    {f.fracao != null && <span className="fe-barra"><i style={{ width: `${Math.round(f.fracao * 100)}%` }} /></span>}
  </button>;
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
        <p className="pq apagado">Use o usuário e a senha que o escritório passou.</p>
        <label className="campo-ic"><Icone n="pessoa" /><input placeholder="nome.sobrenome" autoCapitalize="none" autoCorrect="off" value={u} onChange={(e) => setU(e.target.value)} /></label>
        <label className="campo-ic"><Icone n="cadeado" /><input placeholder="Senha" type={ver ? 'text' : 'password'} value={s} onChange={(e) => setS(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && ir()} />
          <button type="button" className="ic" onClick={() => setVer(!ver)} aria-label="Mostrar senha"><Icone n="olho" /></button></label>
        {erro && <div className="faixa ruim">{erro}</div>}
        <button className="grande laranja" disabled={ok} onClick={ir}><Icone n="entrar" />{ok ? 'Entrando…' : 'Entrar'}</button>
        <p className="pq apagado" style={{ textAlign: 'center' }}>Você só entra uma vez.</p>
      </div>
      <p className="nota-baixo">No iPhone: Safari › Compartilhar › <b>Adicionar à Tela de Início</b>. Abra sempre pelo ícone.</p>
    </div>
  );
}

// ---------- Início: No celular / Agenda ----------
function Inicio({ email, abaInicial, aoTrocarAba, ir, sair: sairApp }: { email: string; abaInicial?: 'vistorias' | 'envio'; aoTrocarAba: (a: 'vistorias' | 'envio') => void; ir: (t: Tela) => void; sair: () => void }) {
  // Duas abas (Tiago, 24/12/2026): Vistorias (a do momento em destaque, as outras em uma linha) e Envio.
  const [aba, setAba] = useState<'vistorias' | 'envio'>(abaInicial ?? 'vistorias');
  const [verDias, setVerDias] = useState(false); const [aberta, setAberta] = useState<string | null>(null);
  const [ag, setAg] = useState<{ itens: AgendaItem[]; doCache: boolean; em: string | null } | null>(null);
  const [erro, setErro] = useState('');
  const [locais, setLocais] = useState<Registro[]>([]);
  const [busca, setBusca] = useState('');
  const [perfil, setPerfil] = useState(false);
  const [novos, setNovos] = useState<Set<string>>(new Set()); const [chegou, setChegou] = useState<string[]>([]); const [avisos, setAvisos] = useState<AvisoRenova[]>([]);
  const [sit, setSit] = useState<Record<string, Situacao>>({});
  const [frust, setFrust] = useState<Set<string>>(new Set());
  const [, forcar] = useState(0);
  const [assinar, setAssinar] = useState(false);
  const [espaco, setEspaco] = useState<{ usado: number; total: number } | null>(null);
  const [msgLimpeza, setMsgLimpeza] = useState(''); const [msgPush, setMsgPush] = useState('');
  const envio = useEnvio(); const envioRef = useRef(envio); envioRef.current = envio;
  useEffect(() => { if (perfil) espacoLivre().then(setEspaco); }, [perfil]);
  const [versaoNova, setVersaoNova] = useState(() => !!(window as unknown as { campoVersaoNova?: boolean }).campoVersaoNova);
  useEffect(() => { const f = () => setVersaoNova(true); window.addEventListener('campo-versao', f); return () => window.removeEventListener('campo-versao', f); }, []);
  // Versão nova pronta (o próprio app já baixou): troca sozinho, com o vistoriador no Início, nada subindo e nenhuma folha aberta.
  useEffect(() => {
    if (!versaoNova) return;
    const t = setInterval(() => { if (navigator.onLine && !envioRef.current?.enviando && !document.querySelector('.folha-fundo') && !(document.activeElement instanceof HTMLInputElement)) location.reload(); }, 1500);
    return () => clearInterval(t);
  }, [versaoNova]);
  const carregar = useCallback(async () => {
    setErro('');
    banco.listar().then(async (l) => { setLocais(l); const fechadas = l.filter((r) => r.vistoria.status !== 'emAndamento').map((r) => r.vistoria.id); const s = await situacoes(fechadas); setSit(s);
      for (const id of fechadas) if ((s[id]?.refazer_pendentes ?? 0) > 0) await buscarRefazer(id); if (fechadas.some((id) => (s[id]?.refazer_pendentes ?? 0) > 0)) setLocais(await banco.listar()); });
    frustradasPendentes().then(setFrust);
    try { const a = await buscarAgenda(); setAg(a); if (!a.doCache) banco.listar().then((l) => prepararPdfs(a.itens, new Set(l.filter((x) => x.vistoria.status === 'emAndamento').map((x) => String(x.vistoria.agenda_id ?? '')).filter(Boolean)))).catch(() => {}); const n = await novasNaAgenda(a.itens); setNovos(n.novos); if (n.chegaram.length) setChegou(n.chegaram.map((i) => `${i.tipo} · ${i.endereco}`)); } catch (e) { setErro((e as Error).message); }
    avisosRenova().then(setAvisos);
  }, []);
  useEffect(() => { carregar(); }, [carregar]);
  // com o app aberto: confere a agenda e os avisos do escritório a cada minuto e ao voltar para o app
  useEffect(() => { const f = () => { if (document.visibilityState === 'visible' && navigator.onLine) carregar(); }; const t = setInterval(f, 60000); document.addEventListener('visibilitychange', f); return () => { clearInterval(t); document.removeEventListener('visibilitychange', f); }; }, [carregar]);
  const abaVista = useRef(aba); useEffect(() => { aoTrocarAba(aba); if (abaVista.current !== aba) { abaVista.current = aba; window.scrollTo(0, 0); } }, [aba, aoTrocarAba]);
  const env = useDadosEnvio();
  const andamento = locais.filter((r) => r.vistoria.status === 'emAndamento').sort((a, b) => b.atualizado_em.localeCompare(a.atualizado_em));
  // 100% no servidor: some da tela na hora (backup invisível de 24 h em servidor.ts). Só volta com pedido de ajuste do escritório.
  const concluidas = locais.filter((r) => r.vistoria.status !== 'emAndamento' && !todaNoSistema(r));
  useEffect(() => { banco.listar().then(setLocais).catch(() => {}); }, [envio?.enviando, envio?.pendentes]);
  const q = busca.trim().toLowerCase();
  const filtra = (s: string) => !q || s.toLowerCase().includes(q);
  const dias = useMemo(() => {
    const m = new Map<string, AgendaItem[]>();
    for (const a of (ag?.itens ?? []).filter((x) => x.minha && x.dia >= hojeIso()).sort((a, b) => (a.dia + hhmm(a.inicio)).localeCompare(b.dia + hhmm(b.inicio)))) {
      m.set(a.dia, [...(m.get(a.dia) ?? []), a]);
    }
    return [...m.entries()];
  }, [ag]);
  // Nunca duas vistorias para a mesma agenda: guarda o que está sendo criado (toque repetido) e o que já foi criado.
  const criando = useRef(new Map<string, Promise<string>>());
  const [travaGps, setTravaGps] = useState<null | { a: AgendaItem; motivo: 'sem_gps' | 'fora'; metros?: number; raio: number; aviso?: string }>(null);
  const [travaAnt, setTravaAnt] = useState<null | { a: AgendaItem; x: Anterior }>(null);
  async function iniciar(a: AgendaItem) {
    const existe = locais.find((r) => r.vistoria.agenda_id === a.id);
    if (existe && todaNoSistema(existe)) return;
    if (existe) return ir({ t: 'vistoria', id: existe.vistoria.id });
    if (a.feita) return;
    const antes = await vistoriaSemFinalizar(a.id); if (antes) { setTravaAnt({ a, x: antes }); return; }
    // Trava de GPS (Tiago, 17/12/2026): quem a equipe marcou só inicia a até 150 m do endereço da vistoria.
    const rg = await regrasInicio();
    if (rg.gps) { const c = await conferirInicio(a, rg.raio_m); if (!c.ok) { setTravaGps({ a, motivo: c.motivo, metros: c.metros, raio: rg.raio_m }); return; } }
    let p = criando.current.get(a.id);
    if (!p) { p = criarVistoria(a, email); criando.current.set(a.id, p); }
    const id = await p;
    ir({ t: 'vistoria', id });
  }
  const abertos = new Set(andamento.map((r) => r.vistoria.agenda_id).filter(Boolean));
  const localDe = (a: AgendaItem) => locais.find((r) => r.vistoria.agenda_id === a.id);
  const feita = (a: AgendaItem) => { const l = localDe(a); return !!l && l.vistoria.status !== 'emAndamento'; };
  const hojeTodas = dias.find(([d]) => d === hojeIso())?.[1] ?? [];
  const nHoje = hojeTodas.length; const feitasHoje = hojeTodas.filter((a) => feita(a) || (!localDe(a) && a.feita)).length;
  const deHoje = hojeTodas.filter((a) => !abertos.has(a.id) && !feita(a) && filtra(a.endereco)).sort((a, b) => Number(!localDe(a) && !!a.feita) - Number(!localDe(b) && !!b.feita)); // já feita vai para o fim
  const proximos = dias.filter(([d]) => d !== hojeIso()).map(([d, l]): [string, AgendaItem[]] => [d, l.filter((a) => !abertos.has(a.id) && filtra(a.endereco))]).filter(([, l]) => l.length);
  const ajustes = concluidas.filter((r) => (sit[r.vistoria.id]?.refazer_pendentes ?? 0) > 0 || Object.keys(r.refazer?.liberados ?? {}).length > 0);
  const cartao = (a: AgendaItem, lista: AgendaItem[]) => <CartaoAgenda key={a.id} a={a} local={localDe(a)} iniciar={async () => { await tirarSeloNovo(a.id); await iniciar(a); }} aceitou={carregar} frustrada={frust.has(a.id)} outras={lista} novo={novos.has(a.id)} />;
  // Pedido por aceitar fica sempre aberto: pede uma resposta. O resto é uma linha; o toque abre o cartão inteiro.
  const linhaAgenda = (a: AgendaItem, lista: AgendaItem[]) => a.aceite === 'pendente' || aberta === a.id
    ? <div key={a.id}>{cartao(a, lista)}{aberta === a.id && a.aceite !== 'pendente' && <button className="lnk centro-l" onClick={() => setAberta(null)}>Fechar ▴</button>}</div>
    : <LinhaCurta key={a.id} hora={horarioDe(a.inicio)} titulo={a.endereco} apoio={[TIPO_ROT[tipoDe(a.tipo)], a.bairro, a.cidade].filter(Boolean).join(' · ')} tipo={tipoDe(a.tipo)} novo={novos.has(a.id)} entrada={a.entrada?.selo} abrir={() => setAberta(a.id)} />;
  return (
    <div className={`pag ${aba === 'envio' ? 'com-baixo' : ''}`}>
      <header className="cab-inicio">
        <div><small className="dia-cab">{new Date().toLocaleDateString('pt-BR', { weekday: 'long', day: '2-digit', month: '2-digit' }).replace('-feira', '').replace(/^./, (c) => c.toUpperCase())}</small>
          <h1>{aba === 'envio' ? 'Envio' : nHoje ? `Hoje · ${nHoje} ${nHoje === 1 ? 'vistoria' : 'vistorias'}` : 'Suas vistorias'}</h1></div>
        <button className="redondo" onClick={() => setPerfil(true)} aria-label="Perfil"><Icone n="pessoa" /></button>
      </header>
      <div className="segmento suave">
        <button className={aba === 'vistorias' ? 'sel' : ''} onClick={() => setAba('vistorias')}><Icone n="agenda" t={18} />Vistorias</button>
        <button className={aba === 'envio' ? 'sel' : ''} onClick={() => setAba('envio')}><Icone n="subir" t={18} />Envio{env.faltam > 0 && <i className={`bolha ${env.situacao === 'enviando' ? '' : 'parada'}`} aria-label={`${env.faltam} subindo`}>{env.faltam}</i>}</button>
      </div>
      {aba === 'vistorias' && <FaixaDeEnvio soProblema aoTocar={() => setAba('envio')} />}
      {aba === 'envio' && <AbaEnvio d={env} abrir={(x) => ir({ t: 'vistoria', id: x.vistoria.id })} entrar={() => location.reload()} />}
      {chegou.length > 0 && <button className="faixa azul-s" style={{ border: 0, width: '100%' }} onClick={() => { setChegou([]); setAba('vistorias'); }}><b>{chegou.length === 1 ? 'Nova vistoria na sua agenda' : `${chegou.length} vistorias novas na sua agenda`}:</b>&nbsp;{chegou.slice(0, 2).join('; ')}</button>}
      {travaAnt && <TravaAnterior x={travaAnt.x} agendaId={travaAnt.a.id} abrir={() => ir({ t: 'vistoria', id: travaAnt.x.id })} voltar={() => setTravaAnt(null)}
        tentar={() => { const a = travaAnt.a; setTravaAnt(null); void iniciar(a); }} />}
      {travaGps && <div className="folha-fundo centro"><div className="dialogo">
        <h2 style={{ color: 'var(--pendente)' }}>{travaGps.motivo === 'fora' ? 'Você não está no endereço' : 'Ligue a localização'}</h2>
        <p>{travaGps.motivo === 'fora'
          ? `Você está a ${travaGps.metros! < 1000 ? `${travaGps.metros} m` : `${(travaGps.metros! / 1000).toFixed(1).replace('.', ',')} km`} do imóvel. Para iniciar, chegue a até ${travaGps.raio} m do endereço da vistoria.`
          : 'Não foi possível saber onde você está. Ligue a localização do celular para o Renova e tente de novo.'}</p>
        <p className="pq apagado">Endereço da vistoria errado? Avise a equipe: ela confere e libera o início ou corrige o endereço.</p>
        {travaGps.aviso && <p className="pq">{travaGps.aviso}</p>}
        <div className="linha"><button className="bt-cl" onClick={async () => { try { await avisarInicioFora(travaGps.a.id, travaGps.metros); setTravaGps({ ...travaGps, aviso: 'Equipe avisada. Quando ela liberar, toque em Tentar de novo.' }); } catch { setTravaGps({ ...travaGps, aviso: 'Sem internet para avisar agora. Tente de novo com sinal.' }); } }}>Avisar a equipe</button>
          <button className="bt-lar" onClick={() => { const a = travaGps.a; setTravaGps(null); void iniciar(a); }}>Tentar de novo</button></div>
        <div className="linha"><span /><button className="lnk" onClick={() => setTravaGps(null)}>Fechar</button></div></div></div>}
      {avisos.length > 0 && <div className="folha-fundo centro"><div className="dialogo"><h2>{avisos[0].titulo || 'Aviso da Renova'}</h2><p style={{ whiteSpace: 'pre-wrap' }}>{avisos[0].texto}</p>
        <div className="linha"><span /><button className="bt-lar" onClick={async () => { const a = avisos[0]; setAvisos(avisos.slice(1)); try { await sb.rpc('rv_app_aviso_visto', { p_id: a.id }); } catch { /* vai na próxima */ } }}>Entendi</button></div></div></div>}
      {versaoNova && <button className="faixa azul-s" style={{ border: 0, width: '100%', justifyContent: 'center' }} onClick={() => location.reload()}>Versão nova do app pronta. Toque para atualizar.</button>}
      {aba === 'vistorias' && (<>
        {ag?.doCache && <div className="faixa aviso"><Icone n="nuvem" t={16} />Sem internet · agenda salva em {ag.em ? new Date(ag.em).toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }).replace(',', ' às') : '—'}</div>}
        {erro && <div className="faixa ruim">{erro}</div>}
        {!ag && !erro && !andamento.length && <p className="apagado">Carregando a agenda…</p>}
        {(busca || andamento.length >= 4) && <label className="busca"><Icone n="busca" /><input placeholder="Buscar pelo endereço" value={busca} onChange={(e) => setBusca(e.target.value)} /></label>}
        {ajustes.length > 0 && <h3 className="sec">O ESCRITÓRIO PEDIU AJUSTE · {ajustes.length}</h3>}
        {ajustes.map((r) => <LinhaLocal key={r.vistoria.id} r={r} sit={sit[r.vistoria.id]} abrir={() => ir({ t: 'vistoria', id: r.vistoria.id })} />)}
        {andamento[0] && filtra(andamento[0].vistoria.endereco) && <Hero r={andamento[0]} abrir={() => ir({ t: 'vistoria', id: andamento[0].vistoria.id })} />}
        {andamento.length > 1 && <h3 className="sec">TAMBÉM EM ANDAMENTO · {andamento.length - 1}</h3>}
        {andamento.slice(1).filter((r) => filtra(r.vistoria.endereco)).map((r) => <LinhaCurta key={r.vistoria.id} hora={horaDe(r)} titulo={r.vistoria.endereco} apoio={`${TIPO_ROT[r.vistoria.tipo]} · ${contagemItens(r)}`} tipo={r.vistoria.tipo} abrir={() => ir({ t: 'vistoria', id: r.vistoria.id })} />)}
        {!andamento.length && deHoje[0] && cartao(deHoje[0], deHoje)}
        {(andamento.length ? deHoje : deHoje.slice(1)).length > 0 && <h3 className="sec linha"><span>DEPOIS · HOJE</span>{feitasHoje > 0 && <span className="c-ok">{feitasHoje} {feitasHoje === 1 ? 'feita' : 'feitas'}</span>}</h3>}
        {(andamento.length ? deHoje : deHoje.slice(1)).map((a) => linhaAgenda(a, deHoje))}
        {ag && !andamento.length && !deHoje.length && <div className="cartao vazio"><b>{feitasHoje ? 'As vistorias de hoje estão feitas' : 'Nada agendado para hoje'}</b><p>{feitasHoje ? 'Veja na aba Envio se já subiram.' : 'Quando o escritório agendar, aparece aqui.'}</p></div>}
        {proximos.length > 0 && <button className="lnk centro-l" aria-expanded={verDias} onClick={() => setVerDias(!verDias)}>Próximos dias · {proximos.reduce((n, [, l]) => n + l.length, 0)} {verDias ? '▴' : '▾'}</button>}
        {verDias && proximos.map(([dia, lista]) => <div key={dia} className="pilha"><h3 className="sec">{ddmm(dia)} · {lista.length}</h3>{lista.map((a) => linhaAgenda(a, lista))}</div>)}
      </>)}
      <div className="fim-lista" aria-hidden="true" />
      {aba === 'envio' && (env.situacao === 'enviando' || env.situacao === 'completo' || env.situacao === 'vazio') && <BotaoBaixo cor="claro" onClick={() => { carregar(); enviarTudo({ dadosAgora: true }); }}><Icone n="sync" />{envio?.enviando ? `Enviando · faltam ${envio.pendentes}` : 'Sincronizar agora'}</BotaoBaixo>}
      {perfil && (
        <div className="folha-fundo" onClick={() => setPerfil(false)}>
          <div className="folha" onClick={(e) => e.stopPropagation()}>
            <span className="puxador" />
            <h3>{email}</h3>
            <h4 className="rot">APARÊNCIA</h4>
            <div className="chips">{[['sistema', 'Do aparelho'], ['claro', 'Claro'], ['escuro', 'Escuro']].map(([k, t]) => <button key={k} className={`chip ${(localStorage.getItem('campo-tema') ?? 'claro') === k ? 'sel' : ''}`} onClick={() => { localStorage.setItem('campo-tema', k); aplicarAparencia(); forcar((x) => x + 1); }}>{t}</button>)}</div>
            <div className="chips">{[['normal', 'Letras normais'], ['grande', 'Grandes'], ['extra', 'Extra grandes']].map(([k, t]) => <button key={k} className={`chip ${(localStorage.getItem('campo-letras') ?? 'normal') === k ? 'sel' : ''}`} onClick={() => { localStorage.setItem('campo-letras', k); aplicarAparencia(); forcar((x) => x + 1); }}>{t}</button>)}
              <button className={`chip ${localStorage.getItem('campo-contraste') === '1' ? 'sel' : ''}`} onClick={() => { localStorage.setItem('campo-contraste', localStorage.getItem('campo-contraste') === '1' ? '0' : '1'); aplicarAparencia(); forcar((x) => x + 1); }}>Alto contraste</button></div>
            <h4 className="rot">CÂMERA E ESPAÇO</h4>
            {espaco && <p className="pq">Usando {(espaco.usado / 1048576).toFixed(0)} MB de {(espaco.total / 1073741824).toFixed(1)} GB liberados pelo iPhone para o app.</p>}
            <button className="linha-menu" onClick={async () => { setMsgLimpeza('Conferindo com o escritório…'); const x = await limparAparelho(true).catch(() => null); setMsgLimpeza(x ? (x.vistorias ? `Liberado: ${x.vistorias} vistoria(s) e ${x.fotos} foto(s) já liberadas no painel.` : 'Nada para limpar: só sai do aparelho o que o painel já liberou e confirmou.') : 'Sem internet agora.'); carregar(); }}><Icone n="celular" />Liberar espaço</button>
            {msgLimpeza && <p className="pq">{msgLimpeza}</p>}
            <h4 className="rot">APLICATIVO DE MAPA</h4>
            <p className="pq">{mapaPreferido() ? `Abrindo sempre no ${nomeMapa(mapaPreferido())}.` : 'O app pergunta a cada vez: Waze, Google Maps ou Mapas.'}</p>
            {mapaPreferido() && <button className="linha-menu" onClick={() => { esquecerMapa(); setMsgLimpeza((x) => x + ''); setPerfil(false); }}><Icone n="mapa" />Voltar a perguntar</button>}
            <h4 className="rot">NOTIFICAÇÕES</h4>
            {notificacoes() === 'granted' ? <p className="pq">{localStorage.getItem('campo-push') ? 'Ativas neste iPhone: nova vistoria, recado do escritório, pedido de ajuste e pedido de envio chegam mesmo com o app fechado.' : `Permitidas, mas este aparelho ainda não foi inscrito${msgPush ? ` (${msgPush})` : ''}.`}{!localStorage.getItem('campo-push') && <button className="lnk" onClick={async () => { setMsgPush(await inscreverPush()); forcar((x) => x + 1); }}> Tentar de novo</button>}</p>
              : notificacoes() === 'sem' ? <p className="pq">Este iPhone só libera notificações com o app instalado pela Tela de Início (iOS 16.4 ou mais novo).</p>
              : <button className="linha-menu" onClick={async () => { const r = await pedirNotificacoes(); if (r !== 'granted' && r !== 'denied' && r !== 'default') setMsgPush(r); forcar((x) => x + 1); }}><Icone n="info" />{notificacoes() === 'denied' ? 'Notificações bloqueadas: libere em Ajustes › Notificações › Renova Vistoria' : 'Ativar notificações'}</button>}
            <h4 className="rot">LOCALIZAÇÃO DO EXPEDIENTE</h4>
            <TextoCurto>Durante a vistoria, o app registra por onde você passou (só com o app aberto). Fora da vistoria nada é registrado. O registro serve para o escritório saber onde a equipe está e para conferir a distância até o endereço ao concluir.</TextoCurto>
            <div className="chips"><button className={`chip ${rastreioLigado() ? 'sel' : ''}`} onClick={() => { localStorage.setItem('campo-rastreio', '1'); rastrear(); forcar((x) => x + 1); }}>Ativa</button><button className={`chip ${!rastreioLigado() ? 'sel ruim' : ''}`} onClick={() => { localStorage.setItem('campo-rastreio', '0'); pararRastreio(); forcar((x) => x + 1); }}>Desligada</button></div>
            <h4 className="rot">CONTA</h4>
            <button className="linha-menu" onClick={() => setAssinar(true)}><Icone n="lapis" />Refazer minha assinatura</button>
            <button className="linha-menu" onClick={async () => { await sairPush(); sairApp(); }}><Icone n="entrar" />Sair</button>
            <p className="pq apagado">Renova Campo para iPhone · mesmas regras do app Android. O envio e a localização funcionam com o app aberto.</p>
            {assinar && <AssinaturaDesenho aoFechar={() => setAssinar(false)} aoSalvar={() => setAssinar(false)} />}
          </div>
        </div>
      )}
    </div>
  );
}

const contagemItens = (r: Registro) => { const c = contarProntos(r); return c.total ? `${c.prontos} de ${c.total} itens prontos` : 'sem ambientes ainda'; };
const horaDe = (r: Registro) => { const q = r.vistoria.agendada_para || r.vistoria.inicio; return q ? new Date(q).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' }) : ''; };

function Hero({ r, abrir }: { r: Registro; abrir: () => void }) {
  const v = r.vistoria; const c = contarProntos(r);
  return (
    <div className="cartao hero2">
      <div className="linha"><Tipo t={v.tipo} /><span className="apagado pq">{horaDe(r)}</span></div>
      <h2>{v.endereco}</h2>
      {v.solicitante && <p className="apagado pq">{v.solicitante}</p>}
      <span className="barra-prog azul"><i style={{ width: `${c.total ? Math.round((c.prontos / c.total) * 100) : 0}%` }} /></span>
      <p className="apagado pq">{contagemItens(r)}</p>
      <div className="dois-bt"><BotaoMapa className="bt-cl" lat={v.latitude} lng={v.longitude} endereco={v.endereco} /><button className="bt-lar" onClick={abrir}><Icone n="play" />Continuar</button></div>
    </div>
  );
}
/** Vistoria em uma linha: hora, endereço, tipo e lugar. O toque abre. */
function LinhaCurta({ hora, titulo, apoio, tipo, novo, entrada, abrir }: { hora: string; titulo: string; apoio: string; tipo: string; novo?: boolean; entrada?: 'renova' | 'terceiros' | null; abrir: () => void }) {
  return <button className="cartao linha-curta" onClick={abrir}><b className={`hora-c c-${tipo}`}>{hora || '—'}</b>
    <span className="lc-t"><b>{titulo}</b><small>{apoio}</small>{(novo || entrada) && <span className="selos">{novo && <span className="selo laranja-s">NOVO</span>}<SeloEntrada selo={entrada} /></span>}</span><Icone n="dir" cor="var(--apagado)" /></button>;
}
/** Topo dos cartões (Tiago, 20/12/2026): horário grande (sem caixa fixa, nunca cortado), tipo na cor do tipo
 * e imobiliária em destaque; endereço logo abaixo. Com letras grandes, horário e tipo descem de linha. */
function TopoCartao({ horario, dia, tipo, imobiliaria, endereco, local, extra }: { horario: string; dia?: string; tipo: Vistoria['tipo']; imobiliaria: string; endereco: string; local?: string; extra?: ReactNode }) {
  return (<>
    <span className="topo-v"><b className={`hora-g c-${tipo}`}>{horario || 'Sem horário'}</b>{dia && <small className="dia-g">{dia}</small>}<Tipo t={tipo} />{extra}</span>
    {imobiliaria && <span className="imob-g"><Icone n="predio" t={18} />{imobiliaria}</span>}
    <b className="end-g">{endereco}</b>
    {local && <span className="apagado local-g">{local}</span>}
  </>);
}
export function LinhaLocal({ r, abrir, sit }: { r: Registro; abrir: () => void; sit?: Situacao }) {
  const falta = r.fotos.filter((f) => !f.enviada_em).length;
  const quando = r.vistoria.agendada_para || r.vistoria.inicio;
  const [mais, setMais] = useState(false);
  const hora = quando ? new Date(quando).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' }) : '';
  const dia = quando && quando.slice(0, 10) !== hojeIso() ? ddmm(quando) : undefined;
  return (
    <div className={`cartao linha-vist2 b-${r.vistoria.tipo}`} role="button" tabIndex={0} onClick={abrir}>
      <span className="linha-topo"><span className="col"><TopoCartao horario={hora} dia={dia} tipo={r.vistoria.tipo} imobiliaria={r.vistoria.solicitante} endereco={r.vistoria.endereco} /></span><Icone n="dir" /></span>
      <span className="selos"><span className="selo cinza">{r.vistoria.status === 'emAndamento' ? 'EM ANDAMENTO' : 'CONCLUÍDA'}</span>
        {falta > 0 ? <span className="selo cinza"><Icone n="nuvem" t={13} />{falta} para enviar</span> : <span className="selo verde">ENVIADA</span>}
        {sit?.situacao && <span className={`selo ${sit.situacao === 'liberada' || sit.situacao === 'encerrada' ? 'verde' : 'cinza'}`}>{{ emRevisao: 'EM REVISÃO', liberada: 'LIBERADA', emContestacao: 'EM CONTESTAÇÃO', encerrada: 'ENCERRADA' }[sit.situacao] ?? sit.situacao.toUpperCase()}</span>}
        {(sit?.refazer_pendentes ?? 0) > 0 && <span className="selo vermelho-s">REFAZER · {sit!.refazer_pendentes}</span>}</span>
      {sit?.codigo_rv && <button className="ver-mais-c" onClick={(e) => { e.stopPropagation(); setMais(!mais); }}>{mais ? 'Ver menos ▴' : 'Ver mais ▾'}</button>}
      {mais && sit?.codigo_rv && <span className="codigo">{sit.codigo_rv}</span>}
    </div>
  );
}
export function CartaoAgenda({ a, local, iniciar, aceitou, frustrada, outras, novo }: { a: AgendaItem; local?: Registro; iniciar: () => Promise<void>; aceitou: () => void; frustrada?: boolean; outras?: AgendaItem[]; novo?: boolean }) {
  const t = tipoDe(a.tipo);
  const [ocupado, setOcupado] = useState(false);
  const [mais, setMais] = useState(false);
  const grande = (a.m2 ?? 0) >= 200;
  const [folha, setFolha] = useState<null | 'frustrada' | 'recusar' | 'historico'>(null);
  const [motivo, setMotivo] = useState(''); const [hist, setHist] = useState<Record<string, unknown>[] | null>(null); const [erro, setErro] = useState('');
  // Só compara horas de verdade (antes "Manhã" e "Tarde" viravam vazio e davam falso aviso de mesmo horário).
  const conflito = hhmm(a.inicio) ? (outras ?? []).find((o) => o.id !== a.id && hhmm(o.inicio) === hhmm(a.inicio)) : undefined;
  const pendente = a.aceite === 'pendente';
  return (
    <div className={`cartao agenda agenda2 f-${t}`}>
      <TopoCartao horario={horarioDe(a.inicio)} tipo={t} imobiliaria={a.imobiliaria} endereco={a.endereco} local={[a.bairro, a.cidade].filter(Boolean).join(' · ')}
        extra={novo ? <span className="selo laranja-s">NOVO</span> : undefined} />
      {a.entrada?.selo && <span className="selos"><SeloEntrada selo={a.entrada.selo} /></span>}
      {conflito && <span className="faixa aviso">Mesmo horário de outra vistoria ({conflito.endereco}). Avise o escritório.</span>}
      {frustrada && <span className="faixa ruim">Visita frustrada registrada. Sobe quando houver internet.</span>}
      {erro && <span className="faixa ruim">{erro}</span>}
      <div className="bts-ag">
        <BotaoMapa className="bt-cl" lat={a.lat} lng={a.lng} endereco={[a.endereco, a.bairro, a.cidade].filter(Boolean).join(', ')} />
        {a.entrada?.pdf && !pendente && <PdfInicial agendaId={a.id} tipo={t} endereco={a.endereco} cheia />}
        {pendente
          ? <button className="bt-lar" disabled={ocupado} onClick={async () => { setOcupado(true); setErro(''); try { await aceitar(a.id); aceitou(); } catch (e) { setErro((e as Error).message); } finally { setOcupado(false); } }}><Icone n="ok" />Aceitar</button>
          : local && todaNoSistema(local) ? <span className="selo verde no-sistema"><Icone n="nuvem" t={16} />No sistema</span>
          : !local && a.feita ? <span className="selo verde no-sistema"><Icone n="ok" t={16} />Já feita</span>
          : <button className="bt-lar" disabled={ocupado} onClick={async () => { setOcupado(true); try { await iniciar(); } finally { setOcupado(false); } }}><Icone n="play" />{local ? 'Continuar' : ocupado ? 'Preparando…' : 'Iniciar vistoria'}</button>}
      </div>
      {pendente && <button className="pilula-pq ruim" onClick={() => setFolha('recusar')}>Recusar</button>}
      <button className="ver-mais-c" onClick={() => setMais(!mais)}>{mais ? 'Ver menos ▴' : 'Ver mais ▾'}</button>
      {mais && <div className="mais-c">
        {a.codigo && <span className="codigo">{a.codigo}</span>}
        {grande ? <span className="faixa laranja-s">Imóvel grande: {a.m2} m²{a.mobiliado ? ' · mobiliado' : ''}, reserve mais tempo</span>
          : (a.m2 || a.mobiliado) ? <span className="apagado">{a.m2 ? `${a.m2} m² · ` : ''}{a.mobiliado ? 'mobiliado' : 'sem móveis'}</span> : null}
        {a.obs && <div className="obs">{a.obs}</div>}
        {a.equipe && <span className="faixa azul-s"><Icone n="grupo" t={16} />Vistoria em equipe · {a.equipe.membros.length} vistoriadores</span>}
        <div className="duas-pq">
          {!local && !pendente && <button className="pilula-pq" onClick={() => setFolha('frustrada')}>Visita frustrada</button>}
          <button className="pilula-pq" onClick={async () => { setFolha('historico'); setHist(null); try { setHist(await historicoImovel(a.endereco)); } catch { setHist([]); } }}>Histórico do imóvel</button>
        </div>
      </div>}
      {folha === 'frustrada' && <FolhaFrustrada agendaId={a.id} endereco={a.endereco} aoFechar={() => setFolha(null)} aoRegistrar={() => { setFolha(null); aceitou(); }} />}
      {folha === 'recusar' && <div className="folha-fundo centro" onClick={() => setFolha(null)}><div className="dialogo" onClick={(e) => e.stopPropagation()}>
        <h2>Recusar esta vistoria?</h2><p>O escritório é avisado e passa para outro vistoriador.</p><input autoFocus placeholder="Motivo" value={motivo} onChange={(e) => setMotivo(e.target.value)} />
        <div className="linha"><button className="bt-lar" onClick={() => setFolha(null)}>Voltar</button><button className="bt-lar c-ruim" disabled={!motivo.trim()} onClick={async () => { try { await recusarAgenda(a.id, motivo.trim()); setFolha(null); aceitou(); } catch (e) { setErro((e as Error).message); setFolha(null); } }}>Recusar</button></div>
      </div></div>}
      {folha === 'historico' && <div className="folha-fundo" onClick={() => setFolha(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><h3>Histórico do imóvel</h3><p className="pq apagado">{a.endereco}</p>
        {!hist && <p className="carregando">Buscando…</p>}
        {hist && !hist.length && <p className="pq">Nenhuma vistoria anterior encontrada neste endereço.</p>}
        {(hist ?? []).map((h, k) => <div key={k} className="comp-l"><b>{String(h.tipo ?? '').toUpperCase()} · {h.data ? new Date(String(h.data)).toLocaleDateString('pt-BR') : ''}<br /><span className="txt">{String(h.codigo ?? h.codigo_rv ?? '')} {String(h.endereco ?? '')}</span></b></div>)}
        <button className="grande marinho" onClick={() => setFolha(null)}>Fechar</button>
      </div></div>}
    </div>
  );
}
/** Tela de envio: mostra o andamento e segura a tela acesa. No iPhone o envio só anda com o app aberto. */
// ---------- criar vistoria a partir da agenda ----------
/** Monta a saída (ambientes, itens, textos e fotos) a partir da vistoria de origem já guardada no servidor. */
async function montarDaOrigem(r: Registro, origemId: string) {
  const id = r.vistoria.id;
  const o = await baixarOrigem(origemId);
  const mapa = new Map<string, string>();
  ((o?.ambientes as Ambiente[]) ?? []).forEach((x, i) => { const nid = uuid(); mapa.set(x.id, nid); r.ambientes.push({ id: nid, vistoria_id: id, nome: x.nome, ordem: i, observacao: '', complemento: x.complemento ?? '', faxina: null, faxina_texto: '' }); });
  r.entrada_fotos = {}; r.entrada_fotos_em = {}; for (const f of ((o?.fotos as { item_id: string; storage_path?: string; oculta?: number; midia?: string; capturada_em?: string }[]) ?? [])) if (f.storage_path && !f.oculta && f.midia !== 'video') { (r.entrada_fotos[f.item_id] ??= []).push(f.storage_path); (r.entrada_fotos_em[f.item_id] ??= []).push(f.capturada_em ?? ''); }
  const idsItens = new Map<string, string>(); const pais: [Item, string | null][] = [];
  for (const x of ((o?.itens as Item[]) ?? [])) { const am = mapa.get(x.ambiente_id); if (am) { const n = novoItem(am, x.nome, x.ordem, { entrada_texto: x.descricao ?? '', entrada_item_id: x.id, subitem: x.subitem ?? 0, cantos: x.cantos ?? 0, copiloto: JSON.stringify({ ficha_entrada: x.ficha ?? '{}' }) }); idsItens.set(x.id, n.id); pais.push([n, x.pai_id]); r.itens.push(n); } }
  for (const [n, p] of pais) if (p) n.pai_id = idsItens.get(p) ?? null;
  return r.ambientes.length;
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
    try { await montarDaOrigem(r, a.origem.id);
    } catch { /* sem a origem: monta vazio */ }
  }
  // Entrada enviada como arquivo (ZIP + JSON + PDF): a saída nasce igualzinha a ela (Tiago, 16/12/2026).
  if (tipo === 'saida' && !r.ambientes.length) {
    try { const ind = await baixarIndiceEntrada(a.id); if (ind) montarDoIndice(r, ind, a.id); } catch { /* sem o arquivo: monta vazio */ }
  }
  // Vistoria inicial em PDF no padrão da Renova: o servidor já leu; a saída nasce montada, como no Android. PDF de
  // terceiros não monta nada (24/12/2026): o vistoriador abre o PDF pelo botão e monta os ambientes.
  if (tipo === 'saida' && !r.ambientes.length && a.entrada?.montar) {
    const p = await entradaPdf(a.id); if (p?.laudo && p.selo !== 'terceiros') montarDoLaudo(r, p.laudo);
  }
  // Entrada de terceiros (PDF de outra empresa) e nada montado: saída livre, como se fosse do zero.
  if (tipo === 'saida' && a.entrada?.selo === 'terceiros' && !a.origem?.id && !r.ambientes.length && !r.entrada_zip) r.vistoria.livre = true;
  await banco.gravar(r);
  return id;
}

// ---------- Vistoria: Ambientes / Geral e medidores ----------
const MED: Record<string, { nome: string; ic: string }> = { energia: { nome: 'Energia', ic: 'raio' }, agua: { nome: 'Água', ic: 'gota' }, gas: { nome: 'Gás', ic: 'chama' } };
/** Como a vistoria estava ao abrir um item (ambiente aberto, chaves, dados): o Voltar devolve igual. */
const comoEstava = new Map<string, { amb?: string | null; chaves: boolean | null; dados: boolean }>();
function TelaVistoria({ id, aba, ir, voltar }: { id: string; aba: 'ambientes' | 'imovel' | 'envio'; ir: (t: Tela) => void; voltar: () => void }) {
  const { r, salvar, recarregar, desfazer, pilha } = useRegistro(id);
  const [puxando, setPuxando] = useState(false); const [msgOrigem, setMsgOrigem] = useState('');
  const [lote, setLote] = useState<null | { fase: 'perguntar' | 'rodando' | 'fim'; total: number; feitos: number; escritos: number; falhas: string[] }>(null); const loteCancel = useRef(false);
  const [verG, setVerG] = useState<{ itemId: string; foto: string } | null>(null);
  const [menuAmb, setMenuAmb] = useState<Ambiente | null>(null);
  const [falaAmb, setFalaAmb] = useState<Ambiente | null>(null);
  const [buscaItem, setBuscaItem] = useState<string | null>(null);
  const [toast, setToast] = useState('');
  const [medAberto, setMedAberto] = useState<string | null>(null);
  const [etapa, setEtapa] = useState<null | { t: 'tipo' } | { t: 'chaves' } | { t: 'semMedidor' } | { t: 'confira'; lista: Pendencia[] } | { t: 'aprovados'; lista: Item[] } | { t: 'fora'; msg: string } | { t: 'assinar' } | { t: 'desenhar' }>(null);
  const pulos = useRef<Set<string>>(new Set());
  const [nReparos, setNReparos] = useState(0);
  useEffect(() => { if (r && r.vistoria.tipo !== 'saida' && r.vistoria.tipo !== 'revistoria') dominio<ReparoL[]>('reparos', estruturaDe(r)).then((l) => setNReparos(l.length)).catch(() => {}); }, [r]);
  // Saída com entrada enviada como arquivo: monta a estrutura (se está vazia) ou liga a saída já começada à entrada,
  // sem apagar nada. Uma vez por vistoria; precisa de internet.
  const [msgEstrutura, setMsgEstrutura] = useState('');
  const ligouEstrutura = useRef('');
  useEffect(() => {
    if (!r || r.vistoria.tipo !== 'saida' || !r.vistoria.agenda_id || r.vistoria.status !== 'emAndamento' || r.entrada_zip || r.vistoria.entrada_id) return;
    if (ligouEstrutura.current === r.vistoria.id || !navigator.onLine) return;
    ligouEstrutura.current = r.vistoria.id;
    const agendaId = r.vistoria.agenda_id;
    baixarIndiceEntrada(agendaId).then(async (ind) => {
      if (!ind) return;
      let res = { ligados: 0, semPar: 0 };
      await salvar((x) => {
        if (x.entrada_zip) return;
        if (!x.ambientes.length) montarDoIndice(x, ind, agendaId); else res = adaptarEmAndamento(x, ind, agendaId);
      }, 'Estrutura da entrada');
      if (res.ligados || res.semPar) setMsgEstrutura(`Ligamos ${res.ligados} item(ns) à entrada.${res.semPar ? ` ${res.semPar} ficaram sem correspondência (veja abaixo).` : ''}`);
    }).catch(() => { ligouEstrutura.current = ''; });
  }, [r?.vistoria.id, r?.vistoria.status]); // eslint-disable-line react-hooks/exhaustive-deps
  // Três telas (Tiago, 24/12/2026): Vistoria (ambientes, chaves e finalizar), Imóvel (medidores, dados e registros) e Envio.
  const env = useDadosEnvio(); const [novoItemEm, setNovoItemEm] = useState<Ambiente | null>(null); const [verTermo, setVerTermo] = useState(false);
  const [menuV, setMenuV] = useState(false); const [itemAberto, setItemAberto] = useState<string | null>(null);
  // Um toque abre ou fecha na hora (sem esperar o segundo); dois toques rápidos no mesmo lugar entram no item. Escuta a tela
  // toda porque a lista pode andar entre um toque e outro, e o segundo não pode cair no item vizinho.
  const toqueItem = useRef<{ id: string; t: number; x: number; y: number } | null>(null);
  useEffect(() => {
    const ver = (e: MouseEvent) => { const u = toqueItem.current; toqueItem.current = null; if (!u || e.timeStamp - u.t > 350 || Math.hypot(e.clientX - u.x, e.clientY - u.y) > 32) return; e.preventDefault(); e.stopPropagation(); ir({ t: 'item', id, item: u.id }); };
    document.addEventListener('click', ver, true); return () => document.removeEventListener('click', ver, true);
  }, [id]);
   const [ambAberto, setAmbAberto] = useState<string | null | undefined>(comoEstava.get(id)?.amb); const [verChaves, setVerChaves] = useState<boolean | null>(comoEstava.get(id)?.chaves ?? null); const [verDados, setVerDados] = useState(comoEstava.get(id)?.dados ?? false);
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
  const [frustrar, setFrustrar] = useState(false);
  const [regraMed, setRegraMed] = useState(false);
  useEffect(() => { regrasInicio().then((x) => setRegraMed(x.medidor)).catch(() => {}); }, []);
  // Aberta antes e ainda sem foto: também espera a anterior ser finalizada.
  const [antes, setAntes] = useState<Anterior | null>(null); const pdfE = usePdfDaEntrada(r?.vistoria.agenda_id); const vazia = !!r && r.vistoria.status === 'emAndamento' && !r.fotos.length; const agendaDaqui = r?.vistoria.agenda_id ?? null;
  const verAntes = useCallback(() => { if (vazia) vistoriaSemFinalizar(agendaDaqui, id).then(setAntes); else setAntes(null); }, [vazia, agendaDaqui, id]);
  useEffect(() => { verAntes(); }, [verAntes]);
  if (!r) return <div className="carregando">Abrindo…</div>;
  if (antes) return <div className="pag"><Barra r={r} voltar={voltar} /><TravaAnterior x={antes} agendaId={agendaDaqui} abrir={() => ir({ t: 'vistoria', id: antes.id })} tentar={verAntes} voltar={voltar} /></div>;
  const v = r.vistoria; const eq = r.equipe ?? null; const lider = !eq || ehLider(eq);
  const emAjuste = Object.keys(r.refazer?.liberados ?? {}).length > 0;
  const termoNaTela = (v.tipo === 'saida' || v.tipo === 'revistoria') && !eq;
  const aberta = v.status === 'emAndamento' && !(eq && !lider && eq.parte_concluida);
  const fotosDe = (itemId: string) => r.fotos.filter((f) => f.item_id === itemId && !f.oculta);
  const faltaMed = (t: string) => { const m = r.medidores.find((x) => x.tipo === t)!; const f = fotosDe(`medidor:${id}:${t}`).length;
    return m.nao_possui ? (f ? '' : 'falta a foto do local') : !f ? 'falta a foto' : !m.numero && !m.leitura ? 'falta o nº ou a leitura' : ''; };
  const medPend = lider ? (['energia', 'agua', 'gas'] as const).filter((t) => faltaMed(t)) : [];
  const medSel = medAberto ?? medPend[0] ?? 'energia';
  // Medidor obrigatório (Tiago, 17/12/2026): para quem a equipe marcou, os ambientes só abrem com a foto de cada medidor
  // (ou a foto que comprove que não há medidor/leitura). Igual ao Android (dominio/medidor.dart, faltasInicioMedidores).
  const medSemFoto = (['energia', 'agua', 'gas'] as const).filter((t) => !fotosDe(`medidor:${id}:${t}`).length);
  const travaMed = regraMed && lider && aberta && !emAjuste && medSemFoto.length > 0;
  const abaEf = travaMed ? 'imovel' : aba;
  const setAba = (a: typeof aba) => { if (a !== abaEf) ir({ t: 'vistoria', id, aba: a }); };
  // Visita frustrada de dentro da vistoria: só enquanto ela ainda não começou por dentro (nenhuma foto de ambiente
  // e nenhum item escrito). Foto de medidor ou de chaves não impede (Tiago, 07/12/2026): o medidor fica do lado de fora
  // e o vistoriador fotografa antes de descobrir que não entra. Em equipe e em ajuste não aparece.
  const podeFrustrar = !!v.agenda_id && v.status === 'emAndamento' && !emAjuste && !eq && r.fotos.every((f) => !!f.oculta || /^(medidor|chaves):/.test(f.item_id)) && r.itens.every((i) => !(i.descricao ?? '').trim());
  const cartaoFrustrada = podeFrustrar ? <div className="cartao etapa"><h3><Icone n="info" cor="var(--laranja)" />Não conseguiu entrar no imóvel?</h3>
    <p>Ninguém apareceu, chave não abre, imóvel impedido ou cancelada na hora. Registre a visita frustrada antes de começar a vistoria por dentro.</p>
    <div className="chips"><button className="chip c-ruim" onClick={() => setFrustrar(true)}>Visita frustrada</button></div></div> : null;
  /** Observação do imóvel e termo de comparecimento: criados só no primeiro toque, para não sair em branco na vistoria. */
  async function abrirRegistro(t: TipoRegistro) {
    const alvo = r!.itens.find((i) => registroDe(r!, i) === t);
    // saída e revistoria: o termo é assinado na tela; o item só com texto e foto fica para entrada, equipe e quem já o tinha feito
    if (t === 'termo' && termoNaTela && !alvo) { setNovoAmb(false); setVerTermo(true); return; }
    if (alvo) return ir({ t: 'item', id, item: alvo.id });
    const n = REGISTROS[t]; let novo = '';
    await salvar((x) => {
      let am = x.ambientes.find((a) => a.nome.trim().toLowerCase() === n.ambiente.toLowerCase());
      if (!am) { am = { id: uuid(), vistoria_id: id, nome: n.ambiente, ordem: x.ambientes.length, observacao: '', complemento: '', faxina: null, faxina_texto: '', ...(estruturaTravada(x) ? { extra: 1 } : {}) }; x.ambientes.push(am); if (x.equipe) x.equipe.pendentes.push({ chave: am.id, acao: 'pegar', em: new Date().toISOString() }); }
      const it = novoItem(am.id, n.item, x.itens.filter((i) => i.ambiente_id === am!.id).length, { extra: 1 }); novo = it.id; x.itens.push(it);
    });
    if (eq) sincronizarEquipe(id);
    setNovoAmb(false); if (novo) ir({ t: 'item', id, item: novo });
  }
  /** Item ou subitem a mais, também em ambiente que veio da entrada (Tiago, 24/12/2026). O que veio da entrada continua sem renomear nem apagar. */
  async function addItem(am: Ambiente, nome: string, pai: string | null) {
    const n = await dominio<string>('nome', { nome: nome.trim() }).catch(() => nome.trim()); let novo = '';
    await salvar((x) => {
      const l = x.itens.filter((i) => i.ambiente_id === am.id).sort((a, b) => a.ordem - b.ordem); const p = pai ? l.find((i) => i.id === pai) : undefined;
      const ultimoDoPai = p ? l.filter((i) => i.id === p.id || i.pai_id === p.id).pop() : undefined;
      const it = novoItem(am.id, nomeNumerado(n, l.map((i) => i.nome)), ultimoDoPai ? ultimoDoPai.ordem + 0.5 : l.length, { extra: 1, ...(p ? { subitem: 1, pai_id: p.id } : {}) });
      novo = it.id; [...l, it].sort((a, b) => a.ordem - b.ordem).forEach((i, k) => { i.ordem = k; }); x.itens.push(it);
    }, `Adicionar ${n}`);
    setNovoItemEm(null); if (novo) ir({ t: 'item', id, item: novo });
  }
  async function addAmbiente(tipo: string, complemento = '') {
    const nome = nomeNumerado(tipo, r!.ambientes.map((a) => a.nome));
    const travada = estruturaTravada(r!);
    const am: Ambiente = { id: uuid(), vistoria_id: id, nome, ordem: r!.ambientes.length, observacao: '', complemento, faxina: null, faxina_texto: '', ...(travada ? { extra: 1 } : {}) };
    const { itens } = await itensDoAmbiente(nome);
    const novos = itens.map((it, k) => novoItem(am.id, it.nome, k, { cantos: it.cantos ? 1 : 0 }));
    await salvar((x) => { x.ambientes.push(am); x.itens.push(...novos); if (x.equipe) x.equipe.pendentes.push({ chave: am.id, acao: 'pegar', em: new Date().toISOString() }); });
    if (eq) sincronizarEquipe(id);
    setNovoAmb(false); if (novos[0]) ir({ t: 'item', id, item: novos[0].id });
  }
  // Trava da conclusão (Tiago, 07/12/2026, caso Rua dos Jatobás; igual ao Android, dominio/trava_conclusao.dart): só o
  // defeito que aconteceu — descrição de preenchimento ("Sistema."), já avisada na hora, no item. Item sem descrição ou
  // sem foto continua como aviso. Na saída, só os itens com alteração (os demais guardam o texto da entrada).
  function travas(): string[] {
    const e: string[] = []; const saida = tipoEf(r!) !== 'entrada';
    for (const am of r!.ambientes.filter((a) => !eq || donoDe(eq, a.id) === eq.eu)) for (const it of r!.itens.filter((i) => i.ambiente_id === am.id && !registroDe(r!, i))) {
      // Item sem texto também trava desde 22/12/2026 (igual ao Android).
      if (!itemDescrito(it, saida) && !textoDePreenchimento(it.descricao ?? '')) { e.push(`${am.nome} › ${it.nome}: ${!saida ? 'falta a descrição' : it.situacao ? 'falta escrever o que mudou' : 'falta marcar se mudou'}`); continue; }
      if (saida && it.situacao !== 'alterado') continue;
      const texto = (it.descricao ?? '').trim();
      if (textoDePreenchimento(texto)) e.push(`${am.nome} › ${it.nome}: "${texto}" não descreve o item`);
    }
    return e;
  }
  function conferir(): string[] {
    const e: string[] = [];
    for (const t of medPend) e.push(`Medidor de ${MED[t].nome.toLowerCase()}: ${faltaMed(t)}`);
    for (const am of r!.ambientes.filter((a) => !eq || donoDe(eq, a.id) === eq.eu)) for (const it of r!.itens.filter((i) => i.ambiente_id === am.id && !registroDe(r!, i))) {
      const igual = tipoEf(r!) !== 'entrada' && it.situacao === 'igual';
      if (!fotosDe(it.id).length && !it.descricao.trim() && !igual) e.push(`${am.nome} › ${it.nome}: sem foto e sem texto`);
      else if (!it.descricao.trim() && !igual) e.push(`${am.nome} › ${it.nome}: sem texto`);
      if (tipoEf(r!) !== 'entrada' && !it.situacao) e.push(`${am.nome} › ${it.nome}: marque Sem alteração ou Com alteração`);
      if (it.situacao === 'alterado' && !it.reparo && am.extra !== 1) e.push(`${am.nome} › ${it.nome}: com alteração e sem o reparo`);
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
  /** Conclusão no passo a passo do Android: medidores e tipo travam; o resto avisa e deixa "concluir assim mesmo". */
  async function concluir(): Promise<boolean> {
    const pula = pulos.current;
    { const t = travas(); if (t.length) { setFaltas(t); return false; } }
    if (!lider) { const e = conferir(); if (e.length) { setFaltas(e); return false; } await salvar((x) => { if (x.equipe) x.equipe.parte_concluida = true; x.enviado_hash = null; }); enviarTudo({ dadosAgora: true }); return true; }
    if (medPend.length) { setFaltas(medPend.map((t) => `Medidor de ${MED[t].nome.toLowerCase()}: ${faltaMed(t)}`)); return false; }
    if (!r!.ambientes.length) { setFaltas(['Nenhum ambiente']); return false; }
    if (!v.tipo_imovel) { setEtapa({ t: 'tipo' }); return false; }
    const chavesOk = v.com_chaves === 0 ? !!v.motivo_sem_chaves.trim() : v.com_chaves === 1 && !!v.qtd_chaves && !!v.local_chaves && fotosDe(`chaves:${id}`).length > 0;
    if (!chavesOk && !pula.has('chaves')) { setEtapa({ t: 'chaves' }); return false; }
    if (r!.medidores.every((m) => m.nao_possui) && !pula.has('semMedidor')) { setEtapa({ t: 'semMedidor' }); return false; }
    if (v.tipo === 'revistoria' && !pula.has('aprovados')) { const l = r!.itens.filter((i) => i.situacao === 'aprovado' && !fotosDe(i.id).length); if (l.length) { setEtapa({ t: 'aprovados', lista: l }); return false; } }
    if (!pula.has('confira')) {
      let lista: Pendencia[] = [];
      try { lista = await dominio<Pendencia[]>('pendencias', { ...estruturaDe(r!), saida: tipoEf(r!) !== 'entrada', garantia: v.garantia }); } catch { /* sem as regras: segue */ }
      for (const it of r!.itens) { const am = r!.ambientes.find((x) => x.id === it.ambiente_id); if (/\bteste\b/i.test(it.nome)) lista.push({ ambiente_id: it.ambiente_id, item_id: it.id, falta: 'livre', detalhe: '', descricao: `${am?.nome} › ${it.nome}: nome de teste no item`, importante: true });
        if ((it.situacao === 'alterado' || it.situacao === 'reprovado') && !it.reparo) lista.push({ ambiente_id: it.ambiente_id, item_id: it.id, falta: 'livre', detalhe: '', descricao: `${am?.nome} › ${it.nome}: com alteração e sem o reparo`, importante: true }); }
      const registros = new Set(r!.itens.filter((i) => registroDe(r!, i)).map((i) => i.id)); lista = lista.filter((p) => !p.item_id || !registros.has(p.item_id));
      if (lista.length) { setEtapa({ t: 'confira', lista }); return false; }
    }
    if (!pula.has('fora') && v.latitude != null && v.longitude != null) {
      setToast('Conferindo a localização…');
      const pos = await checkin(v.agenda_id ?? '', 'fim'); pula.add('checkin');
      if (pos) { const R = 6371000, rad = Math.PI / 180; const dLat = (pos.lat - v.latitude) * rad, dLon = (pos.lng - v.longitude) * rad; const h = Math.sin(dLat / 2) ** 2 + Math.cos(v.latitude * rad) * Math.cos(pos.lat * rad) * Math.sin(dLon / 2) ** 2; const d = 2 * R * Math.asin(Math.sqrt(h));
        await salvar((x) => { x.vistoria.distancia_conclusao = Math.round(d); });
        if (d > (v.raio_m || 300) + (pos.acc || 0) && !v.excecao_local) { setEtapa({ t: 'fora', msg: `Você está a ${d < 1000 ? `${Math.round(d)} m` : `${(d / 1000).toFixed(1)} km`} do endereço da vistoria.` }); return false; } }
    }
    setToast('');
    if (!pula.has('assinar')) { setEtapa((await tenhoAssinatura()) ? { t: 'assinar' } : { t: 'desenhar' }); return false; }
    await salvar((x) => {
      // registro aberto e deixado em branco não sai na vistoria
      const vazios = new Set(x.itens.filter((i) => registroDe(x, i) && !itemPronto(x, i)).map((i) => i.id)); const ambs = new Set(x.itens.filter((i) => vazios.has(i.id)).map((i) => i.ambiente_id));
      x.itens = x.itens.filter((i) => !vazios.has(i.id)); x.ambientes = x.ambientes.filter((a) => !ambs.has(a.id) || x.itens.some((i) => i.ambiente_id === a.id));
      x.vistoria.status = 'finalizadaAguardandoEnvio'; x.vistoria.fim = new Date().toISOString();
    });
    const jaFezCheckin = pula.has('checkin'); pulos.current = new Set(); setEtapa(null); ir({ t: 'inicio', aba: 'envio' });
    // Finalizou: sai da lista de vistorias e fica só no Envio, com a porcentagem. Localização e assinatura seguem por trás.
    (async () => { if (!jaFezCheckin) await checkin(v.agenda_id ?? '', 'fim'); const fim = await banco.ler(id); if (fim) await registrarAssinatura(fim, 'toque'); await enviarTudo({ dadosAgora: true }); enviarAssinaturas(); })();
    return true;
  }
  const seguir = (k: string) => { pulos.current.add(k); setEtapa(null); concluir(); };
  const ordenados = [...r.ambientes].sort((a, b) => a.ordem - b.ordem);
  const itensDe = (ambId: string) => r.itens.filter((i) => i.ambiente_id === ambId).sort((a, b) => a.ordem - b.ordem);
  const meuAmb = (ambId: string) => !eq || donoDe(eq, ambId) === eq.eu;
  const pendentesItens = ordenados.filter((a) => meuAmb(a.id)).flatMap((a) => itensDe(a.id).filter((i) => !registroDe(r, i) && !itemPronto(r, i)));
  // aberto: o último em que o vistoriador mexeu, se ainda falta algo nele; senão, o primeiro com pendência
  const ultimo = ultimoAmbiente.get(id);
  const ambPadrao = (ultimo && pendentesItens.some((i) => i.ambiente_id === ultimo) ? ultimo : pendentesItens[0]?.ambiente_id) ?? ultimo ?? ordenados[0]?.id ?? null;
  const ambSel = ambAberto === undefined ? ambPadrao : ambAberto;
  comoEstava.set(id, { amb: ambSel, chaves: verChaves, dados: verDados });
  const proximoItem = pendentesItens.find((i) => i.ambiente_id === ambPadrao) ?? pendentesItens[0];
  const chavesProntas = v.com_chaves === 0 ? !!String(v.motivo_sem_chaves ?? '').trim() : v.com_chaves === 1 && !!v.qtd_chaves && !!v.local_chaves && fotosDe(`chaves:${id}`).length > 0;
  const faltaImovel = medPend.length + (v.tipo_imovel ? 0 : 1);
  const subidas = new Set((env.linhas.find((l) => l.r.vistoria.id === id)?.r ?? r).fotos.filter((f) => f.enviada_em).map((f) => f.id)); // relido a cada 5 s
  const cont = contarProntos(r);
  const chavesAbertas = verChaves ?? (!medPend.length && !chavesProntas && !proximoItem);
  const mSel = r.medidores.find((x) => x.tipo === medSel); const nSel = fotosDe(`medidor:${id}:${medSel}`).length;
  const tudoPronto = !!r.ambientes.length && !proximoItem && !medPend.length && chavesProntas;
  const cartaoChaves = (
        <div id="chaves" className="cartao chaves" style={lider ? undefined : { pointerEvents: 'none', opacity: .6 }}>
          <button className="amb-bt" aria-expanded={chavesAbertas} onClick={() => setVerChaves(!chavesAbertas)}><AnelP n={chavesProntas ? 1 : 0} de={1} /><span className="lc-t"><b>Chaves</b><small>{v.com_chaves == null ? 'quantidade e com quem ficaram' : v.com_chaves ? `${v.qtd_chaves || '?'} chaves${v.local_chaves ? ` · ${String(v.local_chaves).toLowerCase()}` : ''} · ${fotosDe(`chaves:${id}`).length} fotos` : 'sem chaves'}</small></span><span className={`seta-a ${chavesAbertas ? 'cima' : ''}`}><Icone n="dir" cor="var(--apagado)" /></span></button>
          {chavesAbertas && <>{v.com_chaves == null && <p className="c-ruim pq">Falta dizer se tem chaves. Sem isso, a conclusão fica com divergência.</p>}
          <div className="chips">{[[1, 'Com chaves'], [0, 'Sem chaves']].map(([k, t]) => <button key={k} disabled={!aberta} className={`chip ${v.com_chaves === k ? 'sel' : ''}`} onClick={() => salvar((x) => { x.vistoria.com_chaves = k as number; })}>{t}</button>)}</div>
          {v.com_chaves === 1 && <>
            <div className="dois"><Entrada inputMode="numeric" placeholder="Quantidade" valor={String(v.qtd_chaves || '')} disabled={!aberta} aoGravar={(val) => salvar((x) => { x.vistoria.qtd_chaves = Number(val) || 0; })} />
              <Entrada placeholder="Ex.: simples e tetra" valor={String(v.desc_chaves)} disabled={!aberta} aoGravar={(val) => salvar((x) => { x.vistoria.desc_chaves = val; })} /></div>
            <div className="chips">{['Com a imobiliária', 'Ficaram no imóvel', 'Com o proprietário', 'Com o locatário', 'Na portaria'].map((o) => <button key={o} disabled={!aberta} className={`chip ${v.local_chaves === o ? 'sel' : ''}`} onClick={() => salvar((x) => { x.vistoria.local_chaves = o; })}>{o}</button>)}</div>
            {fotosDe(`chaves:${id}`).length > 0 && <div className="tira">{fotosDe(`chaves:${id}`).map((f) => <Mini key={f.id} id={f.id} f={f} abrir={() => setVerG({ itemId: `chaves:${id}`, foto: f.id })} />)}</div>}
            {aberta && <button className="grande laranja" onClick={() => setCam({ itemId: `chaves:${id}`, titulo: 'Chaves' })}><Icone n="camera" />Fotografar as chaves</button>}
          </>}
          {v.com_chaves === 0 && <Entrada placeholder="Motivo (fechadura com senha, portaria…)" valor={String(v.motivo_sem_chaves)} disabled={!aberta} aoGravar={(val) => salvar((x) => { x.vistoria.motivo_sem_chaves = val; })} />}</>}
        </div>
  );
  return (
    <div className="pag com-baixo">
      <div className="topo-fixo"><header className="barra">
        <button className="redondo" onClick={voltar} aria-label="Voltar"><Icone n="voltar" /></button>
        <div className="barra-t"><b>{v.endereco}</b><span><Tipo t={v.tipo} />{cont.total ? `${cont.prontos} de ${cont.total} itens` : 'sem ambientes'}</span></div>
        <button className="redondo" onClick={() => setMenuV(true)} aria-label="Mais opções"><Icone n="pontos" /></button>
      </header>
      <div className="segmento suave tres" role="tablist">
        <button role="tab" aria-selected={abaEf === 'ambientes'} disabled={travaMed} className={abaEf === 'ambientes' ? 'sel' : ''} onClick={() => setAba('ambientes')}><Icone n="casa" t={18} />Vistoria</button>
        <button role="tab" aria-selected={abaEf === 'imovel'} className={abaEf === 'imovel' ? 'sel' : ''} onClick={() => setAba('imovel')}><Icone n="predio" t={18} />Imóvel{aberta && lider && faltaImovel > 0 && <i className="bolha parada" aria-label={`faltam ${faltaImovel}`}>{faltaImovel}</i>}</button>
        <button role="tab" aria-selected={abaEf === 'envio'} disabled={travaMed} className={abaEf === 'envio' ? 'sel' : ''} onClick={() => setAba('envio')}><Icone n="subir" t={18} />Envio</button>
      </div></div>
      {abaEf === 'ambientes' && cont.total > 0 && <span className="barra-prog azul" role="progressbar" aria-valuenow={cont.prontos} aria-valuemax={cont.total}><i style={{ width: `${Math.round((cont.prontos / cont.total) * 100)}%` }} /></span>}
      {abaEf !== 'envio' && <FaixaDeEnvio id={id} soProblema aoTocar={() => setAba('envio')} />}
      {abaEf === 'envio' && <AbaEnvio d={env} abrir={(x) => (x.vistoria.id === id ? setAba('ambientes') : ir({ t: 'vistoria', id: x.vistoria.id }))} entrar={() => location.reload()} />}
      {menuV && <div className="folha-fundo" onClick={() => setMenuV(false)}><div className="folha" onClick={(e) => e.stopPropagation()} data-sem-arrasto>
        <span className="puxador" /><h3>{v.endereco}</h3>
        <BotaoMapa className="linha-op" lat={v.latitude} lng={v.longitude} endereco={v.endereco} />
        {pdfE.tem && v.agenda_id && <PdfInicial agendaId={v.agenda_id} tipo={v.tipo} endereco={v.endereco} className="linha-op" aoAbrir={() => setMenuV(false)} rotulo={`PDF da ${v.tipo === 'revistoria' ? 'saída' : 'entrada'}`} />}
        {!travaMed && <button className="linha-op" onClick={() => { setMenuV(false); setBuscaItem(''); }}><Icone n="busca" />Buscar item</button>}
        {aberta && !travaMed && <button className="linha-op" onClick={() => { setMenuV(false); abrirRegistro('observacao'); }}><Icone n="lapis" />Observação do imóvel</button>}
        {aberta && !travaMed && <button className="linha-op" onClick={() => { setMenuV(false); abrirRegistro('termo'); }}><Icone n="documento" />Termo de comparecimento</button>}
        {v.tipo !== 'saida' && v.tipo !== 'revistoria' && <button className="linha-op" onClick={() => ir({ t: 'reparos', id })}><Icone n="ajustes" />Sugestão de reparos · {nReparos}</button>}
        {aberta && !travaMed && <button className="linha-op" onClick={() => { setMenuV(false); setNovoAmb(true); }}><Icone n="casa" />Adicionar ambiente</button>}
        <p className="pq apagado">Tempo de vistoria: <TempoTxt v={v} /></p>
      </div></div>}
      {frustrar && v.agenda_id && <FolhaFrustrada agendaId={v.agenda_id} endereco={v.endereco} aoFechar={() => setFrustrar(false)}
        aoRegistrar={async () => { setFrustrar(false); try { await banco.apagar(id); } catch { /* a vistoria vazia fica; a frustrada já foi registrada */ } ir({ t: 'inicio' }); }} />}
      {travaMed && <div className="cartao etapa" style={{ borderColor: 'var(--laranja)' }}><h3><Icone n="velocimetro" cor="var(--laranja)" />Fotografe os medidores para iniciar</h3>
        <p>A equipe exige a foto de cada medidor antes de começar os ambientes. Se o imóvel não tem o medidor ou não há leitura, fotografe o local como comprovação. Falta: {medSemFoto.map((t) => MED[t].nome.toLowerCase()).join(', ')}.</p></div>}
      {!travaMed && pilha.length > 0 && aberta && <div className="acoes-vist">
        {pilha.length > 0 && aberta && <button onClick={async () => { const x = await desfazer(); if (x) setToast(`Desfeito: ${x}`); }}>↶ Desfazer ({pilha.length})</button>}
      </div>}
      {emAjuste && <CartaoAjuste r={r} ir={ir} recarregar={recarregar} />}
      {toast && <div className="toast" onClick={() => setToast('')}>{toast}</div>}
      {abaEf === 'ambientes' && (<>
        {(() => { if (!r || tipoEf(r) !== 'entrada' || !aberta) return null; const alvos = r.itens.filter((i) => !i.descricao.trim() && r.fotos.some((f) => f.item_id === i.id && !f.oculta && f.midia === 'foto') && (!eq || donoDe(eq, i.ambiente_id) === eq.eu)); if (!alvos.length) return null;
          return <button className="cartao lote" onClick={() => setLote({ fase: 'perguntar', total: alvos.length, feitos: 0, escritos: 0, falhas: [] })}><Icone n="brilho" cor="var(--laranja)" /><b>Descrever com a Nova · {alvos.length} {alvos.length === 1 ? 'item' : 'itens'}</b><span className="pq apagado">A Nova escreve pelas fotos os itens em branco.</span></button>; })()}
        {cartaoFrustrada}
        {v.agenda_id && v.tipo !== 'entrada' && <CartaoPdfInicial agendaId={v.agenda_id} tipo={v.tipo} endereco={v.endereco} />}
        {!r.ambientes.length && v.tipo !== 'entrada' && v.entrada_id && aberta && <div className="cartao" style={{ background: 'var(--laranja-suave, #FFF4EC)' }}>
          <b>Indicada pelo painel</b><p className="pq">Esta vistoria tem uma {v.tipo === 'revistoria' ? 'saída' : 'entrada'} de origem que ainda não foi baixada. Com internet, toque para trazer os ambientes, os textos e as fotos.</p>
          {msgOrigem && <p className="pq">{msgOrigem}</p>}
          <button className="bt-lar" disabled={puxando} onClick={async () => {
            setPuxando(true); setMsgOrigem('');
            try { const c: Registro = { ...r, ambientes: [], itens: [] }; const n = await montarDaOrigem(c, v.entrada_id!);
              if (!n) setMsgOrigem('A origem veio sem ambientes. Monte os ambientes pelo botão lá embaixo.');
              else await salvar((x) => { if (!x.ambientes.length) { x.ambientes = c.ambientes; x.itens = [...x.itens, ...c.itens]; x.entrada_fotos = c.entrada_fotos; x.entrada_fotos_em = c.entrada_fotos_em; } });
            } catch (e) { setMsgOrigem(navigator.onLine ? `O servidor não liberou a vistoria de origem agora (${(e as { message?: string })?.message?.slice(0, 80) || 'sem detalhe'}). Avise o escritório.` : 'Sem internet agora. Conecte e tente de novo.'); }
            setPuxando(false);
          }}>{puxando ? 'Baixando…' : 'Usar esta'}</button></div>}
        {msgEstrutura && <div className="cartao"><span className="pq">{msgEstrutura}</span></div>}
        {(() => { if (!estruturaTravada(r) || v.tipo !== 'saida') return null;
          const soltos = r.ambientes.filter((a) => a.extra !== 1 && !ambienteDaEntrada(r, a));
          const itensSoltos = r.itens.filter((i) => !i.entrada_item_id && !i.extra && r.ambientes.some((a) => a.id === i.ambiente_id && a.extra !== 1 && ambienteDaEntrada(r, a)));
          if (!soltos.length && !itensSoltos.length) return null;
          return <div className="cartao" style={{ background: 'var(--laranja-suave, #FFF4EC)' }}><b>Sem correspondência na entrada</b>
            <p className="pq">Estes itens não existem na entrada. Não são apagados: o revisor decide. Se for alteração feita pelo locatário, fotografe e descreva sem reparo.</p>
            {soltos.map((a) => <div key={a.id} className="linha"><span>{a.nome}</span>{aberta && <button className="lnk" onClick={() => salvar((x) => { const y = x.ambientes.find((z) => z.id === a.id); if (y) y.extra = 1; }, `Ambiente novo ${a.nome}`)}>É ambiente novo</button>}</div>)}
            {itensSoltos.map((i) => <div key={i.id} className="linha"><span>{r.ambientes.find((a) => a.id === i.ambiente_id)?.nome} › {i.nome}</span></div>)}</div>; })()}
        {!r.ambientes.length && <div className="cartao vazio"><b>Nenhum ambiente ainda</b><p>Toque em <b>Adicionar ambiente</b> para começar pela Fachada.</p></div>}
        {eq && <button className="cartao faixa-eq" onClick={() => setVerEquipe(true)}>
          <span className="linha-ic"><Icone n="grupo" cor="var(--azul)" /><b>Vistoria em equipe · {eq.membros.length} vistoriadores</b></span>
          <span className="eq-membros">{progressoDosMembros(eq, r).map((p, k) => <span key={p.membro.email} className={`eq-m c${k}`}><i>{iniciaisDe(p.membro.nome || p.membro.email)}</i>{p.ambientes} amb · {p.prontos}/{p.itens}{p.concluiu ? ' ✓' : ''}</span>)}</span>
          {eq.avisos.map((a) => <span key={a} className="aviso-l">{a}</span>)}
        </button>}
        {ordenados.map((am, ai) => { const its = itensDe(am.id); const prontos = its.filter((x) => itemPronto(r, x)).length; const abertoA = am.id === ambSel; const nf0 = its.reduce((n, x) => n + fotosDe(x.id).length, 0); const falta = its.filter((x) => !itemPronto(r, x)); const tocado = prontos > 0 || nf0 > 0; const dono = eq ? donoDe(eq, am.id) : null; const meu = !eq || dono === eq.eu; const pp = eq ? podePegar(eq, am.id) : 'jaEMeu'; const mk = eq ? eq.membros.findIndex((m) => m.email === dono) : -1; return (
          <div key={am.id} className={`cartao amb ${abertoA ? 'aberto-a' : ''} ${meu ? '' : 'travado'}`}>
            <div className="amb-cab"><button className="amb-bt" aria-expanded={abertoA} onClick={() => setAmbAberto(abertoA ? null : am.id)}><AnelP n={prontos} de={its.length} />
              <span className="lc-t"><b>{ai + 1}. {am.nome}{am.complemento ? ` – ${am.complemento}` : ''}</b><small>{!its.length ? 'sem itens' : prontos === its.length ? `pronto · ${fotosNoSistema(r, its.map((x) => x.id), subidas)}` : !tocado ? `não iniciado · ${its.length} ${its.length === 1 ? 'item' : 'itens'}` : abertoA ? `${prontos} de ${its.length} prontos` : `falta: ${falta.slice(0, 3).map((x) => x.nome).join(', ')}${falta.length > 3 ? ` e mais ${falta.length - 3}` : ''}`}</small></span>
              <span className={`seta-a ${abertoA ? 'cima' : ''}`}><Icone n="dir" cor="var(--apagado)" /></span></button>
              {aberta && meu && abertoA && <button className="lnk" onClick={() => setMenuAmb(am)} aria-label={`Opções de ${am.nome}`}><Icone n="pontos" /></button>}</div>
            {eq && <span className="eq-dono">
              {dono ? <span className={`eq-m c${mk}`}><i>{iniciaisDe(eq.membros[mk]?.nome || dono)}</i>{meu ? 'comigo' : `com ${primeiroNome(eq.membros[mk] ?? { email: dono, nome: dono })}`}</span> : <span className="apagado">livre</span>}
              {aberta && (meu ? <button className="lnk" onClick={() => pedir(id, am.id, 'liberar').then(recarregar)}>Liberar</button>
                : pp === 'comOutro' ? null : <button className="lnk" onClick={() => pedir(id, am.id, 'pegar').then(recarregar)}>{pp === 'livre' ? 'Pegar' : pp === 'abandonado' ? 'Pegar (sem sinal há 90 min)' : 'Pegar para mim'}</button>)}
            </span>}
            {abertoA && its.map((it, ii) => {
              const nf = fotosDe(it.id).length;
              // Com texto: o toque abre ali mesmo (texto inteiro e fotos), um item por vez. Sem texto: entra direto no item.
              const temTexto = !!it.descricao?.trim(); const abertoI = temTexto && itemAberto === it.id; const entrar = () => ir({ t: 'item', id, item: it.id });
              return (<Fragment key={it.id}>
                <button className={`linha-item ${it.subitem ? 'sub' : ''} ${abertoI ? 'aberta' : ''}`} aria-expanded={temTexto ? abertoI : undefined} onClick={(e) => { if (!temTexto) { entrar(); return; } if (e.detail) toqueItem.current = { id: it.id, t: e.timeStamp, x: e.clientX, y: e.clientY }; setItemAberto(abertoI ? null : it.id); }}>
                  <i className={`ponto ${itemPronto(r, it) ? 'ok' : nf || it.descricao ? 'meio-p' : ''}`} /><span className="mono">{ai + 1}.{numeroNaLista(its, ii)}</span><b>{it.nome}</b>
                  {abertoI && (registroDe(r, it) || tipoEf(r) === 'entrada' || !it.situacao) ? null : registroDe(r, it) ? <span className="txt">{it.descricao || (nf ? 'registrado' : 'em branco')}</span> : tipoEf(r) !== 'entrada' && it.situacao ? <span className={it.situacao === 'alterado' ? 'c-ruim' : 'c-ok'}>{it.situacao === 'alterado' ? 'com alteração' : 'sem alteração'}</span>
                    : it.descricao ? <span className="txt">{it.descricao}</span> : <i className="falta">{tipoEf(r) !== 'entrada' ? 'a verificar' : 'falta descrever'}</i>}
                  {nf > 0 && <span className="nf"><Icone n="camera" t={13} />{nf}</span>}
                  {temTexto && <span className={`abre ${abertoI ? 'cima' : ''}`}><Icone n="dir" t={18} /></span>}
                </button>
                {abertoI && <div className={`item-aberto ${it.subitem ? 'sub' : ''}`}>
                  <button className="ia-txt" aria-label={`Abrir ${it.nome}: ${it.descricao}`} onClick={entrar}><span>{it.descricao}</span><Icone n="dir" t={18} /></button>
                  {nf > 0 && <div className="tira">{fotosDe(it.id).map((f) => <Mini key={f.id} id={f.id} f={f} abrir={entrar} />)}</div>}
                </div>}
              </Fragment>);
            })}
            {abertoA && aberta && meu && !['saida', 'revistoria'].includes(tipoEf(r)) && its.some((x) => !registroDe(r, x)) && <button className="lnk mais-item" onClick={() => setFalaAmb(am)}><Icone n="mic" t={18} />Falar o ambiente</button>}
            {abertoA && aberta && meu && !its.some((x) => registroDe(r, x) === 'termo') && <button className="lnk mais-item" onClick={() => setNovoItemEm(am)}><Icone n="mais" t={18} />Adicionar item ou subitem</button>}
          </div>
        ); })}
        {aberta && !!r.ambientes.length && <button className="lnk centro-l" onClick={() => setNovoAmb(true)}><Icone n="casa" t={18} />Adicionar ambiente</button>}
        {cartaoChaves}
        <div className="cartao finalizar" id="finalizar">
          <h3><Icone n="bandeira" />{lider ? 'Finalizar vistoria' : 'Concluir minha parte'}</h3>
          {!lider ? (eq!.parte_concluida ? <>
            <p className="c-ok">Sua parte foi concluída. O líder fecha a vistoria.</p>
            {!eq!.juntada_em && <button className="grande claro" onClick={async () => { await salvar((x) => { if (x.equipe) x.equipe.parte_concluida = false; x.enviado_hash = null; }); enviarTudo({ dadosAgora: true }); }}>Reabrir minha parte</button>}</> : <>
            <p>Quando terminar os seus ambientes, conclua a sua parte. O líder conclui a vistoria inteira.</p>
            <button className="grande laranja" onClick={() => concluir()}>Concluir minha parte</button></>)
          : aberta ? <>
            <p>{medPend.length ? 'Falta completar os medidores, na tela Imóvel.' : 'Ela sai desta lista e sobe na tela Envio, com a porcentagem.'}</p>
            {!tudoPronto && <button className="grande claro" onClick={() => concluir()}><Icone n="subir" />Finalizar e enviar</button>}
          </> : <p className="c-ok">Vistoria concluída em {v.fim ? new Date(v.fim).toLocaleString('pt-BR') : ''}.</p>}
          {eq && lider && <button className="lnk" onClick={async () => { try { await juntarAgora(id); alert('Vistoria juntada. O painel já vê a vistoria inteira.'); } catch (e) { alert(`Não deu para juntar agora: ${(e as Error).message}`); } }}>Juntar as partes agora</button>}
        </div>
      </>)}
      {abaEf === 'imovel' && (<>
        {eq && !lider && <div className="faixa aviso">Medidores, chaves e a conclusão da vistoria são do líder ({primeiroNome(eq.membros.find((m) => m.email === eq.lider) ?? { email: eq.lider, nome: eq.lider })}). Você conclui a sua parte.</div>}
        <div className="cartao etapa quadro-med" style={medPend.length && aberta ? { borderColor: 'var(--laranja)' } : undefined}>
          <h3><Icone n="velocimetro" cor="var(--laranja)" />Medidores<span className="contador-med">{3 - medPend.length} de 3</span></h3>
          {medPend.length > 0 && aberta && <p>2 fotos, nº e leitura de cada um.</p>}
          <div className="tres-med">{(['energia', 'agua', 'gas'] as const).map((t) => { const ok = !faltaMed(t); const sel = t === medSel;
            return <button key={t} className={`bt-med ${sel ? 'sel' : ''} ${ok ? 'ok' : ''}`} onClick={() => setMedAberto(t)}><Icone n={MED[t].ic} t={22} cor={ok ? 'var(--ok)' : 'var(--laranja)'} /><b>{MED[t].nome}</b><small>{ok ? 'pronto' : faltaMed(t)}</small></button>; })}</div>
        </div>
        {(['energia', 'agua', 'gas'] as const).filter((t) => !aberta || t === medSel).map((t) => {
          const m = r.medidores.find((x) => x.tipo === t)!; const fid = `medidor:${id}:${t}`; const fs = fotosDe(fid); const falta = faltaMed(t);
          const set = (p: Partial<typeof m>) => salvar((x) => { Object.assign(x.medidores.find((y) => y.tipo === t)!, p); });
          return (
            <div key={t} className="cartao medidor">
              <div className="linha"><h3><Icone n={MED[t].ic} cor="var(--laranja)" />{MED[t].nome}</h3>{falta.includes('foto') && <span className="selo vermelho-s"><Icone n="camera" t={13} />FALTA A FOTO</span>}</div>
              <div className="chips">
                {[['ligado', 'Ligado'], ['desligado', 'Desligado'], ['nao', 'Não possui']].map(([k, rot]) => {
                  const sel = k === 'nao' ? !!m.nao_possui : !m.nao_possui && (k === 'ligado' ? m.ligado === 1 : m.ligado === 0);
                  return <button key={k} disabled={!aberta || !lider} className={`chip ${sel ? 'sel' : ''}`} onClick={async () => { await set(k === 'nao' ? { nao_possui: m.nao_possui ? 0 : 1 } : { nao_possui: 0, ligado: k === 'ligado' ? 1 : 0 });
                    if (k === 'desligado' && !sel) { const est = (x: typeof m) => (x.nao_possui ? 'nao_possui' : x.ligado ? 'ligado' : 'desligado'); const estado: Record<string, string> = {}; r.medidores.forEach((x) => { estado[x.tipo] = x.tipo === t ? 'desligado' : est(x); });
                      alertaFornecimento({ vistoria_id: id, agenda_id: v.agenda_id ?? '', endereco: v.endereco, tipo_vistoria: v.tipo, tipo: t, estado });
                      setToast(`${MED[t].nome.toUpperCase()} DESLIGADO. ${{ energia: 'Não dá para testar tomadas, luzes, chuveiro e equipamentos elétricos.', agua: 'Não dá para testar torneiras, descargas, chuveiros e vazamentos.', gas: 'Não dá para testar fogão, aquecedor e pontos de gás.' }[t]} O escritório e a imobiliária foram avisados.`); } }}>{rot}</button>;
                })}
              </div>
              {m.nao_possui ? <p className="apagado pq">Fotografe o local comprovando que não há medidor (quadro, cavalete ou área do gás).</p> : (
                <div className="dois"><Entrada placeholder="Nº do medidor" valor={String(m.numero)} disabled={!aberta || !lider} aoGravar={(val) => set({ numero: val })} />
                  <Entrada placeholder="Leitura" inputMode="numeric" valor={String(m.leitura)} disabled={!aberta || !lider} aoGravar={(val) => set({ leitura: val })} /></div>)}
              {fs.length > 0 && <div className="tira">{fs.map((f) => <Mini key={f.id} id={f.id} f={f} abrir={() => setVerG({ itemId: fid, foto: f.id })} />)}</div>}
            </div>
          );
        })}
        <div className="cartao chaves">
          <button className="amb-bt" aria-expanded={verDados} onClick={() => setVerDados(!verDados)}><AnelP n={v.tipo_imovel ? 1 : 0} de={1} /><span className="lc-t"><b>Dados do imóvel</b><small>{v.tipo_imovel ? `${v.tipo_imovel}${v.observacoes ? ' · com observações' : ''}` : 'falta o tipo do imóvel'}</small></span><span className={`seta-a ${verDados ? 'cima' : ''}`}><Icone n="dir" cor="var(--apagado)" /></span></button>
          {verDados && <>
        <h4 className="rot">TIPO</h4><div className="chips">{['apartamento', 'casa', 'sobrado', 'kitnet', 'comercial', 'galpão', 'terreno'].map((t) => <button key={t} disabled={!aberta || !lider} className={`chip ${v.tipo_imovel === t ? 'sel' : ''}`} onClick={() => salvar((x) => { x.vistoria.tipo_imovel = t; })}>{t}</button>)}</div>
          {v.tipo !== 'entrada' && <><h4 className="rot">IMÓVEL ENTREGUE LIMPO?</h4><div className="chips">{[[1, 'Sim, faxinado'], [0, 'Não, precisa de faxina']].map(([k, t]) => <button key={k} disabled={!aberta || !lider} className={`chip ${v.faxinado === k ? (k ? 'sel' : 'sel ruim') : ''}`} onClick={() => salvar((x) => { x.vistoria.faxinado = k as number; })}>{t}</button>)}</div></>}
          <h4 className="rot">OBSERVAÇÕES GERAIS</h4><textarea rows={2} disabled={!aberta || !lider} defaultValue={v.observacoes} onBlur={(e) => { const t = e.target.value; if (t !== v.observacoes) salvar((x) => { x.vistoria.observacoes = t; }); }} placeholder="O que vale para o imóvel todo" />
        <div className="info dados-ag">
          <div><Icone n="relogio" t={18} /><span>Início</span><b>{new Date(v.inicio).toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' }).replace(',', '')}</b></div>
          <div><Icone n="pessoa" t={18} /><span>Vistoriador</span><b>{v.vistoriador.split('@')[0]}</b></div>
          <div><Icone n="predio" t={18} /><span>Solicitante</span><b>{v.solicitante || '—'}</b></div>
          <div><Icone n="escudo" t={18} /><span>Garantia</span><b>{v.garantia || 'não informada'}</b></div>
          {v.codigo_rv && <div><Icone n="info" t={18} /><span>Código</span><b>{v.codigo_rv}</b></div>}
        </div>
          </>}
        </div>
        {(['observacao', 'termo'] as const).map((t) => { const i = r.itens.find((x) => registroDe(r, x) === t); const nf = i ? fotosDe(i.id).length : 0; const tem = (!!i && itemPronto(r, i)) || (t === 'termo' && !!r.termo);
          return <button key={t} className="cartao linha-curta" disabled={!i && !aberta && !(t === 'termo' && r.termo)} onClick={() => abrirRegistro(t)}><span className="ic-reg"><Icone n={t === 'termo' ? 'documento' : 'lapis'} cor={tem ? 'var(--ok)' : 'var(--azul)'} /></span>
            <span className="lc-t"><b>{t === 'termo' ? 'Termo de comparecimento' : 'Observação do imóvel'}</b><small className="uma">{t === 'termo' && r.termo && !i ? resumoDoTermo(r.termo) : tem ? `${i!.descricao || 'registrado'}${nf ? ` · ${nf} ${nf === 1 ? 'foto' : 'fotos'}` : ''}` : t === 'termo' ? (termoNaTela ? 'nome, CPF e assinatura na tela' : 'quem compareceu à vistoria e a foto do termo') : 'só se precisar registrar algo do imóvel'}</small></span><Icone n="dir" cor="var(--apagado)" /></button>; })}
      </>)}
      {aberta && abaEf === 'ambientes' && (!r.ambientes.length ? <BotaoBaixo onClick={() => setNovoAmb(true)}><Icone n="casa" />Adicionar ambiente</BotaoBaixo>
        : tudoPronto && lider ? <BotaoBaixo onClick={() => concluir()}><Icone n="subir" />Finalizar e enviar</BotaoBaixo> : null)}
      {aberta && lider && abaEf === 'imovel' && medPend.length > 0 && <BotaoBaixo onClick={() => setCam({ itemId: `medidor:${id}:${medSel}`, titulo: `Medidor de ${MED[medSel].nome.toLowerCase()}` })}><Icone n="camera" />{mSel?.nao_possui ? 'Fotografar o local' : `Fotografar ${{ energia: 'a energia', agua: 'a água', gas: 'o gás' }[medSel as 'energia']}`}{nSel ? ` (${nSel})` : ''}</BotaoBaixo>}
      {novoAmb && (
        <div className="folha-fundo" onClick={() => setNovoAmb(false)}>
          <div className="folha alta" onClick={(e) => e.stopPropagation()}>
            <span className="puxador" /><h3>Adicionar ambiente</h3>
            <div className="grade-amb regs"><button onClick={() => abrirRegistro('observacao')}><Icone n="lapis" t={18} />Imóvel · Observação</button><button onClick={() => abrirRegistro('termo')}><Icone n="documento" t={18} />Termo de comparecimento</button></div>
            <EscolherAmbiente aoEscolher={addAmbiente} />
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
      {lote && <div className="folha-fundo centro"><div className="dialogo">
        {lote.fase === 'perguntar' && <><h2>Nova descreve {lote.total} {lote.total === 1 ? 'item' : 'itens'}?</h2><p>A Nova lê as fotos e escreve o texto dos itens que estão em branco. O que você já escreveu não muda. Depois confira cada item. Precisa de internet.</p>
          <div className="linha"><button className="bt-lar" onClick={() => setLote(null)}>Cancelar</button><button className="bt-lar" onClick={async () => {
            const reg = await banco.ler(id); if (!reg) return; const alvos = reg.itens.filter((i) => !i.descricao.trim() && reg.fotos.some((f) => f.item_id === i.id && !f.oculta && f.midia === 'foto') && (!reg.equipe || donoDe(reg.equipe, i.ambiente_id) === reg.equipe.eu));
            loteCancel.current = false; setLote({ fase: 'rodando', total: alvos.length, feitos: 0, escritos: 0, falhas: [] });
            const fim = await descreverLote(alvos.map((i) => ({ id: i.id, nome: `${reg.ambientes.find((a) => a.id === i.ambiente_id)?.nome} › ${i.nome}` })), async (iid) => {
              const atual = await banco.ler(id); const it = atual?.itens.find((i) => i.id === iid); if (!atual || !it || it.descricao.trim()) return false;
              const res = await pedirNova({ modo: 'descrever', tipoVistoria: atual.vistoria.tipo, ambiente: atual.ambientes.find((a) => a.id === it.ambiente_id)?.nome ?? '', item: it.nome, quantidade: it.quantidade, pintura: it.pintura, estado: it.estado, fotos: atual.fotos.filter((f) => f.item_id === iid && !f.oculta), agendaId: atual.vistoria.agenda_id, garantia: atual.vistoria.garantia });
              if (!res.texto.trim()) return false;
              await salvar((x) => { const y = x.itens.find((i) => i.id === iid); if (y && !y.descricao.trim()) { y.descricao = res.texto; let c: Record<string, unknown> = {}; try { c = JSON.parse(y.copiloto || '{}'); } catch { /* */ } y.copiloto = JSON.stringify({ ...c, escrito_nova: res.texto }); } }); return true;
            }, (feitos, escritos, falhas) => setLote((l) => (l ? { ...l, feitos, escritos, falhas } : l)), () => loteCancel.current);
            setLote({ fase: 'fim', total: alvos.length, ...fim });
          }}>Descrever</button></div></>}
        {lote.fase !== 'perguntar' && <><h2>{lote.fase === 'fim' ? 'A Nova terminou' : 'A Nova está escrevendo'}</h2><p>{lote.feitos} de {lote.total} itens</p><span className="barra-prog"><i style={{ width: `${lote.total ? Math.round((lote.feitos / lote.total) * 100) : 0}%` }} /></span>
          <p>{lote.escritos} {lote.escritos === 1 ? 'item escrito' : 'itens escritos'} pelas fotos.</p>
          {lote.fase === 'fim' && <p className="pq">Confira cada um: o item abre com a faixa "Escrito pela Nova". Toque em Conferi ou corrija o texto.</p>}
          {lote.falhas.length > 0 && <p className="pq c-ruim">Ficaram em branco ({lote.falhas.length}): {lote.falhas.slice(0, 4).join('; ')}{lote.falhas.length > 4 ? '…' : ''}</p>}
          <div className="linha">{lote.fase === 'rodando' ? <button className="bt-lar" onClick={() => { loteCancel.current = true; }}>Parar</button> : <button className="bt-lar" onClick={() => setLote(null)}>OK</button>}</div></>}
      </div></div>}
      {verG && <Visualizador fotos={fotosDe(verG.itemId)} inicial={verG.foto} texto="" exigeCantos={false} editavel={aberta && lider} soApagar aoFechar={() => setVerG(null)}
        aoMarcar={async () => {}} aoEditar={async () => {}}
        aoApagar={(f) => salvar((x) => { const y = x.fotos.find((z) => z.id === f.id); if (y) y.oculta = 1; }, 'Apagar foto')} />}
      {novoItemEm && <NovoItem r={r} am={novoItemEm} aoFechar={() => setNovoItemEm(null)} adicionar={(n, pai) => addItem(novoItemEm, n, pai)} />}
      {verTermo && <TermoFolha r={r} editavel={aberta} salvar={salvar} aoFechar={() => setVerTermo(false)} />}
      {menuAmb && <MenuAmbiente r={r} am={menuAmb} salvar={salvar} aoFechar={() => setMenuAmb(null)} />}
      {falaAmb && <FalarAmbiente r={r} am={falaAmb} salvar={salvar} aoFechar={() => setFalaAmb(null)} />}
      {buscaItem != null && <div className="folha-fundo" onClick={() => setBuscaItem(null)}><div className="folha alta" onClick={(e) => e.stopPropagation()}>
        <span className="puxador" /><label className="busca"><Icone n="busca" /><input autoFocus placeholder="Buscar item ou ambiente" value={buscaItem} onChange={(e) => setBuscaItem(e.target.value)} /></label>
        {r.itens.filter((i) => { const q = buscaItem.trim().toLowerCase(); const am = r.ambientes.find((a) => a.id === i.ambiente_id)?.nome ?? ''; return q && (`${am} ${i.nome} ${i.descricao}`).toLowerCase().includes(q); }).slice(0, 30).map((i) => <button key={i.id} className="comp-l" onClick={() => ir({ t: 'item', id, item: i.id })}><b>{r.ambientes.find((a) => a.id === i.ambiente_id)?.nome} › {i.nome}</b><span className="txt">{i.descricao}</span></button>)}
        {(() => { const pend = r.itens.filter((i) => (tipoEf(r) === 'entrada' ? !i.descricao.trim() || !fotosDe(i.id).length : !i.situacao)); return !buscaItem.trim() && pend.length ? <><h4 className="rot">PRÓXIMOS PENDENTES · {pend.length}</h4>{pend.slice(0, 15).map((i) => <button key={i.id} className="comp-l" onClick={() => ir({ t: 'item', id, item: i.id })}><b>{r.ambientes.find((a) => a.id === i.ambiente_id)?.nome} › {i.nome}</b></button>)}</> : null; })()}
      </div></div>}
      {etapa?.t === 'desenhar' && <AssinaturaDesenho aoFechar={() => setEtapa(null)} aoSalvar={() => setEtapa({ t: 'assinar' })} />}
      {etapa && etapa.t !== 'desenhar' && <div className="folha-fundo centro" onClick={() => setEtapa(null)}><div className="dialogo" onClick={(e) => e.stopPropagation()}>
        {etapa.t === 'tipo' && <><h2>Falta o tipo do imóvel</h2><p>A vistoria fica salva, mas só pode ser concluída com o tipo do imóvel (apartamento, casa…).</p>
          <div className="chips">{['apartamento', 'casa', 'sobrado', 'kitnet', 'comercial', 'galpão', 'terreno'].map((t) => <button key={t} className="chip" onClick={async () => { await salvar((x) => { x.vistoria.tipo_imovel = t; }); setEtapa(null); }}>{t}</button>)}</div></>}
        {etapa.t === 'chaves' && <><h2>Faltam as chaves</h2><p>As chaves ainda não estão completas: conte, fotografe e diga com quem ficaram. Sem isso, a conclusão fica com divergência.</p>
          <div className="linha"><button className="bt-lar" onClick={() => setEtapa(null)}>Voltar</button><button className="bt-lar" onClick={() => seguir('chaves')}>Concluir assim mesmo</button></div></>}
        {etapa.t === 'semMedidor' && <><h2>Nenhum medidor no imóvel?</h2><p>Energia, água e gás estão marcados como "Não possui". É raro um imóvel sem nenhum medidor, e a vistoria vai sair dizendo que ele não tem. Se algum existe (mesmo trancado), volte e preencha.</p>
          <div className="linha"><button className="bt-lar" onClick={() => setEtapa(null)}>Voltar e preencher</button><button className="bt-lar" onClick={() => seguir('semMedidor')}>Confirmo: não tem medidores</button></div></>}
        {etapa.t === 'aprovados' && <><h2>{etapa.lista.length === 1 ? 'Item aprovado sem foto' : `${etapa.lista.length} itens aprovados sem foto`}</h2><p>A revistoria mostra a foto do reparo feito. Toque num item para fotografar agora:</p>
          <ul>{etapa.lista.slice(0, 10).map((i) => <li key={i.id}><button className="lnk" onClick={() => ir({ t: 'item', id, item: i.id })}>{r.ambientes.find((a) => a.id === i.ambiente_id)?.nome} › {i.nome}</button></li>)}</ul>
          <div className="linha"><button className="bt-lar" onClick={() => setEtapa(null)}>Voltar</button><button className="bt-lar" onClick={() => seguir('aprovados')}>Concluir mesmo assim</button></div></>}
        {etapa.t === 'confira' && <><h2>Confira antes de concluir ({etapa.lista.length})</h2><p>Nada aqui impede de concluir. Toque num ponto para ajustar agora, ou conclua: fica anotado para a revisão.</p>
          <ul>{etapa.lista.slice(0, 14).map((p, k) => <li key={k}><Icone n="info" t={18} cor={p.importante ? 'var(--pendente)' : 'var(--laranja)'} />{p.item_id ? <button className="lnk" style={{ textAlign: 'left' }} onClick={() => ir({ t: 'item', id, item: p.item_id! })}>{p.descricao}</button> : p.descricao}</li>)}</ul>
          {etapa.lista.length > 14 && <p className="apagado">e mais {etapa.lista.length - 14}.</p>}
          <div className="linha"><button className="bt-lar" onClick={() => setEtapa(null)}>Voltar e ajustar</button><button className="bt-lar" onClick={() => seguir('confira')}>Concluir assim mesmo</button></div></>}
        {etapa.t === 'fora' && <><h2>Fora do endereço</h2><p>{etapa.msg} Pode concluir assim mesmo: a distância fica registrada na vistoria e no painel.</p>
          <div className="linha"><button className="bt-lar" onClick={() => setEtapa(null)}>Voltar</button><button className="bt-lar" onClick={() => seguir('fora')}>Concluir assim mesmo</button></div></>}
        {etapa.t === 'assinar' && <><h2>Assinar e concluir</h2><p>Ao assinar, você declara que vistoriou este imóvel e que as fotos e as descrições são verdadeiras. A assinatura fica registrada com data, hora, local e aparelho.</p>
          <div className="linha"><button className="bt-lar" onClick={() => setEtapa(null)}>Voltar</button><button className="bt-lar" onClick={() => seguir('assinar')}>Assinar e concluir</button></div></>}
      </div></div>}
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
      {cam && <Camera titulo={cam.titulo} contagem={fotosDe(cam.itemId).length} aoFechar={async () => {
          const c = cam; setCam(null); const reg = await banco.ler(id); if (!reg) return; const fs = reg.fotos.filter((f) => f.item_id === c.itemId && !f.oculta);
          if (c.itemId.startsWith('medidor:')) { const t = c.itemId.split(':')[2]; const m = reg.medidores.find((x) => x.tipo === t); if (m && !m.nao_possui && (!m.numero || !m.leitura)) { const j = await lerFoto('medidor', fs, MED[t].nome.toLowerCase()); if (j) { await salvar((x) => { const y = x.medidores.find((z) => z.tipo === t)!; if (!y.numero && j.numero) y.numero = String(j.numero); if (!y.leitura && j.leitura) y.leitura = String(j.leitura); }); setToast('A Nova leu o medidor pela foto. Confira o nº e a leitura.'); } } }
          else if (c.itemId.startsWith('chaves:') && !reg.vistoria.qtd_chaves) { const j = await lerFoto('chaves', fs); if (j?.quantidade) { await salvar((x) => { x.vistoria.qtd_chaves = Number(j.quantidade) || 0; if (!x.vistoria.desc_chaves && j.descricao) x.vistoria.desc_chaves = String(j.descricao); }); setToast('A Nova contou as chaves pela foto. Confira.'); } }
        }}
        aoTirar={async (c) => { const f = await guardarFoto(id, cam.itemId, cam.titulo, cam.itemId.startsWith('chaves') ? 'Geral' : 'Medidores', c); await salvar((x) => { x.fotos.push(f); }); }} />}
    </div>
  );
}
const TempoTxt = ({ v }: { v: Vistoria }) => <>{useTempo(v.inicio, v.fim)}</>;
/** Fotos do ambiente: se já estão todas no sistema ou quantas ainda sobem. */
const fotosNoSistema = (r: Registro, ids: string[], subidas: Set<string>) => { const l = r.fotos.filter((f) => !f.oculta && ids.includes(f.item_id)); const falta = l.filter((f) => !subidas.has(f.id)).length; return !l.length ? '0 fotos' : falta ? `${l.length} ${l.length === 1 ? 'foto' : 'fotos'}, ${falta} subindo` : `${l.length} ${l.length === 1 ? 'foto' : 'fotos'} no sistema`; };
/** Número do item na lista: subitem usa o número do pai (1.2.1), como na tela do item e na impressão. */
const numeroNaLista = (its: Item[], k: number) => { const it = its[k]; const p = its.filter((x) => !x.pai_id); if (!it.pai_id) return `${p.indexOf(it) + 1}`; const pai = p.findIndex((x) => x.id === it.pai_id); return pai < 0 ? `${k + 1}` : `${pai + 1}.${its.filter((x) => x.pai_id === it.pai_id).indexOf(it) + 1}`; };
/** Item a mais no ambiente, ou subitem de um item que já existe. */
function NovoItem({ r, am, aoFechar, adicionar }: { r: Registro; am: Ambiente; aoFechar: () => void; adicionar: (nome: string, pai: string | null) => Promise<void> }) {
  const its = r.itens.filter((i) => i.ambiente_id === am.id).sort((a, b) => a.ordem - b.ordem); const principais = its.filter((i) => !i.pai_id);
  const [sub, setSub] = useState(false); const [pai, setPai] = useState(principais[0]?.id ?? ''); const [nome, setNome] = useState(''); const [sug, setSug] = useState<string[]>([]); const [indo, setIndo] = useState(false);
  const nomePai = principais.find((i) => i.id === pai)?.nome ?? '';
  useEffect(() => { let vivo = true; const f = sub ? dominio<{ subitens: string[] }>('ambiente', { nome: am.nome, principal: nomePai }).then((x) => x.subitens) : itensDoAmbiente(am.nome).then((x) => x.itens.map((i) => i.nome));
    f.then((l) => { if (vivo) setSug(l.filter((n) => !its.some((i) => i.nome.toLowerCase() === n.toLowerCase())).slice(0, 12)); }).catch(() => { if (vivo) setSug([]); }); return () => { vivo = false; }; }, [sub, nomePai, am.nome]); // eslint-disable-line react-hooks/exhaustive-deps
  const vai = (n: string) => { if (indo || !n.trim()) return; setIndo(true); adicionar(n, sub ? pai : null).catch(() => setIndo(false)); };
  return <div className="folha-fundo" onClick={aoFechar}><div className="folha alta" onClick={(e) => e.stopPropagation()} data-sem-arrasto>
    <span className="puxador" /><h3>Adicionar em {am.nome}</h3>
    <div className="segmento suave"><button className={sub ? '' : 'sel'} onClick={() => setSub(false)}>Item</button><button className={sub ? 'sel' : ''} disabled={!principais.length} onClick={() => setSub(true)}>Subitem</button></div>
    {sub && <><h4 className="rot">SUBITEM DE</h4><div className="chips">{principais.map((i) => <button key={i.id} className={`chip ${i.id === pai ? 'sel' : ''}`} onClick={() => setPai(i.id)}>{i.nome}</button>)}</div></>}
    <h4 className="rot">NOME</h4><input value={nome} placeholder={sub ? 'Ex.: tomada, interruptor, maçaneta' : 'Ex.: armário, varal'} onChange={(e) => setNome(e.target.value)} />
    {sug.length > 0 && <><h4 className="rot">MAIS USADOS</h4><div className="chips">{sug.map((n) => <button key={n} className="chip" disabled={indo} onClick={() => vai(n)}>{n}</button>)}</div></>}
    <button className="grande laranja" disabled={!nome.trim() || indo} onClick={() => vai(nome)}>Adicionar {sub ? 'subitem' : 'item'}</button>
  </div></div>;
}
/** Anel pequeno de andamento: quanto está pronto; completo = ✓. */
function AnelP({ n, de }: { n: number; de: number }) {
  const c = 2 * Math.PI * 14; const ok = de > 0 && n >= de;
  return <svg className="anel-p" viewBox="0 0 36 36" width="32" height="32" role="img" aria-label={`${n} de ${de}`}><circle cx="18" cy="18" r="14" fill="none" stroke="var(--linha)" strokeWidth="4" />
    {n > 0 && <circle cx="18" cy="18" r="14" fill="none" stroke={ok ? 'var(--ok)' : 'var(--azul)'} strokeWidth="4" strokeLinecap="round" strokeDasharray={`${(c * n) / Math.max(de, 1)} ${c}`} transform="rotate(-90 18 18)" />}
    {ok && <path d="M12 18.5l4 4 8-9" fill="none" stroke="var(--ok)" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" />}</svg>;
}

// ---------- Item (uma tela por item, como no Android) ----------

const semAcentoAmb = (t: string) => t.trim().toLowerCase().normalize('NFD').replace(/\p{M}/gu, '').replace(/\s+/g, ' ');

/** Buscar (lupa) e complemento na criação do ambiente, como no Android (Tiago, 02/01/2027). */
function EscolherAmbiente({ aoEscolher }: { aoEscolher: (nome: string, complemento: string) => void }) {
  const [busca, setBusca] = useState(''); const [comp, setComp] = useState('');
  const q = semAcentoAmb(busca);
  const lista = AMBIENTES.filter((n) => semAcentoAmb(n).includes(q));
  // Nome que não está na lista: vale o que foi digitado. Chaves não viram ambiente (ficam no cartão Chaves).
  const chaves = /^chaves?$|^chaves? |^chaves\//.test(q);
  const livre = q && !chaves && !AMBIENTES.some((n) => semAcentoAmb(n) === q) ? busca.trim().replace(/\s+/g, ' ') : '';
  const usar = (n: string) => aoEscolher(n, comp.trim());
  return (<>
    <label className="busca"><Icone n="busca" /><input placeholder="Buscar ambiente" value={busca} onChange={(e) => setBusca(e.target.value)} /></label>
    <input placeholder="Complemento (ex.: com suíte, térreo)" value={comp} onChange={(e) => setComp(e.target.value)} style={{ margin: '8px 0' }} />
    {chaves && <p className="pq c-aviso">As chaves ficam num lugar só: no cartão Chaves (quantidade, foto e onde estão).</p>}
    <div className="grade-amb">
      {lista.map((n) => <button key={n} onClick={() => usar(n)}>{n}</button>)}
      {livre && <button onClick={() => { const n = livre[0].toUpperCase() + livre.slice(1); if (window.confirm(`Criar o ambiente "${n}"? Confira se o nome está completo.`)) usar(n); }}>Criar “{livre}”</button>}
    </div>
  </>);
}
