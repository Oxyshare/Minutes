local Device = require("device")
local Geom = require("ui/geometry")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InfoMessage = require("ui/widget/infomessage")
local logger = require("logger")
local Face = require("k3face")
local Power = require("k3power")
local Screen = Device.screen

local Plugin = WidgetContainer:extend{ name = "k3clock", is_doc_only = false }
local Clock = WidgetContainer:extend{ name = "k3clock_view", modal = true, covers_fullscreen = true }
local function message(text)
    UIManager:show(InfoMessage:new{ text = text })
end

local function sameHour(a, b)
    return a and a.year == b.year and a.month == b.month and a.day == b.day
        and a.hour == b.hour and a.isdst == b.isdst
end

function Clock:init()
    self.analog = G_reader_settings:readSetting("k3clock_analog") == true
    local r = G_reader_settings:readSetting("k3clock_turn")
    self.turn = (r == 1 or r == 2 or r == 3) and r or 0
    self.tick = function() self:updateTime(false) end
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.face = Face.new(self.asset_path, self.dimen.w, self.dimen.h)
    self.time = os.date("*t")
    self.face:draw(self.time, self.analog, self.turn)
end

function Clock:paintTo(bb, x, y)
    if not self.closed then
        bb:blitFrom(self.face.canvas, x, y, 0, 0, self.dimen.w, self.dimen.h)
    end
end

function Clock:updateTime(force)
    if self.closed or self.paused then return end
    UIManager:unschedule(self.tick)
    local now = os.date("*t")
    -- Schedule from the wall clock before drawing. Don't accumulate rendering time.
    UIManager:scheduleIn(math.max(1, 60-now.sec), self.tick)
    local full = force or not sameHour(self.time,now)
    if not full and self.time.min == now.min then return end
    local ok, rect = pcall(self.face.draw, self.face, now, self.analog, self.turn, self.time)
    if not ok then
        logger.err("k3clock draw",rect)
        UIManager:close(self,"full")
        message("绘制失败，已退出时钟。请检查插件文件。")
        return
    end
    self.time = now
    if full then
        UIManager:setDirty(self,"full")
    else
        UIManager:setDirty(self,"ui",Geom:new(rect))
    end
end

function Clock:onShow()
    local warning
    self.power, warning = Power.acquire()
    self:updateTime(false)
    if warning then message(warning) end
end

function Clock:onKeyPress(key)
    if key.Back or key.Home or key.Q then
        UIManager:close(self,"full")
    elseif key.Press or key[" "] then
        self.analog = not self.analog
        G_reader_settings:saveSetting("k3clock_analog",self.analog)
        self:updateTime(true)
    elseif key.R or key.L then
        self.turn = (self.turn + (key.R and 1 or -1)) % 4
        G_reader_settings:saveSetting("k3clock_turn",self.turn)
        self:updateTime(true)
    elseif key.F then
        self:updateTime(true)
    elseif key.H or key.Menu then
        message("纸上时钟 K3\n\n中键 / 空格　切换表盘\nR / L　顺时针 / 逆时针旋转\nF　全屏刷新\nBack / Q　退出时钟\n\n退出时钟后再休眠或连接电脑。")
    end
    return true
end

function Clock:onKeyRepeat() return true end
function Clock:onKeyRelease() return true end

function Clock:onSuspend()
    self.paused = true
    UIManager:unschedule(self.tick)
end

function Clock:onResume()
    self.paused = false
    self:updateTime(true)
end

function Clock:onCloseWidget()
    if self.closed then return end
    self.closed = true
    UIManager:unschedule(self.tick)
    local restored = Power.release(self.power)
    self.face:free()
    self.owner.clock = nil
    if not restored then
        logger.err("k3clock: could not restore automatic screensaver")
        UIManager:nextTick(function()
            message("恢复自动锁屏失败。请打开 KOReader 的 Keep alive，再选关闭，或重启 Kindle。")
        end)
    end
end

function Clock:onClose()
    if not self.closed then UIManager:close(self,"full") end
end

function Plugin:init()
    self.ui.menu:registerToMainMenu(self)
end

function Plugin:openClock()
    if self.clock then return end
    local w,h = Screen:getWidth(),Screen:getHeight()
    if not Device:isKindle() or not ((w == 600 and h == 800) or (w == 800 and h == 600)) then
        message("纸上时钟 K3 适用于 600 × 800 的 Kindle Keyboard。")
        return
    end
    local ok, clock = pcall(Clock.new, Clock, { owner = self, asset_path = self.path or "plugins/k3clock.koplugin" })
    if not ok then
        logger.err("k3clock startup",clock)
        message("时钟加载失败。请检查 k3clock.koplugin 目录及 art.gray 是否完整。")
        return
    end
    self.clock = clock
    UIManager:show(clock,"full")
end

function Plugin:addToMainMenu(items)
    items.k3clock = {
        text = "纸上时钟 K3",
        sorting_hint = "more_tools",
        callback = function() self:openClock() end,
    }
end

function Plugin:onCloseWidget()
    if self.clock then self.clock:onClose() end
end

return Plugin
