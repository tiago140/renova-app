import { useEffect, useState } from 'react';
import { falhas24h, resumoLocal, VERSAO_APP } from './medidor';
import { Icone } from './Icone';

/** Contador de desempenho e de erros do envio (mesmos números da tela "Envio para a nuvem" do Android). Só lê; não envia nada. */
export const textoVelocidade = (kbps: number) => (kbps <= 0 ? '—' : kbps >= 1000 ? `${(kbps / 1000).toFixed(1).replace('.', ',')} Mbit/s` : `${Math.round(kbps)} kbit/s`);
export const textoTamanho = (mb: number) => (mb < 1 ? `${Math.round(mb * 1024)} KB` : mb < 1024 ? `${mb.toFixed(1).replace('.', ',')} MB` : `${(mb / 1024).toFixed(2).replace('.', ',')} GB`);
export function textoHa(iso: string | null, agora = Date.now()) {
  if (!iso) return 'ainda não';
  const s = (agora - Date.parse(iso)) / 1000;
  if (s < 45) return 'agora'; if (s < 3600) return `há ${Math.max(1, Math.round(s / 60))} min`; if (s < 86400) return `há ${Math.floor(s / 3600)} h`;
  const d = Math.floor(s / 86400); return `há ${d} ${d === 1 ? 'dia' : 'dias'}`;
}
export const tempoPorFoto = (ms: number, fotos: number) => (fotos > 0 && ms > 0 ? `${(ms / 1000 / fotos).toFixed(1).replace('.', ',')} s` : '—');

export function PainelDesempenho({ pendentes }: { pendentes: number }) {
  const [, tic] = useState(0);
  const [copiado, setCopiado] = useState(false);
  useEffect(() => { const t = setInterval(() => tic((x) => x + 1), 2000); return () => clearInterval(t); }, []);
  const r = resumoLocal();
  const erros = r.errosJs + r.travadas;
  const resumo = [
    `Renova App iPhone ${VERSAO_APP}`,
    `Velocidade média: ${textoVelocidade(r.kbps)}`,
    `Fotos enviadas: ${r.fotos} (${textoTamanho(r.mb)})`,
    `Falhas de envio: ${falhas24h()} nas últimas 24 h (${r.falhas} no total) · Erros do app: ${r.errosJs} · Travadas: ${r.travadas}`,
    `Pendentes na fila: ${pendentes}`,
    `Última sincronização: ${textoHa(r.ultimoSucesso)}`,
    ...r.recentes.slice(0, 5).map((e) => `${textoHa(e.em)} · ${e.tipo}: ${e.texto}`),
  ].join('\n');
  const num = (t: string, v: string, cor?: string) => <div className="desemp-num"><b className={cor}>{v}</b><span>{t}</span></div>;
  return (
    <div className="cartao desemp">
      <div className="linha"><span className="linha-ic"><Icone n="relogio" t={20} />Desempenho do envio</span>
        <button className="chip" onClick={async () => { try { await navigator.clipboard.writeText(resumo); setCopiado(true); setTimeout(() => setCopiado(false), 2000); } catch { /* sem permissão */ } }}>{copiado ? 'Copiado ✓' : 'Copiar resumo'}</button></div>
      <div className="desemp-grade">
        {num('velocidade média', textoVelocidade(r.kbps))}{num('tempo por foto', tempoPorFoto(r.ultimaRodadaMs, r.ultimaRodadaFotos))}
        {num(`fotos enviadas (${textoTamanho(r.mb)})`, String(r.fotos))}{num('na fila agora', String(pendentes))}
        {num('falhas de envio (24 h)', String(falhas24h()), falhas24h() ? 'c-aviso' : undefined)}{num('erros do app', String(erros), erros ? 'c-ruim' : undefined)}
      </div>
      <p className="apagado pq">Última sincronização com sucesso: {textoHa(r.ultimoSucesso)}</p>
      {r.recentes.length > 0 && <><p className="desemp-tit">ÚLTIMOS ERROS</p>{r.recentes.slice(0, 5).map((e, i) => <p key={i} className="desemp-erro">{textoHa(e.em)} · {e.texto}</p>)}</>}
    </div>
  );
}
