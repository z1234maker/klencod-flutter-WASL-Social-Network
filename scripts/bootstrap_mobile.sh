#!/usr/bin/env bash
# Generates the android/ and ios/ platform folders with the official Flutter
# tooling (they cannot be hand-written reliably). Run once, then commit them.
set -euo pipefail
cd "$(dirname "$0")/../apps/wasl_mobile"
tmp="$(mktemp -d)"
cp -r lib test pubspec.yaml analysis_options.yaml l10n.yaml "$tmp"/
flutter create --platforms=android,ios --org app.wasl --project-name wasl_mobile .
cp -r "$tmp"/lib "$tmp"/test "$tmp"/pubspec.yaml "$tmp"/analysis_options.yaml "$tmp"/l10n.yaml .
flutter pub get
flutter analyze
flutter test
echo "Done. Review android/ and ios/, then commit."
