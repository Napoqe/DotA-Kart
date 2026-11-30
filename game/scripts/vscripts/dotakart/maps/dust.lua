-- FIX136: map "dust" (Ancient Egypt desert). Pyramid walls, the skip entrance wall
-- (jump it with Leap or other movement items), decor obstacles and slow sand patches.
local data = require("dotakart/maps/dust_data")
local M = {}
function M:IsEnabled()
    return GetMapName ~= nil and GetMapName() == "dust"
end
local function toLocal(pos, cx, cy, yaw)
    local r = math.rad(yaw)
    local dx, dy = pos.x - cx, pos.y - cy
    local c, s = math.cos(r), math.sin(r)
    return dx * c + dy * s, -dx * s + dy * c
end
-- True when a kart/projectile at pos (with probe radius) hits solid scenery.
function M:IsBlocked(pos, radius)
    if pos == nil then return false end
    radius = tonumber(radius) or 0
    for _, p in ipairs(data.pyramids) do
        local lx, ly = toLocal(pos, p.x, p.y, p.yaw)
        if math.abs(lx) <= p.half + radius and math.abs(ly) <= p.half + radius then
            -- the road tunnel runs along the local X axis
            if math.abs(ly) + radius > p.tunnel_half then return true, "dust_pyramid" end
        end
    end
    for _, w in ipairs(data.walls) do
        local lx, ly = toLocal(pos, w.x, w.y, w.yaw)
        if math.abs(lx) <= w.half_length + radius and math.abs(ly) <= w.half_width + radius then return true, "dust_skip_wall" end
    end
    for _, c in ipairs(data.circles) do
        local dx, dy = pos.x - c[1], pos.y - c[2]
        local rr = c[3] + radius
        if dx * dx + dy * dy <= rr * rr then return true, "dust_decor" end
    end
    return false
end
function M:IsInSand(pos)
    if pos == nil then return false end
    for _, s in ipairs(data.sand) do
        local lx, ly = toLocal(pos, s.x, s.y, s.yaw)
        if (lx * lx) / (s.a * s.a) + (ly * ly) / (s.b * s.b) <= 1 then return true end
    end
    return false
end
-- FIX138: public bots have a high chance to steer around a sand patch on their route.
-- Returns the clear-side road point to drive to, or nil.
function M:GetSandAvoidTarget(bot, pos, moveDir)
    if pos == nil or moveDir == nil or bot == nil then return nil end
    bot.dust_sand_choice = bot.dust_sand_choice or {}
    for i, s in ipairs(data.sand) do
        local dx, dy = s.x - pos.x, s.y - pos.y
        local fwd = dx * moveDir.x + dy * moveDir.y
        local side = math.abs(dx * moveDir.y - dy * moveDir.x)
        if fwd > -200 and fwd < 2600 and side < 1100 then
            if bot.dust_sand_choice[i] == nil then
                bot.dust_sand_choice[i] = (RandomFloat and RandomFloat(0, 1) or math.random()) < (tonumber(data.bot_sand_avoid_chance) or 0.9)
            end
            if bot.dust_sand_choice[i] == true then
                local ax, ay = s.avoid_x - pos.x, s.avoid_y - pos.y
                if ax * moveDir.x + ay * moveDir.y > 120 then return Vector(s.avoid_x, s.avoid_y, pos.z) end
            end
        elseif fwd < -1500 or fwd > 6000 then
            bot.dust_sand_choice[i] = nil
        end
    end
    return nil
end
function M:GetSandSpeedFactor()
    return tonumber(data.sand_speed_factor) or 0.5
end
-- FIX144: off-road uses the real road meshes (dust_road_* and dust_skip_road), like Rome.
local function triangle(x,y,ax,ay,bx,by,cx,cy)
    local a=(x-ax)*(by-ay)-(y-ay)*(bx-ax)
    local b=(x-bx)*(cy-by)-(y-by)*(cx-bx)
    local c=(x-cx)*(ay-cy)-(y-cy)*(ax-cx)
    return not ((a < -0.001 or b < -0.001 or c < -0.001) and (a > 0.001 or b > 0.001 or c > 0.001))
end
local roadGrid=nil
local function buildRoadGrid()
    roadGrid={}
    for _,q in ipairs(data.road or {}) do
        local minx,maxx=math.min(q[1],q[3],q[5],q[7]),math.max(q[1],q[3],q[5],q[7])
        local miny,maxy=math.min(q[2],q[4],q[6],q[8]),math.max(q[2],q[4],q[6],q[8])
        for x=math.floor(minx/1024),math.floor(maxx/1024) do
            for y=math.floor(miny/1024),math.floor(maxy/1024) do
                local key=x..":"..y;roadGrid[key]=roadGrid[key] or {};table.insert(roadGrid[key],q)
            end
        end
    end
end
function M:IsOnRoad(pos)
    if pos==nil or not self:IsEnabled() then return true end
    if data.road==nil or #data.road==0 then return true end
    if roadGrid==nil then buildRoadGrid() end
    for _,q in ipairs(roadGrid[math.floor(pos.x/1024)..":"..math.floor(pos.y/1024)] or {}) do
        if triangle(pos.x,pos.y,q[1],q[2],q[3],q[4],q[5],q[6]) or triangle(pos.x,pos.y,q[1],q[2],q[5],q[6],q[7],q[8]) then return true end
    end
    return false
end
return M
