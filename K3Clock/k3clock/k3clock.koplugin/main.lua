local Device = require("device")
local Geom = require("ui/geometry")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InfoMessage = require("ui/widget/infomessage")
local logger = require("logger")
local Face = require("k3face")
local Power = require("k3power")
local Radio = require("k3radio")
local ClockTime = require("k3time")
local Panel = require("k3panel")
local Screen = Device.screen

local Plugin = WidgetContainer:extend{ name = "k3clock", is_doc_only = false }
local Clock = WidgetContainer:extend{ name = "k3clock_view", modal = true, covers_fullscreen = true }
local function message(text,timeout)
    UIManager:show(InfoMessage:new{ text = text, timeout = timeout })
end

local function sameHour(a, b)
    return a and a.year == b.year and a.month == b.month and a.day == b.day
        and a.hour == b.hour and a.isdst == b.isdst
end

local function battery()
    local ok,level = pcall(function() return Device:getPowerDevice():getCapacity() end)
    if ok and type(level) == "number" and level >= 0 and level <= 100 then
        return tostring(level).."%"
    end
    return "未知"
end

function Clock:init()
    self.radios = {}
    self.startLevel = battery()
    self.started = os.time()
    self.analog = G_reader_settings:readSetting("k3clock_analog") == true
    local r = G_reader_settings:readSetting("k3clock_turn")
    self.turn = (r == 1 or r == 2 or r == 3) and r or 0
    self.tick = function() self:updateTime(false) end
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.face = Face.new(self.asset_path, self.dimen.w, self.dimen.h)
    self.source = ClockTime.new()
    local raw,reset = self.source:sample()
    self.resetNotice = reset
    self.time = self.source:frame(raw)
    self.cancelEdit = function() self:finishEdit() end
    self.face:draw(self.time, self.analog, self.turn)
end

function Clock:paintTo(bb, x, y)
    if self.closed then return end
    local patch = self.patch
    self.patch = nil
    -- Only the next ordinary minute paint can reuse the previous screen.
    -- Exposing a covered clock, switching buffers or a second paint needs all pixels.
    local top = UIManager.getTopmostVisibleWidget and UIManager:getTopmostVisibleWidget() == self
    if patch and self.visible and top and self.target == bb and x == 0 and y == 0 then
        bb:blitFrom(self.face.canvas, patch.x, patch.y, patch.x, patch.y, patch.w, patch.h)
    else
        bb:blitFrom(self.face.canvas, x, y, 0, 0, self.dimen.w, self.dimen.h)
    end
    self.visible = top
    self.target = bb
end

function Clock:updateTime(force)
    if self.closed or self.paused or self.editor then return end
    UIManager:unschedule(self.tick)
    local raw,reset = self.source:sample()
    local now,delay = self.source:frame(raw)
    UIManager:scheduleIn(delay,self.tick)
    if reset or self.resetNotice then
        self.resetNotice = nil
        message("检测到系统时间变化，已清除旧偏移，保留每日补偿。",5)
    end
    local full = force or reset or not sameHour(self.time,now)
    if not full and self.time.min == now.min then return end
    local previous
    if not full and not self.patch then previous = self.time end
    local ok, rect = pcall(self.face.draw, self.face, now, self.analog, self.turn, previous)
    if not ok then
        logger.err("k3clock draw",rect)
        UIManager:close(self,"full")
        message("绘制失败，已退出时钟。请检查插件文件。")
        return
    end
    self.time = now
    self.patch = rect
    if full then
        UIManager:setDirty(self,"full")
    elseif rect then
        UIManager:setDirty(self,"ui",Geom:new(rect))
    else
        UIManager:setDirty(self,"ui",self.dimen)
    end
end

function Clock:onShow()
    local warning
    self.power, warning = Power.acquire()
    self:updateTime(false)
    if warning then message(warning) end
end

function Clock:wireless()
    if next(self.radios) then
        message(Radio.restore(self.radios) or "已恢复本次关闭的无线开关。")
        return
    end
    local ConfirmBox = require("ui/widget/confirmbox")
    UIManager:show(ConfirmBox:new{
        text = "暂时关闭 Wi-Fi 和 3G？网络连接将中断。再次按 W 或正常退出时尝试恢复。若异常退出，请手动核对无线设置。",
        ok_text = "关闭无线", cancel_text = "取消",
        ok_callback = function()
            if not self.closed then message(Radio.off(self.radios)) end
        end,
    })
