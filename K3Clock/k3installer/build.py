from pathlib import Path
from zipfile import ZipFile
import base64, gzip, hashlib, json
here = Path(__file__).resolve().parent
archive = here.parent / 'K3Clock-2.1.1-install.zip'
known = {}
for old,checksum in [
    ("v1.zip","62c7f61cf681f09a946f1148e90cf4c235f2fb063cbbfaa13621e4781cecf0c6"),
    ("v2.zip","3ff6fe5b06eb17cd5ef84c4e884522f19a837ed02fd276f326b125d291a1283d"),
    ("../K3Clock-2.1.0-install.zip","acdf9ceaa56093460d84a3a57fd4bd97aceb402da07c1a8db320797b5521a215"),
]:
    archive_path = here / old
    assert hashlib.sha256(archive_path.read_bytes()).hexdigest() == checksum
    with ZipFile(archive_path) as previous:
        for entry in previous.namelist():
            known.setdefault(entry,set()).add(hashlib.sha256(previous.read(entry)).hexdigest())
payload = []
with ZipFile(archive) as z:
    for entry in sorted(z.namelist(), key=lambda n:n.endswith('/main.lua')):
        if not entry.startswith('k3clock.koplugin/'):
            continue
        name = entry.split('/',1)[1]
        assert '/' not in name and name and name != '..'
        data = z.read(entry)
        payload.append(dict(name=name, previous=sorted(known.get(entry,())), size=len(data), sha=hashlib.sha256(data).hexdigest(), data=base64.b64encode(gzip.compress(data,mtime=0)).decode()))
assert len(payload)==11 and payload[-1]['name']=='main.lua'
out = here.parent / 'K3Clock-2.1.1-Setup.html'
out.write_text((here/'template.html').read_text().replace('/*PAYLOAD*/', json.dumps(payload,separators=(',',':'))))
print(out, out.stat().st_size)
