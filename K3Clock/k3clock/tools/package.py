"""Build a plugin archive and a complete development archive, then read both back."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
root = Path(__file__).resolve().parents[1]
for kind in ("install", "source"):
    out = root.parent / f"K3Clock-{kind}.zip"
    paths = sorted(p for p in root.rglob("*") if p.is_file() and not p.name.startswith(".") and "__pycache__" not in p.parts)
    if kind == "install":
        paths = [p for p in paths if p.parent.name=="k3clock.koplugin" or p.name=="README.md"]
    with ZipFile(out, "w", ZIP_DEFLATED, compresslevel=9) as z:
        for path in paths:
            z.write(path, path.relative_to(root))
    with ZipFile(out) as z:
        assert z.testzip() is None
        assert "k3clock.koplugin/main.lua" in z.namelist()
        for path in paths:
            assert z.read(path.relative_to(root).as_posix()) == path.read_bytes()
    print(out, len(paths), out.stat().st_size)
