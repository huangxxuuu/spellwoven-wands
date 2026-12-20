-- Transient indexes for a player's journal. Saved summaries and wand records
-- remain independent from the damage clock and ranking order.
local C = require("nw/constants/journal")
local copy = require("nw/util").copy
local M = {metrics=copy(C.metrics), windows=copy(C.windows)}
local CAPACITY = C.max_window * C.bucket_rate
local COUNT = C.leaders_per_metric

function M.reset(journal)
    journal._tick, journal._sequence = nil, 0
    journal._ticks, journal._buckets = {}, {}
    journal._starts, journal._sums = {}, {}
end

-- Only nonempty ticks occupy the ring. Each window has its own cursor so
-- expired values are subtracted in chronological order, once per window.
local function advance(journal, tick)
    local previous, sequence = journal._tick, journal._sequence
    local ticks, buckets = journal._ticks, journal._buckets
    local starts, sums = journal._starts, journal._sums
    if not previous or tick < previous or tick-previous >= CAPACITY then
        sequence = 0
        for _, seconds in ipairs(M.windows) do
            starts[seconds], sums[seconds] = 1, 0
        end
    else
        for _, seconds in ipairs(M.windows) do
            local until_tick = tick - seconds*C.bucket_rate
            local start, sum = starts[seconds], sums[seconds]
            while start <= sequence do
                local slot = (start-1) % CAPACITY + 1
                if ticks[slot] > until_tick then break end
                sum = math.max(0, sum-buckets[slot])
                start = start+1
            end
            starts[seconds], sums[seconds] = start, sum
        end
    end
    local slot = sequence % CAPACITY + 1
    ticks[slot], buckets[slot] = tick, 0
    journal._tick, journal._sequence, journal._slot = tick, sequence+1, slot
end

function M.damage(journal, now, amount)
    local tick = math.floor(now*C.bucket_rate + C.tick_epsilon)
    if tick ~= journal._tick then advance(journal, tick) end
    local slot, buckets, sums = journal._slot, journal._buckets, journal._sums
    buckets[slot] = buckets[slot] + amount
    for _, seconds in ipairs(M.windows) do
        sums[seconds] = sums[seconds] + amount
    end
    return sums
end

local function insert(leaders, wands, metric, direction, uid)
    local score = wands[uid].stats[metric] * direction
    local i = #leaders+1
    while i > 1 do
        local other = leaders[i-1]
        local previous = wands[other].stats[metric] * direction
        if previous > score or previous == score and other < uid then break end
        if i <= COUNT then leaders[i] = other end
        i = i-1
    end
    if i <= COUNT then leaders[i] = uid end
end

function M.rank(journal, row)
    local id, wands = row.wand_uid, journal.wands
    local previous = wands[id]
    wands[id] = row
    local keep = {}
    for metric, direction in pairs(M.metrics) do
        local leaders = journal.leaders[metric] or {}
        if not previous then
            -- All retained wands have already competed for these positions.
            insert(leaders, wands, metric, direction, id)
        elseif previous.stats[metric] ~= row.stats[metric] then
            -- A former leader can lose its place. Reconsider the other
            -- retained wands for this metric, including those outside its top.
            leaders = {}
            for uid in pairs(wands) do insert(leaders, wands, metric, direction, uid) end
        end
        journal.leaders[metric] = leaders
        for _, uid in ipairs(leaders) do keep[uid] = true end
    end
    for uid in pairs(wands) do if not keep[uid] then wands[uid] = nil end end
end

return M
