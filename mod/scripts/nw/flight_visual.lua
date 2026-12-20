local C=require("nw/constants/visuals/flight_visual")
local Pool=require("nw/visual_pool")
local M={}
local function update(world)
    local pool=(world or TheWorld)._nw_flight_visuals
    if not pool or not TheCamera then return end
    local active=pool.items
    local camera=TheCamera.heading*DEGREES
    local pitch=math.sin(TheCamera.pitch*DEGREES)
    for i=#active,1,-1 do
        local inst=active[i]
        if not inst:IsValid() then
            active[i]=active[#active];active[#active]=nil
        else
            local rel=-inst.Transform:GetRotation()*DEGREES-camera
            if rel~=inst._nw_view or pitch~=inst._nw_pitch then
                inst._nw_view,inst._nw_pitch=rel,pitch
                local heading=math.atan2(math.cos(rel)*pitch,math.sin(rel))
                local bin=(math.floor(heading/(2*math.pi)*C.directions+.5)+(inst._nw_art_turn or 0))%C.directions
                if bin~=inst._nw_dir then
                    inst._nw_dir=bin;inst._visual.AnimState:PlayAnimation((inst._nw_dir_prefix or "dir_")..bin,true)
                end
            end
        end
    end
    if #active==0 then Pool.stop(pool) end
end
local drawn=C.drawn
function M.attach(inst,id,turn)
    inst._nw_art_turn=turn or 0
    inst._nw_dir_prefix=id=="farm_hoe" and "hoe_dir_" or nil
    local visual=inst._visual
    local anim=visual.AnimState
    anim:SetOrientation(ANIM_ORIENTATION.BillBoard)
    anim:SetBank("nw_spell_world");anim:SetBuild("nw_spell_world")
    if require("nw/arsenal").notes[id] then id="soundwave" elseif id=="fireflies" then id="bee_swarm" end
    if id=="oceanfishingrod" then
        inst._nw_dir_prefix="hook_dir_"
        anim:OverrideSymbol("body","oceanfishing_hook","hook")
        anim:OverrideSymbol("hook_line","oceanfishing_hook","line_01")
        visual.Transform:SetScale(C.hook_scale,C.hook_scale,C.hook_scale)
    elseif drawn[id] then anim:OverrideSymbol("body","nw_spell_world","body_"..id)
    else anim:OverrideSymbol("body","nw_objects",id=="spore_sentry" and "garden_thorn" or "nw_spell_"..id) end
    anim:PlayAnimation((inst._nw_dir_prefix or "dir_")..inst._nw_art_turn,true)
    local pool=TheWorld._nw_flight_visuals
    if not pool then pool=Pool.start(TheWorld,"_nw_flight_visuals",{items={}},FRAMES,update,0) end
    pool.items[#pool.items+1]=inst
end
return M
