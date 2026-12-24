// Termo de comparecimento assinado na tela (Tiago, 24/12/2026). Fica dentro da vistoria (snapshot.termo) e funciona sem internet.
import { useRef, useState } from 'react';
import type { Registro } from './banco';
import { hashTexto } from './banco';
import { Icone } from './Icone';
import { descricaoAparelho } from './medidor';
import { emailAtual, posicao } from './servidor';
import { declaracao, faltaNoTermo, formatarCpf, lerTermo, mascararCpf, soDigitos, type DadosTermo, type SituacaoTermo } from './dominio/termo';

export const caminhoDaAssinatura = (t: number[][][]) => t.map((l) => l.map(([x, y], i) => `${i ? 'L' : 'M'}${(x * 300).toFixed(1)} ${(y * 100).toFixed(1)}`).join('')).join('');

export function TermoFolha({ r, editavel, salvar, aoFechar }: { r: Registro; editavel: boolean; salvar: (f: (r: Registro) => void) => Promise<void>; aoFechar: () => void }) {
  const feito = lerTermo(r.termo); const [refazer, setRefazer] = useState(false);
  return <div className="folha-fundo" onClick={aoFechar}><div className="folha alta" onClick={(e) => e.stopPropagation()} data-sem-arrasto>
    <span className="puxador" /><h3>Termo de comparecimento</h3>
    {feito && !refazer ? <Pronto d={feito} editavel={editavel} aoFechar={aoFechar} refazer={() => setRefazer(true)} /> : <Formulario r={r} salvar={salvar} aoFechar={aoFechar} />}
  </div></div>;
}

function Pronto({ d, editavel, aoFechar, refazer }: { d: DadosTermo; editavel: boolean; aoFechar: () => void; refazer: () => void }) {
  const [certeza, setCerteza] = useState(false);
  return <>
    <p className="linha-ic"><Icone n="ok" cor="var(--ok)" /><b>{d.situacao === 'compareceu' ? 'Assinado na tela' : d.situacao === 'recusou' ? 'Recusou-se a assinar' : 'Locatário não compareceu'}</b></p>
    {d.nome && <p>{d.nome}{d.cpf ? ` · CPF ${mascararCpf(d.cpf)}` : ''}<br /><span className="apagado pq">{d.papel === 'representante' ? `Representante do locatário${d.em_nome_de ? ` ${d.em_nome_de}` : ''}` : 'Locatário'}</span></p>}
    <p className="apagado pq">{new Date(d.em).toLocaleString('pt-BR', { dateStyle: 'short', timeStyle: 'short' })}{d.lat != null ? ' · com localização' : ' · sem localização'}</p>
    {d.tracos && <svg className="assinatura-ver" viewBox="0 0 300 100" role="img" aria-label={`Assinatura de ${d.nome}`}><path d={caminhoDaAssinatura(d.tracos)} /></svg>}
    {certeza ? <><p>O termo atual será apagado e precisará ser feito de novo.</p><div className="dois-bt"><button className="bt-cl" onClick={() => setCerteza(false)}>Cancelar</button><button className="bt-lar" onClick={refazer}>Fazer de novo</button></div></>
      : <><button className="grande marinho" onClick={aoFechar}>Fechar</button>{editavel && <button className="lnk centro-l" onClick={() => setCerteza(true)}>Fazer de novo</button>}</>}
  </>;
}

