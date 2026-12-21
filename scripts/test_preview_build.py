"""Check Gradle release boundaries without building artifacts or using live credentials."""
import base64
import json
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
preview = json.loads((root / 'config/preview.json').read_text())

def check(task, config, expected):
    defines = ','.join(base64.b64encode(f'{key}={str(value).lower() if isinstance(value, bool) else value}'.encode()).decode() for key, value in config.items())
    result = subprocess.run(['./gradlew', task, '--dry-run', '--offline', '--console=plain', '-Pdart-defines=' + defines], cwd=root / 'android', text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    if result.returncode == 0 or expected not in result.stdout:
        raise SystemExit(f'FAIL {task}: expected release guard was not observed. Inspect Gradle setup before release.')
    print(f'PASS {task}: {expected}')

check(':app:bundleRelease', preview, 'Client previews are sample-only APKs')
check(':app:assembleRelease', {**preview, 'SUPABASE_URL': 'https://fixture.invalid', 'SUPABASE_ANON_KEY': 'fixture'}, 'Client previews are sample-only APKs')
check(':app:assembleRelease', {**preview, 'APP_ENV': 'development'}, 'Configure client release signing' if not (root / 'android/key.properties').exists() else 'Production configuration required')
