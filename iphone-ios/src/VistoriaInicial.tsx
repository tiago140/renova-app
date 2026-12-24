// Vistoria inicial no cartão da agenda (Tiago, 24/12/2026): um selo de uma linha e o botão PDF. Ver docs/VISTORIA_INICIAL.md.
import { useState } from 'react';
import { Icone } from './Icone';
import { entradaPdf } from './servidor';

export function SeloEntrada({ selo }: { selo?: 'renova' | 'terceiros' | null }) {
  if (selo === 'renova') return <span className="selo verde"><Icone n="escudo" t={14} />RENOVA</span>;
  if (selo === 'terceiros') return <span className="selo ambar"><Icone n="documento" t={14} />PDF de terceiros</span>;
  return null;
}

/** Abre o PDF da vistoria inicial. O link vale 24 h: é pedido na hora e não fica guardado. No iPhone só um toque num link
 *  abre outra janela; por isso o link pronto aparece numa folha. */
export function PdfInicial({ agendaId, tipo }: { agendaId: string; tipo: string }) {
  const [f, setF] = useState<null | { fase: 'buscando' | 'pronto' | 'erro'; url?: string; msg?: string }>(null);
  const nome = tipo === 'revistoria' ? 'saída' : 'entrada';
  async function pedir() {
    if (!navigator.onLine) return setF({ fase: 'erro', msg: 'Sem internet para abrir o PDF.' });
    setF({ fase: 'buscando' });
    const p = await entradaPdf(agendaId);
    setF(p?.url ? { fase: 'pronto', url: p.url } : { fase: 'erro', msg: navigator.onLine ? 'O PDF não está disponível agora. Tente de novo ou avise o escritório.' : 'Sem internet para abrir o PDF.' });
  }
  return (<>
    <button className="bt-cl" onClick={pedir}><Icone n="documento" />PDF</button>
    {f && <div className="folha-fundo" onClick={() => setF(null)}><div className="folha" onClick={(e) => e.stopPropagation()} data-sem-arrasto>
      <span className="puxador" /><h3>Vistoria de {nome} em PDF</h3>
      {f.fase === 'buscando' && <p className="apagado">Buscando o PDF…</p>}
      {f.fase === 'erro' && <div className="faixa ruim">{f.msg}</div>}
      {f.fase === 'pronto' && <a className="grande laranja" href={f.url} target="_blank" rel="noopener" onClick={() => setF(null)}><Icone n="documento" />Abrir o PDF</a>}
      <button className="grande claro" onClick={() => setF(null)}>Fechar</button></div></div>}
  </>);
}
