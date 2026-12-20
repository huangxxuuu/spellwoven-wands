local C=require("nw/constants/visuals/electric_visual")
local Glow=require("nw/projectile_glow")
local M={pixels_per_unit=C.pixels_per_unit,arc_pixels=C.arc_pixels,directions=C.directions}
local TAU=2*math.pi
local HEIGHT=C.height

function M.target_height(target)
    local _,y=target.Transform:GetWorldPosition()
    local size,height
    if GetCombatFxSize then _,size,height=GetCombatFxSize(target) end
    return y+(HEIGHT[size] or C.default_target_height)*(height=="low" and C.low_height_scale or height=="high" and C.high_height_scale or 1)
end

function M.project(dx,dy,dz,heading,pitch)
    local c,s=math.cos(heading),math.sin(heading)
    return dz*c-dx*s,(dx*c+dz*s)*math.sin(pitch)-dy*math.cos(pitch)
end

function M.span(dx,dy,dz,lift,heading,pitch)
    local raised=(lift or 0)/math.max(C.minimum_projection_cosine,math.cos(pitch))
    local sx,sy=M.project(dx,dy-raised,dz,heading,pitch)
    local length=math.sqrt(sx*sx+sy*sy)
    if length<.001 then return 0,0,0,raised end
    local count=math.max(1,math.ceil(length/C.segment_length))
    local direction=math.floor(math.atan2(sy,sx)/TAU*M.directions+.5)%M.directions
    return count,length/count*M.pixels_per_unit/M.arc_pixels*C.segment_overlap_scale,direction,raised
end

local function local_fx(parent,bank,build)
    local fx=CreateEntity()
    fx.entity:AddTransform();fx.entity:AddAnimState();fx.entity:SetCanSleep(false)
    fx.entity:SetParent(parent.entity)
    fx:AddTag("FX");fx:AddTag("NOCLICK");fx.persists=false
    fx.AnimState:SetBank(bank);fx.AnimState:SetBuild(build)
    fx.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
    fx.AnimState:SetFinalOffset(C.final_offset)
    return fx
end

function M.attach(inst)
    if TheNet:IsDedicated() then return end
    local pieces,contact,chain={},nil,nil
    local positioned=TheWorld.ismastersim
    local last_target,last_anim,shape
    local born=GetTime()
    local function clear_native()
        for _,piece in ipairs(pieces) do if piece:IsValid() then piece:Remove() end end
        if contact and contact:IsValid() then contact:Remove() end
        pieces,contact,shape={},nil,nil
    end
    local function refresh()
        local step=inst._chain_step:value()
        if step~=0 then
            -- Net dirty can precede a remote proxy's initial world transform.
            -- Wait for the existing zero-delay task before drawing that chord.
            if not positioned then return end
            if not chain then
                clear_native()
                chain=require(step<0 and "nw/twin_arc_visual" or "nw/chain_visual").attach(inst)
            end
            chain.refresh()
            return
        end
        local camera=TheCamera
        local heading=(camera and camera.heading or 0)*math.pi/180
        local pitch=(camera and camera.pitch or C.camera_pitch)*math.pi/180
        local dx,dy,dz=inst._dx:value(),inst._dy:value(),inst._dz:value()
        local lift=inst._lift:value()
        -- Pieces are children of the network root. Its translation does
        -- not affect local offsets, but still affects the light at each one.
        local changed=not shape or shape.dx~=dx or shape.dy~=dy or shape.dz~=dz
            or shape.lift~=lift or shape.heading~=heading or shape.pitch~=pitch
        if changed then
            shape=shape or {}
            shape.dx,shape.dy,shape.dz=dx,dy,dz
            shape.lift,shape.heading,shape.pitch=lift,heading,pitch
            shape.count,shape.scale,shape.direction,shape.raised=M.span(dx,dy,dz,lift,heading,pitch)
        end
        local count,scale,direction,raised=shape.count,shape.scale,shape.direction,shape.raised
        local now=GetTime()
        local age=math.max(0,now-born)
        local ambient=count>0 and Glow.ambient_floor() or nil
        local alpha=math.min(1,math.max(0,(C.lifetime-age)/C.fade_time))
        for i=#pieces,count+1,-1 do
            if pieces[i]:IsValid() then pieces[i]:Remove() end
            pieces[i]=nil
        end
        for i=1,count do
            local piece=pieces[i]
            if not piece then
                piece=local_fx(inst,"nw_electric_arc","shock_fx");pieces[i]=piece
            end
            if changed then
                local t=(i-.5)/count
                piece.Transform:SetPosition(dx*t,raised+(dy-raised)*t,dz*t)
                piece.AnimState:SetScale(scale,scale)
            end
            Glow.update(piece,nil,now,ambient)
            if piece._nw_direction~=direction then
                piece._nw_direction=direction
                piece.AnimState:PlayAnimation("arc_"..direction,true)
                piece.AnimState:SetTime((age+(i%C.animation_frames)/C.animation_fps)%(C.animation_frames/C.animation_fps))
            end
            if changed or shape.alpha~=alpha then piece.AnimState:SetMultColour(1,1,1,alpha) end
        end
        shape.alpha=alpha
        local target,anim=inst._contact:value(),inst._shockanim:value()
        if target~=last_target or anim~=last_anim then
            if contact and contact:IsValid() then contact:Remove() end
            contact=nil;last_target,last_anim=target,anim
            if target and target:IsValid() and anim~="" then
                contact=local_fx(target,"shock_fx","shock_fx")
                local sx,sy,sz=target.Transform:GetScale()
                contact.Transform:SetScale(1/sx,1/sy,1/sz)
                contact.AnimState:PlayAnimation(anim)
            end
        end
        if contact and contact:IsValid() then Glow.update(contact,nil,now,ambient) end
    end
    inst:ListenForEvent("nw_arcdirty",refresh)
    inst:DoTaskInTime(0,function() positioned=true;refresh() end)
    local task=inst:DoPeriodicTask(C.refresh_period,refresh)
    inst:ListenForEvent("onremove",function()
        task:Cancel()
        clear_native()
        if chain then chain.detach() end
    end)
    return refresh
end

return M
