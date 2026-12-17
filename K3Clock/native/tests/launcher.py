from pathlib import Path
import tempfile
import subprocess
import json
import xml.etree.ElementTree as ET

base=Path("kual")
assert ET.parse(base/"config.xml").findtext(".//version")=="3.0.2"
items=json.loads((base/"menu.json").read_text())["items"][0]["items"]
assert items[1]["params"]=="--probe"
for action in (items[0],items[2]):
    assert action["exitmenu"] and not action["refresh"] and not action["status"]
with tempfile.TemporaryDirectory() as temp:
    root=Path(temp)
    script=(base/"start.sh").read_text().replace("/mnt/us/extensions/k3clock",temp).replace("/tmp/k3clock-session",temp+"/lock")
    (root/"start.sh").write_text(script)
    for name,text in {
        "k3clock": 'echo "$1" >>actions; if [ "$1" = "--run" ]; then echo "$K3CLOCK_POLICY" >policy; exit "$RUN"; fi; exit "$CHECK"',
        "lipc-get-prop": 'echo "$PRIOR"',
        "lipc-set-prop": 'echo "$3" >>actions; [ "$3" != "$FAIL" ]',
        "sleep": "exit 0",
    }.items():
        path=root/name
        path.write_text("#!/bin/sh\n"+text+"\n")
        path.chmod(0o755)
    def test(expected,code=0,prior="0",run="0",check="0",fail="",option=None):
        (root/"actions").write_text("")
        result=subprocess.run(["/bin/sh","start.sh"]+([option] if option else []),cwd=temp,
            env=dict(PATH=temp+":/usr/bin:/bin",PRIOR=prior,RUN=run,CHECK=check,FAIL=fail))
        assert result.returncode==code and (root/"actions").read_text().split()==expected.split()
        if "--run" in expected:
            assert (root/"policy").read_text().strip()==("system" if option=="--system-sleep" else "awake")
        assert not (root/"lock").exists()
    test("--probe",option="--probe")
    test("--probe --run",prior="unknown",option="--system-sleep")
    test("--probe 1 --run 0")
    test("--probe --run",prior="1")
    test("--probe",1,prior="unknown")
    test("--probe",1,check="1")
    test("--probe 1",1,fail="1")
    test("--probe 1 --run 0",17,run="17")
    test("--probe 1 --run 0",1,fail="0")
print("KUAL menu, read-only probe, power ownership and failure cleanup OK")
