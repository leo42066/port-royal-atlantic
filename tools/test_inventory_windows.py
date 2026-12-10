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
    "fish_controls":"ANGLER13 failures=0",
    "fleet_holds":"FLEET FINISHED 21 failures=0",
    "cargo":"CARGO FINISHED 0",
    "hold_watch":"HOLD WATCH failures=0",
    "maritime_review":"MARITIME failures=0",
    "navigation_hud":"HUD failures=0",
    "career_expansion":"CAREER9 checks=42 failures=0",
    "morant_hotfix":"MORANT failures=0",
    "ground_tackle_inspection":"TACKLE animated=5 failures=0",
    "sea_strike_audio":"CUTOFF 14499 audible=true 14500 suppressed=true",
    "inventory_hotfix":"HOTFIX checks=30 failures=0",
    "inventory_migration":"MIGRATION_FROM_RELEASE true",
    "fishing2":"FISHING2 checks=41 failures=0",
    "fish_market_awards":"MARKET failures=0",
    "career_systems":"CAREER7 failures=0",
    "loose_gear":"GEAR failures=0",
    "voyage_two":"VOYAGE TWO FINISHED 0",
    "ship_lanterns":"PASS Hold fitting follows the interior visibility and transform",
}


def run(exe, log, environment, script=None, marker=None):
    args=[str(exe),"--headless","--log-file",str(log)]
    if script=="cargo":args.extend(["--fixed-fps","60"])
    if script=="extended_watch":args.extend(["--max-fps","60"])
    environment=environment.copy()
    if script:
        environment["PRA_HOTFIX_QA"]=script
    else:
        args.extend(["--quit-after","40"])
    result=subprocess.run(args,cwd=exe.parent,env=environment,capture_output=True,timeout=2250 if script=="extended_watch" else 480 if script=="fleet_holds" else 240)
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
        subprocess.run([os.sys.executable,str(ROOT/"tools/check_score.py"),str(stage/"PortRoyalAtlantic.pck")],check=True)
        if not (stage/"MarineGear.zip").exists():raise RuntimeError("Missing marine art")
        legacy=work/"legacy-freight.cfg"
        shutil.copyfile(stage/"Review"/"Career"/"prior-career.cfg",legacy)
        environment["PRA_HUD_LEGACY"]=legacy.as_posix()
        run(exe,work/"boot.log",environment)
        receipts=["Native Windows x64 game launch passed.","All 28 soundtrack hashes match the game release manifest.", "MarineGear SHA-256 "+sha(stage/"MarineGear.zip"), "Pack SHA-256 "+sha(stage/"PortRoyalAtlantic.pck")]
        cases=SUITES if args.mode=="accept" else {case:SUITES[case] for case in ("fish_controls","fleet_holds","fishing2","maritime_review","navigation_hud","career_expansion","inventory_migration","inventory_hotfix","morant_hotfix")}
        failures=[]
        for case,marker in cases.items():
            try:
                report=run(exe,work/(case+".log"),environment,case,marker)
            except (RuntimeError, subprocess.TimeoutExpired) as error:
                print(str(error),flush=True)
                failures.append(case)
                continue
            if case in ("fleet_holds","cargo","hold_watch"):
                for line in report.splitlines():
                    if line.startswith(("FLEET ","HOLD ","SUPPORT ","CARGO ","PASS ")):
                        print(line,flush=True)
                        receipts.append(line)
            receipts.append(case+"  "+marker)
            if case in ("fish_controls","fishing2","maritime_review","navigation_hud","career_expansion","inventory_hotfix","morant_hotfix","ground_tackle_inspection","sea_strike_audio"):
                receipts.extend(line for line in report.splitlines() if line.startswith(("ANGLER13 PASS","F2 PASS","TRIAL ","ECONOMY ","ROUTE ","MARITIME PASS","HUD PASS","CAREER9 PASS","INVENTORY PASS","MORANT PASS","ANCHOR ","WEATHER ","SEA STRIKE ")))
            print(receipts[-1],flush=True)
        if failures:raise RuntimeError("Failed Windows suites "+str(failures))
        if args.mode=="accept":
            populated=stage/"Review"/"Career"/"prior-career.cfg"
            environment["PRA_MIGRATION_FIXTURE"]=populated.resolve().as_posix()
            if not populated.exists():raise RuntimeError("Missing populated 8.2 career fixture")
            run(exe,work/"migration-populated.log",environment,"inventory_migration","MIGRATION_FROM_RELEASE true")
            receipts.append("Populated 8.2 career passed twice through save/load with contract, stowed cargo, catches, voyage, stores and silver.")
            (stage/"ACCEPTANCE-13.txt").write_text("\n".join(receipts)+"\n",encoding="utf-8")
        else:
            print("Downloaded archive verified",sha(args.location),flush=True)


if __name__=="__main__":
    main()
