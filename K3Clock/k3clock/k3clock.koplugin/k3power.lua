-- Coordinate the two timers: KOReader AutoSuspend and the Kindle power daemon.
local share = require("pluginshare")
local Power = {}
local property = "com.lab126.powerd preventScreenSaver"

local function read()
    local pipe = io.popen("lipc-get-prop -i "..property.." 2>/dev/null", "r")
    if not pipe then return end
    local result = tonumber(pipe:read("*l") or "")
    pipe:close()
    if result == 0 or result == 1 then return result end
end

local function set(value)
    local status = os.execute("lipc-set-prop "..property.." "..value)
    return status == 0 or status == true
end

function Power.acquire()
    local state = { pause = share.pause_auto_suspend, keep = share.keepalive }
    share.pause_auto_suspend = true
    if state.keep then return state end
    local ok, prior = pcall(read)
    if not ok then prior = nil end
    if prior ~= 1 then
        -- Some older firmware only exposes the setter. Use the same on/off pair
        -- as KOReader KeepAlive there, and tell the user about the assumption.
        if not set(1) then
            return state, "Kindle 未接受常亮请求，可能自动锁屏。请检查 KOReader 的 Keep alive 功能。"
        end
        state.owned = true
    end
    share.keepalive = true
    if prior == nil then
        return state, "已请求常亮，但无法读取原屏保设置。退出时将恢复自动锁屏。"
    end
    return state
end

function Power.release(state)
    if not state then return true end
    share.pause_auto_suspend = state.pause
    if state.owned and not set(0) then
        -- Match the still-active powerd lock. KeepAlive can now release it.
        return false
    end
    share.keepalive = state.keep
    return true
end
return Power
