-- Shared client renderer for the painted flight sheets. The event carried
-- by nw_elemental_hit_fx is the only source of a contact in the live game.
local Flight = require("nw/elemental_flight")
local Budget = require("nw/trail_budget")
local Glow = require("nw/projectile_glow")
local Limits = require("nw/spell_limits")
local Profile = require("nw/flight_vfx_profile")
local Art = require("nw/flight_ornaments")
local M = {list = {}, by_id = {}}

local function register(C, reserve_stroke)
    C.reserve_stroke = reserve_stroke
    M.list[#M.list+1] = C
    M.by_id[C.id] = C
end

-- Keep the dependencies literal for targeted installation.
register(require("nw/gust_vfx"))
register(require("nw/spore_ball_vfx"))
register(require("nw/grow_orb_vfx"))
register(require("nw/heal_bolt_vfx"))
register(require("nw/scatter_vfx"), true)
register(require("nw/fire_vfx"))
register(require("nw/frost_vfx"))
register(require("nw/glass_disc_vfx"))
register(require("nw/star_vortex_vfx"), true)
register(require("nw/tri_electric_vfx"), true)
register(require("nw/bee_swarm_vfx"), true)
register(require("nw/fireflies_vfx"), true)
register(require("nw/cursed_orb_vfx"), true)
register(require("nw/swapper_vfx"), true)

-- The texture sheets are native world-space particles. The optional ink
-- pieces have a separate clock, so late contact rings survive the proxy.
local emitters = {}
local function emitter(C)
    if not emitters[C.id] then
        emitters[C.id] = require("nw/pixel_trail_emitter")({
            prefix=C.bank, prefab=C.prefab, outer=C.tail, compact=C.dust, extra=C.extra,
            interpolation_slack=.1, preserve_scale=true,
        })
    end
    return emitters[C.id]
end

function M.prefabs(assets, dependencies)
    local result = {}
    for _, config in ipairs(M.list) do
        local C = config
        assets[#assets+1] = Asset("ANIM", "anim/"..C.bank..".zip")
        if C.head_bank and C.head_bank ~= C.bank then
            assets[#assets+1] = Asset("ANIM", "anim/"..C.head_bank..".zip")
        end
        if C.head_build and C.head_build ~= C.bank and C.head_build ~= C.head_bank then
            assets[#assets+1] = Asset("ANIM", "anim/"..C.head_build..".zip")
        end
        local resources = {Asset("IMAGE", C.tail.texture), Asset("IMAGE", C.dust.texture),
            Asset("SHADER", C.tail.shader)}
        if C.dust.shader ~= C.tail.shader then resources[#resources+1] = Asset("SHADER", C.dust.shader) end
        if C.extra then
            local seen = {[C.tail.texture]=true, [C.dust.texture]=true, [C.tail.shader]=true, [C.dust.shader]=true}
            for _, layer in ipairs(C.extra) do
                if not seen[layer.texture] then resources[#resources+1] = Asset("IMAGE", layer.texture) end
                if not seen[layer.shader] then resources[#resources+1] = Asset("SHADER", layer.shader) end
                seen[layer.texture], seen[layer.shader] = true, true
            end
        end
        dependencies[#dependencies+1] = C.prefab
        result[#result+1] = Prefab(C.prefab, function() return emitter(C).create_emitter() end, resources)
    end
    return result
end

local function random_stream(seed)
    local state = {}
    return function() return Profile.random(state, seed) end
end

-- Velocities here are displacement per engine tick, including on lighting
-- replays. Sample the same attenuated path the particle has actually taken.
local function travel(drag, ticks)
    if drag == 0 then return ticks, 1 end
    local decay = (1-drag)^ticks
    return (1-decay)/drag, decay
end

local function brightness(s, p)
    if s.ambient >= Glow.threshold then
        p.strength, p.dark_since, p.dark_from = 1, nil, nil
        return 0
    end
    local d = travel(p.layer.drag, (s.time-p.born) / s.tick)
    local strength = Glow.strength_at(p, p.x+p.vx*d, p.y+p.vy*d, p.z+p.vz*d, s.time, s.ambient,
        s.config.light_cutoff)
    return s.emitter.levels - math.floor(strength*s.emitter.levels+.5)
end

local function discard(p) p.expires = 0 end

local function advance(s, previous)
    local n = 0
    for i = 1, #s.parts do
        local p = s.parts[i]
        if p.expires <= s.time+.000001 then
            Budget.remove(p)
        elseif p.layer.follow and not s.visible then
            s.emitter.refresh(s, p, s.emitter.levels)
            Budget.remove(p)
        else
            n = n+1
            s.parts[n] = p
            local level, uv = p.level, p.u_frame
            local moved = previous and p.u and p.frame == s.last_time
            if moved then s.config.path.reposition(s, p, previous) end
            -- Follow channels submit offsets from the current emitter. Even
            -- a later light-bank replay must see exactly (0, 0, 0).
            if p.layer.follow then p.x, p.y, p.z = s.x, s.y, s.z end
            if moved or s.ambient < Glow.threshold or p.strength ~= 1 or p.dark_since then
                level = brightness(s, p)
            end
            if p.layer.tile_at then
                -- Reuse the light replay so a spark can split and die off
                -- without a second emitter or extra births at the same point.
                local t = 1-(p.expires-s.time)/p.layer.lifetime
                p.u_frame = p.layer.tile_at(t)/p.layer.uv_cols
            end
            if moved or level ~= p.level or uv ~= p.u_frame or (p.layer.follow and p.birth_size ~= s.scale) then
                s.emitter.refresh(s, p, level)
            end
        end
    end
    for i = #s.parts, n+1, -1 do s.parts[i] = nil end
end

local function deposit(s, p)
    p.level = brightness(s, p)
    s.parts[#s.parts+1] = p
    Budget.track(p, p.born, discard)
    s.emitter.add(s, p)
end

local function spawn(s, source, e, u)
    if (s.share and #s.parts+s.decorations.count >= s.share) or not Budget.can_emit(s.inst) then return end
    local back = 1-u
    local age = s.dt*back
    local x, y, z = s.x-s.dx*back, s.y, s.z-s.dz*back
    if not source.phase then
        Art.emit(s, e, x, y, z, age)
        return
    end
    local layer = source.layer
    local life = e.life or layer.lifetime
    if life <= age then return end
    -- A fraction of one tick can be compensated without advancing the other
    -- particles on this channel. Whole missed ticks use the normal replay.
    local late = age % s.tick
    local distance, decay = travel(layer.drag, late/s.tick)
    local vx, vy, vz = (e.vx or 0)*s.tick, (e.vy or 0)*s.tick, (e.vz or 0)*s.tick
    local angle = e.angle or (source.phase == 0 and s.frame.angle or 0)
    local p = {
        layer=layer, phase=source.phase, born=s.time-age+late, lifetime=life-late,
        expires=s.time-age+life, x=x+(e.x or 0)+vx*distance, y=y+(e.y or 0)+vy*distance,
        z=z+(e.z or 0)+vz*distance, vx=vx*decay, vy=vy*decay, vz=vz*decay,
        rotation=angle+(e.spin or 0)*late, spin=(e.spin or 0)*s.tick,
        u_frame=(layer.tile_at and layer.tile_at(age/life) or e.tile or 0)/layer.uv_cols, v_frame=0,
    }
    deposit(s, p)
end

local function stream(s, layer, index, phase)
    local source = {layer=layer, phase=phase, random=random_stream(s.seed+index*947)}
    source.emit = function(e, u, twin)
        if layer.paired then
            -- Never spend the last budget slot on just one edge. On a slow
            -- frame both cuts use the very same interpolated birth time.
            local age = s.dt*(1-u)
            if not twin or math.min(e.life or layer.lifetime, twin.life or layer.lifetime) <= age
                or (s.share and #s.parts+s.decorations.count+2 > s.share)
                or not Budget.can_emit(s.inst, 2) then return end
            spawn(s, source, twin, u)
        end
        spawn(s, source, e, u)
    end
    s.sources[index] = source
end

local function stop(s)
    Art.remove_ground(s)
    for _, p in ipairs(s.parts) do Budget.remove(p) end
    s.emitter.stop(s)
end

local function start(C, inst, x, y, z, time, scale, seed)
    local s = {config=C, inst=inst, emitter=emitter(M.by_id[C.id]), seed=seed, scale=scale,
        x=x, y=y, z=z, time=time, started=time, sources={}, frame={}, parts={}, decorations={count=0}, visible=true,
        tick=TheSim:GetTickTime(), ambient=Glow.ambient_floor()}
    stream(s, C.tail, 1, 0)
    stream(s, C.dust, 2, 1)
    for i, layer in ipairs(C.extra or {}) do stream(s, layer, i+2, i+1) end
    for _, layer in ipairs(C.details or {}) do stream(s, layer, #s.sources+1) end
    s.fx = s.emitter.start(s)
    s.fx:ListenForEvent("onremove", function() stop(s) end)
    s.fx:ListenForEvent("onremove", function() s.fx:Remove() end, TheWorld)
    return s
end

-- A painted seam bridges the last moving sample and the rear facet. It
-- belongs to the line, so a stationary shot hides it.
local function seam(s, visual, moving)
    local join = s.config.join
    if not join or not visual then return end
    local show = not join.hidden and moving or false
    if s.join_visible == show then return end
    s.join_visible = show
    if show then visual.AnimState:ShowSymbol(join.symbol)
    else visual.AnimState:HideSymbol(join.symbol) end
end

local function update_share(s)
    if s.inst and Budget.limit ~= 0 then
        local pool = TheWorld._nw_elemental_flights
        local count = (pool and #pool.shots or 1) + (TheWorld._nw_heavy_flights or 0)
        s.share = math.max(1, math.floor(Budget.ceiling(s.inst)/count))
    else
        s.share = nil
    end
end

local function sample(s, visual, x, y, z, size, first)
    local C, f = s.config, s.frame
    local visible = not visual or visual.entity:IsVisible()
    local dx, dz = x-s.x, z-s.z
    local distance = math.sqrt(dx*dx+dz*dz)
    local valid = not first and visible and s.visible and s.dt > 0 and s.dt <= 6*FRAMES+.000001
        and distance <= Limits.max_speed*s.dt+.1
    s.x, s.y, s.z, s.visible = x, y, z, visible
    s.emitter.move(s, size)
    if valid and distance > .001 then Flight.face_trail(s.inst, s.time, x, y, z, dx, 0, dz) end
    Flight.refresh_stage(s.inst, s.time)
    local flight = s.inst._nw_elemental_flight
    local stage, direction = flight.stage or 1, flight.direction
    f.size, f.age, f.stage, f.height, f.angle = size, s.time-s.started, stage, y, -360*direction/C.directions
    if C.join then seam(s, visual, valid and distance > .001) end
    if visual then
        local light = Glow.strength_at(s, x, y, z, s.time, s.ambient, C.light_cutoff)
        local a = visual.AnimState
        -- Match the median visible area of the Workshop 1.0.18 head.
        -- Transform still owns the spell's size modifier.
        if C.head_scale and s.scaled_head ~= visual then
            a:SetScale(C.head_scale, C.head_scale)
            s.scaled_head = visual
        end
        a:SetLightOverride(light * (C.head_light or 1))
        local tint = C.head_tint
        if tint then
            a:SetMultColour(tint[1], tint[2], tint[3], light)
        else
            a:SetMultColour(1, 1, 1, light)
        end
        if C.symbol_tint and s.tinted_symbols ~= visual then
            if a.SetSymbolMultColour then
                for symbol, colour in pairs(C.symbol_tint) do
                    a:SetSymbolMultColour(symbol, colour[1], colour[2], colour[3], colour[4] or 1)
                end
            end
            s.tinted_symbols = visual
        end
        if C.core and s.bloom ~= (light>0) then
            s.bloom = light>0
            if s.bloom then a:SetSymbolBloom(C.core) else a:ClearSymbolBloom(C.core) end
        end
    end
    if C.ground then Art.ground(s, C.ground(f)) end
    -- The first post-update, not the netvar callback, has the real muzzle
    -- position on a replica. Never repeat this on an idle tick or a teleport.
    if first and visible and C.launch then
        local flash = C.launch(f)
        if flash then Art.emit(s, flash, x, y, z) end
    end
    if C.path then
        update_share(s)
        local previous = C.path.step(s, valid, dx, dz, distance)
        advance(s, previous)
        if visible then C.path.emit(s, deposit) end
        return
    end
    if not valid then
        for _, source in ipairs(s.sources) do source.progress = 0 end
        return
    end
    if distance <= .001 then return end
    s.dx, s.dz = dx, dz
    f.dx, f.dz, f.distance, f.speed = dx/distance, dz/distance, distance, distance/s.dt
    -- First reserve enough for a short stroke per active shot. Under load
    -- reduce new samples, never kill marks that are still fading.
    update_share(s)
    -- For the split sheets, throttle the distance sampler before it fills
    -- its share. This spreads scarce strokes across time rather than drawing
    -- a bright clump followed by a gap. Keep both edges of a blade together.
    local tail = s.sources[1]
    local scarce
    if s.share and C.reserve_stroke then
        local slots = math.floor(s.share/(C.tail.paired and 2 or 1))
        local demand = math.ceil(math.min(C.tail.rate, f.speed/(C.tail.spacing*size))*C.tail.lifetime)
        scarce = slots < demand+3
        tail.rate = math.min(C.tail.rate, math.max(1,slots-.5)/C.tail.lifetime)
    else
        tail.rate = nil
    end
    for index, source in ipairs(s.sources) do
        local reserve = index == 1 and (source.layer.paired and 2 or 1) or 2*index
        local room = not s.share or #s.parts+s.decorations.count+reserve <= s.share
        if room and (index==1 or not scarce) and Budget.can_emit(s.inst, reserve) then
            Profile.sample(source.layer, source, f, source.emit)
        else
            source.progress = 0
        end
    end
end

local function tick(s)
    local now = GetTime()
    local inst = s.inst
    if s.anchor and inst then
        -- On replicas the dirty event often precedes the initial transform.
        -- The first post-update can have the *same* time; use it once anyway.
        local x, y, z = inst._visual.Transform:GetWorldPosition()
        Flight.face_launch(inst, now, x, y, z)
        s.anchor, s.time, s.ambient = false, now, Glow.ambient_floor()
        sample(s, inst._visual, x, y, z, math.max(1, inst._size:value()), true)
    end
    if now == s.time then return end
    s.last_time, s.dt, s.time, s.ambient, s.tick = s.time, now-s.time, now, Glow.ambient_floor(), TheSim:GetTickTime()
    if not inst or not s.config.path then advance(s) end
    if inst then
        local x, y, z = inst._visual.Transform:GetWorldPosition()
        sample(s, inst._visual, x, y, z, math.max(1, inst._size:value()))
    elseif #s.parts == 0 then
        s.fx:Remove()
        return
    end
    s.emitter.redraw(s, now)
end

function M.attach(inst, id)
    if TheNet:IsDedicated() or inst._nw_flight_vfx then return end
    local C = M.by_id[id]
    inst._nw_flight_vfx = id
    Flight.attach(inst, id, true, C)
    local x, y, z = inst._visual.Transform:GetWorldPosition()
    local size = math.max(1, inst._size:value())
    local s = start(C, inst, x, y, z, GetTime(), size, inst.GUID)
    if TheWorld.ismastersim then
        sample(s, inst._visual, x, y, z, size, true)
    else
        if C.join then seam(s, inst._visual, false) end
        s.anchor = true
    end
    s.fx:ListenForEvent("onremove", function()
        s.inst = nil
        Art.remove_ground(s)
    end, inst)
    EmitterManager:AddEmitter(s.fx, nil, function() tick(s) end)
end

local function contact(s, heading, detail)
    local C = s.config
    local dx, dz = math.cos(heading), math.sin(heading)
    local dir = Flight.motion_direction(C.id, s.x, s.y, s.z, dx, 0, dz, C.directions)
    local f = {size=s.scale, height=s.y, dx=dx, dz=dz, angle=-360*dir/C.directions,
        detail=detail, stage=C.staged and math.max(1,detail) or 1, age=s.time-(s.started or s.time)}
    if C.turn and detail == 2 then
        -- The turn uses the existing positional cue only. It must never
        -- enter the hit/burst path, even if the returning disc misses.
        Art.emit(s, C.turn(f), s.x, s.y, s.z)
        return
    end
    if C.burst and not (C.id == "heal_bolt" and detail == 0) then
        C.burst(f, random_stream(s.seed+7919), function(o)
            Art.emit(s, o, s.x, s.y, s.z)
        end)
    end
    s.contact_scale = C.impact_scale and C.impact_scale(f) or 1
    s.contact_clip = C.id..(C.pierce and detail == 1 and "_pierce_dir_" or "_hit_dir_")
    s.heading = heading
end

local function impact_pose(s, visual, age)
    local C, a = s.config, visual.AnimState
    local direction = Flight.motion_direction(C.id, s.x, s.y, s.z, math.cos(s.heading), 0,
        math.sin(s.heading), C.directions)
    if direction ~= s.direction then
        a:PlayAnimation(s.contact_clip..direction)
        a:Pause()
        s.direction = direction
    end
    local scale = s.scale*s.contact_scale
    visual.Transform:SetScale(scale, scale, scale)
    local life = C.impact_life or .2
    a:SetTime(math.min(.2-.000001, age*.2/life))
    local fade = C.impact_fade or .62
    local alpha = math.max(0, math.min(1, (1-age/life)/(1-fade)))
    local light = Glow.strength_at(s, s.x, s.y, s.z, s.time, s.ambient)
    a:SetLightOverride(light * (C.impact_light or C.head_light or 1))
    local tint = C.impact_tint or C.head_tint
    if tint then
        a:SetMultColour(tint[1], tint[2], tint[3], light*alpha)
    else
        a:SetMultColour(1, 1, 1, light*alpha)
    end
end

function M.impact(inst, visual, C, now, age)
    if TheNet:IsDedicated() then return end
    local s = inst._nw_painted_impact
    if not s then
        local x, y, z = inst.Transform:GetWorldPosition()
        s = {inst=inst, config=C, time=now, seed=inst.GUID, scale=math.max(1, inst._size:value()),
            x=x, y=y+inst._height:value(), z=z, ambient=Glow.ambient_floor()}
        inst._nw_painted_impact = s
        contact(s, inst._heading:value(), inst._nw_fx_detail:value())
    else
        s.time, s.ambient = now, Glow.ambient_floor()
        s.scale = math.max(1, inst._size:value())
    end
    if s.contact_clip then impact_pose(s, visual, age) else visual:Hide() end
end

return M
