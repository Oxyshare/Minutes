-- Compare the new retained canvas against the original, independent full renderer.
local ffi = require("ffi")
ffi.cdef[[int memcmp(const void *, const void *, size_t);]]
local BB = require("ffi/blitbuffer")
local v1 = dofile("tools/face_v1.lua").new("k3clock.koplugin",600,800)
local v2 = require("k3face").new("k3clock.koplugin",600,800)
for _,analog in ipairs({false,true}) do
    for rotation=0,3 do
        local last
        local n,oldArea,newArea,frames=0,0,0,0
        local screen = BB.new(600,800,BB.TYPE_BB8)
        for index=0,(analog and 719 or 59) do
            local d={year=2026,month=3,day=31,wday=3,hour=math.floor(index/60),min=index%60}
            if d.min==0 then last=nil end
            local before=v1:draw(d,analog,rotation,last)
            local after=v2:draw(d,analog,rotation,last)
            if last then
                assert(after.w>0 and after.h>0 and after.x>=0 and after.y>=0 and after.x+after.w<=600 and after.y+after.h<=800)
                screen:blitFrom(v2.canvas,after.x,after.y,after.x,after.y,after.w,after.h)
                n=n+1
                oldArea=oldArea+before.w*before.h
                newArea=newArea+after.w*after.h
            else
                screen:blitFrom(v2.canvas,0,0,0,0,600,800)
            end
            frames=frames+1
            assert(ffi.C.memcmp(v1.canvas.data,v2.canvas.data,480000)==0, "canvas mismatch "..rotation.."@"..index)
            assert(ffi.C.memcmp(v1.canvas.data,screen.data,480000)==0, "patch mismatch "..rotation.."@"..index)
            last=d
        end
        screen:free()
        print(string.format("%s %3d deg | %d frames equal | %d patches | mean area %.1f -> %.1f | reduction %.2f%% | blit reduction %.2f%%",
                analog and "analog" or "digital",rotation*90,frames,n,oldArea/n,newArea/n,100*(1-newArea/oldArea),100*(1-newArea/(n*480000))))
    end
end
v1:free()
v2:free()
