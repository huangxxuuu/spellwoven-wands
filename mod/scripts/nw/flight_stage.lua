-- Replicate only the two changes of appearance, including for a late observer.
-- Staged damage shares the animation clock, independent of client rendering.
local stages = require("nw/constants/visuals/flight_stages")
local growth_weights = require("nw/constants/projectiles").growth_weights
local M = {thresholds = stages}

function M.phase(t, age)
    local clock = (age or 0) + .000001
    return clock >= t[2] and 3 or clock >= t[1] and 2 or 1
end
function M.at(id, age)
    local t=stages[id]
    return t and M.phase(t,age) or 0
end

function M.stage_damage(base, growth, phase, weights)
    -- Only scale the growth component; flat damage bonuses apply once.
    return base + (growth or 0)*(weights or growth_weights)[phase]
end

function M.damage(params,p,age,base)
    if p.flags.harmless then return 0 end
    local growth=p.growth_damage or base*(params.legacy_growth or 0)
    return M.stage_damage(base,growth,M.phase(params.times,age),params.weights)
end

function M.update(inst, shot)
    local phase = M.at(shot.fx_stages, shot.age)
    if phase ~= shot.fx_stage then
        shot.fx_stage = phase
        inst._nw_fx_stage:set(phase)
    end
end

return M
