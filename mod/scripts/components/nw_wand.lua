local C=require("nw/constants/wands")
local U = require("nw/util")
local Generator = require("nw/generator")
local Compiler = require("nw/compiler")
local Balance = require("nw/balance")
local Projection = require("nw/wand_projection")
local Status = require("nw/cast_status")
local Updates = require("nw/wand_updates")
local Save = require("nw/wand_save")
local Identity = require("nw/card_identity")
local Wand = Class(function(self, inst)
    self.inst = inst
    self.data = nil
    self.last_time = GetTime()
end)
-- Project the clock for action picking. Compiler owns the draw cursor and
-- copies the discard pile; neither projection nor preview advances the wand.
local function mana_at(d,dt)
    return math.min(d.stats.mana_max,d.runtime.mana+dt*d.stats.mana_regen)
end
local function compile_at(d,mana)
    for _,card in ipairs(d.cards) do
        if card and not Identity.valid(card.card_uid) then return nil,"INVALID_DECK" end
    end
    if mana==d.runtime.mana then return Compiler.compile(d) end
    local view=U.shallow(d)
    view.runtime=U.shallow(d.runtime)
    view.runtime.mana=mana
    return Compiler.compile(view)
end
local function minimum_mana(plan)
    return plan.ready_min_mana or plan.mana_required
end
function Wand:ReadyPlan(mana)
    local d=self.data
    if not d then return nil,self.invalid_save and "INVALID_SAVE" or "NOT_READY" end
    if d.broken then return nil,"BROKEN" end
    local r=d.runtime
    mana=mana or r.mana
    local c=self._ready_cache
    local balanced=Balance.is_balanced()
    if not c or c.runtime~=r or c.revision~=d.config_revision or c.balanced~=balanced or mana<c.low or mana>=c.high then
        local plan,err=compile_at(d,mana)
        if plan then plan._source_runtime=r;plan._config_revision=d.config_revision;plan._balanced=balanced end
        c={runtime=r,revision=d.config_revision,balanced=balanced,low=plan and minimum_mana(plan) or math.floor(mana),
            high=plan and plan.next_afford or math.floor(mana)+1,plan=plan,err=err}
        self._ready_cache=c
    end
    return c.plan,c.err
end
local function publish(self,clock_only)
    Projection.sync(self,clock_only)
    Updates.refresh(self.inst)
end
function Wand:Sync(clock_only)
    if not self.data then return end
    local d,view=self.data,self._projection
    if not clock_only or not view or view.cards~=d.cards or view.revision~=d.config_revision then
        Identity.repair(d)
    end
    publish(self,clock_only)
end
function Wand:InitializeNew(tier, source, theme, seed)
    if self.data or self.invalid_save then return end
    local factory = require("nw/wand_factory")
    self.data = factory.build(tier, source, theme, seed or math.random(1, C.max_seed),
        theme and math.random(1,C.max_seed),math.random(0,require("nw/visual").cosmetic_rolls-1))
    self.inst.components.named:SetName(factory.name(self.data))
    self.last_time = GetTime()
    publish(self)
end
function Wand:InitializePrototype()
    if self.data or self.invalid_save then return end
    self.data = Generator.starter(math.random(0,require("nw/visual").cosmetic_rolls-1))
    self.data.stats.capacity = C.prototype.capacity
    self.data.cards = { require("nw/wand_factory").card("spark","debug"), false, false, false }
    self.data.wand_uid = require("nw/wand_factory").uid()
    self.data.source = "debug"
    self.data.runtime = Compiler.initial(self.data.cards, self.data.stats, self.data.seed)
    self.data.config_revision = 1
    self.last_time = GetTime()
    publish(self)
end
function Wand:UpdateTime()
    if not self.data then return end
    local now = GetTime()
    local dt = math.max(0, now - self.last_time)
    self.last_time = now
    local r = self.data.runtime
    r.mana = mana_at(self.data,dt)
    r.remaining_cast = math.max(0, r.remaining_cast - dt)
    r.remaining_recharge = math.max(0, r.remaining_recharge - dt)
    self:Sync(true)
end
function Wand:PreviewCast()
    local d=self.data
    if not d then return nil,self.invalid_save and "INVALID_SAVE" or "NOT_READY" end
    if d.broken then return nil,"BROKEN" end
    local plan,err=compile_at(d,mana_at(d,math.max(0,GetTime()-self.last_time)))
    -- Even nested recipe tables in a public preview must be detached.
    return U.copy(plan),err
