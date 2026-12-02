#!/usr/bin/env bash
# Build do iOS (rodar num Mac com Xcode, na pasta app/), com o mesmo servidor e a mesma versão do APK.
# Uso: bash scripts/ios_build.sh [número da versão]   (padrão: 192, a do último APK)
# Depois: abra ios/Runner.xcworkspace no Xcode, Product > Archive e envie ao TestFlight.
set -euo pipefail
N="${1:-192}"
IA_URL="${IA_URL:-https://xzpgufkdhtsyfiljvosi.supabase.co/functions/v1/descrever-item}"
# A chave anon é pública (feita para ir no app); é a mesma do workflow do APK.
IA_CHAVE="${IA_CHAVE:-eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inh6cGd1ZmtkaHRzeWZpbGp2b3NpIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTEyNTA4NTQsImV4cCI6MjEwNjgyNjg1NH0.2XpireIpjMj8CQONCgwsE_I0FNA7a7E6TvcvMOTZX7c}"
flutter pub get
flutter build ipa --release --build-name=1.0.0 --build-number="$N" \
  --dart-define=IA_URL="$IA_URL" --dart-define=VERSAO="ios-$N" --dart-define=IA_CHAVE="$IA_CHAVE"
