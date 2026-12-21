#!/usr/bin/env bash
# Sample-data-only client APKs. This never builds or signs a production bundle.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/client
flutter pub get
flutter build apk --release --target-platform android-arm64 --split-per-abi --analyze-size --dart-define-from-file=config/preview.json
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk build/client/Falimees-Preview-arm64.apk
flutter build apk --release --dart-define-from-file=config/preview.json
cp build/app/outputs/flutter-apk/app-release.apk build/client/Falimees-Preview-universal.apk
(cd build/client && sha256sum Falimees-Preview-arm64.apk Falimees-Preview-universal.apk > SHA256SUMS.txt)
printf '%s\n' 'Client APKs: build/client/ — sample data only; not for Play Store submission.'
