#!/usr/bin/env bash
set -euo pipefail

# Generates real client configuration; never substitutes made-up project IDs.
if [[ $# -ne 1 || -z "$1" ]]; then
  echo "Usage: $0 <firebase-project-id>" >&2
  exit 2
fi
project_id="$1"
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$HOME/.pub-cache/bin:$PATH"
command -v firebase >/dev/null || { echo 'Install Firebase CLI first.' >&2; exit 1; }
command -v flutterfire >/dev/null || { echo 'Run: dart pub global activate flutterfire_cli' >&2; exit 1; }

flutterfire configure \
  --project="$project_id" \
  --platforms=android,ios \
  --android-package-name=com.example.erasmus_hub \
  --ios-bundle-id=com.example.erasmusHub \
  --out=lib/firebase_options.dart \
  --yes

python3 scripts/check_firebase_config.py "$project_id"
