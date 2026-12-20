-- World-space channel samples owned by a single flight. Draw order is
-- birth order, including when the light level forces a native replay.
local Budget = require("nw/trail_budget")
local Records = require("nw/particle_records")
local Glow = require("nw/projectile_glow")
local Profile = require("nw/flight_vfx_profile")
local Art = require("nw/flight_ornaments")
local M = {}

function M.random_stream(seed)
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

-- The glass disc owns additional curve and path fields. Keep those records
-- out of the generic pool. A retired shot never needs any new samples.
local function retire(s, p)
    Budget.remove(p)
    if s.inst and not s.config.path then
        Records.keep(s, p, s.config.tail.particles)
    end
end

function M.advance(s, previous)
    local n = 0
    for i = 1, #s.parts do
        local p = s.parts[i]
        if p.expires <= s.time+.000001 then
            retire(s, p)
        elseif p.layer.follow and not s.visible then
            s.emitter.refresh(s, p, s.emitter.levels)
            retire(s, p)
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

function M.deposit(s, p)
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
    local p = Records.take(s)
    p.layer, p.phase = layer, source.phase
    p.born, p.lifetime, p.expires = s.time-age+late, life-late, s.time-age+life
    p.x, p.y, p.z = x+(e.x or 0)+vx*distance, y+(e.y or 0)+vy*distance, z+(e.z or 0)+vz*distance
    p.vx, p.vy, p.vz = vx*decay, vy*decay, vz*decay
    p.rotation, p.spin = angle+(e.spin or 0)*late, (e.spin or 0)*s.tick
    p.u_frame, p.v_frame = (layer.tile_at and layer.tile_at(age/life) or e.tile or 0)/layer.uv_cols, 0
    M.deposit(s, p)
end

function M.stream(s, layer, index, phase)
    local source = {layer=layer, phase=phase, random=M.random_stream(s.seed+index*947)}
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

return M
