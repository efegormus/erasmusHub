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
  --ios-target=Runner \
  --ios-out=ios/Runner/GoogleService-Info.plist \
  --android-out=android/app/google-services.json \
  --out=lib/firebase_options.dart \
  --yes

# Native default-app initialization reads resources emitted by this plugin.
python3 - <<'PYTHON'
from pathlib import Path
for name, declaration in [
    ('android/settings.gradle.kts', '    id("com.google.gms.google-services") version "4.6.0" apply false'),
    ('android/app/build.gradle.kts', '    id("com.google.gms.google-services")'),
]:
    path = Path(name)
    text = path.read_text()
    if 'com.google.gms.google-services' not in text:
        if 'plugins {\n' not in text:
            raise SystemExit(f'Cannot find plugins block in {name}; configure Google services manually.')
        path.write_text(text.replace('plugins {\n', 'plugins {\n' + declaration + '\n', 1))
PYTHON

python3 scripts/check_firebase_config.py "$project_id"
