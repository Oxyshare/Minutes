"""Build a plugin archive and a complete development archive, then read both back."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZipInfo
root = Path(__file__).resolve().parents[1]
for kind in ("install", "source"):
    out = root.parent / f"K3Clock-2.1.1-{kind}.zip"
    paths = sorted(p for p in root.rglob("*") if p.is_file() and not p.name.startswith(".") and "__pycache__" not in p.parts)
    if kind == "install":
        paths = [p for p in paths if p.parent.name=="k3clock.koplugin" or p.name=="README.md"]
    if kind=="source":
        paths.append(root.parent / "K3Clock-2.1.0-install.zip")
        paths += sorted((root.parent/"k3installer").glob("*.*"))
    base = root if kind=="install" else root.parent
    with ZipFile(out, "w", ZIP_DEFLATED, compresslevel=9) as z:
        for path in paths:
            # Stable ZIP metadata keeps checksums independent of checkout time.
            info = ZipInfo(path.relative_to(base).as_posix())
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            z.writestr(info, path.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(out) as z:
        assert z.testzip() is None
        assert (root / "k3clock.koplugin/main.lua").relative_to(base).as_posix() in z.namelist()
        for path in paths:
            assert z.read(path.relative_to(base).as_posix()) == path.read_bytes()
    print(out, len(paths), out.stat().st_size)
