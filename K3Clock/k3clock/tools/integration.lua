-- Use upstream event classes, scheduling, refresh coalescing and painting. Stub hardware.
local BB = require("ffi/blitbuffer")
local Key = require("device/key")
local Event = require("ui/event")
local noop = function() end
local t = os.time{ year=2026, month=12, day=31, hour=22, min=58, sec=37 }
local date = os.date
os.date = function(fmt,stamp) return date(fmt,stamp or t) end
local settings = {}
G_reader_settings = {
    readSetting = function(_,key) return settings[key] end,
    saveSetting = function(_,key,val) settings[key] = val end,
    isTrue = function(_,key) return settings[key] == true end,
}
local screen = {
    bb = BB.new(600,800,BB.TYPE_BB4),
    beforePaint = noop, afterPaint = noop,
    getWidth = function(self) return self.bb:getWidth() end,
    getHeight = function(self) return self.bb:getHeight() end,
}
screen.bb:setInverse(1)
local log = {}
local editing = false
local function logRefresh(mode)
    return function(_,x,y,w,h)
        log[#log+1] = mode
        assert(x >= 0 and y >= 0 and x+w <= screen:getWidth() and y+h <= screen:getHeight())
        if mode == "full" or editing then assert(w*h == 480000) else assert(w*h < 480000) end
    end
end
screen.refreshFull = logRefresh("full")
screen.refreshUI = logRefresh("ui")
local loaded = package.loaded
loaded["device"] = { input={}, screen=screen, _UIManagerReady=noop, isKindle=function() return true end }
loaded["logger"] = { dbg=noop, info=noop, err=function(...) print("logger",...) end }
loaded["util"] = {}
loaded["gettext"] = function(s) return s end
local skew = 0
loaded["ui/time"] = {
    now=function() return t end, s=function(s) return s end,
    realtime=function() return (t+skew)*1000000 end,
    monotonic=function() return t*1000000 end, to_s=function(us) return us/1000000 end,
}
loaded["ui/hook_container"] = { new=function() return {} end }
loaded["dbg"].v = noop
local share = {}
loaded["pluginshare"] = share
local UI = require("ui/uimanager")
local Widget = require("ui/widget/widget")
loaded["ui/widget/infomessage"] = Widget:extend{modal=true, paintTo=noop }
local current, writes, failure = 0, {}, nil
io.popen = function(cmd)
    assert(cmd:find("lipc%-get%-prop"))
    return {read=function() return tostring(current) end,close=noop}
end
os.execute = function(cmd)
    assert(cmd:find("^lipc%-set%-prop com%.lab126%.powerd preventScreenSaver [01]$"))
    local value = tonumber(cmd:sub(-1))
    writes[#writes+1] = value
    if failure == value then return 256 end
    current = value
    return 0
end
local Plugin = dofile("k3clock.koplugin/main.lua")
local menu = {}
local p = Plugin:new{path="k3clock.koplugin",ui={menu={registerToMainMenu=function(_,plugin) plugin:addToMainMenu(menu) end}}}
local meta = dofile("k3clock.koplugin/_meta.lua")
assert(meta.fullname == "纸上时钟 K3" and menu.k3clock.text == meta.fullname)
local version = assert(meta.description:match("^([^\n]+)"))
assert(version == "v2.1.1")
local function paint(mode)
    local before = #log
    local patch = p.clock and p.clock.patch
    if mode == "ui" and not editing then assert(patch and patch.w*patch.h < 480000) end
    UI:_repaint()
    if p.clock then
        local expected = BB.new(600,800,BB.TYPE_BB4)
        expected:setInverse(1)
        expected:setRotation(screen.bb:getRotation())
        expected:blitFrom(p.clock.face.canvas,0,0,0,0,screen:getWidth(),screen:getHeight())
        assert(BB.tostring(screen.bb)==BB.tostring(expected), "screen mismatch")
        expected:free()
    end
    assert(#log == before+1 and log[#log] == mode, "unexpected refresh")
end
local function press(k, mode)
    UI:sendEvent(Event:new("KeyPress",Key:new(k,{})))
    paint(mode or "full")
end
local function launch()
    menu.k3clock.callback()
    paint("full")
    assert(p.clock and share.keepalive and share.pause_auto_suspend)
end
launch()
assert(current == 1 and #writes == 1)
assert(UI:getNextTaskTime()==23)
local full = 0
for n=1,62 do
    t = t + (n==1 and 23 or 60)
    UI:_checkTasks()
    local hourly = os.date("%M")=="00"
    paint(hourly and "full" or "ui")
    if hourly then full = full+1 end
    assert(#UI._task_queue == 1 and UI:getNextTaskTime()==60)
end
assert(full==2 and p.clock.time.year==2027 and p.clock.time.day==1 and p.clock.time.wday==6)
assert(not next(settings))
press("Press")
assert(p.clock.analog)
for i=1,4 do press("R") assert(p.clock.turn==i%4) end
press("L")
press("F")
assert(p.clock.turn==3)
UI:broadcastEvent(Event:new("Suspend"))
assert(#UI._task_queue==0)
t=t+127
UI:broadcastEvent(Event:new("Resume"))
paint("full")
assert(UI:getNextTaskTime()==53)
t=t+53
UI:_checkTasks()
paint("ui")
press("Back")
assert(not p.clock and #UI._task_queue==0 and current==0 and #writes==2 and not next(share))
screen.bb:setRotation(1)
share.pause_auto_suspend = true
current = 1
launch()
assert(p.clock.analog and p.clock.turn==3)
press(" ")
press("Q")
assert(current==1 and #writes==2 and share.pause_auto_suspend and not share.keepalive)
assert(screen.bb:getRotation()==1)
share.keepalive=true
launch()
UI:broadcastEvent(Event:new("Close"))
paint("full")
assert(not p.clock and share.keepalive and #writes==2 and #UI._task_queue==0)
print("KOReader event loop OK: 60 local + 2 full timed refreshes, New Year, keys, landscape, resume and exit")
-- Power & radio controls use no recurrent timers and require an explicit opt-in.
local radio = { wifid=1, wan=0 }
local changes, blocked = {},nil
local popen,execute = io.popen,os.execute
io.popen = function(cmd)
    local name = cmd:match("^lipc%-get%-prop %-i com%.lab126%.(%w+) enable ")
    if not name then return popen(cmd) end
    return {read=function() return tostring(radio[name]) end,close=noop}
end
os.execute = function(cmd)
    local name,value = cmd:match("^lipc%-set%-prop %-i com%.lab126%.(%w+) enable ([01])$")
    if not name then return execute(cmd) end
    changes[#changes+1] = name..value
    if name==blocked then return 256 end
    radio[name] = tonumber(value)
    return 0
end
local level,reads = 80,0
loaded["device"].getPowerDevice = function()
    return {getCapacity=function() reads=reads+1 return level end}
end
loaded["ui/widget/confirmbox"]=Widget:extend{modal=true, paintTo=noop}
local function dialog(k)
    UI:sendEvent(Event:new("KeyPress",Key:new(k,{})))
    local w=UI:getTopmostVisibleWidget()
    assert(w~=p.clock)
    UI:close(w,"ui",require("ui/geometry"):new{x=8,y=8,w=360,h=120})
    return w
end
share.keepalive,share.pause_auto_suspend=nil,nil
current=0
launch()
assert(reads==1 and #changes==0)
assert(dialog("H").text:match("^([^\n]+)") == meta.fullname.." "..version)
level=78
local info=dialog("B")
assert(info.text:find("80%%") and info.text:find("78%%") and reads==2)
dialog("W")
assert(#changes==0)
dialog("W").ok_callback()
assert(radio.wifid==0 and #changes==1 and changes[1]=="wifid0")
UI:close(UI:getTopmostVisibleWidget(),"ui",require("ui/geometry"):new{x=8,y=8,w=360,h=120})
dialog("W")
assert(#changes==2 and radio.wifid==1 and changes[2]=="wifid1")
radio.wan=1
dialog("W").ok_callback()
UI:close(UI:getTopmostVisibleWidget(),"ui",require("ui/geometry"):new{x=8,y=8,w=360,h=120})
assert(radio.wan==0 and radio.wifid==0)
UI:_repaint()
t=t+60
UI:_checkTasks()
paint("ui")
assert(#UI._task_queue==1 and reads==2 and #changes==4)
press("Back")
assert(radio.wifid==1 and radio.wan==1 and #changes==6 and #UI._task_queue==0)
local Radio = require("k3radio")
local owned={}
radio.wan=nil
blocked="wifid"
Radio.off(owned)
assert(not next(owned) and #changes==7)
blocked=nil
Radio.off(owned)
assert(owned.wifid and not owned.wan)
blocked="wifid"
assert(Radio.restore(owned) and owned.wifid)
blocked=nil
assert(not Radio.restore(owned) and not next(owned) and radio.wifid==1)
io.popen,os.execute=popen,execute
print("Radio and battery mocks OK: confirm/cancel, restore, partial failure, unavailable radio and no periodic sampling")

-- Calibration controls use the same UI event path as a physical key.
settings.k3clock_analog=false
settings.k3clock_turn=0
screen.bb:setRotation(0)
t = os.time{year=2027,month=12,day=31,hour=23,min=59,sec=23}+.786
launch()
local function near(a,b,tol) assert(math.abs(a-b)<tol,tostring(a).." vs "..tostring(b)) end
near(UI:getNextTaskTime(),36.214,.0011)
local function open()
    editing=true
    press("T")
    assert(p.clock.editor and UI:getNextTaskTime()==120 and #UI._task_queue==1)
end
local function finish(k)
    editing=false
    press(k)
    assert(not p.clock.editor and #UI._task_queue==1)
end
open()
assert(p.clock.editor.hour==0 and p.clock.editor.min==0)
press("Up","ui")
finish("Back")
assert(not settings.k3clock_calibration)
open()
press("Left","ui")
press("RPgFwd","ui")
press("LPgFwd","ui")
assert(p.clock.editor.rate==20)
t=t+34
finish("Press")
local c=settings.k3clock_calibration
near(c.offset,2.214,.00001)
assert(c.rate==20 and p.clock.time.year==2028 and p.clock.time.min==0 and p.clock.time.hour==0)
near(UI:getNextTaskTime(),60/(1+2/86400),.0011)
press("Q")
launch()
assert(p.clock.source:rate()==20 and p.clock.time.year==2028)
t=t+7*86400
local oldOffset=p.clock.source:offset(t)
near(oldOffset,16.214,.00001)
open()
press("Left","ui")
press("Down","ui")
finish("S")
near(p.clock.source:offset(t),oldOffset,.00001)
assert(p.clock.source:rate()==19)
open()
press("X","ui")
press("Up","ui")
assert(not p.clock.editor.reset and p.clock.editor.rate==19)
t=t+120
editing=false
UI:_checkTasks()
paint("full")
assert(p.clock.source:rate()==19 and not p.clock.editor)
open()
press("X","ui")
finish("X")
assert(p.clock.source:rate()==0 and p.clock.source:offset(t)==0)
open()
UI:broadcastEvent(Event:new("Suspend"))
assert(not p.clock.editor and #UI._task_queue==0)
editing=false
t=t+222
UI:broadcastEvent(Event:new("Resume"))
paint("full")
assert(#UI._task_queue==1)
press("Q")
local ClockTime = require("k3time")
local clock = ClockTime.new()
local afterMidnight=os.time{year=2028,month=3,day=1,hour=0,min=0,sec=1}
assert(clock:sync(afterMidnight,{hour=23,min=59,sec=59,rate=-20}))
assert(clock:frame(afterMidnight).day==29)
near(clock:offset(afterMidnight+86400*7),-16,.000001)
clock:sample()
skew=30
local raw,reset = clock:sample()
assert(reset and clock:offset(raw)==0 and clock:rate()==-20)
skew=0
raw,reset=clock:sample()
assert(reset and clock:offset(raw)==0)
local panel=require("k3panel")
local e={field=4,rate=599}
panel.adjust(e,{LPgFwd=true})
assert(e.rate==600)
e.rate=-598
panel.adjust(e,{RPgBack=true})
assert(e.rate==-600)
settings.k3clock_calibration={base=1,rate=0/0,offset="bad"}
assert(ClockTime.new().cal==nil)
for _,rate in ipairs({-600,-20,0,20,600}) do
    local anchor=afterMidnight+.123
    clock:save(anchor,-1.5,rate)
    for i=0,1439 do
        local at=anchor+i*60
        local corrected=at+clock:offset(at)
        local _,wait=clock:frame(at)
        local target=(math.floor(corrected/60)+1)*60
        local error=at+wait+clock:offset(at+wait)-target
        assert(error>=-.000001 and error<.001002)
    end
end
print("Calibration OK: keys, resume, cancel, timeout, reset, persistence, leap day, year change, jumps and 7200 minute deadlines")

local power = require("k3power")
share.keepalive,share.pause_auto_suspend=nil,nil
failure,current = 1,0
local state,warning = power.acquire()
assert(warning and not state.owned and power.release(state) and current==0)
current,failure=nil,nil
state,warning=power.acquire()
assert(warning and state.owned and current==1 and power.release(state) and current==0)
failure=0
state,warning=power.acquire()
assert(not warning and state.owned and not power.release(state) and share.keepalive)
assert(not pcall(require("k3face").new,"/missing",600,800))
screen.bb:free()
print("Power mocks OK: inherited locks, failed enable/restore, unreadable prior state. Missing artwork rejected.")
