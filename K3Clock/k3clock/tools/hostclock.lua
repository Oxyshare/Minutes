-- Smoke-test KOReader's real time source with the Linux desktop ABI before
-- using a simulated event clock for reproducible rollover tests.
local ffi = require("ffi")
if ffi.os == "Linux" and ffi.abi("64bit") then
    ffi.cdef[[
        struct timespec { long tv_sec; long tv_nsec; };
        int clock_gettime(int clock, struct timespec *out);
        int clock_getres(int clock, struct timespec *out);
        enum { CLOCK_REALTIME=0, CLOCK_MONOTONIC=1,
               CLOCK_REALTIME_COARSE=5, CLOCK_MONOTONIC_COARSE=6, CLOCK_BOOTTIME=7 };
    ]]
    package.loaded.logger={dbg=function() end}
    G_reader_settings={readSetting=function() end}
    local time=require("ui/time")
    local clock=require("k3time").new()
    local start=os.time()
    local raw=clock:sample()
    assert(raw>=start and raw<os.time()+1 and clock.lastMono>0)
    local d,wait=clock:frame(raw)
    assert(d.min==tonumber(os.date("%M",math.floor(raw))))
    assert(wait>0 and wait<=60)
    local error=(raw+wait)-(math.floor(raw/60)+1)*60
    assert(error>=-.000001 and error<.001001)
    local previous=time.realtime
    time.realtime=nil
    local fallback=clock:sample()
    assert(fallback%1==0 and math.abs(fallback-os.time())<2)
    time.realtime=previous
    package.loaded["k3time"]=nil
    print("KOReader wall/monotonic clocks and whole-second fallback OK")
end
