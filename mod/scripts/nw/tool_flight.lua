local C=require("nw/constants/native").tool
local Glow=require("nw/projectile_glow")
local Pool=require("nw/visual_pool")
local M={}
local Budget=require("nw/trail_budget")
local Limits=require("nw/spell_limits")
local BANK="nw_tool_flight"
local FRAME=1/C.frame_rate
local TAU=2*math.pi
local DIRECTIONS=C.directions
local supported=C.supported
local animation_period={orange_bolt=C.animation_period.orange_bolt,oceanfishingrod=C.animation_period.oceanfishingrod_frames/C.frame_rate}
local SHOT_PARTS,MAX_BIRTHS=C.shot_parts,C.max_births

local function visible(inst)
    while inst do
        if not inst:IsValid() or not inst.entity:IsVisible() then return false end
        inst=inst.entity:GetParent()
    end
    return true
end

function M.resolve(id) return id=="orangestaff" and "orange_bolt" or id end
function M.supports(id) return supported[M.resolve(id)]==true end
function M.trail_timing(scale) return math.min(C.max_trail_life,C.trail_life*math.sqrt(math.max(1,scale))) end
function M.trail_spacing(scale) return C.spacing*math.max(1,scale) end
function M.project(dx,dy,dz,heading,pitch)
    local c,s=math.cos(heading),math.sin(heading)
    return math.atan2((dx*c+dz*s)*math.sin(pitch)-dy*math.cos(pitch),dz*c-dx*s)
end
function M.direction_bin(angle) return math.floor(angle/TAU*DIRECTIONS+.5)%DIRECTIONS end

local function direction(part)
    local camera=TheCamera
    local heading,pitch=camera and camera.heading or 0,camera and camera.pitch or C.camera_pitch
    local dx,dy,dz=part.dx,part.dy,part.dz
    if part.direction and part.heading==heading and part.pitch==pitch
        and part.view_dx==dx and part.view_dy==dy and part.view_dz==dz then return part.direction end
    part.heading,part.pitch=heading,pitch
    part.view_dx,part.view_dy,part.view_dz=dx,dy,dz
    return M.direction_bin(M.project(dx,dy,dz,heading*DEGREES,pitch*DEGREES))
end
local function position(inst)
    local x,y,z=inst.Transform:GetWorldPosition()
    return x,y+inst._height:value(),z
end
local function head(s,now)
    local dir=direction(s)
    if dir~=s.direction then
        s.direction=dir
        s.visual.AnimState:PlayAnimation(s.id.."_dir_"..dir,true)
        local period=animation_period[s.id]
        if period then s.visual.AnimState:SetTime(math.max(0,(now-s.started+s.phase)%period)) end
    end
end
local function release(part)
    if part.fx:IsValid() then part.fx:Remove() end
    part.owner.parts[part.slot]=nil
    part.pool.count=part.pool.count-1
end
local function face_tail(part,now)
    local dir=direction(part)
    if dir~=part.direction then
        part.direction=dir
        part.fx.AnimState:PlayAnimation("orange_bolt_tail_dir_"..dir,false)
        part.fx.AnimState:SetTime(math.max(0,now-part.born)*C.tail_clip_time/part.life)
        part.fx.AnimState:SetDeltaTimeMultiplier(C.tail_clip_time/part.life)
    end
end
local function emit(pool,s,x,y,z,dx,dy,dz,born,now)
    if not Budget.can_emit(s.inst) then return end
    local index=s.next
    local part=s.parts[index]
    if not part then
        local fx=CreateEntity()
        fx.entity:AddTransform();fx.entity:AddAnimState();fx.entity:SetCanSleep(false)
        fx:AddTag("FX");fx:AddTag("NOCLICK");fx.persists=false
        fx.AnimState:SetBank(BANK);fx.AnimState:SetBuild(BANK)
        fx.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
        part={fx=fx};s.parts[index]=part;pool.count=pool.count+1
    end
    s.next=index%SHOT_PARTS+1
    part.fx.Transform:SetPosition(x,y,z)
    pool.ambient=pool.ambient or Glow.ambient_floor()
    Glow.update(part.fx,nil,now,pool.ambient)
    part.fx.Transform:SetScale(s.scale,s.scale,s.scale)
    part.dx,part.dy,part.dz=dx,dy,dz
    part.born,part.life,part.direction=born,M.trail_timing(s.scale),nil
    part.owner,part.slot,part.pool=s,index,pool
    Budget.track(part,born,release)
    face_tail(part,now)