function Formulario({ r, salvar, aoFechar }: { r: Registro; salvar: (f: (r: Registro) => void) => Promise<void>; aoFechar: () => void }) {
  const v = r.vistoria;
  const [sit, setSit] = useState<SituacaoTermo>('compareceu'); const [papel, setPapel] = useState<DadosTermo['papel']>('locatario');
  const [nome, setNome] = useState(''); const [cpf, setCpf] = useState(''); const [emNomeDe, setEmNomeDe] = useState('');
  const [indo, setIndo] = useState(false); const [erro, setErro] = useState('');
  const cv = useRef<HTMLCanvasElement>(null); const tracos = useRef<number[][][]>([]); const [pontos, setPontos] = useState(0); const desenhando = useRef(false);
  const redesenhar = () => { const c = cv.current; const x = c?.getContext('2d'); if (!c || !x) return; x.clearRect(0, 0, c.width, c.height); x.strokeStyle = '#0B1650'; x.lineWidth = 4; x.lineCap = 'round'; x.lineJoin = 'round';
    for (const t of tracos.current) { x.beginPath(); t.forEach((p, i) => (i ? x.lineTo(p[0] * c.width, p[1] * c.height) : x.moveTo(p[0] * c.width, p[1] * c.height))); x.stroke(); } };
  const pt = (e: React.PointerEvent) => { const b = cv.current!.getBoundingClientRect(); return [(e.clientX - b.left) / b.width, (e.clientY - b.top) / b.height].map((n) => Number(Math.min(1, Math.max(0, n)).toFixed(3))); };
  const texto = declaracao(v.tipo, v.endereco, papel, papel === 'representante' ? emNomeDe : '');
  const falta = sit === 'compareceu' ? faltaNoTermo({ nome, cpf, pontos }) : '';
  async function concluir() {
    if (falta || indo) return; setIndo(true); setErro('');
    try {
      const em = new Date().toISOString(); const p = await posicao(); const assinou = sit === 'compareceu';
      const d: DadosTermo = { versao: 1, situacao: sit, papel, nome: sit === 'ausente' ? '' : nome.trim().replace(/\s+/g, ' '), cpf: assinou ? soDigitos(cpf) : '', em_nome_de: sit !== 'ausente' && papel === 'representante' ? emNomeDe.trim() : '',
        declaracao: assinou ? texto : '', tracos: assinou ? tracos.current : null, endereco: v.endereco, tipo_vistoria: v.tipo, em, lat: p?.lat ?? null, lng: p?.lng ?? null, precisao: p ? Math.round(p.acc) : null,
        aparelho: descricaoAparelho(), vistoriador: (await emailAtual()) ?? v.vistoriador };
      const dados = JSON.stringify(d); const hash = await hashTexto(dados);
      await salvar((x) => { x.termo = { dados, hash }; }); aoFechar();
    } catch (e) { setErro(`Não foi possível guardar: ${(e as Error).message}. Tente de novo.`); setIndo(false); }
  }
  return <>
    <div className="chips">{([['compareceu', 'Compareceu'], ['recusou', 'Não quis assinar'], ['ausente', 'Não compareceu']] as const).map(([k, t]) => <button key={k} className={`chip ${sit === k ? 'sel' : ''}`} onClick={() => setSit(k)}>{t}</button>)}</div>
    {sit !== 'ausente' && <>
      <div className="chips">{([['locatario', 'Locatário'], ['representante', 'Representante']] as const).map(([k, t]) => <button key={k} className={`chip ${papel === k ? 'sel' : ''}`} onClick={() => setPapel(k)}>{t}</button>)}</div>
      <input value={nome} autoComplete="off" autoCapitalize="words" placeholder={sit === 'recusou' ? 'Nome (se informou)' : 'Nome completo de quem assina'} aria-label="Nome completo" onChange={(e) => setNome(e.target.value)} />
      {papel === 'representante' && <input value={emNomeDe} autoComplete="off" autoCapitalize="words" placeholder="Em nome de qual locatário" aria-label="Em nome de qual locatário" onChange={(e) => setEmNomeDe(e.target.value)} />}
    </>}
    {sit === 'compareceu' && <>
      <input value={cpf} inputMode="numeric" autoComplete="off" placeholder="CPF" aria-label="CPF" onChange={(e) => setCpf(formatarCpf(e.target.value))} />
      <div className="termo-texto">{texto}</div>
      <canvas ref={cv} width={900} height={300} className="assinatura termo-cv" aria-label="Assine aqui com o dedo"
        onPointerDown={(e) => { (document.activeElement as HTMLElement | null)?.blur?.(); (e.target as Element).setPointerCapture(e.pointerId); desenhando.current = true; tracos.current.push([pt(e)]); }}
        onPointerMove={(e) => { if (!desenhando.current) return; tracos.current[tracos.current.length - 1].push(pt(e)); redesenhar(); setPontos((n) => n + 1); }}
        onPointerUp={() => { desenhando.current = false; }} onPointerCancel={() => { desenhando.current = false; }} />
      <div className="linha"><span className="pq apagado">Assine com o dedo. Os dados servem só para comprovar o comparecimento.</span><button className="lnk" disabled={!pontos} onClick={() => { tracos.current = []; setPontos(0); redesenhar(); }}>Limpar</button></div>
    </>}
    {erro && <div className="faixa ruim">{erro}</div>}
    <button className="grande laranja" disabled={!!falta || indo} onClick={concluir}>{indo ? 'Guardando…' : falta || (sit === 'compareceu' ? 'Assinar o termo' : 'Registrar')}</button>
  </>;
}
