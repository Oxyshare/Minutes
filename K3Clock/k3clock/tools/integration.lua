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
local function logRefresh(mode)
    return function(_,x,y,w,h)
        log[#log+1] = mode
        assert(x >= 0 and y >= 0 and x+w <= screen:getWidth() and y+h <= screen:getHeight())
        if mode == "full" then assert(w*h == 480000) else assert(w*h < 480000) end
    end
end
screen.refreshFull = logRefresh("full")
screen.refreshUI = logRefresh("ui")
local loaded = package.loaded
loaded["device"] = { input={}, screen=screen, _UIManagerReady=noop, isKindle=function() return true end }
loaded["logger"] = { dbg=noop, info=noop, err=function(...) print("logger",...) end }
loaded["util"] = {}
loaded["gettext"] = function(s) return s end
loaded["ui/time"] = { now=function() return t end, s=function(s) return s end }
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
local function paint(mode)
    local before = #log
    local patch = p.clock and p.clock.patch
    if mode == "ui" then assert(patch and patch.w*patch.h < 480000) end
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
