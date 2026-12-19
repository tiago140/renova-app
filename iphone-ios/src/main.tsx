import { Component, type ReactNode } from 'react';
import { createRoot } from 'react-dom/client';
import App from './App';
import './estilo.css';

/** Se uma tela quebrar, o app não fica em branco: avisa e deixa recarregar. As vistorias ficam guardadas no aparelho. */
class Protecao extends Component<{ children: ReactNode }, { erro: string }> {
  state = { erro: '' };
  static getDerivedStateFromError(e: Error) { return { erro: e?.message || 'erro' }; }
  render() {
    if (!this.state.erro) return this.props.children;
    return (<div className="pag" style={{ justifyContent: 'center', textAlign: 'center' }}><h2>Esta tela teve um problema</h2>
      <p>Nada foi perdido: as vistorias e as fotos ficam guardadas no aparelho.</p>
      <button className="grande laranja" onClick={() => location.reload()}>Abrir de novo</button>
      <p className="pq apagado">{this.state.erro}</p></div>);
  }
}
// Tela TRAVADA (Tiago, 19/12/2026): o app não entra em zoom por pinça nem por duplo toque; o zoom das fotos é pelos botões.
for (const ev of ['gesturestart', 'gesturechange', 'gestureend']) document.addEventListener(ev, (e) => e.preventDefault());
document.addEventListener('touchmove', (e) => { if ((e as TouchEvent).touches.length > 1) e.preventDefault(); }, { passive: false });

createRoot(document.getElementById('raiz')!).render(<Protecao><App /></Protecao>);

// Funcionar sem internet + avisar quando há versão nova (a troca só acontece quando o vistoriador toca em Atualizar).
if ('serviceWorker' in navigator && location.pathname.startsWith('/iphone')) {
  const tinha = !!navigator.serviceWorker.controller;
  navigator.serviceWorker.register('/iphone/sw.js', { scope: '/iphone/' }).then((reg) => {
    const conferir = () => { if (navigator.onLine) reg.update().catch(() => {}); };
    document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') conferir(); });
    setInterval(conferir, 30 * 60000);
  }).catch(() => {});
  navigator.serviceWorker.addEventListener('controllerchange', () => { if (tinha) { (window as unknown as { campoVersaoNova?: boolean }).campoVersaoNova = true; window.dispatchEvent(new Event('campo-versao')); } });
}
