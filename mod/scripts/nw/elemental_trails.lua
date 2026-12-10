local Target = require("nw/targeting")
local Journal = require("nw/journal_damage")
local Collision = require("nw/constants/projectile_runtime").collision
local Fog = require("nw/constants/dark_fog").sources
local Trail = require("nw/constants/modifiers").effects.elemental_trails
local M = {}

local WIDTH = .35 -- Ground contact radius, in addition to the target's body radius.
local CELL = 4
local MAX_SPAN = 2.4
local INTERVAL = .1
local EPSILON = .00001
local QUERY_RADIUS = CELL / math.sqrt(2) + MAX_SPAN / 2 + WIDTH + Collision.max_target_radius
local EXCLUDE = { "INLIMBO", "FX", "DECOR", "playerghost" }

function M.enabled(flags)
    return flags and (flags.fire_trail or flags.water_trail or flags.lightning_trail)
end

local function touches(segment, x, z, radius)
    local ox, oz = x - segment.x, z - segment.z
    local t = math.clamp((ox * segment.dx + oz * segment.dz) / segment.length_sq, 0, 1)
    return (ox - t * segment.dx)^2 + (oz - t * segment.dz)^2 <= radius^2
end

local function water_amount()
    return TUNING.WATERBALLOON_ADD_WETNESS / Trail.water.balloon_divisor
end

local function crosses_box(segment, cx, cz, half_x, half_z)
    -- A line segment and a box can separate on either box axis or the segment normal.
    local dx, dz = segment.dx * .5, segment.dz * .5
    local x, z = segment.x + dx - cx, segment.z + dz - cz
    return math.abs(x) <= half_x + math.abs(dx) and math.abs(z) <= half_z + math.abs(dz)
        and math.abs(x * dz - z * dx) <= half_x * math.abs(dz) + half_z * math.abs(dx)
end

local function touches_tile(segment, x, z)
    -- Expand the square by the trail's contact radius, rounding its four corners.
    local h = TILE_SCALE * .5
    return crosses_box(segment, x, z, h + WIDTH, h) or crosses_box(segment, x, z, h, h + WIDTH)
        or touches(segment, x - h, z - h, WIDTH) or touches(segment, x + h, z - h, WIDTH)
        or touches(segment, x - h, z + h, WIDTH) or touches(segment, x + h, z + h, WIDTH)
end

local function cover_soil(tiles, path, segment, ex, ez, now)
    local map = TheWorld.Map
    local tx0, tz0 = map:GetTileCoordsAtPoint(math.min(segment.x, ex) - WIDTH, 0, math.min(segment.z, ez) - WIDTH)
    local tx1, tz1 = map:GetTileCoordsAtPoint(math.max(segment.x, ex) + WIDTH, 0, math.max(segment.z, ez) + WIDTH)
    local w, h = map:GetSize()
    for tz = math.max(0, tz0), math.min(h - 1, tz1) do
        for tx = math.max(0, tx0), math.min(w - 1, tx1) do
            local x, _, z = map:GetTileCenterPoint(tx, tz)
            if touches_tile(segment, x, z) then
                local key = tz * w + tx
                local tile = tiles[key]
                if not tile then
                    tile = { x = x, z = z, sources = {} }
                    tiles[key] = tile
                end
                local source = tile.sources[path]
                if not source or source.expires <= now then
                    source = { next_water = now }
                    tile.sources[path] = source
                end
                source.expires = segment.expires
            end
        end
    end
end

-- Coalesce only the client presentation. Each swept piece keeps its own collision and expiry.
local function publish(pool, path, line, now)
    pool.lines[path] = nil
    local remaining = line.expires - now
    if remaining > 0 then
        require("nw/elemental_trail_visual").spawn(line.ax, line.az, line.bx, line.bz, line.mask, remaining, line.owner)
    end
end

local function add_visual(pool, path, owner, mask, ax, az, bx, bz, now)
    local line = pool.lines[path]
    if line then
        local dx, dz = bx - ax, bz - az
        local lx, lz = line.bx - line.ax, line.bz - line.az
        local dot, cross = dx * lx + dz * lz, dx * lz - dz * lx
        if owner == line.owner and mask == line.mask and math.abs(ax - line.bx) < EPSILON
            and math.abs(az - line.bz) < EPSILON and dot > 0 and math.abs(cross) <= .1 * dot
            and (bx - line.ax)^2 + (bz - line.az)^2 <= MAX_SPAN^2 then
            line.bx, line.bz, line.expires = bx, bz, now + Trail.lifetime
            return
        end
        publish(pool, path, line, now)
    end
    pool.lines[path] = { ax = ax, az = az, bx = bx, bz = bz, mask = mask, owner = owner, expires = now + Trail.lifetime }
end