end

function Clock:paintEditor(first)
    UIManager:unschedule(self.cancelEdit)
    UIManager:scheduleIn(120,self.cancelEdit)
    self.patch = nil
    local ok,err = pcall(Panel.draw,self.face,self.turn,self.editor)
    if not ok then
        logger.err("k3clock calibration",err)
        self:finishEdit()
        message("校时页面加载失败，请检查安装包内的图集。")
        return
    end
    UIManager:setDirty(self,first and "full" or "ui")
end

function Clock:finishEdit()
    UIManager:unschedule(self.cancelEdit)
    self.editor = nil
    self:updateTime(true)
end

function Clock:editKey(key)
    local e = self.editor
    if key.Back or key.Q or key.Home then
        self:finishEdit()
    elseif e.reset then
        if key.X then
            self.source:save(self.source:sample(),0,0)
            self:finishEdit()
        else
            e.reset = false
            self:paintEditor(false)
        end
    elseif key.X then
        e.reset = true
        self:paintEditor(false)
    elseif key.Press or key.S then
        local raw,changed = self.source:sample()
        if changed then
            self:finishEdit()
            message("系统时间已变化，请按 T 重新校时。",5)
        elseif key.S then
            self.source:setRate(raw,e.rate)
            self:finishEdit()
        elseif self.source:sync(raw,e) then
            self:finishEdit()
        else
            message("无法匹配此本地时刻，请核对系统日期和时区。")
        end
    elseif Panel.adjust(e,key) then
        self:paintEditor(false)
    end
    return true
end

function Clock:onKeyPress(key)
    if self.editor then return self:editKey(key) end
    if key.T then
        UIManager:unschedule(self.tick)
        local raw,reset = self.source:sample()
        if reset then self.resetNotice = true end
        self.editor = self.source:edit(raw)
        self:paintEditor(true)
    elseif key.Back or key.Home or key.Q then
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
    elseif key.W then
        self:wireless()
    elseif key.B then
        local elapsed = math.floor(math.max(0,os.difftime(os.time(),self.started))/60)
        local raw,reset = self.source:sample()
        if reset then self:updateTime(true) end
        local adjusted = raw+self.source:offset(raw)
        local timing = string.format("按键时刻  %s  ·  每日 %+.1f 秒",os.date("%H:%M:%S",math.floor(adjusted)),self.source:rate()/10)
        message(timing.."\n本次运行 "..math.floor(elapsed/60).." 小时 "..(elapsed%60).." 分钟\n启动电量 "..self.startLevel.."　当前电量 "..battery().."\n电量来自系统，充电会影响对比。")
    elseif key.H or key.Menu then
        message("纸上时钟 K3 · 精准走时版\n\n中键 / 空格　切换表盘\nR / L　顺时针 / 逆时针旋转\nT　校时与每日补偿\nF　全屏刷新\nW　临时关闭或恢复无线\nB　查看本次运行时间与电量\nBack / Q　退出时钟\n\n退出时钟后再休眠或连接电脑。")
    end
    return true
end

function Clock:onKeyRepeat() return true end
function Clock:onKeyRelease() return true end

function Clock:onSuspend()
    self.paused = true
    self.editor = nil
    UIManager:unschedule(self.cancelEdit)
    UIManager:unschedule(self.tick)
end

function Clock:onResume()
    self.paused = false
    self.source:resume()
    self:updateTime(true)
end

function Clock:onCloseWidget()
    if self.closed then return end
    self.closed = true
    UIManager:unschedule(self.cancelEdit)
    UIManager:unschedule(self.tick)
    local warning = Radio.restore(self.radios)
    local restored = Power.release(self.power)
    self.face:free()
    self.owner.clock = nil
    if not restored then
        logger.err("k3clock: could not restore automatic screensaver")
        warning = "恢复自动锁屏失败。请打开 KOReader 的 Keep alive，再选关闭，或重启 Kindle。"..(warning or "")
    end
    if warning then UIManager:nextTick(function() message(warning) end) end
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
        message("纸上时钟 K3 · 精准走时版 适用于 600 × 800 的 Kindle Keyboard。")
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
        text = "纸上时钟 K3 · 精准走时版",
        sorting_hint = "more_tools",
        callback = function() self:openClock() end,
    }
end

function Plugin:onCloseWidget()
    if self.clock then self.clock:onClose() end
end

return Plugin
