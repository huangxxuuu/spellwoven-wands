local C = require("nw/constants/visuals/spark_vfx_trail")
local Emitter = require("nw/spark_vfx_emitter")
local scatter = require("nw/spark_vfx_scatter")
local trail = require("nw/pixel_trail")(C, Emitter, scatter)
local M = {create_emitter = Emitter.create_emitter}

function M.attach(inst)
    if TheNet:IsDedicated() or inst._nw_spark_vfx_trail then return end
    local visual = inst._visual
    local r, g, b, mix = unpack(C.head_tint)
    visual.AnimState:SetMultColour(1 - mix, 1 - mix, 1 - mix, 1)
    visual.AnimState:SetAddColour(r * mix, g * mix, b * mix, 0)
    inst._nw_spark_vfx_trail = true
    trail.attach(inst)
end

return M
