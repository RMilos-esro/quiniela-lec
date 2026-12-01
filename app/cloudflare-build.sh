#!/usr/bin/env bash
set -euo pipefail

flutter_version="3.50.1"
flutter_root="${HOME}/flutter-${flutter_version}"

if [[ ! -x "${flutter_root}/bin/flutter" ]]; then
  git clone --depth 1 --branch "${flutter_version}" \
    https://github.com/flutter/flutter.git "${flutter_root}"
fi

export PATH="${flutter_root}/bin:${PATH}"

flutter config --no-analytics
flutter pub get

supabase_url="${SUPABASE_URL:-}"
supabase_key="${SUPABASE_PUBLISHABLE_KEY:-${SUPABASE_ANON_KEY:-}}"

flutter build web --release \
  "--dart-define=SUPABASE_URL=${supabase_url}" \
  "--dart-define=SUPABASE_PUBLISHABLE_KEY=${supabase_key}"
