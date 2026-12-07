#!/usr/bin/env bash
# Menghubungkan app Flutter ke project Firebase per flavor.
# Menimpa app/lib/core/env/firebase_options_<flavor>.dart (placeholder).
#
# Prasyarat: firebase login, dart pub global activate flutterfire_cli
# Pemakaian:  scripts/flutterfire-configure.sh dev|staging|prod
set -euo pipefail

flavor="${1:-}"
case "$flavor" in
  dev)     project="nots-dev";     suffix=".dev" ;;
  staging) project="nots-staging"; suffix=".staging" ;;
  prod)    project="nots-prod";    suffix="" ;;
  *) echo "Pemakaian: $0 dev|staging|prod" >&2; exit 1 ;;
esac

cd "$(dirname "$0")/../app"

flutterfire configure \
  --yes \
  --project="$project" \
  --platforms=android,ios \
  --android-package-name="id.nots.app${suffix}" \
  --ios-bundle-id="id.nots.app${suffix}" \
  --out="lib/core/env/firebase_options_${flavor}.dart" \
  --android-out="android/app/src/${flavor}/google-services.json" \
  --ios-out="ios/flavors/${flavor}/GoogleService-Info.plist" \
  --no-apply-gradle-plugins  # inisialisasi lewat Dart options, bukan plugin Gradle

echo "✔ firebase_options_${flavor}.dart diperbarui untuk project ${project}."
echo "  Jangan lupa: tambahkan SHA-1 debug & rilis di Firebase Console → Project settings → Android app."
