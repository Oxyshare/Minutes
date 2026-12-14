-- Explicit, session-only opt-in. Never assume an unreadable radio was on.
local Radio = {}
local names = { "wan", "wifid" }
local labels = { wan = "3G", wifid = "Wi-Fi" }

local function read(service)
    local pipe = io.popen("lipc-get-prop -i com.lab126."..service.." enable 2>/dev/null", "r")
    if not pipe then return end
    local n = tonumber(pipe:read("*l") or "")
    pipe:close()
    return n
end

local function get(service)
    local ok,n = pcall(read,service)
    if ok and (n == 0 or n == 1) then return n end
end

local function set(service,n)
    local ok,status = pcall(os.execute,"lipc-set-prop -i com.lab126."..service.." enable "..n)
    return ok and (status == 0 or status == true)
end

function Radio.off(owned)
    local results = {}
    for _,name in ipairs(names) do
        local prev = get(name)
        local status = "未识别，未更改"
        if prev == 0 then
            status = "已关闭"
        elseif prev == 1 then
            if set(name,0) then
                owned[name] = true
                status = get(name) == 0 and "已关闭" or "关闭请求尚未确认"
            else
                status = "关闭失败"
            end
        end
        results[#results+1] = labels[name].."  "..status
    end
    return table.concat(results,"\n")
end

function Radio.restore(owned)
    local failures = {}
    for i=#names,1,-1 do
        local name = names[i]
        if owned[name] then
            local status = get(name)
            if status == 1 or (status == 0 and set(name,1) and get(name) == 1) then
                owned[name] = nil
            else
                failures[#failures+1] = labels[name]
            end
        end
    end
    if #failures > 0 then
        return "请在 Kindle 设置中核对无线状态，未确认恢复 "..table.concat(failures,"、").."。"
    end
end
return Radio
