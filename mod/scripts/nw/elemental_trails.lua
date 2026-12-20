local Target = require("nw/targeting")
local Journal = require("nw/journal_damage")
local Contacts = require("nw/elemental_contacts")
local Soil = require("nw/elemental_soil")
local Fog = require("nw/constants/dark_fog").sources
local Trail = require("nw/constants/modifiers").effects.elemental_trails
local M = {}

local WIDTH = Contacts.width
local CELL = 4
local MAX_SPAN = 2.4
local INTERVAL = .1
local EPSILON = .00001
local QUERY_RADIUS = CELL / math.sqrt(2) + MAX_SPAN / 2 + WIDTH + Contacts.max_radius


function M.enabled(flags)
    return flags and (flags.fire_trail or flags.water_trail or flags.lightning_trail)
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
            DoDeltaMoistureToEntity(e, Soil.amount())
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
    Soil.refresh(pool.wet_tiles, world.components.farming_manager, now, EPSILON)
    local members = {}
    for key, cell in pairs(pool.cells) do
        if not Contacts.collect(cell, members, now, QUERY_RADIUS) then pool.cells[key] = nil end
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
        Contacts.append(cell, segment)
        if waters_soil then Soil.cover(pool.wet_tiles, path, segment, ex, ez, now) end
        add_visual(pool, path, state.owner, mask, sx, sz, ex, ez, now)
    end
end

return M
