import { createRoot } from 'react-dom/client';
import App from './App';
import './estilo.css';
createRoot(document.getElementById('raiz')!).render(<App />);
if ('serviceWorker' in navigator && location.pathname.startsWith('/campo')) navigator.serviceWorker.register('/iphone/sw.js', { scope: '/iphone/' }).catch(() => {});
