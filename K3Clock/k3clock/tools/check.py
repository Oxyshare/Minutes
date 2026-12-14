"""Exercise the shipped KOReader plugin with upstream libraries and mocked hardware."""
from pathlib import Path
import os
import sys
from lupa.luajit21 import LuaRuntime
from PIL import Image, ImageChops
ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
lua = LuaRuntime(encoding=None)
lua.globals().ref = os.fsencode(Path(sys.argv[1]).resolve())
lua.execute(rb"""
package.path = "./k3clock.koplugin/?.lua;"..ref.."/frontend/?.lua;"..ref.."/?.lua;"..package.path
package.loaded["ffi/util"] = { idiv = function(a,b) return math.floor(a/b) end }
package.loaded["dbg"] = { guard = function() end }
package.loaded["ffi/posix_h"] = true
table.pack = table.pack or function(...) return { n=select("#",...), ... } end
require("ffi").cdef[[
void *calloc(size_t, size_t);
void *malloc(size_t);
void free(void *);
]]
local BB = require("ffi/blitbuffer")
local Face = require("k3face")
local f = Face.new("k3clock.koplugin",600,800)
local last,face,turn
function calibration(turn)
    require("k3panel").draw(f,turn,{hour=10,min=9,sec=0,rate=20,field=turn%2==0 and 2 or 4})
    local screen=BB.new(600,800,BB.TYPE_BB4)
    screen:setInverse(1)
    screen:blitFrom(f.canvas,0,0,0,0,600,800)
    local out=BB.new(600,800,BB.TYPE_BB8)
    out:blitFrom(screen,0,0,0,0,600,800)
    local data=BB.tostring(out)
    out:free()
    screen:free()
    return data
end
function render(analog, rotation, year, month, day, hour, minute)
    local stamp = os.time{year=year,month=month,day=day,hour=hour,min=minute,sec=0}
    local old
    if face == analog and turn == rotation and last == stamp-60 and minute ~= 0 then
        old = os.date("*t",last)
    end
    local rect = f:draw(os.date("*t",stamp),analog,rotation,old) or {x=0,y=0,w=600,h=800}
    last,face,turn = stamp,analog,rotation
    local screen = BB.new(600,800,BB.TYPE_BB4)
    screen:setInverse(1)
    screen:blitFrom(f.canvas,0,0,0,0,600,800)
    local out = BB.new(600,800,BB.TYPE_BB8)
    out:blitFrom(screen,0,0,0,0,600,800)
    local pixels = BB.tostring(out)
    out:free()
    screen:free()
    return pixels,rect.x,rect.y,rect.w,rect.h
end
""")
def render(analog,rotation,stamp=(2026,12,14,10,8)):
    data,x,y,w,h = lua.globals().render(analog,rotation,*stamp)
    return Image.frombytes("L",(600,800),data), (x,y,x+w,y+h)

for turn in range(4):
    data = lua.globals().calibration(turn)
    preview = Image.frombytes("L",(600,800), data).rotate(90*turn,expand=True)
    path = ROOT / "preview" / ("calibration-wide.png" if turn%2 else "calibration.png")
    if turn < 2:
        preview.save(path)
    else:
        assert ImageChops.difference(preview,Image.open(path)).getbbox() is None
for analog, name in enumerate(["digital","analog"]):
    for turn in range(4):
        image, box = render(bool(analog),turn)
        upright = image.rotate(90*turn,expand=True)
        if turn < 2:
            upright.save(ROOT / "preview" / (name+("-wide" if turn else "")+".png"))
        else:
            assert not ImageChops.difference(upright,Image.open(ROOT/"preview"/(name+("-wide" if turn%2 else "")+".png"))).getbbox()
print("Rotation and BB4 rendering OK")
if "--bench" in sys.argv:
    lua.execute((ROOT / "tools/benchmark.lua").read_bytes())
lua.execute((ROOT / "tools/hostclock.lua").read_bytes())
lua.execute((ROOT / "tools/integration.lua").read_bytes())
lua.execute((ROOT / "tools/equivalence.lua").read_bytes())
# A partial refresh is valid only if every changed pixel is inside its bounds.
def contains(a,b):
    return a[0]<=b[0] and a[1]<=b[1] and a[2]>=b[2] and a[3]>=b[3]

for analog in (False,True):
    for turn in range(4):
        prev = None
        for minute in range(60):
            im, rect = render(analog,turn,(2024,2,29,14,minute))
            if prev is not None:
                changed = ImageChops.difference(im,prev).getbbox()
                assert changed and contains(rect,changed), (analog, turn, minute, rect,changed)
            prev = im
print("All 472 minute changes inside dirty rectangles")
# Confirm month layout independently, including leap and six-row months.
import calendar
for year,month in [(2021,2),(2023,2),(2024,2),(2026,3),(2026,12),(2027,1)]:
    start,days = calendar.monthrange(year,month)
    for day in (1,days):
        im,_ = render(False,0,(year,month,day,23,59))
        rows = (start+days+6)//7
        for i in range(42):
            x = 72+i%7*76
            y = round(436+(i//7+.5)*336/rows)
            if y >= 800: break
            tile = im.crop((x-28,y-28,x+28,y+28))
            black = tile.histogram()[0]
            if i==start+day-1: assert black>1500
            elif start<=i<start+days: assert 0<black<1000
            else: assert black==0
print("Calendar: 4/5/6 weeks, leap day, highlights and blank cells OK")
# Capture two clock views in one BB8 surface for side-by-side comparison.
pixels = lua.execute(b"""
local BB = require("ffi/blitbuffer")
local pair = BB.new(1248,832,BB.TYPE_BB8)
pair:fill(BB.Color8(204))
for i=0,1 do
    local data = render(i==1,0,2026,12,14,10,8)
    local clock = BB.fromstring(600,800,BB.TYPE_BB8,data)
    pair:blitFrom(clock,16+i*616,16,0,0,600,800)
    clock:free()
end
local data = BB.tostring(pair)
pair:free()
return data
""")
Image.frombytes("L",(1248,832),pixels).save(ROOT/"preview/pair.png")
