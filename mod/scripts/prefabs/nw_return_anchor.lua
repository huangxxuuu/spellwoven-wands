local Layers=require("nw/spell_layers")
local TAU=math.pi*2

local function anchor(s)
    local x,y,z,t=s.x,s.y+.025,s.z,s.t
    if s.inst then s.u=s:progress() end
    local u=s.u or 0
    local alpha=(1-(s.fade or 0))*math.min(1,t*14)
    local peak=u>=.85
    local d=1.88
    s:draw(1,"ring_bg_360",x,y,z,d,d,.36*alpha,0)
    if u<1 then
        s:draw(2,"countdown",x,y+.008,z,d,d,alpha,0,math.floor(180*u))
    end
    local a=u*TAU
    s:draw(3,"star1",x+.46*d*math.sin(a),y+.014,z-.46*d*math.cos(a),.17,nil,
        alpha*math.min(1,(1-u)*30),0)
    s:draw(4,peak and "diamond_peak" or "diamond_idle",x,y+.18,z,
        (peak and .55 or .33)+.025*math.sin(7*t),nil,alpha)
    s:draw(5,peak and "wisp_recall" or "wisp_idle",x,y,z,peak and .56 or .29,nil,.78*alpha)
    for i=1,3 do
        local f=(t*.65+i/3)%1
        local angle=i*TAU/3+t*.6
        s:draw(5+i,"star"..i,x+.32*math.cos(angle),y+f*1.26,z+.32*math.sin(angle),
            .098,nil,alpha*math.sin(math.pi*f),nil,nil,true)
        if peak then
            local r=(1-u)/.15
            s:draw(8+i,"arc"..i,x+r*.65*math.cos(angle),y+.03,z+r*.65*math.sin(angle),
                .63*r,nil,alpha,90-math.deg(angle),nil,true)
        end
    end
end

-- Fallback distances for targets without usable visual bounds.
local sizeHeight={tiny=2.2,small=3.15,med=4.95,large=8.2}
local upright={x=0,y=1,z=0}
local prefabHeight={
    nw_target_dummy=1.45,
    punchingbag=3.95,punchingbag_lunar=3.95,punchingbag_shadow=3.95,nw_spell_punchingbag=3.95,
    tallbird=5.9,spiderqueen=4.5,klaus=5.7,
    bearger=9.95,mutatedbearger=9.95,toadstool=10.1,toadstool_dark=10.1,
    deerclops=12.4,mutateddeerclops=12.4,
}

local function markHeight(target)
    -- Sample once on attachment so the mark stays steady as the target moves.
    local anim=target.AnimState
    if anim and anim.GetVisualBB then
        -- The bounds are signed offsets from the pivot. Use the full span.
        local _,y1,_,y2=anim:GetVisualBB()
        local height=y1 and y2 and y2-y1
        if height and height>0 and height<math.huge then
            return height*.95
        end
    end
    local height=prefabHeight[target.prefab]
    if height then return height end
    if target:HasTag("player") then
        local rider=target.components.rider
        return rider and rider:IsRiding() and 5.25 or 3.35
    end
    -- Only use the size class. The third return (low/high) can change
    -- with flight, water and the availability of an electrocution state.
    local _,size=GetCombatFxSize(target)
    return sizeHeight[size] or sizeHeight.small
end

local function attachMark(inst,target)
    inst.entity:SetParent(target.entity)
    inst.Transform:SetPosition(0,0,0)
    inst._markHeight:set(markHeight(target))
end

local function curse(s)
    if not s.markHeight then
        if not s.inst or not s.inst.entity:GetParent() then return end
        local height=s.inst._markHeight:value()
        if height<=0 then return end
        s.markHeight=height
    end
    -- Stay centred over the root even at a steep camera pitch. Moving in
    -- the camera's up direction preserves the target's depth and scale.
    local up=TheCamera and TheCamera.camera_up or upright
    local h,t=s.markHeight,s.t
    local x,y,z=s.x+up.x*h,s.y+up.y*h,s.z+up.z*h
    local a=math.min(1,t*10)*(1-(s.fade or 0))
    local w=.79+.046*math.sin(5*t)
    s:draw(1,math.sin(t*5)>0 and "mark_ring_1" or "mark_ring_2",
        x,y,z,w,nil,a,nil,math.floor(7*t)%32)
    s:draw(2,"mark_eye",x,y,z,.224,nil,a)
end

local function echo(s)
    local u=s.t/.28
    local x,y,z=s.x,s.y,s.z
    s:draw(1,u<.32 and "echo_flash" or "echo_burst",x,y,z,1.21+1.18*u,nil,1-u^3)
    for i=1,6 do
        local a=i*TAU/6
        local key=(i%2==0 and "shard" or "wisp")..(i%3==0 and 2 or 1)
        s:draw(1+i,key,x+1.2*u*math.cos(a),y+u*math.sin(a),z+.38*u*math.sin(a*2),
            .19,nil,1-u,nil,math.floor(i*5+12*u)%32,true)
    end
end

local function swap(s)
    local u=s.t/.44
    local x,y,z=s.x,s.y+.025,s.z
    s:draw(1,u<.4 and "swap_ring_a" or "swap_ring_b",x,y,z,.52+1.64*(1-(1-u)^2),nil,1-u*u,0)
    s:draw(2,"swap_wisps",x,y+.41+u,z,.58,nil,.83*(1-u))
    s:draw(3,"swap_fade",x,y+.52+.45*u,z,.8+.72*u,nil,.61*math.sin(math.pi*u))
end

local function recall(s)
    local u=s.t/.34
    s:draw(1,"teleport_ring",s.x,s.y+.02,s.z,2.16-1.58*u,nil,1-u*u,0)
    s:draw(2,"teleport_flash",s.x,s.y+.77,s.z,1.25+.5*u,nil,1-u)
end

local function marker(name,bank,render,life,fade,dependencies)
    return Prefab(name,function()
        local inst=CreateEntity()
        inst.entity:AddTransform()
        if render==anchor then inst.entity:AddAnimState() end
        inst.entity:AddNetwork()
        inst.entity:SetCanSleep(false)
        inst:AddTag("FX");inst:AddTag("NOCLICK");inst.persists=false
        if render==anchor then Layers.clock(inst,bank)
        elseif render==curse then
            inst._markHeight=net_float(inst.GUID,"nw_curse_mark.height")
            if TheWorld.ismastersim then inst.AttachMark=attachMark end
        end
        inst.entity:SetPristine()
        Layers.attach(inst,bank,render,fade)
        if life and TheWorld.ismastersim then inst:DoTaskInTime(life,inst.Remove) end
        return inst
    end,{Asset("ANIM","anim/"..bank..".zip")},dependencies)
end

return marker("nw_return_anchor","nw_flashback_layers",anchor,nil,.16,{"nw_recall_flash"}),
    marker("nw_curse_mark","nw_cursed_orb",curse,nil,.12,{"nw_curse_echo"}),
    marker("nw_curse_echo","nw_cursed_orb",echo,.28),
    marker("nw_swap_ripple","nw_swapper",swap,.44),
    marker("nw_recall_flash","nw_flashback_layers",recall,.34)