end
function Wand:CanCast(doer,prepared,probe)
    if not self.data then return false,self.invalid_save and "INVALID_SAVE" or "NOT_READY" end
    local dt=0
    if probe then dt=math.max(0,GetTime()-self.last_time) else self:UpdateTime() end
    if self.data.broken then return false,"BROKEN" end
    if not doer or not doer:IsValid() or not doer.components.inventory
        or doer.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS) ~= self.inst
        or not doer.components.health or doer.components.health:IsDead() then return false,"NOT_OWNER" end
    local r=self.data.runtime
    if math.max(r.remaining_cast,r.remaining_recharge)-dt>C.cast.cooldown_epsilon then return false,"COOLDOWN" end
    local mana=probe and mana_at(self.data,dt) or r.mana
    local plan,err=prepared,nil
    if plan then
        if plan._source_runtime~=self.data.runtime or plan._config_revision~=self.data.config_revision
            or plan._balanced~=Balance.is_balanced() then
            return false,"STALE_CAST"
        end
        if mana<minimum_mana(plan) then return false,"NO_MANA" end
    else
        plan,err=self:ReadyPlan(mana)
        if not plan then return false,err end
    end
    if plan.projectile_count==0 then return false,Status.reason(plan) end
    if probe then return true end
    return true,nil,plan
end
function Wand:Cast(doer,pos,prepared)
    local ok,reason,plan=self:CanCast(doer,prepared)
    if not ok then return false,reason end
    if not pos or not U.finite(pos.x) or not U.finite(pos.z) then return false,"INVALID_AIM" end
    local x,_,z=doer.Transform:GetWorldPosition()
    local dx,dz=pos.x-x,pos.z-z
    local length=math.sqrt(dx*dx+dz*dz)
    if length<C.cast.min_aim_distance or length>C.cast.max_aim_distance then return false,"OUT_OF_RANGE" end
    dx,dz=dx/length,dz/length
    plan.next_state.mana=math.min(self.data.stats.mana_max,self.data.runtime.mana-plan.mana_spent)
    local mx,my,mz,source=require("nw/muzzle").origin(doer,self.data.stats.capacity,dx,dz,length,require("nw/cast_mode").enabled())
    if source=="tip" then
        -- The sampled tip can move sideways every animation frame. Aim from
        -- its cleared origin before executor adds spread/formation angles.
        -- Collision uses XZ; my remains the visual/ballistic launch height.
        local tx,tz=pos.x-mx,pos.z-mz
        local distance=math.sqrt(tx*tx+tz*tz)
        if distance>0 then dx,dz=tx/distance,tz/distance end
    end
    local result,why=require("nw/executor").execute(plan,doer,mx,mz,dx,dz,my,pos)
    if not result then
        local r=self.data.runtime
        r.remaining_cast=math.max(r.remaining_cast,C.cast.failure_cooldown)
        self.cool_total=math.max(r.remaining_cast,r.remaining_recharge)
        self:Sync(true)
        return false,why
    end
    local journal=doer.components.nw_spelljournal
    if journal then
        journal:RecordCast(self.data,plan)
        journal:ObserveWand(self.inst)
    end
    require("nw/dummy_trials").cast(doer,plan.mana_spent,GetTime())
    self.data.runtime=plan.next_state
    self.cool_total=plan.cooldown
    -- Casting replaces the runtime only. Projection still notices any edit
    -- made by a synchronous effect via the configuration revision.
    self:Sync(true)
    local sanity=doer.components.sanity
    local cost=math.max(C.cast.min_sanity_cost,plan.mana_spent/Generator.sanity_conversion_for(self.data.stats))
    if sanity and sanity.current>0 then
        local paid=math.min(sanity.current,cost)
        sanity:DoDelta(-paid)
        cost=cost-paid
    end
    local hunger=doer.components.hunger
    if Balance.is_balanced() and cost>0 and hunger and hunger.current>0 then
        hunger:DoDelta(-math.min(hunger.current,cost/C.balance.hunger_divisor))
    end
    return true
end
function Wand:SetTestLoadout(mode)
    if self.invalid_save then return false end
    self:InitializePrototype()
    local variants={spark={"spark"},double={"double","spark","arrow"},wrap={"spark","double","arrow"},fast={"speed_up","spark"}}
    if not variants[mode] then return false end
    self.data.stats.capacity=mode=="double" and C.prototype.variant_capacity.double or mode=="wrap" and C.prototype.variant_capacity.wrap or C.prototype.variant_capacity.default
    self.data.cards={}
    for i=1,self.data.stats.capacity do
        local id=variants[mode][i]
        self.data.cards[i]=id and require("nw/wand_factory").card(id,"debug") or false
    end
    self.data.runtime=Compiler.initial(self.data.cards,self.data.stats,self.data.seed)
    self.data.config_revision=(self.data.config_revision or 0)+1
    self.cool_total=0
    self.last_time=GetTime()
    self:Sync()
    return true
end
function Wand:OnSave()
    if self.invalid_save then return U.copy(self._saved_record) end
    self:UpdateTime()
    return Save.capture(self.data,self.cool_total)
end
function Wand:OnLoad(saved)
    self.data,self.cool_total=Save.restore(saved)
    self._ready_cache,self._projection=nil,nil
    self.invalid_save=self.data==nil
    if self.invalid_save then
        self._saved_record=saved==nil and {} or U.copy(saved)
        Projection.quarantine(self)
        Updates.refresh(self.inst)
        return
    end
    self._saved_record=nil
    self.last_time=GetTime()
    -- Save.restore already validated the complete layout and observed IDs.
    publish(self)
end
return Wand
