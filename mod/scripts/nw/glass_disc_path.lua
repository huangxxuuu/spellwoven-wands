-- Only the blade reflections follow the head. Reconstruct the other layers
-- from the motion seen by this client, independently of hit/return events.
local Path = require("nw/spark_vfx_path")
local Budget = require("nw/trail_budget")
local M = {}
local EPS = .000001

local function camera(s)
    local h, pitch = math.rad(TheCamera.heading), math.rad(TheCamera.pitch)
    local co, si, tilt = math.cos(h), math.sin(h), math.sin(pitch)
    s.rx, s.rz = -si, co
    s.ux, s.uy, s.uz = -co*tilt, math.cos(pitch), -si*tilt
end

-- Rotate the projected unit tangent a quarter turn counter-clockwise.
-- Both basis vectors lie in the billboard plane, even on a depth shot.
local function basis(s, dx, dz)
    local r, u = dx*s.rx + dz*s.rz, dx*s.ux + dz*s.uz
    local length = math.sqrt(r*r + u*u)
    if length < EPS then r, u = 1, 0 else r, u = r/length, u/length end
    return r*s.ux-u*s.rx, r*s.uy, r*s.uz-u*s.rz,
        r*s.rx+u*s.ux, u*s.uy, r*s.rz+u*s.uz
end

local function point(s, u)
    if s.curve then return s.curve:sample(u) end
    return s.x-s.dx*(1-u), s.y, s.z-s.dz*(1-u), s.dx, 0, s.dz
end

function M.reposition(s, p, previous)
    local x, y, z, dx, _, dz = previous:sample(p.u)
    if p.edge then
        local nx, ny, nz = basis(s, dx, dz)
        x, y, z = x+nx*p.edge, y+ny*p.edge, z+nz*p.edge
    end
    p.x, p.y, p.z = x, y, z
end

local function break_path(s)
    s.path:reset()
    s.edge_carry, s.mist_carry, s.dust_carry = 0, 0, 0
end

function M.step(s, valid, dx, dz, distance)
    local C = s.config
    if not s.path then
        s.path = Path.new(true, {movement_epsilon=C.movement_epsilon, curve=C.curve,
            outer={turn_drift=0, drag=0}})
        s.leading, s.dust, s.glint, s.mist, s.trailing = unpack(s.sources)
        s.flash = s.seed % 6
    end
    s.length, s.reversed = nil, false
    if not valid then
        break_path(s)
        s.prev_x, s.prev_z = nil, nil
        return
    end
    if distance <= C.movement_epsilon then
        -- Retain the incoming heading across a stationary return tick, but
        -- never smooth a stale segment into a later one.
        s.path:reset()
        return
    end
    camera(s)
    local dot = s.prev_x and (dx*s.prev_x + dz*s.prev_z) or 1
    if dot <= 0 then
        s.reversed = dot < 0
        break_path(s)
    end
    s.dx, s.dz, s.prev_x, s.prev_z = dx, dz, dx, dz
    local previous
    s.curve, previous = s.path:step(s.x, s.y, s.z, dx, 0, dz, distance, s.dt)
    s.length = s.curve and s.curve.length or distance
    return previous
end

local function glint(s, deposit, turn)
    local source = s.glint
    local layer, r = source.layer, source.random
    local count, oldest = 0, nil
    for i, p in ipairs(s.parts) do
        if p.layer.follow then
            count, oldest = count+1, oldest or i
        end
    end
    -- A turn can coincide with the normal beat. Replace only the oldest
    -- reflection, never sacrifice a detached stroke or complete the circle.
    if count >= math.min(2, s.share or 2) then
        local p = table.remove(s.parts, oldest)
        s.emitter.refresh(s, p, s.emitter.levels)
        Budget.remove(p)
    end
    if not Budget.can_emit(s.inst) then return end
    local tile = s.flash % 3
    local light = layer.lights[s.flash % 2 + 1]
    s.flash = s.flash + 1
    local life = turn and layer.turn_life or layer.lifetime
    -- Rig angles are clockwise (image Y down), native particles use
    -- screen Y up. Convert the signed drawing speed once at birth.
    deposit(s, {
        layer=layer, phase=source.phase, born=s.time, lifetime=life, expires=s.time+life,
        x=s.x, y=s.y, z=s.z, vx=0, vy=0, vz=0, u_frame=tile/layer.uv_cols,
        rotation=light-layer.angles[tile+1]+layer.jitter*(2*r()-1),
        spin=-(layer.spin+30*(r()-.5))*s.tick,
        strength=s.strength, dark_since=s.dark_since, dark_from=s.dark_from,
    })
end

local function samples(s, key, gap)
    local carry = s[key] % gap
    local count = math.floor((carry + s.length + EPS)/gap)
    s[key] = math.max(0, carry+s.length-count*gap)
    return count, carry
end

