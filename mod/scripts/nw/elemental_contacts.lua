-- Broad phase for swept elemental trails. Only reject disjoint intervals.
-- The first exact contact in each element still comes from the original
-- segment order, including the swap-removal order at expiry.
local Target = require("nw/targeting")
local MAX_RADIUS = require("nw/constants/projectile_runtime").collision.max_target_radius
local WIDTH = .35
local EXCLUDE = { "INLIMBO", "FX", "DECOR", "playerghost" }
local GROUP_SIZE = 16
local M = {width = WIDTH, max_radius = MAX_RADIUS}

local function touches(segment, x, z, radius)
    local ox, oz = x - segment.x, z - segment.z
    local t = math.clamp((ox * segment.dx + oz * segment.dz) / segment.length_sq, 0, 1)
    return (ox - t * segment.dx)^2 + (oz - t * segment.dz)^2 <= radius^2
end

M.touches = touches

function M.append(cell, segment)
    local list = cell.segments
    list[#list+1] = segment
    -- A cell with no visitors can shrink and refill between two queries.
    local group = cell.groups and cell.groups[math.ceil(#list / GROUP_SIZE)]
    if group then group.last = nil end
    if not cell.next_expiry or segment.expires < cell.next_expiry then
        cell.next_expiry = segment.expires
    end
end

local function expire(cell, now)
    if cell.next_expiry and now < cell.next_expiry then return end
    local list, next_expiry = cell.segments, math.huge
    for i = #list, 1, -1 do
        local expires = list[i].expires
        if expires <= now then
            -- A swap changes just the destination group. The tail group
            -- also sees a different last index when the list shrinks.
            local group = cell.groups and cell.groups[math.ceil(i / GROUP_SIZE)]
            if group then group.last = nil end
            list[i] = list[#list]
            list[#list] = nil
        elseif expires < next_expiry then
            next_expiry = expires
        end
    end
    cell.next_expiry = next_expiry
end

-- Endpoints never move after append. Keep the bounds of complete groups
-- until an expiry swaps a different segment into one of their slots.
local function rebuild(group, list, first, last)
    local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
    local common = list[first].flags
    for i = first, last do
        local seg = list[i]
        local x, z, dx, dz = seg.x, seg.z, seg.dx, seg.dz
        x0, z0 = math.min(x0, x, x+dx), math.min(z0, z, z+dz)
        x1, z1 = math.max(x1, x, x+dx), math.max(z1, z, z+dz)
        if seg.flags ~= common then common = nil end
    end
    group.x0, group.z0, group.x1, group.z1 = x0, z0, x1, z1
    group.first, group.last, group.common = first, last, common
end

local function bounds(cell)
    local list, groups = cell.segments, cell.groups or {}
    cell.groups = groups
    local count = 0
    local fire, water, shock = false, false, false
    for first = 1, #list, GROUP_SIZE do
        local last = math.min(#list, first + GROUP_SIZE - 1)
        count = count + 1
        local group = groups[count]
        if not group then group = {}; groups[count] = group end
        if group.last ~= last then rebuild(group, list, first, last) end
        -- Keep flags live, even if another mod edits a descriptor in place.
        if not (fire and water and shock) then
            for i = first, group.common and first or last do
                local f = list[i].flags
                fire = fire or f.fire_trail
                water = water or f.water_trail
                shock = shock or f.lightning_trail
            end
        end
    end
    for i = #groups, count+1, -1 do groups[i] = nil end
    return groups, fire, water, shock
end

local function contact(list, first, last, e, x, z, radius, hit, fire, water, shock)
    for i = first, last do
        local segment = list[i]
        local flags = segment.flags
        local burn = fire and flags.fire_trail
        local wet = water and flags.water_trail
        local stun = shock and flags.lightning_trail
        if (burn or wet or stun) and touches(segment, x, z, radius)
            and (not flags.targets or Target.allowed(segment.owner, e, flags)) then
            hit = hit or {}
            if burn then hit.fire = segment; fire = false end
            if wet then hit.water = true; water = false end
            if stun then hit.shock = true; shock = false end
            if not (fire or water or shock) then break end
        end
    end
    return hit, fire, water, shock
end

function M.collect(cell, members, now, query_radius)
    expire(cell, now)
    local segments = cell.segments
    if #segments == 0 then return false end
    local groups, has_fire, has_water, has_shock
    local dense = #segments >= 2 * GROUP_SIZE
    if not dense then cell.groups = nil end
    for _, e in ipairs(TheSim:FindEntities(cell.x, 0, cell.z, query_radius, nil, EXCLUDE)) do
        if Target.valid(e) and not e:IsAsleep() then
            local hit, c = members[e], e.components
            local fire = (c.health or c.burnable) and not (hit and hit.fire)
            local water = c.moisture and not (hit and hit.water)
            local shock = e.sg and (c.health or c.locomotor) and not (hit and hit.shock)
            if dense and (fire or water or shock) then
                if not groups then groups, has_fire, has_water, has_shock = bounds(cell) end
                fire, water, shock = fire and has_fire, water and has_water, shock and has_shock
            end
            if fire or water or shock then
                local x, _, z = e.Transform:GetWorldPosition()
                local radius = WIDTH + math.min(MAX_RADIUS, e:GetPhysicsRadius(0))
                if groups then
                    -- Pad the broad phase only. Exact radius and projection
                    -- arithmetic below are identical for grazing contacts.
                    local pad = radius + .00001
                    for i = 1, #groups do
                        local g = groups[i]
                        if x >= g.x0-pad and x <= g.x1+pad and z >= g.z0-pad and z <= g.z1+pad then
                            hit, fire, water, shock = contact(segments, g.first, g.last, e, x, z, radius,
                                hit, fire, water, shock)
                            if not (fire or water or shock) then break end
                        end
                    end
                else
                    hit = contact(segments, 1, #segments, e, x, z, radius, hit, fire, water, shock)
                end
                if hit then members[e] = hit end
            end
        end
    end
    return true
end

return M
