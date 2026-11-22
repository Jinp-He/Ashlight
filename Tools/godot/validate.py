"""Godot checks. Runs fresh, headless processes; logs stay in ignored AgentScripts."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / 'ASHLIGHT'
SUITES = {
    'battle': ('battle_v2_test', 'BATTLE_V2_TESTS checks=232 failures=0'),
    'counter': ('counter_presentation_test', 'COUNTER_PRESENTATION_TEST failures=0'),
    'combo': ('combo_formula_check', 'COMBO_FORMULA failures=0'),
    'aspects': ('role_aspects_check', 'ROLE_ASPECTS failures=0'),
    'aspect-edges': ('role_aspect_edges', 'ROLE_ASPECT_EDGES failures=0'),
    'rewards': ('victory_rewards_check', 'VICTORY_REWARDS failures=0'),
}

def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=os.environ.get('GODOT_BIN', shutil.which('godot') or ''))
    parser.add_argument('--suite', choices=['all', *SUITES], default='all')
    args = parser.parse_args()
    if not args.godot or not Path(args.godot).is_file():
        parser.error('Provide --godot PATH or set GODOT_BIN to the Godot console executable.')
    logs = PROJECT / 'AgentScripts' / 'validation'
    logs.mkdir(parents=True, exist_ok=True)
    def execute(label, extra, marker=None):
        try:
            result = subprocess.run([args.godot, '--headless', '--audio-driver', 'Dummy', '--path', str(PROJECT), *extra], capture_output=True, timeout=90)
            output = (result.stdout + result.stderr).decode('utf-8', errors='replace')
            (logs / f'{label}.log').write_text(output, encoding='utf-8')
            ok = result.returncode == 0 and 'SCRIPT ERROR:' not in output and (marker is None or marker in output)
            print(f'{"PASS" if ok else "FAIL"}: {label} ({logs / (label + ".log")})')
            if 'leaked at exit' in output or 'resources still in use' in output:
                print('  WARNING: resource cleanup messages; see log.')
            return ok
        except subprocess.TimeoutExpired:
            print(f'FAIL: {label} timed out after 90s')
            return False
    if not execute('parse-import', ['--editor', '--quit']):
        return 1
    selected = SUITES if args.suite == 'all' else {args.suite: SUITES[args.suite]}
    results = [execute(key, [f'res://tests/{scene}.tscn'], marker) for key, (scene, marker) in selected.items()]
    return 0 if all(results) else 1

if __name__ == '__main__':
    sys.exit(run())
