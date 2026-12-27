#!/usr/bin/env bash
# Gera o app de campo (webapp para iPhone) e copia para Painel-Renova_2027/gestao/iphone/
# (servido em https://portal.renovavistoria.com.br/iphone/). Mesma URL e chave pública do painel.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORTAL_DIR="${1:-${PORTAL_DIR:-}}"
if [ -z "$PORTAL_DIR" ]; then
  for d in /home/user/painel-renova_2027 /home/user/Painel-Renova_2027 /home/user/plataforma-escolar; do
    [ -d "$d/gestao" ] && PORTAL_DIR="$d" && break
  done
fi
export VITE_SUPABASE_URL="https://xzpgufkdhtsyfiljvosi.supabase.co"
# A chave pública (anon) vem do script do painel, que fica no portal (painel-src/) ou na pasta ../painel antiga.
for f in "$PORTAL_DIR/painel-src/scripts/publicar-no-portal.sh" "$DIR/../painel/scripts/publicar-no-portal.sh"; do
  [ -f "$f" ] && export VITE_SUPABASE_ANON_KEY="$(grep -o 'eyJ[^}"]*' "$f" | head -1)" && break
done
cd "$DIR"; [ -d node_modules ] || npm ci
npx tsc -b && npx vite build
# O aviso "Versão nova do app pronta" só aparece quando o sw.js muda (o navegador troca o service worker). O nome do cache sai da VERSAO_APP
# (medidor.ts), então toda versão publicada muda o sw.js e o aviso aparece sozinho, sem ninguém lembrar de mexer à mão.
V="$(grep -o "VERSAO_APP = 'v[0-9]*'" src/medidor.ts | grep -o 'v[0-9]*')"
[ -n "$V" ] && sed -i "s/renova-campo-v[0-9]*/renova-campo-$V/" dist/sw.js
grep -q "renova-campo-$V'" dist/sw.js || { echo "sw.js sem a versão $V: não publico"; exit 1; }
rm -rf "$PORTAL_DIR/gestao/iphone"; mkdir -p "$PORTAL_DIR/gestao/iphone"; cp -R dist/. "$PORTAL_DIR/gestao/iphone/"
echo "Campo copiado para $PORTAL_DIR/gestao/iphone"
