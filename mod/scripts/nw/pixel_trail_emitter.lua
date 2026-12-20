-- Each trail has its own native channels, age envelopes and light-level cache.
-- Only the full-brightness bank is allocated on a normal daytime shot.
local Limits = require("nw/spell_limits")

-- Samples in the same tick are already at different ages when first drawn.
-- Shift the curves once, so adding a new pixel never advances its neighbours.
local function interpolate(a, b, time)
    local u, values = (time - a[1]) / (b[1] - a[1]), {}
    for j, v in ipairs(a[2]) do values[j] = v + (b[2][j] - v) * u end
    return values
end

local function slice(points, start, finish)
    local result = {}
    finish = finish or 1
    for i = 2, #points do
        local a, b = points[i-1], points[i]
        if b[1] > start then
            if #result == 0 then result[1] = {0, interpolate(a, b, start)} end
            if b[1] >= finish then
                result[#result+1] = {1, b[1] == finish and b[2] or interpolate(a, b, finish)}
                break
            end
            result[#result+1] = {(b[1] - start) / (finish - start), b[2]}
        end
    end
    return result
end

return function(C)
    local M = {levels = 6}
    -- A one-shot contact effect only needs the detached-particle channel.
    local rate = C.inner and C.inner.age_steps / C.inner.lifetime
    local count = rate and math.min(C.inner.age_steps, math.floor(FRAMES * rate) + 1) or 0
    local drift = C.inner and C.inner.drift
    local outer = drift and count * 2 or count
    M.outer = outer
    M.drift_offset = count

    local phases = {[outer] = C.outer}
    local last = outer
    if C.compact then
        last = outer + 1
        M.compact, phases[last] = last, C.compact
    end
    for _, layer in ipairs(C.extra or {}) do
        last = last + 1
        phases[last] = layer
    end
    -- Painted ribbons can have several independently tinted edges. Append
    -- sub-frame channels after all primary layers so their indices stay fixed.
    local slices, capacities = {}, {}
    for i = outer, last do
        local layer = phases[i]
        if layer.age_steps then
            local rate = layer.age_steps / layer.lifetime
            local steps = math.min(layer.age_steps - 1, math.floor(FRAMES * rate + .5))
            -- A bin receives only one age interval per frame, even when
            -- several missed frames are deposited at once. Allow bend slack.
            local per_bin = math.ceil(1.2*(Limits.max_speed + C.interpolation_slack/FRAMES)/rate/layer.spacing)
            capacities[i] = math.min(layer.particles, per_bin*(math.ceil(layer.lifetime/FRAMES)+1))
            slices[i] = {first = last, rate = rate, steps = steps}
            for step = 1, steps do
                local start = step / layer.age_steps
                last = last + 1
                phases[last] = {
                    lifetime = layer.lifetime * (1 - start), drag = layer.drag,
                    texture = layer.texture, shader = layer.shader, sort_offset = layer.sort_offset,
                    particles = capacities[i], radius = layer.radius,
                    colour = slice(layer.colour, start), scale = slice(layer.scale, start),
                }
            end
        end
    end
    function M.age_phase(i, age)
        local row = slices[i]
        local step = math.min(row.steps, math.floor(age * row.rate + .5))
        if step > 0 then i = row.first + step end
        return i, phases[i].lifetime
    end
    M.last = last
    for i = 0, count - 1 do
        local start = (i + .5) / C.inner.age_steps
        local lifetime = C.inner.lifetime * (1 - start)
        local per_tick = math.ceil((Limits.max_speed + C.interpolation_slack / FRAMES) / rate / C.inner.spacing)
        local function phase(from, to, duration)
            return {
                lifetime = duration, drag = 0, sort_offset = C.inner.sort_offset,
                particles = math.min(C.inner.particles, per_tick * (math.ceil(duration / FRAMES) + 1)),
                colour = slice(C.inner.colour, from, to), scale = slice(C.inner.scale, from, to),
            }
        end
        if drift then
            -- Native motion is fixed at birth. Hand the same point to
            -- a second channel once, matching both envelopes at the handoff.
            local split = start + drift.delay / C.inner.lifetime
            phases[i] = phase(start, split, drift.delay)
            phases[i + count] = phase(split, 1, lifetime - drift.delay + drift.linger)
            phases[i + count].drag = drift.drag
        else
            phases[i] = phase(start, 1, lifetime)
        end
        phases[i].total = lifetime
    end

    function M.inner_phase(age)
        local i = math.min(count - 1, math.floor(math.max(0, age) * rate))
        return i, phases[i].total
    end

    local manager, textures, colours, scales
    local unit_sizes

    local function colour_envelope(i, level)
        local bank = colours[level]
        if not bank then bank = {}; colours[level] = bank end
        if bank[i] then return bank[i] end
        local name = C.prefix .. "_pixels_colour_" .. i .. "_" .. level
        local points, strength = {}, 1 - level / M.levels
        for j, key in ipairs(phases[i].colour) do
            local c = key[2]
            points[j] = {key[1], {c[1], c[2], c[3], c[4] * strength}}
        end
        manager:AddColourEnvelope(name, points)
        bank[i] = name
        return name
    end

    local function set_size(effect, scale)
        -- Every new bank starts at unit scale. Native envelopes belong to
        -- the current manager, while radius also depends on the speed cap.
        if scale == 1 and unit_sizes and unit_sizes.speed == Limits.max_speed then
            for i = 0, last do
                effect:SetScaleEnvelope(i, unit_sizes.names[i])
                effect:SetRadius(i, unit_sizes.radii[i])
            end
            return
        end
        local unit = scale == 1 and {names={}, radii={}, speed=Limits.max_speed} or nil
        local suffix = string.format("%.6g", scale)
        for i = 0, last do
            local phase = phases[i]
            local name = C.prefix .. "_pixels_scale_" .. i .. "_" .. suffix
            if not scales[name] then
                local points = {}
                for j, key in ipairs(phase.scale) do
                    points[j] = {key[1], {key[2][1] * scale, key[2][2] * scale}}
                end
                manager:AddVector2Envelope(name, points)
                scales[name] = true
            end
            effect:SetScaleEnvelope(i, name)
            local radius = Limits.max_speed * (phase.lifetime + FRAMES) + C.interpolation_slack
            if not C.inner then
                radius = 2 * phase.radius * scale
            elseif i == outer then
                radius = radius + Limits.max_speed * phase.velocity_scale * phase.lifetime
                    + 1.2 * (phase.drift_min + phase.drift_range) * math.sqrt(scale) + phase.turn_drift
            elseif drift and i >= count and i < outer then
                radius = radius + Limits.max_speed * drift.delay
                    + 2.6 * drift.speed * math.sqrt(scale) * (phase.lifetime + FRAMES)
            end
            local width = 0
            for _, key in ipairs(phase.scale) do width = math.max(width, key[2][1], key[2][2]) end
            radius = radius + width * scale
            effect:SetRadius(i, radius)
            if unit then unit.names[i], unit.radii[i] = name, radius end
        end
        if unit then unit_sizes = unit end
    end

    function M.create_emitter()
        if manager ~= EnvelopeManager then
            manager, textures, colours, scales = EnvelopeManager, {}, {}, {}
            unit_sizes = nil
        end
        local fx = CreateEntity()
        fx.entity:AddTransform()
        fx.entity:SetCanSleep(false)
        fx:AddTag("FX")
        fx:AddTag("NOCLICK")
        fx.persists = false

        local effect = fx.entity:AddVFXEffect()
        effect:InitEmitters(last + 1)
        for i = 0, last do
            local phase = phases[i]
            local texture = phase.texture or C.texture
            textures[texture] = textures[texture] or resolvefilepath(texture)
            effect:SetRenderResources(i, textures[texture], phase.shader or C.shader)
            effect:SetMaxNumParticles(i, capacities[i] or phase.particles)
            effect:SetMaxLifetime(i, phase.max_lifetime or phase.lifetime)
            effect:SetColourEnvelope(i, colour_envelope(i, 0))
            effect:SetRotationStatus(i, true)
            effect:SetFollowEmitter(i, phase.follow == true)
            effect:SetDragCoefficient(i, phase.drag)
            effect:SetUVFrameSize(i, 1 / (phase.uv_cols or 1), 1 / (phase.uv_rows or 1))
            effect:SetBlendMode(i, BLENDMODE.Premultiplied)
            effect:EnableBloomPass(i, false)
            effect:SetSortOrder(i, 0)
            effect:SetSortOffset(i, phase.sort_offset)
        end
        set_size(effect, 1)
        return fx
    end

    -- Native size envelopes affect a whole channel. After a replicated
    -- size correction, keep fading points on their birth-size channels.
    local function bank_key(s, level, size)
        if size and size ~= s.initial_scale then return size.."/"..level end
        return level
    end

    local function bank(s, level, size)
        local key = bank_key(s, level, size)
        local b = s.banks[key]
        if b then return b end
        -- SpawnPrefab initializes the native render node before any particles are added.
        local fx = SpawnPrefab(C.prefab)
        fx.Transform:SetPosition(s.x, s.y, s.z)
        local effect = fx.VFXEffect
        if level ~= 0 then
            for i = 0, last do effect:SetColourEnvelope(i, colour_envelope(i, level)) end
        end
        size = size or s.scale
        if size ~= 1 then set_size(effect, size) end
        b = {fx = fx, effect = effect, cursors = {}, size = size}
        s.banks[key] = b
        return b
    end

    function M.start(s)
        s.banks, s.initial_scale = {}, s.scale
        return bank(s, 0).fx
    end

    function M.move(s, scale)
        for key, b in pairs(s.banks) do
            if C.preserve_scale and key ~= 0 and b.size ~= scale and (b.expires or 0) <= s.time then
                b.fx:Remove()
                s.banks[key] = nil
            else
                b.fx.Transform:SetPosition(s.x, s.y, s.z)
                if not C.preserve_scale and scale ~= s.scale then set_size(b.effect, scale) end
            end
        end
        s.scale = scale
    end

    function M.stop(s)
        for level, b in pairs(s.banks) do
            if level ~= 0 and b.fx:IsValid() then b.fx:Remove() end
        end
    end

    local function submit(effect, s, p)
        -- Keep the selected atlas frame and rotation on lighting/curve replays.
        if p.u_frame ~= nil then
            effect:AddRotatingParticleUV(p.phase, p.lifetime,
                p.x - s.x, p.y - s.y, p.z - s.z, p.vx, p.vy, p.vz,
                p.rotation or 0, p.spin or 0, p.u_frame, p.v_frame or 0)
            return
        end
        effect:AddRotatingParticle(p.phase, p.lifetime,
            p.x - s.x, p.y - s.y, p.z - s.z, p.vx, p.vy, p.vz, p.rotation or 0, p.spin or 0)
    end

    function M.add(s, p)
        if C.preserve_scale then p.birth_size = s.scale end
        if p.level == M.levels then return end
        local b = bank(s, p.level, p.birth_size)
        if p.birth_size then b.expires = math.max(b.expires or 0, p.expires) end
        if p.born < s.time - .000001 then
            b.cursors[p.phase], s.dirty = false, true
        elseif b.cursors[p.phase] == nil then
            submit(b.effect, s, p)
        end
    end

    function M.refresh(s, p, level)
        -- A false cursor marks a channel to rebuild, including a channel now empty.
        if p.level < M.levels then s.banks[bank_key(s,p.level,p.birth_size)].cursors[p.phase] = false end
        local resize = p.layer and p.layer.follow and p.birth_size ~= s.scale
        if resize then p.birth_size = s.scale end
        if (level ~= p.level or resize) and level < M.levels then
            local b = bank(s, level, p.birth_size)
            b.cursors[p.phase] = false
            if p.birth_size then b.expires = math.max(b.expires or 0, p.expires) end
        end
        p.level, s.dirty = level, true
    end

    -- Replay only affected channels in birth order. Moving between levels must
    -- preserve drift, lifetime and the age already spent in darkness.
    function M.redraw(s, now)
        if not s.dirty then return end
        s.dirty = nil
        for _, b in pairs(s.banks) do
            for i in pairs(b.cursors) do b.effect:ClearAllParticles(i) end
        end
        for _, p in ipairs(s.parts) do
            local b, i = s.banks[bank_key(s,p.level,p.birth_size)], p.phase
            if b and b.cursors[i] ~= nil then
                local cursor = b.cursors[i]
                if cursor and p.born > cursor then b.effect:FastForward(i, p.born - cursor) end
                b.cursors[i] = p.born
                submit(b.effect, s, p)
            end
        end
        for _, b in pairs(s.banks) do
            for i, cursor in pairs(b.cursors) do
                if cursor and now > cursor then b.effect:FastForward(i, now - cursor) end
                b.cursors[i] = nil
            end
        end
    end

    return M
end
