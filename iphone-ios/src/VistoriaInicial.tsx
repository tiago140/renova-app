// Vistoria inicial no cartão da agenda e na vistoria (Tiago, 24/12/2026): um selo de uma linha e o PDF, que abre direto no app.
import { useState } from 'react';
import { Icone } from './Icone';
import { usePdfDaEntrada } from './pdfEntrada';
import { VisorPdf } from './VisorPdf';

const nomeDe = (tipo: string) => (tipo === 'revistoria' ? 'saída' : 'entrada');

export function SeloEntrada({ selo }: { selo?: 'renova' | 'terceiros' | null }) {
  if (selo === 'renova') return <span className="selo verde"><Icone n="escudo" t={14} />RENOVA</span>;
  if (selo === 'terceiros') return <span className="selo ambar"><Icone n="documento" t={14} />PDF de terceiros</span>;
  return null;
}

/** Botão que abre o PDF na hora. `ambiente` e `item` levam à página certa. */
export function PdfInicial({ agendaId, tipo, endereco, className = 'bt-cl', rotulo = 'PDF', icone = true, ambiente, item }: { agendaId: string; tipo: string; endereco: string; className?: string; rotulo?: string; icone?: boolean; ambiente?: string; item?: string }) {
  const [aberto, setAberto] = useState(false);
  return (<>
    <button className={className} onClick={() => setAberto(true)}>{icone && <Icone n="documento" />}{rotulo}</button>
    {aberto && <VisorPdf agendaId={agendaId} titulo={`PDF da ${nomeDe(tipo)}`} nomeArquivo={`Vistoria de ${nomeDe(tipo)} - ${endereco}`} ambiente={ambiente} item={item} aoFechar={() => setAberto(false)} />}
  </>);
}

/** Na tela da vistoria: a entrada é de terceiros (ou ainda não foi lida), então não há itens para comparar; o PDF fica à mão. */
export function CartaoPdfInicial({ agendaId, tipo, endereco }: { agendaId: string; tipo: string; endereco: string }) {
  const p = usePdfDaEntrada(agendaId); if (!p.tem || p.selo === 'renova') return null;
  return <div className="cartao pdf-cartao"><span className="linha-ic"><Icone n="documento" t={24} cor="var(--aviso)" /><span><b>{p.selo === 'terceiros' ? `Vistoria de ${nomeDe(tipo)}: PDF de terceiros` : `Vistoria de ${nomeDe(tipo)} em PDF`}</b>
    <small className={p.noCelular ? 'c-ok' : 'apagado'}>{p.noCelular ? '✓ No celular: abre sem internet' : 'Baixa ao abrir, com internet'}</small></span></span>
    <PdfInicial agendaId={agendaId} tipo={tipo} endereco={endereco} className="bt-cl" rotulo="Abrir" icone={false} /></div>;
}
