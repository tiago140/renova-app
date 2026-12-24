// Aba "Envio" (Tiago, 24/12/2026): tudo o que sobe para o sistema num lugar só. Quanto já foi, quanto falta, cada vistoria
// com a sua barra e, se parar, o motivo. Os números de desempenho ficam no fim. Igual ao Android (lib/telas/envio_page.dart).
import { useEffect, useRef, useState } from 'react';
import type { Registro } from './banco';
import { TIPO_ROT } from './comum';
import { PainelDesempenho } from './Desempenho';
import { Icone } from './Icone';
import { minutosQueFaltam, resumoEnvio, type SituacaoEnvio } from './dominio/resumoEnvio';
import { confirmadaEm, enviarTudo, linhasDoEnvio, ouvirEnvio, resumoDoEnvio, todaNoSistema, type EstadoEnvio, type LinhaEnvio } from './servidor';

const hora = (ms: number) => new Date(ms).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' });
const hoje = (ms: number) => new Date(ms).toDateString() === new Date().toDateString();
const nFotos = (n: number) => (n === 1 ? '1 foto' : `${n} fotos`);

export interface DadosEnvio { linhas: LinhaEnvio[]; logado: boolean; rede: boolean; e: EstadoEnvio | null; situacao: SituacaoEnvio; desde: number | null; faltam: number }

/** Lê o envio do aparelho todo: ao andar uma foto, a cada 5 s e quando a internet cai ou volta. */
export function useDadosEnvio(): DadosEnvio {
  const [e, setE] = useState<EstadoEnvio | null>(null); const [linhas, setLinhas] = useState<LinhaEnvio[]>([]); const [logado, setLogado] = useState(true); const [rede, setRede] = useState(navigator.onLine);
  useEffect(() => ouvirEnvio(setE), []);
  useEffect(() => { const f = () => setRede(navigator.onLine); window.addEventListener('online', f); window.addEventListener('offline', f); return () => { window.removeEventListener('online', f); window.removeEventListener('offline', f); }; }, []);
  const ler = useRef(() => {}); ler.current = () => { linhasDoEnvio().then(setLinhas).catch(() => {}); resumoDoEnvio().then((x) => setLogado(x.logado)).catch(() => {}); };
  useEffect(() => { ler.current(); }, [e?.pendentes, e?.enviando]);
  useEffect(() => { const t = setInterval(() => { if (!document.hidden) ler.current(); }, 5000); return () => clearInterval(t); }, []);
  const abertas = linhas.filter((l) => l.ok < l.total || !l.textos);
  const situacao: SituacaoEnvio = !logado ? 'semLogin' : !linhas.length ? 'vazio' : !abertas.length ? 'completo' : !rede ? 'semInternet' : e?.erro && !e.enviando ? 'falha' : 'enviando';
  const [desde, setDesde] = useState<number | null>(null);
  const parado = situacao === 'semInternet' || situacao === 'semLogin' || situacao === 'falha';
  useEffect(() => { setDesde(parado ? Date.now() : null); }, [parado]);
  return { linhas, logado, rede, e, situacao, desde, faltam: abertas.length };
}

function Anel({ fracao, cor, texto }: { fracao: number; cor: string; texto: string }) {
  const c = 2 * Math.PI * 50;
  return <span className="anel"><svg viewBox="0 0 120 120" width="112" height="112" aria-hidden><circle cx="60" cy="60" r="50" fill="none" stroke="var(--linha)" strokeWidth="10" />
    {fracao > 0 && <circle cx="60" cy="60" r="50" fill="none" stroke={cor} strokeWidth="10" strokeLinecap="round" strokeDasharray={`${c * fracao} ${c}`} transform="rotate(-90 60 60)" />}</svg>
    <span><b>{texto}</b><small>{fracao >= 1 ? 'completo' : 'enviado'}</small></span></span>;
}

