#!/usr/bin/env python3
"""Check generated client files without printing API keys or credentials."""
import json
from pathlib import Path
import plistlib
import sys

root = Path(__file__).resolve().parents[1]
expected = sys.argv[1] if len(sys.argv) == 2 else None
try:
    android = json.loads((root / 'android/app/google-services.json').read_text())
    project_id = android['project_info']['project_id']
    if expected and project_id != expected:
        raise ValueError('Android project ID does not match the requested project.')
    clients = android['client']
    if not any(c['client_info']['android_client_info']['package_name'] ==
               'com.example.erasmus_hub' for c in clients):
        raise ValueError('Android package name does not match the app.')
    dart = (root / 'lib/firebase_options.dart').read_text()
    if project_id not in dart:
        raise ValueError('Dart options do not contain the Android project ID.')
    with (root / 'ios/Runner/GoogleService-Info.plist').open('rb') as file:
        ios = plistlib.load(file)
    if ios['PROJECT_ID'] != project_id or ios['BUNDLE_ID'] != 'com.example.erasmusHub':
        raise ValueError('iOS project or bundle ID does not match the app.')
except (OSError, ValueError, KeyError, TypeError) as error:
    sys.exit(f'Firebase client configuration is incomplete: {error}')
print('Android, iOS and Dart Firebase client configuration checks passed.')
