local M={}

function M.run(env,GLOBAL)
    local Visual=GLOBAL.require("nw/visual")
    local wand = GLOBAL.SpawnPrefab("nw_wand")
    GLOBAL.assert(wand and wand.components.nw_wand, "NW_SMOKE: prefab failed")
    wand.components.nw_wand:InitializePrototype()
    local plan, err = wand.components.nw_wand:PreviewCast()
    GLOBAL.assert(plan and plan.projectile_count == 1, err or "NW_SMOKE: compiler failed")
    GLOBAL.assert(wand.components.inventoryitem.imagename==Visual.icon(wand._nw_look:value()),"NW_SMOKE: wand inventory art")
    local saved = wand.components.nw_wand:OnSave()
    GLOBAL.assert(saved.wand.stats.capacity == 4, "NW_SMOKE: save failed")
    for style=1,Visual.styles do
        saved.wand.appearance=Visual.appearance(saved.wand.stats,18*(style-1)+16)
        local restored=GLOBAL.SpawnPrefab("nw_wand")
        restored.components.nw_wand:OnLoad(saved)
        local look=restored._nw_look:value()
        local inv=restored.components.inventoryitem
        GLOBAL.assert(look==Visual.from_data(saved.wand) and inv.atlasname==Visual.atlas(look)
            and inv.imagename==Visual.icon(look), "NW_SHAFT: restored look/icon mismatch")
        local _,_,_,body=Visual.parts(look)
        GLOBAL.assert(body==saved.wand.appearance.body_id,"NW_SHAFT: restore lost the approved body")
        restored:Remove()
    end
    GLOBAL.print("NW_SHAFT_PASS: all nine saved styles restore their network look and inventory page")
    for code = 0, Visual.count-1 do
        Visual.apply(wand, code, "ground")
    end
    for i,length in GLOBAL.ipairs(Visual.lengths) do
        local code=(i-1)*#Visual.tails*#Visual.colors
        Visual.apply_dropped(wand,code,false)
        local hx,hy,_,head=wand.AnimState:GetSymbolPosition("head",0,0,0)
        local tx,ty,_,tail=wand.AnimState:GetSymbolPosition("tail",0,0,0)
        local gx,gy,_,grass=wand.AnimState:GetSymbolPosition("contact_grass",0,0,0)
        GLOBAL.assert(head and tail and grass and GLOBAL.math.abs(hx-tx)>.1 and hy>ty and ty>gy,
            "NW_GROUND: missing contact or incorrect lean for "..length)
        Visual.apply_dropped(wand,code,true)
        GLOBAL.assert(wand.AnimState:IsCurrentAnimation("floating_"..length),"NW_GROUND: water pose")
        GLOBAL.print("NW_GROUND_PASS:",length,hx-tx,hy-ty,gx,gy)
    end
    local visual = GLOBAL.SpawnPrefab("nw_wand_visual")
    GLOBAL.assert(visual, "NW_SMOKE: visual proxy failed")
    visual._look:set(Visual.count-1)
    GLOBAL.assert(visual._look:value() == Visual.count-1, "NW_SMOKE: look network range")
    wand._nw_capacity:set(12)
    GLOBAL.assert(wand._nw_capacity:value() == 12, "NW_SMOKE: capacity network range")
    visual:Remove()
    wand:Remove()
    for _,id in GLOBAL.ipairs(GLOBAL.require("nw/cards").order) do
        local card=GLOBAL.SpawnPrefab("nw_spellcard")
        card:SetSpell(id)
        GLOBAL.assert(card.components.inventoryitem.imagename=="nw_spell_"..id,"NW_ART: icon mismatch")
        GLOBAL.assert(card.components.inspectable.description==GLOBAL.require("nw/cards").names[id],"NW_ART: inspection must say only the name")
        local savedcard={};card:OnSave(savedcard)
        local copy=GLOBAL.SpawnPrefab("nw_spellcard");copy:OnLoad(savedcard)
        GLOBAL.assert(copy.spell_id==id,"NW_ART: spell card restore")
        copy:Remove();card:Remove()
    end
    GLOBAL.print("NW_ART_PASS: all card IDs, icons, descriptions and save/restore")
    local probe=GLOBAL.CreateEntity()
    probe.entity:AddTransform();probe.entity:AddAnimState()
    probe.AnimState:SetBank("wilson");probe.AnimState:SetBuild("wilson")
    probe.AnimState:OverrideSymbol("swap_object","nw_parts","anchor")
    for _,anim in GLOBAL.ipairs({"atk_pre","atk"}) do
        probe.AnimState:PlayAnimation(anim);probe.AnimState:SetFrame(4)
        local _,hand_y,_,found=probe.AnimState:GetSymbolPosition("swap_object",0,0,0)
        for _,capacity in GLOBAL.ipairs({4,8,12}) do
            local x,y,z,source=GLOBAL.require("nw/muzzle").origin(probe,capacity,1,0)
            -- Normal attack animations use hand height. The instant
            -- holding pose samples the actual tip on negative local Y.
            GLOBAL.assert(found and source=="hand" and y>.2 and GLOBAL.math.abs(y-hand_y)<.00001
                and x>0 and z==0,"NW_MUZZLE: native attack hand height and forward origin")
            GLOBAL.print("NW_MUZZLE_PASS:",anim,capacity,x,y,z,source)
        end
    end
    local child=GLOBAL.CreateEntity()
    child.entity:AddTransform();child.entity:AddAnimState();child.entity:AddFollower()
    child.entity:SetParent(probe.entity)
    child.Follower:FollowSymbol(probe.GUID,"swap_object",0,0,0,true)
    local function span(entity,code,pose)
        Visual.apply(entity,code,pose)
        local x,y,z,head=entity.AnimState:GetSymbolPosition("head",0,0,0)
        local tx,ty,tz,tail=entity.AnimState:GetSymbolPosition("tail",0,0,0)
        GLOBAL.assert(head and tail,"NW_HELD: missing attachment")
        return GLOBAL.math.sqrt((x-tx)^2+(y-ty)^2+(z-tz)^2)
    end
    local dropped=GLOBAL.SpawnPrefab("nw_wand")
    for i,length in GLOBAL.ipairs(Visual.lengths) do
        local code=(i-1)*#Visual.tails*#Visual.colors
        local ground=span(dropped,code,"ground")
        local held=span(child,code,"held")
        GLOBAL.assert(ground>0 and GLOBAL.math.abs(held/ground-Visual.held_multiplier)<.05,
            "NW_HELD: equipped/planted span mismatch for "..length.." ("..held..", "..ground..")")
        GLOBAL.print("NW_HELD_PASS:",length,"ground",ground,"held",held)
    end
    dropped:Remove()
    child:Remove()
    probe:Remove()
    GLOBAL.require("nw/smoke_combat").run(function(x,z)
        GLOBAL.require("nw/smoke_cardpile").run(x,z,function()
            GLOBAL.require("nw/smoke_acquisition").run(x,z,env.GetModConfigData("starting_wand") ~= false)
            GLOBAL.require("nw/smoke_firestaff").run(x,z,function()
                GLOBAL.require("nw/smoke_input").run(x,z,function()
                    GLOBAL.require("nw/smoke_perf").run(x,z,function()
                        GLOBAL.require("nw/smoke_spell_lab").run(x,z,function()
                            GLOBAL.print("NW_SMOKE_PASS: spell lab + save + combat + native input + perf + card piles")
                        end)
                    end)
                end)
            end)
        end)
    end)
end

return M