export function AbaEnvio({ d, abrir, entrar }: { d: DadosEnvio; abrir: (r: Registro) => void; entrar: () => void }) {
  const { linhas, e, situacao, desde } = d;
  const abertas = linhas.filter((l) => l.ok < l.total || !l.textos);
  const prontas = linhas.filter((l) => !abertas.includes(l) && (l.r.vistoria.status === 'emAndamento' || hoje(confirmadaEm(l.r)))).sort((a, b) => confirmadaEm(b.r) - confirmadaEm(a.r));
  const base = [...abertas, ...prontas];
  const total = base.reduce((s, l) => s + l.total, 0); const ok = base.reduce((s, l) => s + l.ok, 0);
  const min = minutosQueFaltam(abertas.reduce((s, l) => s + l.faltamBytes, 0), e?.enviando ? e.bytesSeg : 0);
  const v = resumoEnvio(situacao, { total, ok, minutos: min, desde: desde ? hora(desde) : null });
  const fracao = situacao === 'completo' ? 1 : total ? Math.min(ok / total, 0.99) : 0;
  const tentar = () => void enviarTudo({ dadosAgora: true });
  const parado = situacao === 'semInternet' || situacao === 'falha' || situacao === 'semLogin';
  const cor = situacao === 'completo' ? 'var(--ok)' : parado ? 'var(--aviso)' : 'var(--azul)';
  // com esta tela aberta, insiste a cada 15 s (antes era a janela que abria ao concluir)
  const temAbertas = abertas.length > 0;
  useEffect(() => { if (!temAbertas) return; const t = setInterval(() => { if (!document.hidden) void enviarTudo(); }, 15000); return () => clearInterval(t); }, [temAbertas]);
  // a vistoria que está subindo agora é a primeira da fila; as outras esperam a vez
  return (<>
    {situacao === 'vazio' ? <div className="cartao vazio"><b>Nada para enviar</b><p>As fotos e os textos das vistorias aparecem aqui enquanto sobem para o sistema.</p></div>
      : <div className="cartao env-topo" aria-live="polite"><Anel fracao={fracao} cor={cor} texto={fracao >= 1 ? '✓' : `${Math.floor(fracao * 100)}%`} />
        <div><h2 style={{ color: situacao === 'enviando' ? undefined : cor }}>{v.titulo}</h2>{v.linhas.map((x) => <p key={x}>{x}</p>)}{v.apoio && <p className="apagado">{v.apoio}</p>}</div></div>}
    {situacao === 'enviando' && <div className="faixa aviso"><span><b>Deixe o app aberto até terminar.</b> O iPhone não envia com o app fechado.</span></div>}
    {parado && <button className="grande laranja" onClick={situacao === 'semLogin' ? entrar : tentar}><Icone n={situacao === 'semLogin' ? 'entrar' : 'sync'} />{situacao === 'semLogin' ? 'Entrar' : 'Tentar agora'}</button>}
    {situacao === 'falha' && e?.erro && <div className="faixa ruim">{e.erro}</div>}
    {abertas.length > 0 && <h3 className="sec">{parado ? 'ESPERANDO' : 'SUBINDO'} · {abertas.length}</h3>}
    {abertas.map((l, k) => { const p = l.total ? Math.floor((l.ok / l.total) * 100) : 0; return (
      <button key={l.r.vistoria.id} className="cartao env-linha" onClick={() => abrir(l.r)}>
        <span className="linha"><b>{l.r.vistoria.endereco}</b><strong style={{ color: k && !parado ? 'var(--apagado)' : cor }}>{l.ok < l.total ? `${p}%` : l.total ? '99%' : 'textos'}</strong></span>
        <small>{l.r.vistoria.status === 'emAndamento' ? 'Em andamento' : 'Finalizada'} · {l.ok} de {nFotos(l.total)} · {l.textos ? 'textos no sistema' : 'faltam os textos'}{parado ? ' · parada' : k ? ' · na fila' : ''}</small>
        <span className="barra-prog"><i style={{ width: `${l.total ? Math.max(l.ok ? 2 : 0, p) : 0}%`, background: cor }} /></span>
      </button>); })}
    {prontas.length > 0 && <h3 className="sec">JÁ NO SISTEMA</h3>}
    {prontas.map((l) => { const em = confirmadaEm(l.r); const fim = todaNoSistema(l.r); return (
      <button key={l.r.vistoria.id} className="cartao env-linha" onClick={() => { if (!fim) abrir(l.r); }}>
        <span className="linha"><b>{l.r.vistoria.endereco}</b><strong className="c-ok">{fim ? '✓ Completa' : '✓ Em dia'}</strong></span>
        <small>{TIPO_ROT[l.r.vistoria.tipo]} · {l.total ? `${nFotos(l.total)} e os textos` : 'textos'}{em ? ` · ${hora(em)}` : ''}{fim ? '' : ' · em andamento'}</small></button>); })}
    <PainelDesempenho pendentes={e?.pendentes ?? 0} />
  </>);
}
