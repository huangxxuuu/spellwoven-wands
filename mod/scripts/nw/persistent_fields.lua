local Copy=require("nw/util").copy
local Components=require("nw/spell_components")
local M={}
local Players=require("nw/player_lookup")
function M.is(id)
    return Components.of({id=id}).permanent==true
end
function M.userid(e)
    return e and type(e.userid)=="string" and e.userid~="" and e.userid or nil
end
function M.caster(e)
    if not require("nw/spell_effects").live(e) or e:HasTag("playerghost")
        or e.IsInLimbo and e:IsInLimbo() then return end
    if M.userid(e) and not Players.contains(e) then return end
    return e
end
local function key(owner) return M.userid(owner) or tostring(owner.GUID) end
function M.crystals(owner)
    local all=TheWorld._nw_crystal_owners or {}
    TheWorld._nw_crystal_owners=all
    local id=key(owner)
    all[id]=all[id] or {}
    owner._nw_crystals=all[id]
    return all[id]
end
function M.owner(inst)
    local data=inst._nw_stored
    local owner=inst._nw_owner
    if not owner or not owner:IsValid() then
        owner=nil
        if data.userid and data.userid~="" then
            owner=Players.find(data.userid)
        end
        inst._nw_owner=owner
    end
    if owner then
        M.crystals(owner)
        return M.caster(owner)
    end
end
-- Normal placements append. Restores can arrive in any order, including
-- duplicate legacy order numbers. Keep the public list dense and ordered.
local function after_order(list,order)
    local lo,hi=1,#list+1
    while lo<hi do
        local mid=math.floor((lo+hi)/2)
        if list[mid]._nw_stored.order<=order then lo=mid+1 else hi=mid end
    end
    return lo
end
local function track(inst)
    local data=inst._nw_stored
    local all=TheWorld._nw_crystal_owners or {}
    TheWorld._nw_crystal_owners=all
    local id=data.userid or data.owner_key
    local list=all[id] or {};all[id]=list
    local order=data.order
    if #list==0 or list[#list]._nw_stored.order<=order then
        list[#list+1]=inst
    else
        table.insert(list,after_order(list,order),inst)
    end
    inst:ListenForEvent("onremove",function()
        if list[#list]==inst then list[#list]=nil;return end
        if list[1]==inst then table.remove(list,1);return end
        local i=after_order(list,order)-1
        while i>0 and list[i]._nw_stored.order==order do
            if list[i]==inst then table.remove(list,i);return end
            i=i-1
        end
    end)
end
function M.start(inst,data,owner,loading)
    inst._nw_stored=Copy(data)
    data=inst._nw_stored
    local c=Components.of(data.p)
    if c.store_payload then
        -- Only the small emission ledger is persisted, never closures or entities.
        inst._nw_cast_emissions=inst._nw_cast_emissions or require("nw/cast_emissions").restore(data.cast_emissions)
        data.cast_emissions=nil
    end
    data.p._nw_root=require("nw/balance_damage").root(data.p._nw_root)
    require("nw/balance_damage").tag(inst,data.p)
    require("nw/entity_limits").restore_field(inst,data.userid or data.owner_key,"permanent_fields",data.order)
    data.order=inst._nw_permanent_order or data.order
    require("nw/projectile_size").field(inst,data.p)
    inst._nw_owner=owner
    if data.neutral and not owner then
        local x,_,z=inst.Transform:GetWorldPosition()
        owner=require("nw/payload_caster").neutral(x,z);inst._nw_owner=owner
    end
    require("nw/payload_caster").retain(owner,inst)
    TheWorld._nw_placement_order=math.max(TheWorld._nw_placement_order or 0,data.order or 0)
    if not data.order then
        TheWorld._nw_placement_order=TheWorld._nw_placement_order+1
        data.order=TheWorld._nw_placement_order
    end
    if c.crystal then track(inst) end
    local function joined(_,player)
        if data.userid and player.userid==data.userid then inst._nw_owner=player;M.crystals(player) end
    end
    inst:ListenForEvent("ms_playerjoined",joined,TheWorld)
    owner=M.owner(inst)
    local fire
    if c.store_payload then
        fire=function(x,z,dx,dz,triggerer)
            local actors=require("nw/payload_caster")
            local caster=actors.resolve(triggerer) or actors.neutral(x,z)
            if not caster then return false end
            if not data.payload then return true end
            return require("nw/executor").execute(Copy(data.payload),caster,x,z,dx,dz,data.height,nil,data.p._nw_root,inst._nw_cast_emissions)
        end
    end
    if require("nw/field_motion").start(inst,owner,data.p,data.dx,data.dz,data.age,data.motion)==false then return end
    require("nw/expanded_fields").start(inst,owner,data.p,data.dx,data.dz,fire,loading)
end
function M.install(inst)
    inst.OnSave=function(self,data)
        if not self._nw_stored or self._nw_spent then return end
        local saved=Copy(self._nw_stored)
        if Components.of(saved.p).store_payload then saved.cast_emissions=require("nw/cast_emissions").save(self._nw_cast_emissions) end
        saved.cleanup_absent=require("nw/permanent_motion_cleanup").elapsed(self)
        local motion=self._nw_motion
        if motion then
            saved.dx,saved.dz,saved.age=motion.dx,motion.dz,motion.age
            saved.motion=require("nw/field_motion").save(self)
        end
        if self._nw_armed_at then saved.arm_left=math.max(0,self._nw_armed_at-GetTime()) end
        data.placement=saved
    end
    inst.OnLoad=function(self,data)
        if data and data.placement then M.start(self,data.placement,nil,true) end
    end
end
function M.launch(inst,owner,p,dx,dz,height,payload)
    M.start(inst,{userid=M.userid(owner),owner_key=key(owner),neutral=owner._nw_neutral,p=p,dx=dx,dz=dz,height=height,payload=payload},owner)
end
return M
