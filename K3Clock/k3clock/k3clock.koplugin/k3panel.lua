-- The calibration editor shares the normal clock canvas, rotation and glyphs.
local BB = require("ffi/blitbuffer")
local Panel = {}
local fields = {"hour","min","sec","rate"}
local moduli = {24,60,60}

function Panel.adjust(e,key)
    if key.Left or key.Right then
        e.field = (e.field-1+(key.Right and 1 or -1))%4+1
        return true
    end
    local fastUp = key.LPgFwd or key.RPgFwd
    local fastDown = key.LPgBack or key.RPgBack
    if not (key.Up or key.Down or fastUp or fastDown) then return false end
    local step = (key.Up or fastUp) and 1 or -1
    if fastUp or fastDown then step = step*(e.field==4 and 10 or 5) end
    local name = fields[e.field]
    if name=="rate" then
        e.rate = math.min(600,math.max(-600,e.rate+step))
    else
        e[name] = (e[name]+step)%moduli[e.field]
    end
    return true
end

function Panel.draw(face,turn,e)
    local b = face.canvas
    b:setRotation(turn)
    b:fill(BB.COLOR_WHITE)
    local w = b:getWidth()
    local wide = w==800
    local cx = w/2
    local row = wide and 189 or 233
    local spread = wide and 212 or 180
    local rateY = wide and 325 or 421
    local footer = wide and 417 or 536
    face:tile("title",cx-171,wide and 45 or 61)
    face:tile("local",cx+162,wide and 45 or 61)
    face:line(34,wide and 81 or 112,w-68,3)
    for i,field in ipairs({"hour","minute","second"}) do
        local x = cx+(i-2)*spread
        local value = e[fields[i]]
        face:tile(field,x,row-(wide and 77 or 83))
        face:tile("125"..math.floor(value/10),x-29,row)
        face:tile("125"..(value%10),x+29,row)
        if i==e.field then b:invertRect(x-68,row-56,136,112) end
        if i<3 then
            face:tile("dot28",x+spread/2,row-22)
            face:tile("dot28",x+spread/2,row+22)
        end
    end
    face:line(34,wide and 266 or 336,w-68)
    face:tile("drift",cx-184,rateY)
    face:tile("unit",cx+205,rateY)
    local rate=math.abs(e.rate)
    local digits = string.format("%d",math.floor(rate/10))
    local count = #digits
    local center = cx+15
    local start = center-(count*30+74)/2
    face:tile(e.rate<0 and "64-" or "64+",start+13,rateY)
    for i=1,count do face:tile("64"..digits:sub(i,i),start+13+30*i,rateY) end
    face:tile("64.",start+35+30*count,rateY+19)
    face:tile("64"..rate%10,start+57+30*count,rateY)
    if e.field==4 then b:invertRect(center-94,rateY-35,188,70) end
    face:tile("sign",cx,rateY+(wide and 58 or 72))
    face:line(34,footer,w-68,2)
    face:tile("adjust",cx,footer+(wide and 27 or 44))
    face:tile(e.reset and "reset" or "set",cx,footer+(wide and 68 or 98))
    local y = footer+(wide and 114 or 166)
    face:tile("save",cx-179,y)
    face:tile("clear",cx,y)
    face:tile("cancel",cx+179,y)
    face:tile("hint",cx,footer+(wide and 158 or 226))
    b:setRotation(0)
end

return Panel
