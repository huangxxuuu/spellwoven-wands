local Stages=require("nw/field_stages")
local assets={Asset("ANIM","anim/nw_field_stages.zip")}
for _,id in ipairs({"guard_ring","moon_fall","shock_ring","deer_decoy"}) do
    assets[#assets+1]=Asset("ANIM","anim/nw_"..id.."_layers.zip")
end
local function make(name,id)
    return Prefab(name,function()
        local inst=CreateEntity()
        inst.entity:AddTransform();inst.entity:AddAnimState();inst.entity:AddNetwork()
        inst.entity:SetCanSleep(false)
        inst:AddTag("FX");inst:AddTag("NOCLICK")
        if id then Stages.setup(inst,id,true)
        else
            inst.AnimState:SetBank(Stages.bank);inst.AnimState:SetBuild(Stages.bank)
            inst.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
        end
        inst.entity:SetPristine()
        if id then Stages.attach(inst,id) end
        if not TheWorld.ismastersim then return inst end
        inst.persists=false
        function inst:SetStage(field,phase,size,radius,count,age,seed,duration,first_loss)
            Stages.effect_state(self,field,phase,size,radius,count,age,seed,duration,first_loss)
            self:DoTaskInTime(Stages.duration(field,phase=="shatter" and "end" or phase),self.Remove)
        end
        return inst
    end,assets)
end
return make("nw_field_stage_fx"),make("nw_guard_stage_fx","guard_ring"),make("nw_vital_stage_fx","vital_ring"),
    make("nw_moon_fall_stage_fx","moon_fall"),make("nw_shock_ring_stage_fx","shock_ring"),
    make("nw_deer_decoy_stage_fx","deer_decoy")
