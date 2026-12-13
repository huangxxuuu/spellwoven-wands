-- Replicate only the two changes of appearance, including for a late observer.
-- Staged damage shares the animation clock, independent of client rendering.
local stages = require("nw/constants/visuals/flight_stages")
local M = {thresholds = stages}

function M.at(id, age)
    local t = stages[id]
    if not t then return 0 end
    local clock = (age or 0) + .000001
    return clock >= t[2] and 3 or clock >= t[1] and 2 or 1
end

function M.stage_damage(base, growth, phase)
    -- Only scale the growth component; flat damage bonuses apply once.
    if phase==1 or not growth then return base end
    return base + (phase==2 and growth*(15/31) or growth)
end

function M.update(inst, shot)
    local phase = M.at(shot.fx_stages, shot.age)
    if phase ~= shot.fx_stage then
        shot.fx_stage = phase
        inst._nw_fx_stage:set(phase)
    end
end

return M
