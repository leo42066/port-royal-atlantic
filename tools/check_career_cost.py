"""Check repeated CPU sailing workloads against the base pack on the same runner."""
from pathlib import Path
import re
from statistics import median
import sys

report=Path(sys.argv[1])
values={"baseline":[],"candidate":[]}
for line in report.read_text().splitlines():
    match=re.fullmatch(r"(baseline|candidate) SAILING_CPU frames=2280 p50_ms=[\d.]+ p95_ms=([\d.]+) p99_ms=[\d.]+",line)
    if not match:
        raise ValueError("Missing sailing benchmark sample: "+line)
    values[match[1]].append(float(match[2]))
if any(len(data)!=2 for data in values.values()):
    raise ValueError("Two samples of each game pack are required")
difference=median(values["candidate"])-median(values["baseline"])
with report.open("a") as file:
    file.write(f"Candidate minus baseline median p95: {difference:+.3f} ms. Limit +0.50 ms.\n")
    file.write("Headless physics CPU, same runner. GPU rendering, owner hardware and long voyages are outside this measurement.\n")
if difference>.5:
    raise RuntimeError("Sailing physics exceeded the paired CPU regression threshold")
