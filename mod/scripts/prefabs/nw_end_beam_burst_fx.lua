-- A replicated position, radius and quiet sound only. Every visible part is
-- local and can be removed along with this anchor before its natural expiry.
local C=require("nw/constants/prefabs").spell_fx
local Beam=require("nw/constants/visuals/beam_visual")
local Burst=require("nw/beam_burst")
local DEFAULT_HEIGHT=require("nw/constants/visuals/muzzle").default_height
local assets={Asset("ANIM","anim/nw_end_beam_head.zip")}

local function attach(inst)
    local state,world={},TheWorld
    local pending,timer,started
    local function clear()
        if pending then pending:Cancel();pending=nil end
        if timer then timer:Cancel();timer=nil end
        Burst.clear(state)
    end
    local function update()
        local x,_,z=inst.Transform:GetWorldPosition()
        if not Burst.draw(state,x,z,inst._radius:value(),GetTime()-started,inst,inst._height:value()) then clear() end
    end
    local function begin()
        pending=nil
        if started or not inst:IsValid() or inst._radius:value()<=0 then return end
        started=GetTime()
        timer=inst:DoPeriodicTask(Beam.frame,update)
        update()
    end
    local function schedule()
        -- Initial dirty events may precede the replicated Transform.
        if not started and not pending then pending=inst:DoTaskInTime(0,begin) end
    end
    local function detach()
        clear()
        inst:RemoveEventCallback("nw_beam_burst_dirty",schedule)
        inst:RemoveEventCallback("onremove",detach)
        world:RemoveEventCallback("onremove",detach)
    end
    inst:ListenForEvent("nw_beam_burst_dirty",schedule)
    inst:ListenForEvent("onremove",detach)
    world:ListenForEvent("onremove",detach)
    if not world.ismastersim then schedule() end
    return begin
end

local function fn()
    local inst=CreateEntity()
    inst.entity:AddTransform();inst.entity:AddSoundEmitter();inst.entity:AddNetwork()
    inst.entity:SetCanSleep(false)
    inst:AddTag("FX");inst:AddTag("NOCLICK");inst.persists=false
    inst._radius=net_float(inst.GUID,"nw_beam_burst.radius","nw_beam_burst_dirty")
    inst._height=net_float(inst.GUID,"nw_beam_burst.height","nw_beam_burst_dirty")
    inst._nw_trail_userid=net_string(inst.GUID,"nw_beam_burst.owner","nw_trailownerdirty")
    inst.entity:SetPristine()
    local begin
    if not TheNet:IsDedicated() then begin=attach(inst) end
    if TheWorld.ismastersim then
        function inst:SetRadius(radius,owner,height)
            if self._radius:value()>0 or radius<=0 then return end
            self._nw_trail_userid:set(owner and owner.userid or "")
            self._height:set(height or DEFAULT_HEIGHT)
            self._radius:set(radius)
            self.SoundEmitter:PlaySound("dontstarve/common/blackpowder_explo",nil,C.soft_blast_volume)
            if begin then begin() end
        end
        inst:DoTaskInTime(Burst.lifetime+2*Beam.frame,inst.Remove)
    end
    return inst
end

return Prefab("nw_end_beam_burst_fx",fn,assets)
