#!/usr/bin/env bash
# Usage: scripts/ensure_platform.sh android|ios   (run from apps/wasl_mobile)
# If the platform folder is not committed yet, generate it with `flutter create`
# without touching our own sources. Prefer committing the generated folders
# (see bootstrap_mobile.sh); this is a CI safety net.
set -euo pipefail
platform="$1"
if [ -d "$platform" ]; then echo "$platform/ exists"; exit 0; fi
tmp="$(mktemp -d)"
cp -r lib test pubspec.yaml analysis_options.yaml l10n.yaml "$tmp"/
flutter create --platforms="$platform" --org app.wasl --project-name wasl_mobile .
cp -r "$tmp"/lib "$tmp"/test "$tmp"/pubspec.yaml "$tmp"/analysis_options.yaml "$tmp"/l10n.yaml .
