"""Run the weather review in isolated Linux Godot profiles against two built game packs."""
import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile

QA = Path(__file__).resolve().parents[1] / 'qa'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path, help="0.5.0 PCK")
    parser.add_argument("candidate", type=Path, help="0.5.1 PCK")
    parser.add_argument("logs", type=Path)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--candidate-only", action="store_true", help="Skip benchmarks of the old pack. Still use it for migration.")
    args = parser.parse_args()
    if not sys.platform.startswith("linux"):
        parser.error("This runner isolates test saves with Linux XDG_DATA_HOME. Run it on Linux.")
    if not args.baseline.is_file() or not args.candidate.is_file():
        parser.error("Both packs must exist")
    def run(version, case, profile=None, fixture=False):
        log = args.logs / version / case
        log.parent.mkdir(exist_ok=True, parents=True)
        script, _, seed = case.partition('-')
        cmd = [args.godot, '--headless','--fixed-fps','60','--main-pack',
               str(getattr(args, version).resolve()), '--script', str(QA/(script+'.gd'))]
        with tempfile.TemporaryDirectory() as temp:
            env = dict(os.environ, XDG_DATA_HOME=profile or temp, WIND_SEED=seed or '1691',
                       FORGE_FIXTURE='1' if fixture else '0')
            with log.open('w') as f:
                result = subprocess.run(cmd,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=220)
        data = log.read_text()
        unexpected = [l for l in data.splitlines() if (l.startswith(('ERROR:','SCRIPT ERROR:','FAIL ')) and 'leaked at exit' not in l and 'resources still in use at exit' not in l)]
        if result.returncode or unexpected:
            raise SystemExit(f'{version} {case} failed ({result.returncode}). See {log} {unexpected[:2]}')
        print(version,case,'passed',flush=True)
    with tempfile.TemporaryDirectory() as profile:
        run('baseline','forge_resume',profile,True)
        run('candidate','forge_resume',profile)
    run('candidate','forge_world')
    run('candidate','forge_pacific')
    for version in (['candidate'] if args.candidate_only else ['baseline','candidate']):
        for case in ['forge_cost','americas_air','americas_wind','outbound_tacks','voyage_weather',
                     'americas_passage-1691','americas_passage-17','americas_passage-9821',
                     'cloud_watch','panama','americas_keepers','pilot_traffic']:
            run(version,case)

if __name__ == '__main__':
    main()
