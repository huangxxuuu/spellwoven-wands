local C = require("nw/constants/visuals/arrow_vfx")
local Particles = require("nw/arrow_particles")
local Flight = require("nw/elemental_flight")
local emitter = require("nw/pixel_trail_emitter")
local pixels = require("nw/pixel_trail")
local trail = pixels(C, emitter(C), Particles.scatter, Particles.density, Particles.drift)
local impact = {
    prefix = "nw_arrow_impact", prefab = "nw_arrow_impact_emitter",
    texture = C.texture, shader = C.shader, outer = C.impact,
    max_sample_frames = C.max_sample_frames, interpolation_slack = C.interpolation_slack,
}
local flash = pixels(impact, emitter(impact))
local M = {create_emitter = trail.create_emitter, create_impact = flash.create_emitter}

function M.tint(visual)
    visual.AnimState:SetMultColour(unpack(C.head_mult))
    visual.AnimState:SetAddColour(unpack(C.head_add))
end

function M.attach(inst)
    if TheNet:IsDedicated() or inst._nw_arrow_vfx then return end
    inst._nw_arrow_vfx = true
    -- Keep the original inked, 128-direction head and its six-frame clock.
    Flight.attach(inst, "arrow", true)
    inst._visual.Transform:SetScale(C.head_scale, C.head_scale, C.head_scale)
    M.tint(inst._visual)
    trail.attach(inst, Flight.face_trail, not TheWorld.ismastersim and Flight.face_launch or nil)
end

function M.impact(inst, visual)
    M.tint(visual)
    visual.AnimState:SetScale(C.impact.ink_scale, C.impact.ink_scale)
    local x, y, z = inst.Transform:GetWorldPosition()
    flash.burst(x, y + inst._height:value(), z, inst._heading:value(),
        math.max(1, inst._size:value()), Particles.burst)
end

return M
