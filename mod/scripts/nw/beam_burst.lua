local Beam=require("nw/constants/visuals/beam_visual")
local C=Beam.burst
local Budget=require("nw/trail_budget")
local Glow=require("nw/projectile_glow")
local Visual=require("nw/beam_visual")
local DEFAULT_HEIGHT=require("nw/constants/visuals/muzzle").default_height
local M={lifetime=C.life}

local function spawn(clip,order)
    local fx=CreateEntity()
    fx.entity:AddTransform();fx.entity:AddAnimState();fx.entity:SetCanSleep(false)
    fx:AddTag("FX");fx:AddTag("NOCLICK");fx.persists=false
    local a=fx.AnimState
    a:SetBank(Beam.head_bank);a:SetBuild(Beam.head_bank)
    a:SetOrientation(ANIM_ORIENTATION.BillBoard)
    a:SetFinalOffset(order)
    a:PlayAnimation(clip,true)
    return {fx=fx,clip=clip}
end

local function discard(part)
    if part and part.fx and part.fx:IsValid() then part.fx:Remove() end
    if part then part.fx=nil end
end

function M.clear(state)
    discard(state.peak)
    if state.shards then
        for _,part in pairs(state.shards) do Budget.remove(part) end
    end
    state.peak=nil;state.shards=nil
end

local function pose(state,part,x,y,z,scale,alpha)
    local fx=part.fx
    if not fx or not fx:IsValid() then return end
    fx.Transform:SetPosition(x,y,z)
    fx.AnimState:SetScale(scale,scale)
    Visual.shade(fx,alpha,state.ambient,state.clock)
end

local function clamp(t)
    return math.max(0,math.min(1,t))
end

function M.draw(state,x,z,radius,age,source,height)
    if TheNet:IsDedicated() or radius<=0 or age<0 or age>=C.life then
        M.clear(state)
        return false
    end
    state.ambient=Glow.ambient_floor()
    state.clock=GetTime()
    height=height or DEFAULT_HEIGHT

    if age<C.peak_end then
        state.peak=state.peak or spawn("blast_peak",Beam.head_offset+2)
        local flash=clamp(age/C.contract)
        local decay=clamp((age-C.contract)/(C.peak_end-C.contract))
        pose(state,state.peak,x,height,z,radius*(.36+.84*flash)*(1-.42*decay),1-decay^2)
    else
        discard(state.peak);state.peak=nil
    end

    -- Place all five pieces in the world at their own light samples. Keep
    -- their birth directions when the camera turns. No simulation RNG draws.
    if age<C.shard_start or age>=C.shard_end then
        if state.shards then
            for _,part in pairs(state.shards) do Budget.remove(part) end
            state.shards=nil
        end
        return true
    end
    if not state.shards then
        state.shards={}
        state.heading=math.rad(TheCamera and TheCamera.heading or -90)+math.pi*.5
    end
    for i,settings in ipairs(C.shards) do
        local t=clamp((age-C.shard_start)/(C.shard_end-settings[5]-C.shard_start))
        local part=state.shards[i]
        if t>=1 then
            if part then Budget.remove(part);state.shards[i]=nil end
        else
            if not part then
                -- Remember an omitted birth, so a busy scene cannot launch
                -- extra fragments halfway through the explosion.
                part=Budget.can_emit(source) and spawn("shard_"..i,Beam.head_offset+1) or {}
                state.shards[i]=part
                if part.fx then Budget.track(part,state.clock-age+C.shard_start,discard) end
            end
            local theta=settings[1]+state.heading
            local d=radius*(.14+settings[2]*(1-(1-t)^3))
            local h=height*(1-t*t)+radius*settings[4]*4*t*(1-t)
            pose(state,part,x+math.cos(theta)*d,h,z+math.sin(theta)*d,
                radius*settings[3]*(1-.52*t),1-t*t)
        end
    end
    return true
end

return M
