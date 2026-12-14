-- All layout coordinates are for the clock itself, independent of reader rotation.
local BB = require("ffi/blitbuffer")
local art = require("k3art")
local Face = {}
Face.__index = Face
local floor, abs, min, max = math.floor, math.abs, math.min, math.max
local names = { "日", "一", "二", "三", "四", "五", "六" }
local function round(x) return floor(x + .5) end
local function two(x) return string.format("%02d", x) end

function Face.new(path, w, h)
    local f = assert(io.open(path.."/art.gray", "rb"))
    local pixels = f:read(art.width * art.height + 1)
    f:close()
    assert(pixels and #pixels == art.width * art.height, "incomplete art.gray")
    return setmetatable({
        sheet = BB.fromstring(art.width, art.height, BB.TYPE_BB8, pixels),
        canvas = BB.new(w, h, BB.TYPE_BB8),
    }, Face)
end

function Face:free()
    self.canvas:free()
    self.sheet:free()
end

function Face:tile(id, x, y)
    local t = assert(art[id], id)
    local w, h = t[3], t[4]
    self.canvas:blitFrom(self.sheet, round(x-w/2), round(y-h/2), t[1], t[2], w, h)
end

function Face:line(x, y, w, thickness)
    self.canvas:paintRect(x, y, w, thickness or 2, BB.COLOR_BLACK)
end

-- Each run has its own type size and tracking. Center the complete line optically.
function Face:text(cx, cy, runs)
    local glyphs, x = {}, 0
    for _, run in ipairs(runs) do
        if type(run) == "number" then
            x = x + run
        else
            for ch in run[1]:gmatch("[^\128-\191][\128-\191]*") do
                local key = run[2]..ch
                local width = art[key][3]
                glyphs[#glyphs+1] = {key, x+width/2}
                x = x + width + run[3]
            end
            x = x - run[3]
        end
    end
    for _, glyph in ipairs(glyphs) do
        self:tile(glyph[1], cx - x/2 + glyph[2], cy)
    end
end

local function weekday(d) return "星期"..names[d.wday] end

function Face:date(d, x, y, big, with_week)
    local a,b = big and 64 or 48, big and 44 or 34
    local runs = {{tostring(d.year),a,4},7,{"年",b,0},13,{two(d.month),a,4},7,{"月",b,0},
                  13,{two(d.day),a,4},7,{"日",b,0}}
    if with_week then
        runs[#runs+1] = big and 50 or 36
        runs[#runs+1] = {weekday(d),b,5}
    end
    self:text(x,y,runs)
end

local lengths = {31,28,31,30,31,30,31,31,30,31,30,31}
local function monthLength(d)
    local y = d.year
    if d.month == 2 and y%4 == 0 and (y%100 ~= 0 or y%400 == 0) then return 29 end
    return lengths[d.month]
end

function Face:calendar(d)
    self:line(34, 356, 532, 3)
    for i=0,6 do
        self:tile("28"..names[(i+1)%7+1], 72+i*76, 397)
    end
    self:line(34, 432, 532)
    local first = (d.wday - 2 - (d.day-1)) % 7 -- Monday is column zero
    local count = monthLength(d)
    local dy = 336 / math.ceil((first+count)/7)
    for day=1,count do
        local slot = first+day-1
        self:tile((day == d.day and "t" or "d")..day, 72+slot%7*76, 436+(floor(slot/7)+.5)*dy)
    end
end

function Face:digital(d, wide, old)
    local cx,cy,px,unit,gap,offset = 300,140,278,122,35,49
    if wide then cx,cy,px,unit,gap,offset = 400,245,382,164,46,68 end
    local hhmm = two(d.hour)..two(d.min)
    local xs = {cx-gap-1.5*unit,cx-gap-.5*unit,cx+gap+.5*unit,cx+gap+1.5*unit}
    for i,x in ipairs(xs) do self:tile(px..hhmm:sub(i,i),x,cy) end
    local dot = wide and "dot37" or "dot28"
    self:tile(dot,cx,cy-offset)
    self:tile(dot,cx,cy+offset)
    if wide then
        self:line(46, 415, 708, 3)
        self:date(d,400,492,true,true)
    else
        self:date(d,300,300,false,true)
        self:calendar(d)
    end
    local from = old and floor(old.min/10) == floor(d.min/10) and 4 or 3
    local left = xs[from]-unit/2
    local half = wide and 143 or 104
    return left,cy-half,xs[4]+unit/2-left,2*half
end

-- Grayscale coverage of a rectangular hand. Clip the loop to its bounding box.
local ink = {}
for i=0,15 do ink[i] = BB.Color8(255-i*17) end
function Face:hand(cx, cy, angle, length, radius)
    local u,v = math.sin(angle), -math.cos(angle)
    local dx,dy = length*u,length*v
    local pad = radius+1
    for y=floor(min(0,dy)-pad), math.ceil(max(0,dy)+pad) do
        for x=floor(min(0,dx)-pad), math.ceil(max(0,dx)+pad) do
            local along = u*x + v*y
            local inside = min(radius-abs(v*x-u*y), length-along, along)
            if inside >= .5 then
                self.canvas:setPixel(cx+x,cy+y,BB.COLOR_BLACK)
            elseif inside > -.5 then
                local p = self.canvas:getPixel(cx+x,cy+y):getColor8().a
                local index = 15-round((.5-inside)*p/17)
                self.canvas:setPixel(cx+x,cy+y,ink[index])
            end
        end
    end
end

function Face:analog(d,wide)
    local x,y = 300,wide and 300 or 316
    self:tile("dial",x,y)
    self:hand(x,y,(d.hour%12+d.min/60)*math.pi/6,124,10)
    self:hand(x,y,d.min*math.pi/30,176,5)
    self.canvas:paintCircle(x,y,17,BB.COLOR_BLACK)
    self.canvas:paintCircle(x,y,5,BB.COLOR_WHITE)
    if wide then
        self:text(676,156,{{tostring(d.year),53,4},7,{"年",34,0}})
        self:line(596,200,160,3)
        self:text(676,251,{{two(d.month),53,4},8,{"月",34,0}})
        self:text(676,347,{{two(d.day),125,6},9,{"日",39,0}})
        self:line(596,422,160)
        self:text(676,467,{{weekday(d),34,5}})
    else
        self:date(d,300,665,true,false)
        self:line(94,742,106)
        self:line(400,742,106)
        self:text(300,743,{{weekday(d),39,6}})
    end
    return x-180,y-180,360,360
end

function Face:draw(d, analog, rotation, old)
    local b = self.canvas
    b:setRotation(rotation)
    b:fill(BB.COLOR_WHITE)
    local wide = b:getWidth() == 800
    local render = analog and self.analog or self.digital
    local x,y,w,h = render(self,d,wide,old)
    x,y,w,h = b:getPhysicalRect(x,y,w,h)
    b:setRotation(0)
    -- Keep the dirty rectangle aligned for the Kindle's packed 4-bit screen.
    local l,t = floor(x/4)*4, floor(y/4)*4
    return {x=l, y=t, w=math.ceil((x+w)/4)*4-l, h=math.ceil((y+h)/4)*4-t}
end

return Face
