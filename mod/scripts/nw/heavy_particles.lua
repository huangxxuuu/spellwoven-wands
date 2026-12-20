-- Random draws are confined
-- to one shot and one layer, never touching the simulation's random stream.
local C = require("nw/constants/visuals/heavy_vfx")
local Stage = require("nw/flight_stage")
local M = {}
local salts = {ash=311,chip=739,echo=81,ember=527}
local function random(state)
    state.rng = (state.rng * 48271) % 2147483647
    return state.rng / 2147483647
end

function M.stage(age)
    return Stage.at("heavy",age)
end

local function scatter(kind, state, frame, u, life, level)
    local cfg, size = C[kind], frame.size
    -- Only the live renderer consumes the sample synchronously. Callers
    -- which keep samples get distinct tables by default.
    local e = frame.reuse_events and state.event or {}
    if frame.reuse_events then state.event=e end
    e.u=u
    if kind=="echo" then
        -- The afterimage is a frozen earlier pose, anchored in world space.
        local born = frame.time - (1-u)*frame.dt
        -- A multi-tick sample can cross a fracture threshold. Only walk the
        -- phase back when the local clock agrees with the replicated stage.
        if level==M.stage(frame.time) then level=M.stage(born) end
        e.angle = (level-1)*36 + math.floor((born%C.period)*30)
        return e
    end
    local side = (random(state)-.5) * (kind=="chip" and .60 or .31) * size
    local lateral = (random(state)-.5) * (kind=="chip" and 1.7 or .8)
    e.x,e.z = -frame.dz*side,frame.dx*side
    e.vx,e.vz = -frame.dz*lateral,frame.dx*lateral
    if kind=="chip" then
        e.angle = 1 + math.floor(random(state)*4)
        e.y = (.36*random(state)-.22)*size
        e.vy = .22 + .84*random(state)
    else
        local is_ash = kind=="ash"
        e.y = (random(state)-.5)*(is_ash and .24 or .51)*size
        e.vy = (random(state)-.35)*(is_ash and .67 or 1.8)
        e.angle = 360*random(state)
        e.lifetime = math.max(.01,life*cfg.flight_fraction*(.78+.22*random(state)))
    end
    return e
end

-- A fractional gap is carried across samples. Cap distance sampling at an
-- independent per-layer rate so speed modifiers don't turn rocks into a wall.
function M.trail(kind, frame, spawn, spacing, life)
    if frame.distance <= .000001 then return end
    local state, cfg = frame.state, C[kind]
    local stage = frame.stage or M.stage(frame.time)
    state.rng = state.rng or (frame.seed+salts[kind])%2147483646+1
    local factor = kind=="echo" and 1 or kind=="ash" and (1.31-.14*stage) or 1.75-.31*stage
    local gap = math.max((spacing or cfg.spacing)*factor*frame.size,frame.speed/cfg.rate)
    local left = state.left or gap*(.54+.28*random(state))
    while left <= frame.distance+.000001 do
        local u = math.min(1,left/frame.distance)
        spawn(scatter(kind,state,frame,u,life or cfg.lifetime,stage))
        left = left + gap*(kind=="echo" and 1 or .77+.46*random(state))
    end
    state.left = math.max(.000001,left-frame.distance)
end

function M.burst(kind, seed, size, spawn, life, stage, limit)
    local state = {rng=(seed+salts[kind])%2147483646+1}
    local cfg = C[kind]
    local strength = C.burst_strength[stage] or C.burst_strength[3]
    -- Distribute a reduced batch over the whole circle, not just its first arc.
    local count = math.min(math.floor(cfg.burst_count*strength),limit or math.huge)
    local phase = random(state)*2*math.pi
    local width = math.sqrt(size)
    for i=1,count do
        local a = phase+(i+.6*random(state))*2*math.pi/count
        local x,z = math.cos(a),math.sin(a)
        local speed = (kind=="chip" and 2.25 or kind=="ash" and 1.18 or 1.74)*(1+.91*random(state))*width*strength
        local e = {u=1,x=.19*x*size,z=.19*z*size,vx=x*speed,vz=z*speed,
            y=(random(state)-.54)*.34*width}
        if kind=="chip" then
            e.vy = 1.1+2.9*random(state)
            e.angle = 1+math.floor(random(state)*4)
            e.lifetime = life or cfg.burst_lifetime
        else
            e.vy = kind=="ash" and .68*random(state)-.56 or 2.6*random(state)-1
            e.angle = random(state)*360
            e.lifetime = math.max(.01,(life or cfg.lifetime)*(.78+.22*random(state)))
        end
        spawn(e)
    end
end
return M
