local D=require("nw/definitions").spells
local Position=require("nw/position_spells")
local Curse=require("nw/curse")
local Copy=require("nw/util").copy
local Target=require("nw/targeting")
local actors={}
local function actor(x,player)
    local e={valid=true,x=x,z=0,components={locomotor={},combat={},health={IsDead=function() return false end}},
        tags={player=player},events={},entity={SetParent=function() end}}
    function e:IsInLimbo() return false end
    function e:SetDuration(t) self.duration=t end
    function e:AttachMark(target) self.parent=target end
    function e:IsValid() return self.valid end
    function e:GetCurrentPlatform() return self.platform end
    function e:HasTag(tag) return self.tags[tag] end
    function e:HasAnyTag(...)
        for _,k in ipairs({...}) do if self.tags[k] then return true end end
        return false
    end
    function e:ListenForEvent(evt,fn,source)
        local events=(source or self).events
        events[evt]=events[evt] or {}
        table.insert(events[evt],{self,fn})
    end
    function e:push(evt)
        for _,pair in ipairs(self.events[evt] or {}) do
            if pair[1]==self or pair[1].valid then pair[2]() end
        end
    end
    function e:Remove() assert(self.valid);self.valid=false;self:push("onremove") end
    function e:DoTaskInTime(t,fn) self.delay=t;self.run=fn end
    e.Transform={GetWorldPosition=function() return e.x,0,e.z end,
        SetPosition=function(_,px,y,pz) e.x,e.z=px,pz end}
    e.Physics={Teleport=e.Transform.SetPosition}
    e.components.combat.CanTarget=function() return true end
    actors[#actors+1]=e
    return e
end
function SpawnPrefab(id)
    if id=="nw_elemental_hit_fx" or id=="nw_swap_ripple" or id=="nw_recall_flash" or id=="nw_curse_echo" then return end
    assert(id=="nw_curse_mark" or id=="nw_return_anchor")
    return actor(0)
end
Vector3=function(x,y,z) return {x=x,y=y,z=z} end
local a,b,mob=actor(0,true),actor(8,true),actor(5)
local shot={p=D.swapper,owner=a}
mob.components.locomotor=nil
Position.swap(shot,mob)
assert(not shot.swapped and a.x==0 and mob.x==5)
mob.components.locomotor={}
mob.x=13
Position.swap(shot,mob);Position.swap(shot,mob)
assert(shot.swapped and a.x==13 and mob.x==0)

Position.flashback(a,D.flashback,a.x,a.z)
local old=actors[#actors]
a.x=4;Position.flashback(a,D.flashback,a.x,a.z)
local newer=actors[#actors]
assert(old.valid and newer~=old and newer.delay==3)
a.x=30;old.run()
assert(a.x==13 and not old.valid and newer.valid)
newer.run()
assert(a.x==4 and not newer.valid)
for _,evt in ipairs({"ms_playerdespawnanddelete","ms_playerdespawnandmigrate"}) do
    Position.flashback(a,D.flashback,a.x,a.z)
    local anchor=actors[#actors]
    a:push(evt);assert(not anchor.valid)
end

local bonus=0
Target.damage=function(owner,target,amount,flags,p)
    assert(owner==a and target==mob and p.id=="cursed_orb" and p._nw_root=="next")
    bonus=bonus+amount
end
local function hit(owner,id,fraction,harmless)
    local p=Copy(D[id]);p.flags={harmless=harmless};p.effect_scale=fraction;p._nw_root="next"
    Curse.contact({owner=owner,p=p},mob,0,0)
end
hit(a,"cursed_orb")
local previous=mob._nw_curses[a]
hit(a,"cursed_orb",.6);hit(b,"cursed_orb")
assert(not previous.valid and mob._nw_curses[a].delay==4)
hit(a,"heal_bolt");hit(a,"spark",1,true)
assert(bonus==0 and mob._nw_curses[a])
hit(a,"spark");hit(a,"spark")
assert(math.abs(bonus-15.6)<.001 and mob._nw_curses[b] and not mob._nw_curses[a])
mob._nw_curses[b].run();assert(not mob._nw_curses)
hit(a,"cursed_orb");a:push("death");assert(not mob._nw_curses)
print("Position and curse: mobile targets, expiry, ownership and single follow-up")
