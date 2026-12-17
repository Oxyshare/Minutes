"""Build the native sprite atlas from the project's rasterized assets."""
from pathlib import Path
import re
import sys

out = Path("build")
art = Path("tools/base")
if not art.exists():
    art = Path("../k3clock/k3clock.koplugin")
labels = [
    ("title3", "纸上时钟 K3    v3.0.2", 36),
    ("keys1", "中键 / 空格    切换表盘", 26),
    ("keys2", "R / L    旋转         F    全刷", 26),
    ("keys3", "T    离线校时         B    读数", 26),
    ("keys4", "H    帮助          Back / Q    退出", 26),
    ("keys5", "校时页按 A 对时并估算每日补偿", 24),
    ("keys6", "两次对时至少间隔一天，建议一周", 24),
    ("close", "按任意键返回表盘", 22),
    ("snapshot", "按键时刻", 32),
    ("battery", "剩余电量", 30),
    ("pct", "%", 32),
    *((f"level{ch}", ch, 24) for ch in "0123456789%"),
    ("auto", "A  对时并估算补偿    ·    两分钟无操作取消", 21),
    ("short", "请先用中键对时，至少一天后再估算", 24),
    ("bad", "时间不匹配或误差过大，请重新对时", 24),
    ("failed", "设置保存失败，请检查存储空间", 24),
    ("jump", "检测到系统跳时，请按 T 重新对时", 24),
    ("saved", "已对时并更新每日补偿", 26),
    ("invalid", "设置损坏，已使用默认值", 24),
]
# Only regenerating the additional labels needs a local font and Pillow.
if len(sys.argv) == 2:
    from PIL import Image, ImageFont, ImageDraw, ImageOps
    pixels, positions = bytearray(), []
    for key, text, size in labels:
        font = ImageFont.truetype(sys.argv[1], size*4, index=2)
        x, y, r, b = font.getbbox(text)
        im = Image.new("L", (r-x+8, b-y+8))
        ImageDraw.Draw(im).text((4-x,4-y), text, font=font, fill=255)
        im = ImageOps.invert(im.crop(im.getbbox()))
        im = im.resize((round(im.width/4),round(im.height/4)), Image.Resampling.LANCZOS)
        assert im.width < 560
        positions.append(f"{key} {im.width} {im.height}")
        pixels.extend(im.point([round(i/17)*17 for i in range(256)]).tobytes())
    Path("tools/labels.gray").write_bytes(pixels)
    Path("tools/labels.txt").write_text("\n".join(positions)+"\n")

data = (art/"art.gray").read_bytes()
coords = (art/"k3art.lua").read_text()
width, height = map(int, re.search(r'width = (\d+), height = (\d+)', coords).groups())
assert len(data) == width*height
tiles = {}
for name,x,y,w,h in re.findall(r'\["(.+?)"\] = \{ (\d+), (\d+), (\d+), (\d+) \}', coords):
    x,y,w,h = map(int, (x,y,w,h))
    tiles[name] = b''.join(data[i*width+x:i*width+x+w] for i in range(y,y+h)),w,h
extra = Path("tools/labels.gray").read_bytes()
for line in Path("tools/labels.txt").read_text().splitlines():
    name,w,h = line.split()
    w,h = int(w),int(h)
    tiles[name] = extra[:w*h],w,h
    extra = extra[w*h:]
assert not extra
out.mkdir(exist_ok=True)
with (out/"art.h").open("w") as header, (out/"art.bin").open("wb") as output:
    for name,(pixels,w,h) in sorted(tiles.items()):
        assert len(pixels)==w*h
        print(f'{{"{name}", {output.tell()}, {w}, {h}}},',file=header)
        output.write(pixels)
