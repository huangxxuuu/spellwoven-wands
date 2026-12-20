local C=require("nw/constants/native").elemental
local Glow=require("nw/projectile_glow")
local M={}
local Budget=require("nw/trail_budget")
local Limits=require("nw/spell_limits")
local FRAME=1/C.frame_rate
local CLIP_TIME=C.clip_frames*FRAME
local BASE_TRAIL_LIFE=C.trail_life
local MAX_SAMPLE_DT=C.max_sample_dt
local ARROW_SLOTS=C.arrow_slots
local MAX_PATH_BIRTHS=C.max_path_births
local BANK="nw_elemental_flight"
local profiles=C.profiles

function M.resolve(id)
    if profiles[id] then return id end
    local note=id and require("nw/arsenal").notes[id]
    if type(note)=="table" and note.instrument=="ocarina" then return "soundwave" end
end

function M.supports(id) return M.resolve(id)~=nil end

function M.trail_motion(id)
    local profile=profiles[M.resolve(id)]
    if profile then return profile.drift,profile.offset end
end

function M.head_period(id)
    local profile=profiles[M.resolve(id)]
    return (profile and profile.head_frames or C.clip_frames)*FRAME/(profile and profile.head_playback or 1)
end

function M.trail_spacing(scale,id)
    scale=math.max(1,scale)
    local profile=profiles[M.resolve(id)]
    return (profile and profile.spacing or C.spacing)*scale,(profile and profile.coverage or C.coverage)*scale
end

function M.trail_timing(scale,id)
    local profile=profiles[M.resolve(id)]
    local rate=profile and profile.rate or C.rate
    local base=profile and profile.life or BASE_TRAIL_LIFE
    local maximum=profile and profile.maxlife or C.max_trail_life
    local lifetime=math.min(maximum,base*math.sqrt(math.max(1,scale)))
    if profile and profile.spatial then return lifetime,M.trail_spacing(scale,id)/C.spatial_reference_speed end
    return lifetime,lifetime/(base*rate)
end

function M.direction_count(id)
    local profile=profiles[M.resolve(id)]
    return profile and profile.directions or C.directions
end

local function nearest_direction(angle,id,count)
    count=count or M.direction_count(id)
    return math.floor(angle/(2*math.pi)*count+.5)%count
end

function M.direction(heading,id,count)
    if not TheCamera then return nearest_direction(heading,id,count) end
    local radians=math.pi/180
    local rel=heading-TheCamera.heading*radians
    local pitch=math.sin(TheCamera.pitch*radians)
    local angle=math.atan2(math.cos(rel)*pitch,math.sin(rel))
    return nearest_direction(angle,id,count)
end

-- Project both ends with the current camera. A change in camera position is
-- not projectile motion. Screen Y points up, the painted directions clockwise.
function M.motion_direction(id,x,y,z,dx,dy,dz,count)
    if TheSim and TheSim.GetScreenPos then
        local px,py=TheSim:GetScreenPos(x-dx,y-dy,z-dz)
        local cx,cy=TheSim:GetScreenPos(x,y,z)
        if cx and cy and px and py and (cx~=px or cy~=py) then
            return nearest_direction(math.atan2(py-cy,cx-px),id,count)
        end
    end
    return M.direction(math.atan2(dz,dx),id,count)
end

local function set_head_direction(s,now,direction)
    local stage=s.staged and math.max(1,s.inst._nw_fx_stage:value()) or nil
    if direction~=s.direction or stage~=s.stage then
        s.direction=direction
        s.stage=stage
        local head=profiles[s.id].head or s.id
        if stage then head=head.."_"..stage end
        s.visual.AnimState:PlayAnimation(head.."_dir_"..direction,true)
        s.visual.AnimState:SetDeltaTimeMultiplier(s.head_playback)
        s.visual.AnimState:SetTime(((now-s.started)*s.head_playback+s.phase)%s.head_time)
    end
end

function M.refresh_stage(inst,now)
    local s=inst._nw_elemental_flight
    if s and s.staged and s.direction then set_head_direction(s,now,s.direction) end
end

local function initial_heading(s)
    return s.launch_heading or -s.inst.Transform:GetRotation()*math.pi/180
end

