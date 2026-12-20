-- The trace is reconstructed only from client-observed positions. Each card
-- supplies its own appearance, emitter and detached-particle distribution.
local Path = require("nw/spark_vfx_path")
local Glow = require("nw/projectile_glow")
local Budget = require("nw/trail_budget")
local Limits = require("nw/spell_limits")

return function(C, Emitter, scatter, density, drift_velocity)
    local M = {create_emitter = Emitter.create_emitter}

    local MAX_SAMPLE_DT = C.max_sample_frames * FRAMES
    local EPSILON = .000001
    local drift = C.inner and C.inner.drift

    local function brightness(s, p)
        if s.ambient >= Glow.threshold then
            p.strength, p.dark_since, p.dark_from = 1, nil, nil
            return 0
        end
        local x, y, z = p.x, p.y, p.z
        if (p.vx ~= 0 or p.vy ~= 0 or p.vz ~= 0) and s.time > p.born then
            -- Native velocities are displacement per tick. Detached points must
            -- sample light where they drift, even after the projectile is gone.
            local ticks = (s.time - p.born) / s.tick
            local drag = p.phase == Emitter.outer and C.outer.drag or drift and drift.drag or 0
            local travel = drag > 0 and (1 - (1 - drag)^ticks) / drag or ticks
            x, y, z = x + p.vx * travel, y + p.vy * travel, z + p.vz * travel
        end
        local strength = Glow.strength_at(p, x, y, z, s.time, s.ambient)
        return Emitter.levels - math.floor(strength * Emitter.levels + .5)
    end

    local function dispose(p)
        p.expires = 0
    end

    local function release(s, p)
        -- Keep one budget record, the original world position, and any fade
        -- already in progress. This also works after the shot has gone away.
        local vx, vy, vz = p.dx, p.dy, p.dz
        -- Samples deposited earlier within the tick have already travelled
        -- a little further. Without this offset the line steps at every tick.
        local decay = (1 - drift.drag)^(p.subframe / s.tick)
        local dt = drift.drag > 0 and s.tick * (1 - decay) / drift.drag or p.subframe
        p.x, p.y, p.z = p.x + dt * vx, p.y + dt * vy, p.z + dt * vz
        p.vx, p.vy, p.vz = vx * s.tick * decay, vy * s.tick * decay, vz * s.tick * decay
        p.distance, p.u, p.subframe = nil, nil, nil
        p.dx, p.dy, p.dz = nil, nil, nil
        p.phase, p.born = p.phase + Emitter.drift_offset, p.born + drift.delay
        p.lifetime = p.expires - p.born
    end

    local Records = require("nw/particle_records")
    local function advance(s, previous)
        -- Outer lifetimes vary. Compact in birth order for native channel replays.
        local parts, n = s.parts, 0
        for i = 1, #parts do
            local p = parts[i]
            if p.expires <= s.time then
                Budget.remove(p)
                Records.keep(s, p)
            else
                n = n + 1
                parts[n] = p
                -- Only the last tick's inner samples share the newly measured
                -- junction. Keep age, phase, budget slot and outer particles intact.
                local moved = previous and p.u and p.frame == s.last_time
                if moved then p.x, p.y, p.z = previous:sample(p.u) end
                if p.distance and p.born + drift.delay <= s.time + EPSILON then
                    release(s, p)
                    p.level = brightness(s, p)
                    Emitter.add(s, p)
                elseif moved or s.ambient < Glow.threshold or p.strength ~= 1 or p.dark_since then
                    local level = brightness(s, p)
                    if moved or level ~= p.level then Emitter.refresh(s, p, level) end
                end
            end
        end
        for i = #parts, n + 1, -1 do parts[i] = nil end
    end

    local function add(s, phase, born, life, x, y, z, vx, vy, vz, u, distance, subframe, rotation, tile)
        if born + life <= s.time then return end
        if not Budget.can_emit(s.inst) then return false end
        local p = Records.take(s)
        p.phase, p.born, p.lifetime, p.expires = phase, born, life, born + life
        p.frame, p.u, p.distance, p.subframe = s.time, u, distance, subframe
        p.rotation = rotation
        p.spin = nil
        if phase == Emitter.outer then
            if C.outer.spin then p.spin = C.outer.spin * s.tick end
            if tile then
                local cols = C.outer.uv_cols or 1
                p.u_frame, p.v_frame = (tile % cols) / cols, math.floor(tile / cols) / (C.outer.uv_rows or 1)
            end
        end
        p.x, p.y, p.z = x, y, z
        p.vx, p.vy, p.vz = vx, vy, vz
        if distance and life > drift.delay then
            local fraction, extra
            p.dx, p.dy, p.dz, fraction, extra = drift_velocity(s.seed, distance, s.scale, drift,
                s.tx, s.ty, s.tz, C.inner.spacing)
            p.expires = born + drift.delay + (life - drift.delay) * fraction + (s.reduced and 0 or extra)
            if p.expires <= s.time then Records.keep(s, p);return end
            if born + drift.delay <= s.time + EPSILON then
                release(s, p)
            else
                p.lifetime = drift.delay
            end
        else
            p.distance = nil
        end
        p.level = brightness(s, p)
        s.parts[#s.parts+1] = p
        Budget.track(p, born, dispose)
        Emitter.add(s, p)
    end

    local function inner(s, distance, gap, max_life)
        s.reduced = max_life ~= nil
        local compact = Emitter.compact and gap > C.inner.spacing * 1.45
        if compact and not s.compact then
            -- Stagger the first dash along each arrow, then keep its true
            -- spacing remainder instead of laying a grid across a volley.
            s.carry = gap * ((s.seed * 37) % 101) / 101
        end
        s.compact = compact
        local carry = s.carry % gap
        local count = math.floor((carry + distance + EPSILON) / gap)
        s.carry = math.max(0, carry + distance - count * gap)
        if drift and not s.curve then
            s.tx, s.ty, s.tz = s.dx / distance, s.dy / distance, s.dz / distance
        end
        -- A valid sample can span several ticks. The speed and time limits in
        -- sample() bound this loop; a one-tick cap would cut off the start of the path.
        for i = 1, count do
            local offset = i * gap - carry
            local u = math.min(1, offset / distance)
            local age = s.dt * (1 - u)
            local elapsed = math.floor(age / FRAMES) * FRAMES
            local phase, life = Emitter.inner_phase(age - elapsed)
            if max_life then life = math.min(life, max_life) end
            local x, y, z
            if s.curve then
                x, y, z, s.tx, s.ty, s.tz = s.curve:sample(u)
            else
                x, y, z = s.x - s.dx * (1 - u), s.y - s.dy * (1 - u), s.z - s.dz * (1 - u)
            end
            if compact then
                local rel = math.atan2(s.tz, s.tx) - math.rad(TheCamera.heading)
                local down = math.cos(rel) * math.sin(math.rad(TheCamera.pitch))
                local angle = -math.deg(math.atan2(down, math.sin(rel)))
                local variation = ((s.seed + math.floor((s.travelled + offset) / gap + .5) * 7) % 11) / 10
                if add(s, Emitter.compact, s.time - elapsed, math.min(C.compact.lifetime, life) * (.66 + .34 * variation),
                    x, y, z, 0, 0, 0, u, nil, nil, angle) == false then break end
            else
                if add(s, phase, s.time - elapsed, life, x, y, z, 0, 0, 0, u,
                    drift and s.travelled + offset or nil, drift and age - elapsed or nil) == false then break end
            end
        end
        -- A full budget cannot reopen inside this synchronous inner run.
        -- Carry and travelled still include the whole chord. Scatter runs
        -- separately so its random sequence advances even on a full tick.
        s.travelled = s.travelled + distance
    end

    local function outer(s, u, life, x, y, z, vx, vy, vz, rotation, tile)
        local back = 1 - u
        local elapsed = math.floor(s.dt * back / FRAMES) * FRAMES
        if s.curve then
            local px, py, pz, tx, ty, tz = s.curve:sample(u)
            local velocity = s.curve.length / s.dt * C.outer.velocity_scale
            x, y, z, vx, vy, vz = s.curve:release(tx, ty, tz, velocity, x, y, z, vx, vy, vz)
            x, y, z = px + x, py + y, pz + z
        else
            local inherit = C.outer.velocity_scale / s.dt
            x, y, z = s.x - s.dx * back + x, s.y - s.dy * back + y, s.z - s.dz * back + z
            vx, vy, vz = vx + s.dx * inherit, vy + s.dy * inherit, vz + s.dz * inherit
        end
        add(s, Emitter.outer, s.time - elapsed, life, x, y, z, vx * s.tick, vy * s.tick, vz * s.tick,
            nil, nil, nil, rotation, tile)
    end

    local function sample(s)
        local inst = s.inst
        local visual = inst._visual
        local x, y, z = visual.Transform:GetWorldPosition()
        -- A late muzzle height sets the plane for a fixed-height shot. It
        -- must not draw a vertical stroke or consume the launch particles.
        local dx, dy, dz = x - s.x, C.fixed_height and 0 or y - s.y, z - s.z
        local visible = visual.entity:IsVisible()
        local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
        local valid = visible and s.visible and s.dt > 0 and s.dt <= MAX_SAMPLE_DT
            and distance <= Limits.max_speed * s.dt + C.interpolation_slack
        s.x, s.y, s.z, s.visible = x, y, z, visible
        Emitter.move(s, math.max(1, inst._size:value()))
        if not valid then
            -- Do not bridge teleports, hidden segments or stale network samples.
            s.carry, s.scatter.left, s.scatter.skipped = 0, nil, true
            s.path:reset()
        elseif distance > C.movement_epsilon then
            if s.on_motion then s.on_motion(inst, s.time, x, y, z, dx, dy, dz) end
            s.dx, s.dy, s.dz = dx, dy, dz
            local previous
            s.curve, previous = s.path:step(x, y, z, dx, dy, dz, distance, s.dt)
            return distance, previous
        else
            s.path:reset()
        end
    end

    local function update(s)
        local now = GetTime()
        -- A replicated projectile gets its transform after the dirty event.
        -- Anchor the first render sample even if the sim clock hasn't advanced.
        if s.on_launch and s.inst then
            local visual = s.inst._visual
            s.x, s.y, s.z = visual.Transform:GetWorldPosition()
            s.visible = visual.entity:IsVisible()
            s.on_launch(s.inst, now, s.x, s.y, s.z)
            s.on_launch = nil
        end
        -- PostUpdate can see an interpolated position before the simulation clock
        -- advances. Keep the last sampled endpoint AND the sub-spacing remainder.
        if now == s.time then return end
        s.last_time, s.dt, s.time = s.time, now - s.time, now
        s.ambient, s.tick = Glow.ambient_floor(), TheSim:GetTickTime()
        local distance, previous
        if s.inst then distance, previous = sample(s) end
        if s.inst and s.on_sample then s.on_sample(s, now, distance) end
        advance(s, previous)
        if distance then
            local length = s.curve and s.curve.length or distance
            local gap, max_life, accents = C.inner.spacing, nil, true
            if density then gap, max_life, accents = density(s.inst, length, s.dt) end
            inner(s, length, gap, max_life)
            if accents then
                scatter(s.scatter, s.inst.GUID, s.dx / distance, s.dy / distance, s.dz / distance,
                    length, outer, s, nil, nil, s.scale)
            else
                s.scatter.left, s.scatter.skipped = nil, true
            end
        elseif not s.inst and #s.parts == 0 then
            s.fx:Remove()
            return
        end
        Emitter.redraw(s, now)
    end

    local function start(s)
        local fx = Emitter.start(s)
        s.fx = fx
        fx:ListenForEvent("onremove", function()
            for _, p in ipairs(s.parts) do Budget.remove(p) end
            Emitter.stop(s)
        end)
        fx:ListenForEvent("onremove", function() fx:Remove() end, TheWorld)
        EmitterManager:AddEmitter(fx, nil, function() update(s) end)
    end

    function M.attach(inst, on_motion, on_launch, on_sample)
        local visual = inst._visual
        local x, y, z = visual.Transform:GetWorldPosition()
        local s = {
            inst = inst, x = x, y = y, z = z, time = GetTime(), visible = visual.entity:IsVisible(),
            scale = math.max(1, inst._size:value()), parts = {}, free = {}, scatter = {}, carry = 0,
            path = Path.new(true, C), seed = inst.GUID, travelled = 0, on_motion = on_motion, on_launch = on_launch,
            on_sample = on_sample,
        }
        start(s)
        inst:ListenForEvent("onremove", function() s.inst = nil end)
    end

    local function burst_point(s, _, life, x, y, z, vx, vy, vz, rotation, tile)
        add(s, Emitter.outer, s.time, life, s.x + x, s.y + y, s.z + z,
            vx * s.tick, vy * s.tick, vz * s.tick, nil, nil, nil, rotation, tile)
    end

    function M.burst(x, y, z, heading, scale, emit)
        if not Budget.can_emit(nil, C.outer.particles) then return end
        local s = {x = x, y = y, z = z, time = GetTime(), scale = scale, parts = {}, free = {},
            ambient = Glow.ambient_floor(), tick = TheSim:GetTickTime()}
        start(s)
        emit(heading, scale, burst_point, s)
    end

    return M
end
