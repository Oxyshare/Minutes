"""Create reproducible Kindle and standalone source archives. Run from native/."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from hashlib import sha256

base = Path("tools/base")
in_tree = not base.exists()
if in_tree:
    base = Path("../k3clock/k3clock.koplugin")

def package(kind, paths):
    archive = Path(f"../K3Clock-3.0.2-{kind}.zip")
    with ZipFile(archive, "w") as output:
        for name, path in sorted(paths.items()):
            entry = ZipInfo(name)
            entry.create_system = 3
            entry.external_attr = (0o100755 if path.name in ("start.sh","k3clock") else 0o100644) << 16
            output.writestr(entry, path.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(archive) as check:
        assert check.testzip() is None
        assert set(check.namelist()) == set(paths)
        for name, path in paths.items():
            assert check.read(name) == path.read_bytes()
    print(sha256(archive.read_bytes()).hexdigest(), archive.name)

binary = Path("build/k3clock")
elf = binary.read_bytes()
assert elf[:6] == b"\x7fELF\x01\x01" and elf[18:20] == b"\x28\x00"
if Path("build/art.bin").read_bytes() not in elf:
    raise ValueError("The ARM binary does not contain the current sprite atlas")
extension = "extensions/k3clock/"
licenses = list(Path("licenses").glob("*.txt")) + [base/"Barlow-OFL.txt",base/"Noto-LICENSE.txt"]
install = {extension+name:Path("kual")/name for name in ("config.xml","menu.json","start.sh")}
install[extension+"k3clock"] = binary
install.update({extension+"licenses/"+p.name:p for p in licenses})
install["README.md"] = Path("README.md")
package("install", install)

source = {}
for folder in ("src","tests","tools","preview","kual","licenses"):
    for path in Path(folder).iterdir():
        if path.is_file() and not path.name.startswith("."):
            source["native/"+path.as_posix()] = path
for name in ("Makefile","README.md","TESTS.md","FEASIBILITY.md",".gitignore"):
    source["native/"+name] = Path(name)
for name in ("k3art.lua","art.gray","Noto-LICENSE.txt","Barlow-OFL.txt","digital.png"):
    path = Path("../k3clock/preview/digital.png") if in_tree and name=="digital.png" else base/name
    source["native/tools/base/"+name] = path
package("source", source)