local function face_head(s,now,heading)
    set_head_direction(s,now,M.direction(heading or initial_heading(s),s.id,s.directions))
end

function M.face_launch(inst,now,x,y,z)
    local s=inst._nw_elemental_flight
    local heading=initial_heading(s)
    set_head_direction(s,now,M.motion_direction(s.id,x,y,z,math.cos(heading),0,math.sin(heading),s.directions))
end

function M.face_trail(inst,now,x,y,z,dx,dy,dz)
    local s=inst._nw_elemental_flight
    if s and s.trail_driven then
        set_head_direction(s,now,M.motion_direction(s.id,x,y,z,dx,dy,dz,s.directions))
    end
end

local function new_segment()
    local fx=CreateEntity()
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX")
    fx:AddTag("NOCLICK")
    fx.persists=false
    fx.AnimState:SetBank(BANK)
    fx.AnimState:SetBuild(BANK)
    fx.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
    return {fx=fx}
end

local function face_segment(s,part,age,force)
    if s.id=="flint_lance" then
        -- Stretch along the world tangent, keeping the transverse width
        -- independent of length. Several soft ends overlap each bright core.
        local a=part.fx.AnimState
        if force then
            a:SetOrientation(ANIM_ORIENTATION.OnGround)
            a:SetFinalOffset(-1)
            a:PlayAnimation("flint_lance_tail_dir_0",true)
            a:Pause()
            a:SetTime(0)
            part.fx.Transform:SetRotation(-math.deg(part.heading))
        end
        local t=math.min(1,age/part.lifetime)
        a:SetScale(2.65,1.12-.72*t)
        a:SetMultColour(1,1,1,.48*(1-t*t))
        return
    end
    local direction=M.direction(part.heading,s.id)
    if force or direction~=part.direction then
        part.direction=direction
        part.fx.AnimState:PlayAnimation(s.id.."_tail_dir_"..direction)
        part.fx.AnimState:SetDeltaTimeMultiplier(part.playback)
        part.fx.AnimState:SetTime(age*part.playback)
    end
end

local function discard(part)
    part.fx:Remove()
    part.owner.parts[part.slot]=nil
    part.pool.count=part.pool.count-1
    if part.arrow then part.pool.arrow_count=part.pool.arrow_count-1 end
end

local function emit(pool,s,born,now,x,y,z,dx,dz,dt,distance,anchored)
    if not Budget.can_emit(s.inst) then return end
    local profile=profiles[s.id]
    local part=s.parts[s.next]
    if part and now-part.born<part.lifetime-C.expiry_epsilon and not profile.spatial then return end
    if not part then
        part=new_segment()
        pool.count=pool.count+1
        if profile.spatial then pool.arrow_count=pool.arrow_count+1 end
        s.parts[s.next]=part
    end
    part.owner,part.slot=s,s.next
    part.arrow=profile.spatial or false
    s.next=s.next%s.slots+1
    local scale=math.max(1,s.inst._size:value())
    part.born=born
    part.pool=pool
    Budget.track(part,born,discard)
    part.lifetime=s.lifetime
    part.playback=CLIP_TIME/part.lifetime
    local offset=anchored and 0 or profile.offset*scale
    part.x,part.y,part.z=x-offset*dx/distance,y,z-offset*dz/distance
    part.vx,part.vz=profile.drift*dx/dt,profile.drift*dz/dt
    part.drag=profile.drag
    part.heading=math.atan2(dz,dx)
    part.fx.Transform:SetScale(scale,scale,scale)
    face_segment(s,part,math.max(0,now-born),true)
end