local function collect(cell, members, now)
    local segments = cell.segments
    for i = #segments, 1, -1 do
        if segments[i].expires <= now then
            segments[i] = segments[#segments]
            segments[#segments] = nil
        end
    end
    if #segments == 0 then return false end

    for _, e in ipairs(TheSim:FindEntities(cell.x, 0, cell.z, QUERY_RADIUS, nil, EXCLUDE)) do
        if Target.valid(e) and not e:IsAsleep() then
            local fire_target = e.components.health or e.components.burnable
            local wettable = e.components.moisture
            local shockable = e.sg and (e.components.health or e.components.locomotor)
            if fire_target or wettable or shockable then
                local x, _, z = e.Transform:GetWorldPosition()
                local radius = WIDTH + math.min(Collision.max_target_radius, e:GetPhysicsRadius(0))
                local hit = members[e]
                for _, segment in ipairs(segments) do
                    local flags = segment.flags
                    local fire = fire_target and flags.fire_trail and not (hit and hit.fire)
                    local water = wettable and flags.water_trail and not (hit and hit.water)
                    local shock = shockable and flags.lightning_trail and not (hit and hit.shock)
                    if (fire or water or shock) and touches(segment, x, z, radius)
                        and (not flags.targets or Target.allowed(segment.owner, e, flags)) then
                        if not hit then hit = {}; members[e] = hit end
                        if fire then hit.fire = segment end
                        if water then hit.water = true end
                        if shock then hit.shock = true end
                    end
                end
            end
        end
    end
    return true
end

local function apply(e, contact, previous, now)
    if contact.fire then
        contact.entered = previous and previous.entered or now
        contact.ignited = previous and previous.ignited
        local caster = contact.fire.owner
        local owner = caster and caster:IsValid() and caster or nil
        local health = e.components.health
        if health then
            contact.next_fire_damage = previous and previous.next_fire_damage or now
            if now + EPSILON >= contact.next_fire_damage then
                contact.next_fire_damage = now + Trail.fire.interval
                local damage = Trail.fire.damage * health:GetFireDamageScale()
                if damage > 0 and not e:HasTag("fireimmune") then
                    local before = health.currenthealth
                    health:DoDelta(-damage, true, "fire", nil, owner)
                    Journal.loss(owner, contact.fire, health, before)
                    if not Target.valid(e) then return end
                end
            end
        end
        if not contact.ignited and now + EPSILON >= contact.entered + Trail.fire.ignition_delay then
            contact.ignited = true
            local burnable = e.components.burnable
            if burnable and not burnable:IsBurning() then
                burnable:Ignite(true, owner)
            end
        end
    end
    if contact.water and Target.valid(e) and e.components.moisture then
        contact.next_water = previous and previous.next_water or now
        if now + EPSILON >= contact.next_water then
            contact.next_water = now + Trail.water.interval
            DoDeltaMoistureToEntity(e, water_amount())
        end
    end
    if contact.shock and Target.valid(e) then
        contact.next_shock = previous and previous.next_shock or now
        if now + EPSILON >= contact.next_shock then
            contact.next_shock = now + Trail.lightning.interval
            e:PushEventImmediate("electrocute", { duration = TUNING.ELECTROCUTE_SHORT_DURATION, noburn = true })
        end
    end
end

local function refresh(world)
    local pool = world._nw_elemental_trails
    local now = GetTime()
    for path, line in pairs(pool.lines) do publish(pool, path, line, now) end
    local farm = world.components.farming_manager
    for key, tile in pairs(pool.wet_tiles) do
        local pulses = 0
        for path, source in pairs(tile.sources) do
            if source.expires <= now then
                tile.sources[path] = nil
            elseif now + EPSILON >= source.next_water then
                source.next_water = now + Trail.water.interval
                pulses = pulses + 1
            end
        end
        if farm and pulses > 0 then
            farm:AddSoilMoistureAtPoint(tile.x, 0, tile.z, pulses * water_amount())
        end
        if not next(tile.sources) then pool.wet_tiles[key] = nil end
    end
    local members = {}
    for key, cell in pairs(pool.cells) do
        if not collect(cell, members, now) then pool.cells[key] = nil end
    end
    for e, contact in pairs(members) do
        if Target.valid(e) then apply(e, contact, pool.members[e], now) end
    end
    pool.members = members
    if next(pool.cells) == nil then
        pool.task:Cancel()
        world._nw_elemental_trails = nil
    end
end

function M.trail(path, state, ax, az, bx, bz, continuous)
    local flags = Target.flags(state.p)
    if not M.enabled(flags) or not TheWorld.ismastersim then return end
    local dx, dz = bx - ax, bz - az
    local length = math.sqrt(dx^2 + dz^2)
    if length < EPSILON or (not continuous and length > Fog.teleport_distance) then return end
    local pool = TheWorld._nw_elemental_trails
    if not pool then
        pool = { cells = {}, members = {}, lines = {}, wet_tiles = {} }
        TheWorld._nw_elemental_trails = pool
        pool.task = TheWorld:DoPeriodicTask(INTERVAL, refresh, 0)
    end
    local now = GetTime()
    local count = math.ceil(length / MAX_SPAN)
    local mask = (flags.fire_trail and 1 or 0) + (flags.water_trail and 2 or 0) + (flags.lightning_trail and 4 or 0)
    local waters_soil = flags.water_trail and TheWorld.components.farming_manager and Target.allows_category(flags, "nature")
    for i = 1, count do
        local sx, sz = ax + dx * (i - 1) / count, az + dz * (i - 1) / count
        local ex, ez = ax + dx * i / count, az + dz * i / count
        local cx, cz = math.floor((sx + ex) / (2 * CELL)), math.floor((sz + ez) / (2 * CELL))
        local key = cx .. ":" .. cz
        local cell = pool.cells[key]
        if not cell then
            cell = { x = (cx + .5) * CELL, z = (cz + .5) * CELL, segments = {} }
            pool.cells[key] = cell
        end
        local segment = {
            x = sx, z = sz, dx = ex - sx, dz = ez - sz, length_sq = (ex - sx)^2 + (ez - sz)^2,
            expires = now + Trail.lifetime, owner = state.owner, flags = flags,
            journal_id = state.p.journal_id or state.p.id,
        }
        cell.segments[#cell.segments + 1] = segment
        if waters_soil then cover_soil(pool.wet_tiles, path, segment, ex, ez, now) end
        add_visual(pool, path, state.owner, mask, sx, sz, ex, ez, now)
    end
end

return M
