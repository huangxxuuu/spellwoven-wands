local Budget = require("nw/trail_budget")

local BANK = "nw_elemental_trail_particles"
local M = { bank = BANK, duration = 2 }
local CLIP_DURATION = 12 / 30
local FLAME_PERIOD = 16 / 24
local FADE_TIME = .27
local BUDGET_RETRY = .12
local DROP_TIME, CROWN_TIME = .19, .135
local FLAME = { anchored = true, light = .65 }
local EMBER = { anchored = true, light = .7 }
local POOL = { anchored = true, water = true, ground = true, sort = 1, light = .75 }
local DROP = { anchored = true, water = true, light = .56 }
local RING = { anchored = true, water = true, ground = true, sort = 2, light = .56 }
local pool_clips = { "pool1", "pool2", "pool3", "pool4" }
local lightning_profiles = {
    { clips = {"arc_a", "arc_b"}, spacing = .58, interval = .16,
      lifetime = .15, start = .79, peak = .97, finish = .65, height = .09, ground = true, light = .65 },
    { clips = {"flash"}, spacing = 1.35, interval = .39,
      lifetime = .16, start = .34, peak = .57, finish = .25, height = .18, light = .7, delay = .12 },
}

local function random(state)
    -- Listen-server particles share the Lua process with gameplay.
    state.seed = state.seed * 16807 % 2147483647
    return state.seed / 2147483647
end

local function discard(part)
    if part.fx and part.fx:IsValid() then part.fx:Remove() end
    part.fx = nil
    part.born = nil
end

local function new_particle(state, part, now)
    if not Budget.can_emit(state.inst) then return end
    local profile = part.profile
    local fx = CreateEntity()
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX")
    fx:AddTag("NOCLICK")
    fx.persists = false
    if profile.anchored then
        -- The replicated segment can receive its world position after the dirty event.
        fx.entity:SetParent(state.inst.entity)
    end
    fx.AnimState:SetBank(BANK)
    fx.AnimState:SetBuild(BANK)
    fx.AnimState:SetOrientation(profile.ground and ANIM_ORIENTATION.OnGround or ANIM_ORIENTATION.BillBoard)
    fx.AnimState:SetLightOverride(profile.light or .55)
    if profile.water then fx.AnimState:SetAddColour(0, .025, .18, 0) end
    if profile.sort then
        fx.AnimState:SetLayer(LAYER_BACKGROUND)
        fx.AnimState:SetSortOrder(profile.sort)
    end
    part.fx = fx
    part.last_width, part.last_height, part.last_alpha = nil, nil, nil
    Budget.track(part, now, discard)
end