local function path_emit(pool,s,now,x,y,z,dx,dz,dt,distance)
    local offset=profiles[s.id].offset*s.scale
    local ax,az=x-offset*dx/distance,z-offset*dz/distance
    local spacing=M.trail_spacing(s.scale,s.id)
    local path=s.path
    if not path then
        path={x=s.x-offset*dx/distance,y=y,z=s.z-offset*dz/distance,time=s.time,carry=spacing}
        s.path=path
    end
    local px,pz=ax-path.x,az-path.z
    local length=math.sqrt(px*px+pz*pz)
    if length>C.distance_epsilon then
        local births=math.floor((path.carry+length+C.distance_epsilon)/spacing)
        if births>MAX_PATH_BIRTHS then
            emit(pool,s,now,now,ax,y,az,dx,dz,dt,distance,true)
            path.carry=0
        else
            local travelled=spacing-path.carry
            while travelled<=length+C.distance_epsilon do
                local fraction=math.max(0,math.min(1,travelled/length))
                local born=path.time+(now-path.time)*fraction
                emit(pool,s,born,now,path.x+px*fraction,path.y+(y-path.y)*fraction,
                    path.z+pz*fraction,px,pz,dt,length,true)
                travelled=travelled+spacing
            end
            path.carry=path.carry+length-births*spacing
        end
    end
    path.x,path.y,path.z,path.time=ax,y,az,now
end

-- Integrate exponential drag from birth so frame skips and turns never
-- change a detached drop's trajectory. Spacing uses the same position.
local function trail_position(part,age)
    local k=part.drag
    local travel=k and (1-math.exp(-k*age))/k or age
    return part.x+travel*part.vx,part.y,part.z+travel*part.vz
end

local function drop_clear(s,x,z,gap,now)
    for _,part in pairs(s.parts) do
        local age=now-part.born
        if age<part.lifetime-C.expiry_epsilon then
            local px,_,pz=trail_position(part,age)
            if (x-px)^2+(z-pz)^2<gap*gap then return false end
        end
    end
    return true
end

local function speed(inst)
    if not inst.Physics then return 0 end
    local vx,_,vz=inst.Physics:GetVelocity()
    return math.sqrt(vx*vx+vz*vz)
end

local function update(pool,s,now)
    local inst=s.inst
    local alive=not s.retired and inst:IsValid()
    -- Keep counting these shots for the shared particle limit. Only their
    -- PostUpdate trail sampler may change facing after launch.
    if s.trail_driven then return alive end
    if alive then
        local scale=math.max(1,inst._size:value())
        if scale~=s.scale then
            local previous=s.interval
            s.scale=scale
            s.lifetime,s.interval=M.trail_timing(scale,s.id)
            s.next_emit=now+math.max(0,s.next_emit-now)*s.interval/previous
            s.path=nil
        end
        local x,y,z=inst.Transform:GetWorldPosition()
        local profile=profiles[s.id]
        if profile.post_sample then
            x,y,z=s.visual.Transform:GetWorldPosition()
            if now==s.time then return true end
        else
            y=inst._height:value()
        end
        local dt=now-s.time
        local dx,dz=x-s.x,z-s.z
        local distance=math.sqrt(dx*dx+dz*dz)
        local velocity=speed(inst)
        local expected=math.max(velocity,s.speed)
        local continuous=dt>0 and dt<=MAX_SAMPLE_DT+C.distance_epsilon and distance>C.min_distance
            and distance<=math.max(Limits.max_speed,expected)*dt*C.continuity_speed_mult+C.continuity_padding
        if continuous then s.launch_heading=nil end
        face_head(s,now,profiles[s.id].motion_heading and continuous and math.atan2(dz,dx) or nil)
        if s.animated_tail and continuous and s.visual.entity:IsVisible() then
            if profiles[s.id].spatial then
                path_emit(pool,s,now,x,y,z,dx,dz,dt,distance)
            elseif profile.drop_spacing then
                -- Never backfill a string of drops after a fast turn or lag.
                -- A new drop needs both time to detach and clear space.
                local back=profile.offset*s.scale/distance
                local ax,az=x-back*dx,z-back*dz
                local gap=profile.drop_spacing*s.scale
                if now>=s.next_emit and drop_clear(s,ax,az,gap,now) then
                    emit(pool,s,now,now,ax,y,az,dx,dz,dt,distance,true)
                    s.next_emit=now+s.interval
                end
            else
                s.next_emit=math.max(s.next_emit,now-C.catchup_intervals*s.interval+C.expiry_epsilon)
                while s.next_emit<=now+C.distance_epsilon do
                    local age=math.max(0,now-s.next_emit)
                    emit(pool,s,s.next_emit,now,x-dx*age/dt,inst._height:value(),z-dz*age/dt,dx,dz,dt,distance)
                    s.next_emit=s.next_emit+s.interval
                end
            end
        else
            s.next_emit=now+s.interval
            s.path=nil
        end
        s.speed=continuous and distance/dt or velocity
        s.x,s.z,s.time=x,z,now
    end
    local remaining,ambient=false,nil
    for index,part in pairs(s.parts) do
        local age=now-part.born
        if age>=part.lifetime-C.expiry_epsilon then
            Budget.remove(part)
        else
            part.fx.Transform:SetPosition(trail_position(part,age))
            ambient=ambient or Glow.ambient_floor()
            Glow.update(part.fx,nil,now,ambient)
            face_segment(s,part,age,false)
            remaining=true
        end
    end
    return alive or remaining
