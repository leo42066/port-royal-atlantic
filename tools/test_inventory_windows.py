"""Run native Windows QA, reject Godot script errors as well as nonzero process exits."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from zipfile import ZipFile
from inventory_hotfix import BASE_PACK, NAME, sha

ROOT = Path(__file__).resolve().parents[1]
SUITES = {
    "morant_hotfix":"MORANT failures=0",
    "ground_tackle_inspection":"TACKLE animated=5 failures=0",
    "sea_strike_audio":"CUTOFF 14499 audible=true 14500 suppressed=true",
    "inventory_hotfix":"HOTFIX checks=30 failures=0",
    "inventory_migration":"MIGRATION_FROM_RELEASE true",
    "angling":"ANGLING FINISHED 0",
    "fish_market_awards":"MARKET failures=0",
    "career_systems":"CAREER7 failures=0",
    "loose_gear":"GEAR failures=0",
    "voyage_two":"VOYAGE TWO FINISHED 0",
    "ship_lanterns":"PASS Hold fitting follows the interior visibility and transform",
}


def run(exe, log, environment, script=None, marker=None):
    args=[str(exe),"--headless","--log-file",str(log)]
    if script=="extended_watch":args.extend(["--max-fps","60"])
    environment=environment.copy()
    if script:
        environment["PRA_HOTFIX_QA"]=script
    else:
        args.extend(["--quit-after","40"])
    result=subprocess.run(args,cwd=exe.parent,env=environment,capture_output=True,timeout=2250 if script=="extended_watch" else 240)
    report=log.read_text(encoding="utf-8-sig",errors="replace") if log.exists() else ""
    output=result.stdout.decode(errors="replace")+result.stderr.decode(errors="replace")+report
    if result.returncode or (marker and marker not in output) or any(x in output for x in ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "INVENTORY FAIL", "\nFAIL ")):
        raise RuntimeError(f"{script or 'Windows boot'} failed\n{output[-12000:]}")
    return report


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode",choices=["baseline","accept","verify"])
    p.add_argument("location",type=Path)
    p.add_argument("fixture",type=Path)
    args=p.parse_args()
    environment=os.environ.copy()
    environment["PRA_MIGRATION_FIXTURE"]=args.fixture.resolve().as_posix()
    with tempfile.TemporaryDirectory() as tmp:
        work=Path(tmp)
        if args.mode=="verify":
            with ZipFile(args.location) as z:z.extractall(work)
            stage=work/NAME
        else:
            stage=args.location.resolve()
        exe=stage/"PortRoyalAtlantic.exe"
        if args.mode=="baseline":
            if sha(stage/"PortRoyalAtlantic.pck")!=BASE_PACK:raise ValueError("Unexpected old pack")
            environment["PRA_AUTOSAVE_AUDIT"]=work.as_posix()
            appdata=work/"profile"
            appdata.mkdir()
            environment["APPDATA"]=str(appdata)
            run(exe,work/"fixture.log",environment)
            receipt=(work/"WINDOWS-AUTOSAVE.txt").read_text(encoding="utf-8")
            if "Windows" not in receipt:
                raise RuntimeError("The original game's built-in Windows career audit did not run")
            # The existing audit writes its manual snapshot before waiting for a timed autosave.
            # Windows may resolve Roaming AppData through the shell rather than the environment.
            profiles=[appdata,Path(os.environ["APPDATA"])/"Godot"/"app_userdata"/"Port Royal Atlantic"]
            saves=[p for folder in profiles for p in folder.rglob("manual-*.cfg")]
            if not saves:
                raise RuntimeError("The original Windows game did not write a manual career")
            shutil.copyfile(max(saves,key=lambda p:p.stat().st_mtime_ns),args.fixture)
            print("Original Windows career saved",sha(args.fixture),flush=True)
            return
        run(exe,work/"boot.log",environment)
        receipts=["Native Windows x64 game launch passed.", "Pack SHA-256 "+sha(stage/"PortRoyalAtlantic.pck")]
        cases=SUITES if args.mode=="accept" else {case:SUITES[case] for case in ("inventory_hotfix","morant_hotfix")}
        for case,marker in cases.items():
            report=run(exe,work/(case+".log"),environment,case,marker)
            receipts.append(case+"  "+marker)
            if case in ("inventory_hotfix","morant_hotfix","ground_tackle_inspection","sea_strike_audio"):
                receipts.extend(line for line in report.splitlines() if line.startswith(("INVENTORY PASS","MORANT PASS","ANCHOR ","WEATHER ","SEA STRIKE ")))
            print(receipts[-1],flush=True)
        if args.mode=="accept":
            destination=stage/"Review"/"Endurance"
            destination.mkdir(parents=True,exist_ok=True)
            environment["PRA_CAPTURES"]=destination.as_posix()
            print("Starting 35-minute real-time sailing and autosave run",flush=True)
            report=run(exe,destination/"windows-watch.log",environment,"extended_watch","manual and reload=true")
            outcome=next((line for line in report.splitlines() if line.startswith("WATCH elapsed_ms=")),"")
            if "failures=0" not in outcome:
                raise RuntimeError("No successful long-run result: "+outcome)
            receipts.append(outcome)
            (stage/"ACCEPTANCE-8.2.txt").write_text("\n".join(receipts)+"\n",encoding="utf-8")
        else:
            print("Downloaded archive verified",sha(args.location),flush=True)


if __name__=="__main__":
    main()
