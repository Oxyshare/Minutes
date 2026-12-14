-- Local display correction only. The Kindle system clock is never set.
local time = require("ui/time")
local ClockTime = {}
ClockTime.__index = ClockTime
local key = "k3clock_calibration"
local floor,abs = math.floor,math.abs
local DAY = 86400
local function reading(source)
    if not source or not time.to_s then return end
    local ok,value = pcall(function() return time.to_s(source()) end)
    if ok and type(value)=="number" and value>=0 and value<math.huge then return value end
end

local function valid(c)
    return type(c)=="table" and type(c.rate)=="number" and c.rate%1==0 and abs(c.rate)<=600
        and type(c.base)=="number" and c.base>0 and c.base<1e11
        and type(c.offset)=="number" and abs(c.offset)<=DAY
end

function ClockTime.new()
    local c = G_reader_settings:readSetting(key)
    return setmetatable({ cal = valid(c) and c or nil },ClockTime)
end

function ClockTime:rate()
    return self.cal and self.cal.rate or 0 -- integer tenths of a second per day
end

function ClockTime:save(raw,offset,rate)
    local c = { base=raw, offset=offset, rate=rate }
    assert(valid(c),"invalid clock calibration")
    G_reader_settings:saveSetting(key,c)
    self.cal = c
end

function ClockTime:offset(raw)
    local c = self.cal
    return c and c.offset+(raw-c.base)*c.rate/(10*DAY) or 0
end

-- Preserve the displayed instant when only the oscillator correction changes.
function ClockTime:setRate(raw,rate)
    self:save(raw,self:offset(raw),rate)
end

function ClockTime:resume()
    -- On pre-2.6.39 kernels monotonic time does not include sleep.
    self.lastRaw,self.lastMono = nil,nil
end

function ClockTime:sample()
    local raw = reading(time.realtime)
    if not raw or raw==0 then raw = os.time() end
    local mono = reading(time.monotonic)
    local jump = self.lastRaw and mono and self.lastMono
        and abs((raw-self.lastRaw)-(mono-self.lastMono))>2
    local changed = self.cal and (raw<self.cal.base-2 or jump or abs(self:offset(raw))>DAY)
        and (self:rate()~=0 or self.cal.offset~=0)
    if changed then
        -- A system clock step supersedes the old phase, not the measured daily rate.
        self:save(raw,0,self:rate())
    end
    self.lastRaw,self.lastMono = raw,mono
    return raw,changed
end

function ClockTime:frame(raw)
    local corrected = raw + self:offset(raw)
    local now = os.date("*t",floor(corrected))
    local remaining = 60-now.sec-(corrected-floor(corrected))
    -- Wall time and displayed time run at slightly different rates. Round up
    -- to a millisecond; early scheduler callbacks re-sample without painting.
    local delay = remaining/(1+self:rate()/(10*DAY))
    return now,math.max(1,math.ceil(delay*1000))/1000
end

function ClockTime:edit(raw)
    local now = self:frame(raw)
    local nextTime = os.date("*t",floor(raw+self:offset(raw))+60-now.sec)
    return {hour=nextTime.hour, min=nextTime.min, sec=0, rate=self:rate(), field=1}
end

-- Pick the closest matching local date, including across midnight. Refuse an
-- invalid local time (e.g. the missing hour on the day of a DST transition).
function ClockTime:sync(raw,edit)
    local localNow = os.date("*t",floor(raw))
    local best
    for delta=-1,1 do
        local candidate = os.time{year=localNow.year,month=localNow.month,day=localNow.day+delta,
            hour=edit.hour,min=edit.min,sec=edit.sec}
        if candidate and abs(candidate-raw)<=13*3600 then
            local d = os.date("*t",candidate)
            if d.hour==edit.hour and d.min==edit.min and d.sec==edit.sec
                and (not best or abs(candidate-raw)<abs(best-raw)) then
                best = candidate
            end
        end
    end
    if not best then return false end
    self:save(raw,best-raw,edit.rate)
    return true
end

return ClockTime