end
local function trail(pool,s,x,y,z,dx,dy,dz,distance,now)
    local offset=C.offset*s.scale/distance
    local ax,ay,az=x-dx*offset,y-dy*offset,z-dz*offset
    local spacing=M.trail_spacing(s.scale)
    local path=s.path
    if not path then
        path={x=s.x-dx*offset,y=s.y-dy*offset,z=s.z-dz*offset,time=s.time,carry=spacing}
        s.path=path
    end
    local vx,vy,vz=ax-path.x,ay-path.y,az-path.z
    local length=math.sqrt(vx*vx+vy*vy+vz*vz)
    if length>C.distance_epsilon then
        local count=math.floor((path.carry+length+C.distance_epsilon)/spacing)
        if count>MAX_BIRTHS then
            emit(pool,s,ax,ay,az,dx,dy,dz,now,now);path.carry=0
        else
            local travelled=spacing-path.carry
            while travelled<=length+C.distance_epsilon do
                local t=math.max(0,math.min(1,travelled/length))
                emit(pool,s,path.x+vx*t,path.y+vy*t,path.z+vz*t,vx,vy,vz,
                     path.time+(now-path.time)*t,now)
                travelled=travelled+spacing
            end
            path.carry=path.carry+length-count*spacing
        end
    end
    path.x,path.y,path.z,path.time=ax,ay,az,now
end
local function update(pool,s,now)
    local inst=s.inst
    local alive=inst and inst:IsValid() and s.visual:IsValid()
    if alive then
        local x,y,z=position(inst)
        local scale=math.max(1,inst._size:value())
        if scale~=s.scale then s.scale=scale;s.path=nil end
        local dx,dy,dz=x-s.x,y-s.y,z-s.z
        local distance=math.sqrt(dx*dx+dy*dy+dz*dz)
        local dt=now-s.time
        local continuous=dt>0 and dt<=C.max_sample_dt and distance>C.min_distance
            and distance<=math.max(Limits.max_speed,s.speed or 0)*dt*C.continuity_speed_mult+C.continuity_padding
        if continuous then
            s.dx,s.dy,s.dz=dx,dy,dz
            s.speed=distance/dt
            if s.id=="orange_bolt" then
                if visible(s.visual) and visible(inst) then trail(pool,s,x,y,z,dx,dy,dz,distance,now)
                else s.path=nil end
            end
        else
            s.path=nil
            if distance>C.heading_reset_distance then
                local angle=-inst.Transform:GetRotation()*DEGREES
                s.dx,s.dy,s.dz=math.cos(angle),0,math.sin(angle)
            end
            s.speed=0
        end
        head(s,now)
        s.x,s.y,s.z,s.time=x,y,z,now
    end
    local remaining=false
    for _,part in pairs(s.parts) do
        if now-part.born>=part.life-C.expiry_epsilon or not part.fx:IsValid() then Budget.remove(part)
        else
            pool.ambient=pool.ambient or Glow.ambient_floor()
            Glow.update(part.fx,nil,now,pool.ambient)
            face_tail(part,now)
            remaining=true
        end
    end
    return alive or remaining
end
local function tick(world)
    local pool=world._nw_tool_flights
    if not pool then return end
    local now=GetTime()
    pool.ambient=nil
    for index=#pool.shots,1,-1 do
        local shot=pool.shots[index]
        if not update(pool,shot,now) then Pool.remove(pool,pool.shots,shot) end
    end
end
function M.detach(inst,immediate)
    local s=inst._nw_tool_flight
    if not s then return end
    inst:RemoveEventCallback("onremove",s.onremove)
    inst._nw_tool_flight=nil;s.inst=nil
    if immediate or next(s.parts)==nil then
        for _,part in pairs(s.parts) do Budget.remove(part) end
        local pool=s.pool
        Pool.remove(pool,pool.shots,s)
    end
end
function M.attach(inst,id)
    id=M.resolve(id)
    if not supported[id] or not inst._visual or TheNet:IsDedicated() then return end
    if inst._nw_tool_flight then
        if inst._nw_tool_flight.id==id then return end
        M.detach(inst,true)
    end
    local visual=inst._visual
    visual.AnimState:SetBank(BANK);visual.AnimState:SetBuild(BANK)
    visual.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
    local world=TheWorld
    local pool=world._nw_tool_flights
    if not pool then
        pool={shots={},count=0}
        pool.onremove=function()
            for index=#pool.shots,1,-1 do
                local shot=pool.shots[index]
                if shot.inst then M.detach(shot.inst,true)
                else for _,part in pairs(shot.parts) do Budget.remove(part) end end
            end
            pool.shots={};Pool.stop(pool)
        end
        Pool.start(world,"_nw_tool_flights",pool,FRAME,tick)
    end
    local x,y,z=position(inst)
    local angle=-inst.Transform:GetRotation()*DEGREES
    local now=GetTime()
    local s={inst=inst,visual=visual,id=id,x=x,y=y,z=z,dx=math.cos(angle),dy=0,dz=math.sin(angle),
             time=now,started=now,phase=((inst.GUID or 0)%C.phase_frames)*FRAME,scale=math.max(1,inst._size:value()),
             parts={},next=1}
    s.onremove=function() M.detach(inst) end
    inst:ListenForEvent("onremove",s.onremove)
    inst._nw_tool_flight=s;Pool.add(pool,pool.shots,s)
    head(s,now)
end
return M
