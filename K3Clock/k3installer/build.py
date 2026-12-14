from pathlib import Path
from zipfile import ZipFile
import base64, gzip, hashlib, json
here = Path(__file__).resolve().parent
archive = here.parent / 'K3Clock-install.zip'
assert hashlib.sha256(archive.read_bytes()).hexdigest() == '62c7f61cf681f09a946f1148e90cf4c235f2fb063cbbfaa13621e4781cecf0c6'
payload = []
with ZipFile(archive) as z:
    for entry in sorted(z.namelist(), key=lambda n:n.endswith('/main.lua')):
        if not entry.startswith('k3clock.koplugin/'):
            continue
        name = entry.split('/',1)[1]
        assert '/' not in name and name and name != '..'
        data = z.read(entry)
        payload.append(dict(name=name, size=len(data), sha=hashlib.sha256(data).hexdigest(), data=base64.b64encode(gzip.compress(data,mtime=0)).decode()))
assert len(payload)==8 and payload[-1]['name']=='main.lua'
out = here.parent / 'K3Clock-Setup.html'
out.write_text((here/'template.html').read_text().replace('/*PAYLOAD*/', json.dumps(payload,separators=(',',':'))))
print(out, out.stat().st_size)