end

local Pool=require("nw/visual_pool")
local function tick(world)
    local pool=world._nw_elemental_flights
    if not pool then return end
    local now=GetTime()
    for i=#pool.shots,1,-1 do
        local shot=pool.shots[i]
        if not (shot.post_sample and not shot.retired and shot.inst:IsValid() and shot.visual:IsValid())
            and not update(pool,shot,now) then
            pool.shots[i]=pool.shots[#pool.shots]
            pool.shots[#pool.shots]=nil
        end
    end
    if #pool.shots==0 then Pool.stop(pool) end
end

function M.attach(inst,id,trail_driven,style)
    id=M.resolve(id)
    if not profiles[id] or not inst._visual or TheNet:IsDedicated() then return end
    local previous=inst._nw_elemental_flight
    if previous and previous.id==id then return end
    if previous then previous.retired=true end
    local visual=inst._visual
    visual.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
    local bank=style and (style.head_bank or style.bank) or BANK
    local build=style and (style.head_build or style.head_bank or style.bank) or BANK
    visual.AnimState:SetBank(bank)
    visual.AnimState:SetBuild(build)
    local pool=TheWorld._nw_elemental_flights
    if not pool then
        pool=Pool.start(TheWorld,"_nw_elemental_flights",{shots={},count=0,arrow_count=0},FRAME,tick)
    end
    local x,_,z=inst.Transform:GetWorldPosition()
    local now=GetTime()
    local scale=math.max(1,inst._size:value())
    local lifetime,interval=M.trail_timing(scale,id)
    local profile=profiles[id]
    if profile.tint then visual.AnimState:SetMultColour(unpack(profile.tint)) end
    local frames=style and style.head_frames or profile.head_frames or C.clip_frames
    local phase=style and style.head_phase and style.head_phase(inst.GUID,pool) or (inst.GUID or 0)%frames
    local s={inst=inst,visual=visual,id=id,x=x,z=z,time=now,started=now,staged=style and style.staged,
        directions=style and style.directions,
        trail_driven=trail_driven,animated_tail=not trail_driven and profile.trail~=false,
        phase=phase*FRAME,speed=speed(inst),scale=scale,lifetime=lifetime,interval=interval,
        head_playback=style and style.head_playback or profile.head_playback or 1,head_time=frames*FRAME,
        slots=profile.spatial and ARROW_SLOTS or math.ceil((profile.life or BASE_TRAIL_LIFE)*profile.rate),
        next_emit=now+interval*(profile.stagger and ((inst.GUID or 0)%C.stagger_groups+1)/C.stagger_groups or 1),next=1,parts={}}
    inst._nw_elemental_flight=s
    if profile.post_sample and not trail_driven then
        -- Sample after physics so a fast lance cannot leave a one-tick gap.
        -- The pool resumes aging detached marks when the visual is removed.
        s.post_sample=true
        EmitterManager:AddEmitter(visual,nil,function()
            if not s.retired and inst:IsValid() then update(pool,s,GetTime()) end
        end)
    end
    if (id=="land_hook" or trail_driven) and inst._launch_heading and inst._launch_heading:value()~=0 then
        s.launch_heading=inst._launch_heading:value()-C.launch_heading_offset
    end
    pool.shots[#pool.shots+1]=s
    -- During a remote dirty event the transform can still be at the world
    -- origin. Use the heading alone until the first render sample has a pose.
    if trail_driven and TheWorld.ismastersim then
        M.face_launch(inst,now,visual.Transform:GetWorldPosition())
    else
        face_head(s,now)
    end
end
return M