local function room(s, slots)
    return (not s.share or #s.parts+slots <= s.share) and Budget.can_emit(s.inst, slots)
end

local function stroke(s, deposit, source, u, edge, x, y, z, age, life)
    local elapsed = math.floor(age/FRAMES)*FRAMES
    local phase, duration = s.emitter.age_phase(source.phase, age-elapsed)
    local born = s.time-elapsed
    duration = duration - (source.layer.lifetime-life)
    if duration <= elapsed+EPS then return end
    deposit(s, {
        layer=source.layer, phase=phase, born=born, lifetime=duration, expires=born+duration,
        x=x, y=y, z=z, vx=0, vy=0, vz=0, u=u, frame=s.time, edge=edge,
    })
end

local function edges(s, deposit, gap, life, reserve)
    local edge = s.config.head_length*.5*s.config.edge_radius*s.scale
    local count, carry = samples(s, "edge_carry", gap)
    for i = 1, count do
        if not room(s, 2+reserve) then return end
        local u = math.min(1, (i*gap-carry)/s.length)
        local age = s.dt*(1-u)
        local x, y, z, dx, _, dz = point(s, u)
        local nx, ny, nz = basis(s, dx, dz)
        -- Same age and budget decision on both sides of every cross-section.
        stroke(s, deposit, s.leading, u, edge, x+nx*edge, y+ny*edge, z+nz*edge, age, life)
        stroke(s, deposit, s.trailing, u, -edge, x-nx*edge, y-ny*edge, z-nz*edge, age, life)
    end
end

local function mist(s, deposit, reserve)
    local layer = s.mist.layer
    local gap = layer.spacing*s.scale
    local count, carry = samples(s, "mist_carry", gap)
    for i = 1, count do
        if not room(s, 1+reserve) then return end
        local u = math.min(1, (i*gap-carry)/s.length)
        local x, y, z = point(s, u)
        stroke(s, deposit, s.mist, u, nil, x, y, z, s.dt*(1-u), layer.lifetime)
    end
end

local function dust(s, reserve)
    local layer, r = s.dust.layer, s.dust.random
    local gap = math.max(layer.spacing*s.scale, s.length/(s.dt*layer.rate))
    local count, carry = samples(s, "dust_carry", gap)
    for i = 1, count do
        if not room(s, 1+reserve) then return end
        local u = math.min(1, (i*gap-carry)/s.length)
        local x, y, z, dx, _, dz = point(s, u)
        local nx, ny, nz, tx, ty, tz = basis(s, dx, dz)
        local side = r() < .5 and -1 or 1
        local radius = side*s.config.head_length*.5*s.scale*(.94+.13*r())
        -- CCW tangent at +N is -T. Keep only the spin and radial ejection,
        -- so the flakes do not inherit the flight speed.
        local k = math.sqrt(s.scale)
        local tangent, outward = -side*(1.8+1.7*r())*k, side*(.55+.65*r())*k
        local tile = r() < .18 and 2 or (r() < .25 and 3 or math.floor(2*r()))
        local life = tile == 2 and .26+.02*r() or .16+.075*r()
        -- The painted emitter already compensates fractional-tick motion
        -- and drag. Supply the Hermite correction relative to its chord.
        s.dust.emit({
            x=x-(s.x-s.dx*(1-u))+nx*radius, y=y-s.y+ny*radius, z=z-(s.z-s.dz*(1-u))+nz*radius,
            vx=tx*tangent+nx*outward, vy=ty*tangent+ny*outward, vz=tz*tangent+nz*outward,
            angle=r()*360, spin=tile < 2 and 240+150*r() or 85, tile=tile, life=life,
        }, u)
    end
end

function M.emit(s, deposit)
    local glints = s.glint.layer
    if not s.next_flash or s.time+EPS >= s.next_flash then
        glint(s, deposit, false)
        s.next_flash = s.time+glints.interval
    end
    if s.reversed then glint(s, deposit, true) end
    if not s.length then return end

    local layer = s.leading.layer
    local gap, life = layer.spacing*s.scale, layer.lifetime
    local speed = s.length/s.dt
    local reserve, accents = 0, true
    if s.share then
        -- Reserve two reflections before filling this shot's fair share.
        -- Global contention from other particle types can reduce it further.
        local pool = TheWorld._nw_trail_budget
        local share = math.min(s.share, Budget.ceiling(s.inst)-(pool and pool.count or 0)+#s.parts)
        local pairs = math.floor((share-2)/2)
        if pairs < 1 then return end
        local demand = math.ceil(speed*life/gap)
        local extra = math.ceil(speed*s.mist.layer.lifetime/(s.mist.layer.spacing*s.scale))
            + math.ceil(s.dust.layer.rate*s.dust.layer.lifetime)
        accents = share >= 2*demand+extra+4
        if pairs < demand+1 then
            life = math.max(.075, life*math.sqrt(pairs/(demand+1)))
            gap = math.max(gap, speed*life/math.max(.5, pairs-.5))
        end
        reserve = 2
        for _, p in ipairs(s.parts) do
            if p.layer.follow then reserve = reserve-1 end
        end
    end
    edges(s, deposit, gap, life, reserve)
    if accents then
        dust(s, reserve+2)
        mist(s, deposit, reserve+2)
    else
        s.mist_carry, s.dust_carry = 0, 0
    end
end

return M