local function emit(state, part, now, remaining)
    local profile = part.profile
    part.next_emit = now + profile.interval * (.91 + .18 * random(state))
    if not part.fx then
        new_particle(state, part, now)
        if not part.fx then return end
    end

    local progress = part.along + (random(state) - .5) * part.jitter
    local side = part.offset + .13 * (random(state) - .5)
    part.x = progress * state.dx - side * state.uz
    part.z = progress * state.dz + side * state.ux
    part.drift = (random(state) - .5) * .23
    part.rotation = state.heading + (random(state) - .5) * 12
    part.life = math.min(profile.lifetime * (.9 + .1 * random(state)), remaining)
    part.born = now
    local clip = profile.clips[1 + math.floor(random(state) * #profile.clips)]
    local anim = part.fx.AnimState
    anim:PlayAnimation(clip)
    anim:SetDeltaTimeMultiplier(CLIP_DURATION / part.life)
    part.fx:Show()
end

local function update_lightning(state, now, remaining)
    local x, _, z = state.inst.Transform:GetWorldPosition()
    local fade = math.min(1, remaining / FADE_TIME)
    for _, part in ipairs(state.parts) do
        if now >= part.next_emit and remaining >= .085 then emit(state, part, now, remaining) end
        if part.born then
            local age = now - part.born
            local phase = age / part.life
            if phase >= 1 then
                part.fx:Hide()
                part.born = nil
            else
                local profile = part.profile
                local drift = part.drift * age
                local alpha = math.min(1, .45 + phase * 5, (1 - phase) * 2.6) * fade
                local size
                if phase < .28 then
                    size = profile.start + (profile.peak - profile.start) * phase / .28
                else
                    size = profile.peak + (profile.finish - profile.peak) * (phase - .28) / .72
                end
                part.fx.Transform:SetPosition(x + part.x - drift * state.uz,
                    profile.height, z + part.z + drift * state.ux)
                if profile.ground then part.fx.Transform:SetRotation(part.rotation) end
                part.fx.AnimState:SetScale(size, size)
                part.fx.AnimState:SetMultColour(.92, .82, 1, alpha)
            end
        end
    end
end

local function smooth(value)
    local t = math.max(0, math.min(1, value))
    return t * t * (3 - 2 * t)
end

local function ground_point(state, along, lateral)
    return along * state.dx - lateral * state.uz, along * state.dz + lateral * state.ux
end

local function add_fire(state, rng, length, offset, now)
    local count = math.max(1, math.ceil(length / .36))
    for i = 1, count do
        local low = i % 2 == 0
        local px, pz = ground_point(state, (i - .5 + .26 * (random(rng) - .5)) / count,
            offset + (random(rng) - .5) * .10)
        local height = low and .17 + .13 * random(rng) or .31 + .25 * random(rng)
        state.grounded[#state.grounded + 1] = {
            profile = FLAME, clip = "flamecurl", x = px, z = pz,
            width = (low and .26 or .36) + .15 * random(rng),
            height = height, phase = random(rng), rate = 1.2 + .9 * random(rng),
            mirror = random(rng) < .5 and -1 or 1, tail = .36 + .25 * random(rng),
        }
        if not low and (i == 1 or random(rng) < .55) then
            state.accents[#state.accents + 1] = {
                profile = EMBER, x = px, z = pz, height = height * .64,
                stride = .74 + .51 * random(rng), life = .26 + .29 * random(rng),
                lift = .18 + .21 * random(rng), drift = (random(rng) - .5) * .11,
                next_emit = now + .10 + .62 * random(rng),
            }
        end
    end
end

local function add_water(state, rng, length, offset, now)
    local count = math.ceil(length / .48)
    for i = 1, count do
        local px, pz = ground_point(state, (i - .5) / count, offset)
        state.grounded[#state.grounded + 1] = {
            profile = POOL, clip = pool_clips[1 + math.floor(random(rng) * #pool_clips)],
            x = px, z = pz, rotation = state.heading + (random(rng) < .5 and 180 or 0),
            width = math.clamp(length / count * (1.20 + .15 * random(rng)), .40, .55),
            depth = 1.30 + .32 * random(rng), tail = .32 + .22 * random(rng),
        }
    end

    local sites = math.floor(length / .85 + random(rng))
    for i = 1, sites do
        local px, pz = ground_point(state, (i - .5 + .31 * (random(rng) - .5)) / sites,
            offset + (random(rng) - .5) * .08)
        state.accents[#state.accents + 1] = {
            profile = DROP, x = px, z = pz, height = .24 + .16 * random(rng),
            stride = .82 + .43 * random(rng), width = .11 + .035 * random(rng),
            next_emit = now + .06 + .66 * random(rng), ring_life = .39 + .16 * random(rng),
            ring_width = .40 + .18 * random(rng), ring = { profile = RING },
        }
    end
end

local function set_appearance(part, width, height, alpha)
    local anim = part.fx.AnimState
    if width ~= part.last_width or height ~= part.last_height then
        anim:SetScale(width, height)
        part.last_width, part.last_height = width, height
    end
    if part.last_alpha == alpha then return end
    part.last_alpha = alpha
    if part.profile.water then
        anim:SetMultColour(.52, .86, 1, alpha)
    else
        anim:SetMultColour(1, 1, 1, alpha)
    end
end

local function update_ground(state, part, now, remaining)
    local age = now - state.started
    local is_flame = part.profile == FLAME
    local phase = is_flame and part.phase + age * part.rate
    if not part.fx then
        if remaining < .12 or now < (part.retry or 0) then return end
        new_particle(state, part, now)
        if not part.fx then
            part.retry = now + BUDGET_RETRY
            return
        end
        part.fx.Transform:SetPosition(part.x, is_flame and .025 or 0, part.z)
        local anim = part.fx.AnimState
        anim:PlayAnimation(part.clip, is_flame)
        if is_flame then
            anim:SetDeltaTimeMultiplier(FLAME_PERIOD * part.rate)
            anim:SetTime(phase % 1 * FLAME_PERIOD)
        else
            part.fx.Transform:SetRotation(part.rotation)
        end
    end
    local opacity = smooth(age / (is_flame and .105 or .13)) * smooth(remaining / part.tail)
    if is_flame then
        local wave = math.sin(2 * math.pi * phase)
        local height = part.height * (.97 + .15 * wave + .085 * math.sin(2 * math.pi * (phase * .73 + part.phase * 2)))
        set_appearance(part, part.mirror * part.width * (.85 + .15 * opacity) * (1 - .035 * wave),
            height * (.16 + .84 * opacity), opacity ^ .36)
    else
        set_appearance(part, part.width, part.depth, opacity * .90)
    end
end

local function update_ember(part, age, fade)
    local u = age / part.life
    local fx = part.fx
    fx.Transform:SetPosition(part.x + part.drift * u, part.height + part.lift * (u + .18 * u * (1 - u)), part.z)
    set_appearance(part, .050 * (1 - .4 * u), .063 * (1 - .35 * u), fade * math.min(1, u * 8, (1 - u) * 3))
end

local function update_drop(state, part, age, now, fade)
    local impact = age - DROP_TIME
    if part.fx then
        local fx = part.fx
        if impact < 0 then
            local u = age / DROP_TIME
            fx.Transform:SetPosition(part.x, .025 + part.height * (1 - u * u), part.z)
            set_appearance(part, part.width * (1.05 - .17 * u), part.width * (1.05 + .36 * u), fade * smooth(u / .22))
        elseif impact < CROWN_TIME then
            local u = impact / CROWN_TIME
            if not part.crown then
                fx.AnimState:PlayAnimation("watercrown")
                fx.Transform:SetPosition(part.x, .025, part.z)
                part.crown = true
            end
            set_appearance(part, .17 + .12 * u, .17 + .19 * math.sin(math.pi * u), fade * (1 - u) ^ .65)
        else
            Budget.remove(part)
        end
    end

    local ring = part.ring
    if impact >= 0 and impact < part.ring_life then
        if not ring.fx then
            new_particle(state, ring, now)
            if not ring.fx then return end
            ring.fx.AnimState:PlayAnimation("waterring")
            ring.fx.Transform:SetPosition(part.x, 0, part.z)
        end
        local u = impact / part.ring_life
        local size = .07 + (part.ring_width - .07) * (1 - (1 - u) ^ 1.5)
        set_appearance(ring, size, size * 1.5, fade * math.min(1, u * 15) * (1 - u) ^ .52)
    elseif ring.fx then
        Budget.remove(ring)
    end
end

local function update_accent(state, part, now, remaining)
    local is_drop = part.profile == DROP
    if now >= part.next_emit and remaining >= (is_drop and DROP_TIME + CROWN_TIME or .18) then
        part.next_emit = now + part.stride
        if not part.fx then new_particle(state, part, now) end
        if part.fx then
            part.start = now
            part.crown = false
            part.fx.AnimState:PlayAnimation(is_drop and "raindrop" or "glowember")
        end
    end
    if not part.start then return end
    local age = now - part.start
    local fade = smooth(remaining / .36)
    if is_drop then
        update_drop(state, part, age, now, fade)
        if age >= DROP_TIME + part.ring_life then part.start = nil end
    elseif part.fx and age < part.life then
        update_ember(part, age, fade)
    else
        Budget.remove(part)
        part.start = nil
    end
end

local function prepare_particles(state)
    local mask, length, now = state.mask, state.length, state.started
    local layered = mask ~= 1 and mask ~= 2 and mask ~= 4
    if math.floor(mask / 4) % 2 == 1 then
        for _, profile in ipairs(lightning_profiles) do
            local count = math.max(1, math.ceil(length / profile.spacing))
            for i = 1, count do
                state.parts[#state.parts + 1] = {
                    profile = profile, along = (i - .5) / count, jitter = .42 / count,
                    offset = 0, next_emit = now + (profile.delay or 0) + .075 * random(state),
                }
            end
        end
    end
    local rng = { seed = state.seed }
    if mask % 2 == 1 then add_fire(state, rng, length, layered and -.09 or 0, now) end
    if math.floor(mask / 2) % 2 == 1 then
        -- Early PRNG outputs from adjacent GUIDs otherwise choose the same first pool.
        random(rng)
        random(rng)
        add_water(state, rng, length, layered and .09 or 0, now)
    end
end

local function update(state, now)
    local remaining = state.expires - now
    if not state.inst:IsValid() or remaining <= 0 then
        for _, part in ipairs(state.parts) do Budget.remove(part) end
        for _, part in ipairs(state.grounded) do Budget.remove(part) end
        for _, part in ipairs(state.accents) do
            Budget.remove(part)
            if part.ring then Budget.remove(part.ring) end
        end
        return false
    end
    if state.retry_at then
        if now < state.retry_at then return true end
        if not Budget.can_emit(state.inst) then
            state.retry_at = now + BUDGET_RETRY
            return true
        end
        prepare_particles(state)
        state.retry_at = nil
    end
    if #state.parts > 0 then update_lightning(state, now, remaining) end
    for _, part in ipairs(state.grounded) do update_ground(state, part, now, remaining) end
    for _, part in ipairs(state.accents) do update_accent(state, part, now, remaining) end
    return true
end

local Pool=require("nw/visual_pool")
local function tick(world)
    local pool = world._nw_elemental_trail_particles
    if not pool then return end
    local now = GetTime()
    for i = #pool.segments, 1, -1 do
        if not update(pool.segments[i], now) then
            pool.segments[i] = pool.segments[#pool.segments]
            pool.segments[#pool.segments] = nil
        end
    end
    if #pool.segments == 0 then Pool.stop(pool) end
end

function M.attach(inst)
    local mask = inst._nw_elemental_trail_mask:value()
    if inst._nw_elemental_trail_attached or mask == 0 then return end
    local dx, dz = inst._nw_elemental_trail_dx:value(), inst._nw_elemental_trail_dz:value()
    local length = math.sqrt(dx * dx + dz * dz)
    local lifetime = inst._nw_elemental_trail_time:value()
    if length < .001 or lifetime <= 0 then return end
    inst._nw_elemental_trail_attached = true

    local now = GetTime()
    local state = {
        inst = inst, dx = dx, dz = dz, ux = dx / length, uz = dz / length,
        heading = -math.deg(math.atan2(dz, dx)), parts = {}, grounded = {}, accents = {},
        started = now, expires = now + lifetime, retry_at = now, mask = mask, length = length,
        seed = inst.GUID % 2147483646 + 1,
    }
    local world = TheWorld
    local pool = world._nw_elemental_trail_particles
    if not pool then
        pool = Pool.start(world,"_nw_elemental_trail_particles",{segments={}},FRAMES,tick,0)
    end
    pool.segments[#pool.segments + 1] = state
end

function M.spawn(x1, z1, x2, z2, mask, lifetime, owner)
    local inst = SpawnPrefab("nw_elemental_trail_fx")
    if inst then
        inst.Transform:SetPosition(x1, 0, z1)
        inst:SetTrail(x2 - x1, z2 - z1, mask, lifetime or M.duration, owner)
    end
    return inst
end

return M
