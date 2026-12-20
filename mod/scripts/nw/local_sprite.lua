-- Private, unparented FX. The owner keeps the simulation coordinates and
-- age separately from the last values sent to Transform and AnimState.
local M = {}

function M.create(bank, build, ground, offset, background)
    local fx = CreateEntity()
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX")
    fx:AddTag("NOCLICK")
    fx.persists = false
    local a = fx.AnimState
    a:SetBank(bank)
    a:SetBuild(build or bank)
    a:SetOrientation(ground and ANIM_ORIENTATION.OnGround or ANIM_ORIENTATION.BillBoard)
    if offset then a:SetFinalOffset(offset) end
    if ground and ground ~= "orbit" and background ~= false then a:SetLayer(LAYER_BACKGROUND) end
    return fx
end

function M.position(part, x, y, z)
    if x ~= part.draw_x or y ~= part.draw_y or z ~= part.draw_z then
        part.fx.Transform:SetPosition(x, y, z)
        part.draw_x, part.draw_y, part.draw_z = x, y, z
    end
end

function M.place(part, x, y, z, sx, sy, ground, angle)
    local fx = part.fx
    M.position(part, x, y, z)
    if sx ~= part.sx or sy ~= part.sy then
        fx.AnimState:SetScale(sx, sy)
        part.sx, part.sy = sx, sy
    end
    if ground then
        if angle ~= nil and part.angle ~= angle then
            part.angle = angle
            fx.Transform:SetRotation(angle)
        end
    elseif angle ~= nil then
        -- Billboards use 32 painted poses. World yaw does not rotate them.
        local pose = math.floor(-angle*32/360+.5)%32
        if part.pose ~= pose then
            part.pose = pose
            fx.AnimState:SetTime((pose+.1)/30)
        end
    end
end

function M.colour(part, light, opacity, tint, brightness)
    local a = part.fx.AnimState
    if light ~= part.light then a:SetLightOverride(light);part.light = light end
    local r, g, b = 1, 1, 1
    if tint then r, g, b = tint[1], tint[2], tint[3] end
    if brightness then r, g, b = brightness*r, brightness*g, brightness*b end
    if opacity ~= part.opacity or r ~= part.red or g ~= part.green or b ~= part.blue then
        a:SetMultColour(r, g, b, opacity)
        part.opacity, part.red, part.green, part.blue = opacity, r, g, b
    end
end

return M
