-- Painted fragments have individual paths and sample light after moving.
-- One clock covers all detached game pieces, including late ground ripples.
local Budget = require("nw/trail_budget")
local Glow = require("nw/projectile_glow")
local M = {}

local function create(bank, o)
    local fx = CreateEntity()
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX")
    fx:AddTag("NOCLICK")
    fx.persists = false
    local a = fx.AnimState
    a:SetBank(bank)
    a:SetBuild(bank)
    a:SetOrientation(o.ground and ANIM_ORIENTATION.OnGround or ANIM_ORIENTATION.BillBoard)
    a:SetFinalOffset(o.sort_offset or (o.ground and -2 or -1))
    if o.ground then a:SetLayer(LAYER_BACKGROUND) end
    a:PlayAnimation(o.anim, true)
    a:Pause()
    return fx
end

local function place(part, x, y, z, width, alpha, o, age, now, ambient)
    local fx = part.fx
    local a = fx.AnimState
    fx.Transform:SetPosition(x, y, z)
    local light = Glow.strength_at(part, x, y, z, now, ambient)
    -- Charcoal smoke takes the scene's own light, without an emissive boost.
    a:SetLightOverride(o.unlit and 0 or light * (o.light or 1))
    local tint = o.tint
    if tint then
        a:SetMultColour(tint[1], tint[2], tint[3], alpha * light)
    else
        a:SetMultColour(1, 1, 1, alpha * light)
    end
    a:SetScale(width, width * (o.depth or 1))
    if o.angle or o.spin then
        local angle = (o.angle or 0) + (o.spin or 0) * age
        if o.ground then
            fx.Transform:SetRotation(angle)
        else
            -- Billboards ignore world yaw. The pre-rotated drawing has 32 poses.
            local index = math.floor(-angle * 32 / 360 + .5) % 32
            if index ~= part.pose then
                a:SetTime((index+.1) / 30)
                part.pose = index
            end
        end
    end
end

local function drop(part)
    if part.fx and part.fx:IsValid() then part.fx:Remove() end
    part.fx = nil
end

function M.remove_ground(s)
    if s.footprint then
        Budget.remove(s.footprint)
        s.footprint = nil
    end
end

-- Ground art stays on terrain at the current XZ, including on the first render
-- pass after a remote netvar update. It has no independent simulation lifetime.
function M.ground(s, o)
    if not o or not s.visible then M.remove_ground(s);return end
    local part = s.footprint
    if not part or not part.fx then
        if not Budget.can_emit(s.inst, 2) then return end
        o.ground = true
        part = {fx = create(s.config.bank, o)}
        s.footprint = part
        Budget.track(part, s.time, drop)
    end
    place(part, s.x, 0, s.z, s.scale * o.scale, o.alpha or 1, o, 0, s.time, s.ambient)
end

local function discard(part)
    drop(part)
    if part.counter then part.counter.count = part.counter.count-1 end
    local pool = part.pool
    local last = pool.items[#pool.items]
    pool.items[part.index], last.index = last, part.index
    pool.items[#pool.items] = nil
    if #pool.items == 0 and pool.task then
        pool.task:Cancel()
        pool.world._nw_flight_ornaments = nil
    end
end

local function draw(part, now, ambient)
    local age = now - part.born
    if age < 0 then return end
    local o = part.options
    if age >= o.life - .000001 or (part.fx and not part.fx:IsValid()) then
        Budget.remove(part)
        return
    end
    if not part.fx then part.fx = create(part.bank, o) end
    local t = age / o.life
    local width = part.width * (1 + ((o.finish_scale or 1) - 1) * t)
    local fade = o.fade or .55
    local alpha = (o.alpha or 1) * (t <= fade and 1 or (1-t)/(1-fade))
    if o.fade_in and t < o.fade_in then alpha = alpha * t/o.fade_in end
    local y = o.ground and 0 or math.max(0, part.y + (o.vy or 0)*age - .5*(o.gravity or 0)*age*age)
    place(part, part.x + (o.vx or 0)*age, y, part.z + (o.vz or 0)*age,
        width, alpha, o, age, now, ambient)
end

function M.step(pool, now, ambient)
    for i = #pool.items, 1, -1 do draw(pool.items[i], now, ambient) end
end

local function update(world)
    local pool = world._nw_flight_ornaments
    if pool then M.step(pool, GetTime(), Glow.ambient_floor()) end
end

-- The pool can outlive the
-- source projectile but is bounded by the shared budget and the world lifetime.
function M.emit(s, o, x, y, z, age)
    if TheNet:IsDedicated() or not Budget.can_emit(s.inst) then return end
    local born = s.time - (age or 0) + (o.delay or 0)
    if born + o.life <= s.time then return end
    local pool = TheWorld._nw_flight_ornaments
    if not pool then
        pool = {world=TheWorld, items={}, task=TheWorld:DoPeriodicTask(FRAMES, update)}
        TheWorld._nw_flight_ornaments = pool
    end
    local part = {bank=s.config.bank, born=born, options=o, width=o.scale*s.scale,
        x=x+(o.x or 0), y=y+(o.y or 0), z=z+(o.z or 0), pool=pool, index=#pool.items+1,
        counter=s.decorations}
    if part.counter then part.counter.count = part.counter.count+1 end
    pool.items[part.index] = part
    Budget.track(part, born, discard)
    draw(part, s.time, s.ambient)
end

return M
