-- Moisture is per path and per tile. The renderer can coalesce a line,
-- while gameplay retains its original coverage, period and expiry.
local Contacts = require("nw/elemental_contacts")
local WIDTH = Contacts.width
local Trail = require("nw/constants/modifiers").effects.elemental_trails
local M = {}
local touches = Contacts.touches

function M.amount()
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

function M.cover(tiles, path, segment, ex, ez, now)
    local map = TheWorld.Map
    local tx0, tz0 = map:GetTileCoordsAtPoint(math.min(segment.x, ex) - WIDTH, 0, math.min(segment.z, ez) - WIDTH)
    local tx1, tz1 = map:GetTileCoordsAtPoint(math.max(segment.x, ex) + WIDTH, 0, math.max(segment.z, ez) + WIDTH)
    local w, h = map:GetSize()
    for tz = math.max(0, tz0), math.min(h - 1, tz1) do
        for tx = math.max(0, tx0), math.min(w - 1, tx1) do
            local key = tz * w + tx
            local tile = tiles[key]
            local x, z
            if tile then
                x, z = tile.x, tile.z
            else
                local _
                x, _, z = map:GetTileCenterPoint(tx, tz)
            end
            if touches_tile(segment, x, z) then
                if not tile then
                    tile = { x = x, z = z, sources = {}, next_due = now }
                    tiles[key] = tile
                end
                local source = tile.sources[path]
                if not source or source.expires <= now then
                    source = { next_water = now }
                    tile.sources[path] = source
                end
                source.expires = segment.expires
                tile.next_due = math.min(tile.next_due, source.next_water, source.expires)
            end
        end
    end
end

function M.refresh(tiles, farm, now, epsilon)
    for key, tile in pairs(tiles) do
        -- Extending an expiry may wake a tile early. It must never postpone
        -- an existing path's pulse or the arrival of a new source.
        if now + epsilon >= tile.next_due then
            local pulses, due = 0, math.huge
            for path, source in pairs(tile.sources) do
                if source.expires <= now then
                    tile.sources[path] = nil
                else
                    if now + epsilon >= source.next_water then
                        source.next_water = now + Trail.water.interval
                        pulses = pulses + 1
                    end
                    due = math.min(due, source.next_water, source.expires)
                end
            end
            tile.next_due = due
            if farm and pulses > 0 then
                farm:AddSoilMoistureAtPoint(tile.x, 0, tile.z, pulses * M.amount())
            end
            if not next(tile.sources) then tiles[key] = nil end
        end
    end
end

return M
