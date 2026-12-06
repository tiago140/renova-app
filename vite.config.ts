import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
// App de campo para iPhone (webapp instalado pelo "Adicionar à Tela de Início"), servido em /campo/ no portal.
export default defineConfig({ base: '/campo/', plugins: [react()], build: { target: 'es2020', sourcemap: false } });
