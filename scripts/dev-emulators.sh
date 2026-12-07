#!/usr/bin/env bash
# Menjalankan Firebase Emulator Suite lokal (project demo-nots, offline).
# Data disimpan di .emulator-data/ agar tidak hilang antar sesi.
#
# Lalu jalankan app:
#   cd app && flutter run --flavor dev -t lib/main_dev.dart --dart-define=USE_EMULATOR=true
# HP fisik: tambahkan --dart-define=EMULATOR_HOST=<IP laptop di Wi-Fi yang sama>
set -euo pipefail
cd "$(dirname "$0")/.."

npm --prefix functions run build
npx --prefix functions firebase emulators:start \
  --project demo-nots \
  --import .emulator-data \
  --export-on-exit .emulator-data
