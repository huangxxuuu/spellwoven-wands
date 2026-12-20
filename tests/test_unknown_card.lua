local next_id,observed=0,0
TheWorld={ismastersim=true,components={nw_identity={
    Next=function() next_id=next_id+1;return "n:"..next_id end,
    Observe=function() observed=observed+1 end}}}
local function noop() end
Asset=noop
MakeInventoryPhysics=noop
MakeInventoryFloatable=noop
Prefab=function(name,fn) return {fn=fn} end
package.loaded["nw/ground_card"]={assets=function() return {} end,show=noop}
package.loaded["nw/recycle_mark"]={attach=noop}
net_ushortint=function()
    local n
    return {value=function() return n end,set=function(_,v) assert(v>=0 and v<=65535);n=v end}
end
CreateEntity=function()
    local tags={}
    local inst={entity={AddTransform=noop,AddAnimState=noop,AddNetwork=noop,SetPristine=noop},components={}}
    function inst:AddTag(tag) tags[tag]=true end
    function inst:HasTag(tag) return tags[tag] end
    function inst:RemoveTag(tag) tags[tag]=nil end
    function inst:AddComponent(key)
        self.components[key]={SetOnDeStack=function(c,fn) c.split=fn end,
            GetGrandOwner=noop,ChangeImageName=noop,SetName=noop}
    end
    return inst
end
local create=require("prefabs/nw_spellcard").fn
local a,b=create(),create()
a:OnLoad({spell_id="unknown_future",source="gift",card_uid="retained"})
assert(a._spell:value()==0 and a:HasTag("nw_unknown_card"))
assert(not a:stackable_CanStackWithFn(b) and a:displaynamefn()~=b:displaynamefn())
local high,seen=next_id,observed
assert(a:GetCardUID()=="retained" and next_id==high and observed==seen,"read mutated identity")
a.components.stackable.split(b,a)
assert(b._spell:value()==0 and b:GetCardUID()~=a:GetCardUID() and b.source==a.source)
assert(not a:stackable_CanStackWithFn(b))
local save={}
a:OnSave(save)
assert(save.spell_id=="unknown_future" and save.card_uid=="retained" and save.source=="gift")
b:OnLoad(save)
assert(b._spell:value()==0 and b.spell_id==save.spell_id)
b:OnLoad({spell_id="target_players_all",source="old",card_uid="known"})
assert(not b:HasTag("nw_unknown_card") and b.spell_id=="target_players_other" and b:GetCardUID()=="known")
print("unknown loose cards: preserve ID, identity, split, no stacking, and known legacy migration")
