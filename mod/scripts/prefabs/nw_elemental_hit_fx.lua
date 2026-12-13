local C=require("nw/constants/prefabs").elemental_hit
local Elemental=require("nw/constants/native").elemental
local Flight=require("nw/elemental_flight")
local VFX=require("nw/flight_vfx")
local Glow=require("nw/projectile_glow")
local assets={Asset("ANIM","anim/nw_elemental_flight.zip"),Asset("ANIM","anim/nw_heavy_orb.zip"),
    Asset("ANIM","anim/nw_end_beam_head.zip")}
for _,style in ipairs(VFX.list) do assets[#assets+1]=Asset("ANIM","anim/"..style.bank..".zip") end
local arrow_assets={Asset("IMAGE","fx/pixel.tex"),Asset("SHADER","shaders/vfx_particle_add.ksh")}
local LIFETIME=Elemental.clip_frames/Elemental.frame_rate
local names={"fire","frost","arrow","heavy","scatter",
    "gust","spore_ball","flint_lance","slime","grow_orb","heal_bolt","star_vortex",
    "glass_disc","land_hook","tri_electric","end_beam","soundwave","bee_swarm","fireflies",
    "cursed_orb","swapper"}
local codes={}
for code,id in ipairs(names) do codes[id]=code end
local scale=C.scale

local function fn()
    local inst=CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddNetwork()
    inst.entity:SetCanSleep(false)
    inst:AddTag("FX");inst:AddTag("NOCLICK")
    inst.persists=false
    inst._kind=net_byte(inst.GUID,"nw_elemental_hit.kind","nw_elemental_hitdirty")
    inst._height=net_float(inst.GUID,"nw_elemental_hit.height","nw_elemental_hitdirty")
    inst._size=net_float(inst.GUID,"nw_elemental_hit.size","nw_elemental_hitdirty")
    inst._heading=net_float(inst.GUID,"nw_elemental_hit.heading","nw_elemental_hitdirty")
    inst._nw_fx_detail=net_byte(inst.GUID,"nw_elemental_hit.detail","nw_elemental_hitdirty")
    inst.entity:SetPristine()

    local visual,started,direction,animation,task
    local positioned=TheWorld.ismastersim
    local function refresh()
        if TheNet:IsDedicated() then return end
        local id=names[inst._kind:value()]
        if not id then return end
        local style=VFX.by_id[id]
        -- On remote clients the dirty event may precede the initial transform.
        -- Detached particles must start at the contact, never at map origin.
        if (style or id=="heavy" or id=="end_beam") and not positioned then return end
        local now=GetTime()
        started=started or now
        local age=math.max(0,now-started)
        if age>=LIFETIME-Elemental.expiry_epsilon then
            if visual then visual:Hide() end
            if task then task:Cancel();task=nil end
            return
        end
        if not visual then
            visual=CreateEntity()
            visual.entity:AddTransform();visual.entity:AddAnimState()
            visual.entity:SetCanSleep(false)
            visual.entity:SetParent(inst.entity)
            visual:AddTag("FX");visual:AddTag("NOCLICK");visual.persists=false
            local bank=style and style.bank or id=="end_beam" and "nw_end_beam_head" or "nw_elemental_flight"
            visual.AnimState:SetBank(bank)
            visual.AnimState:SetBuild(bank)
            visual.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
            visual.AnimState:SetLightOverride(1)
            task=inst:DoPeriodicTask(1/Elemental.frame_rate,refresh)
        end
        visual.Transform:SetPosition(0,inst._height:value(),0)
        if style then
            VFX.impact(inst,visual,style,now,age)
            return
        end
        if id=="end_beam" then
            require("nw/beam_visual").contact(inst,visual,age)
            return
        end
        if id=="heavy" then
            if not animation then
                animation=id
                require("nw/heavy_vfx").impact(inst,visual)
            end
            Glow.update(visual)
            return
        end
        local profile=Elemental.profiles[id]
        local size=math.max(1,inst._size:value())*scale[profile.head or id]
        visual.Transform:SetScale(size,size,size)
        if id=="arrow" then
            -- Only the first replicated contact creates a crescent. Camera
            -- rotation and subsequent dirty notifications just refresh the ink.
            if not animation then require("nw/arrow_vfx").impact(inst,visual) end
            Glow.update(visual)
        end
        local face=Flight.direction(inst._heading:value(),id)
        if face~=direction or id~=animation then
            direction,animation=face,id
            if profile.tint then visual.AnimState:SetMultColour(unpack(profile.tint)) end
            local clip=profile.head or id
            visual.AnimState:PlayAnimation(clip.."_hit_dir_"..face)
            visual.AnimState:SetTime(age)
        end
    end
    inst:ListenForEvent("onremove",function()
        if task then task:Cancel();task=nil end
        if visual and visual:IsValid() then visual:Remove() end
    end)
    if not TheWorld.ismastersim then
        inst:ListenForEvent("nw_elemental_hitdirty",refresh)
        inst:DoTaskInTime(0,function() positioned=true;refresh() end)
        return inst
    end
    function inst:SetImpact(id,height,size,heading,detail)
        self._height:set(height)
        self._size:set(size)
        self._heading:set(heading)
        self._nw_fx_detail:set(detail or 0)
        self._kind:set(codes[Flight.resolve(id)] or 0)
        refresh()
    end
    inst:DoTaskInTime(LIFETIME,inst.Remove)
    return inst
end

local function arrow_impact_fn()
    return require("nw/arrow_vfx").create_impact()
end
local dependencies={"nw_arrow_impact_emitter","nw_heavy_emitter"}
return Prefab("nw_elemental_hit_fx",fn,assets,dependencies),
    Prefab("nw_arrow_impact_emitter",arrow_impact_fn,arrow_assets)
