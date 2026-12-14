-- Host CPU only, no sleeping, display driver or radio. Measure rendering + BB4 transfer.
local BB = require("ffi/blitbuffer")
local screen = BB.new(600,800,BB.TYPE_BB4)
screen:setInverse(1)
local v1 = dofile("tools/face_v1.lua").new("k3clock.koplugin",600,800)
local v2 = require("k3face").new("k3clock.koplugin",600,800)
local function measure(face,analog)
    local last
    local start=os.clock()
    for i=0,119 do
        local now={year=2026,month=12,day=14,wday=2,hour=10+math.floor(i/60),min=i%60}
        if now.min==0 then last=nil end
        local box=face:draw(now,analog,0,last)
        if face==v2 and box then
            screen:blitFrom(face.canvas,box.x,box.y,box.x,box.y,box.w,box.h)
        else
            screen:blitFrom(face.canvas,0,0,0,0,600,800)
        end
        last=now
    end
    return (os.clock()-start)*1000
end
for _,analog in ipairs({false,true}) do
    local first,second={},{}
    for run=0,3 do
        if run%2==0 then
            first[run]=measure(v1,analog)
            second[run]=measure(v2,analog)
        else
            second[run]=measure(v2,analog)
            first[run]=measure(v1,analog)
        end
    end
    table.sort(first)
    table.sort(second)
    print(string.format("Host CPU per 120 frames (%s) median ms: %.1f -> %.1f",analog and "analog" or "digital",first[2],second[2]))
end
v1:free()
v2:free()
screen:free()
