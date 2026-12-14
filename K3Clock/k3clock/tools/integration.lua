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
loaded["ui/widget/infomessage"] = Widget:extend{ paintTo=noop }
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
    UI:_repaint()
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
