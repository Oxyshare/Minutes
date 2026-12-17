import csv
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

cmd = [*sys.argv[1:-1], str(Path(sys.argv[-1]).resolve())]
with TemporaryDirectory() as tmp:
    path = Path(tmp)/"battery.log"
    backup = Path(tmp)/"battery.log.1"
    def run(scenario):
        subprocess.run(cmd+[scenario], cwd=tmp, check=True)
        with path.open() as f:
            return list(csv.DictReader(f))

    day = run("day")
    assert len(day)==24
    for i,row in enumerate(day):
        assert row["start_local"]==f"2026-01-01 {i:02}:00:00"
        assert int(row["session_s"])==3600*i and int(row["elapsed_s"])==3600
        assert row["version"]=="3.0.2" and row["policy"]=="awake"
        assert row["face"]=="digital" and row["rotation_deg"]=="0"
        assert int(row["start_pct"])==93-i//2 and int(row["end_pct"])==93-(i+1)//2
        assert int(row["net_drop_pp"])==i%2
        assert row["rise_pp"]==row["missing"]==row["gap"]=="0"
        assert int(row["full"])==(2 if i==0 else 1)
        assert int(row["partial"])==59 and int(row["partial_px"])==59*20000
    print("24h: 1441 simulated readings, 24 windows,",path.stat().st_size,"bytes")
    more = run("mixed")
    assert more[:-1]==day
    last=more[-1]
    assert last["policy"]=="system" and last["face"]==last["rotation_deg"]=="mixed"
    assert last["net_drop_pp"]=="-1" and last["rise_pp"]=="5" and last["missing"]=="1"
    assert last["elapsed_s"]=="240" and last["gap"]=="0"
    gaps=run("gap")
    assert len(gaps)==27 and all(r["gap"]=="1" and r["net_drop_pp"]=="NA" for r in gaps[-2:])
    assert gaps[-2]["elapsed_s"]=="32400" and gaps[-1]["elapsed_s"]=="120"
    with path.open("ab") as f:
        f.truncate(256*1024)
    short=run("short")
    assert backup.stat().st_size==256*1024 and len(short)==1
    assert short[0]["start_pct"]=="0" and short[0]["net_drop_pp"]=="NA"
    path.rename(Path(tmp)/"prior.log")
    path.mkdir()
    failed=subprocess.run(cmd+["failure"],cwd=tmp,check=True,capture_output=True)
    assert failed.stderr.count(b"battery.log disabled")==1
    print("Append, partial exit, unknown samples, rises, time jump, rotation and failure isolation OK")
