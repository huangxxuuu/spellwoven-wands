-- A single client clock drives the four ground fields. The server publishes
-- stage changes alongside the existing actions, never one event per mote.
local C = require("nw/constants/visuals/field_stages")
local Layers = require("nw/painted_layers")
local Glow = require("nw/projectile_glow")
local M = {}
local phases = {}
for key, code in pairs(C.phase) do phases[code] = key == "finish" and "end" or key end
local banks={moon_fall="nw_moon_fall_layers",deer_decoy="nw_deer_decoy_layers",
    shock_ring="nw_shock_ring_layers",vortex="nw_vortex_layers"}

local function rig(id)
    if id=="moon_fall" then return require("nw/moon_fall_vfx") end
    if id=="deer_decoy" then return require("nw/deer_decoy_vfx") end
    if id=="shock_ring" then return require("nw/shock_ring_vfx") end
    if id=="vortex" then return require("nw/vortex_vfx") end
end

function M.new(id, source)
    return {id=id, inst=source, rig=rig(id), ink=Layers.new(banks[id],source)}
end

function M.draw(s, x, y, z, now, ambient)
    local ink = s.ink
    ink:begin(x, y, z, now, ambient)
    s.rig.draw(s, ink)
    ink:finish()
end

-- The original 16 deer poses live on the replicated anchor. Keep its
-- light override and animation untouched, masking only the local viewer.
local function mask_deer(s,value)
    if s.mask==value then return end
    local anim=s.inst.AnimState
    -- Read the unmasked colour so fading never multiplies the previous frame.
    if s.mask and s.mask<1 then anim:OverrideMultColour() end
    if value<1 then
        local r,g,b,a=anim:GetMultColour()
        anim:OverrideMultColour(r,g,b,a*value)
    end
    s.mask=value
end

local function update(s, now, ambient)
    local inst = s.inst
    local seq = inst._nw_stage_seq:value()
    if seq == 0 then return end
    if s.seq ~= seq then
        s.phase = phases[inst._nw_stage_phase:value()]
        s.duration = inst._nw_stage_duration:value()
        s.radius, s.size = inst._nw_stage_radius:value(), inst._nw_stage_size:value()
        if not s.phase or s.radius<=0 or s.size<=0 or s.duration<=0 then return end
        s.seed = inst._nw_stage_seed:value()
        s.seq, s.changed, s.at = seq, now, inst._nw_stage_age:value()
    end
    if not inst.entity:IsVisible() then
        if s.id=="deer_decoy" then
            s.strength,s.dark_since,s.dark_from=nil,nil,nil
            mask_deer(s,0)
        end
        s.ink:clear()
        return
    end
    local x, y, z = inst.Transform:GetWorldPosition()
    if s.id=="deer_decoy" then mask_deer(s,Glow.strength_at(s,x,y,z,now,ambient)) end
    s.elapsed = math.max(0, now-s.changed)
    s.age = s.at+s.elapsed
    M.draw(s,x,y,z,now,ambient)
end

local function detach(s)
    if s.closed then return end
    s.closed = true
    s.ink:clear()
    if s.mask and s.mask<1 and s.inst:IsValid() then s.inst.AnimState:OverrideMultColour() end
    s.inst:RemoveEventCallback("onremove",s.onremove)
    s.inst._nw_field_layers = nil
    local pool = s.pool
    local last = pool[#pool]
    pool[s.index], last.index = last, s.index
    pool[#pool] = nil
    if #pool == 0 then
        pool.task:Cancel()
        pool.world:RemoveEventCallback("onremove",pool.close)
        pool.world._nw_field_layers = nil
    end
end

local function tick(world)
    local pool = world._nw_field_layers
    if not pool then return end
    local now, ambient = GetTime(), Glow.ambient_floor()
    for i=#pool,1,-1 do
        local s = pool[i]
        if s.inst:IsValid() then update(s,now,ambient) else detach(s) end
    end
end

function M.attach(inst, id)
    if TheNet:IsDedicated() then return end
    if inst._nw_field_layers then return inst._nw_field_layers end
    local pool = TheWorld._nw_field_layers
    if not pool then
        pool = {world=TheWorld, task=TheWorld:DoPeriodicTask(FRAMES,tick,0)}
        pool.close = function() while #pool>0 do detach(pool[#pool]) end end
        TheWorld._nw_field_layers = pool
        TheWorld:ListenForEvent("onremove",pool.close)
    end
    local s = M.new(id,inst)
    if id=="deer_decoy" then
        -- Suppress one-frame flashes before the initial position arrives.
        mask_deer(s,0)
    end
    s.pool, s.index = pool, #pool+1
    pool[s.index], inst._nw_field_layers = s, s
    s.onremove = function() detach(s) end
    -- The host can show an impact immediately. Replicas wait for the next
    -- render sample, after all net fields and the position have arrived.
    s.refresh = function() update(s,GetTime()) end
    inst:ListenForEvent("onremove",s.onremove)
    return s
end

return M
