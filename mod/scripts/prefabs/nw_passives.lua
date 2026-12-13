local Flight=require("nw/flight")
local Motion=require("nw/constants/motion").orbit
local Limits=require("nw/spell_limits")
local Facing=require("nw/elemental_flight")
local Layers=require("nw/spell_layers")
local Glow=require("nw/projectile_glow")
local bank="nw_tiny_ghost_layers"
local assets={Asset("ANIM","anim/"..bank..".zip")}
local charge,release=4*FRAMES,8*FRAMES
local speed=15
local radius,height,angular_speed=1.6,1.23,1.3

local function proxy(physics)
    local inst=CreateEntity()
    inst.entity:AddTransform()
    if physics then
        MakeProjectilePhysics(inst,1,.1)
        inst.Physics:ClearCollisionMask()
    end
    inst.entity:AddNetwork()
    inst.entity:SetCanSleep(false)
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst.persists=false
    return inst
end

local function spirit(s)
    local x,y,z,t=s.x,s.y,s.z,s.t
    local target=s.inst._target:value()
    local phase=s.inst._phase:value()
    if phase~=s.phase then s.phase=phase;s.changed=t end
    local age=t-s.changed
    local casting=phase~=0
    local dx,dz=x-(s.lastx or x),z-(s.lastz or z)
    if casting then
        if target and target:IsValid() then
            local tx,_,tz=target.Transform:GetWorldPosition()
            dx,dz=tx-x,tz-z
        else
            -- Keep the last facing through release if the hit killed the target.
            dx,dz=0,0
        end
    end
    if dx*dx+dz*dz>.00001 then
        local dir=Facing.motion_direction(nil,x,y,z,dx,0,dz,128)
        local side=math.cos(dir*math.pi/64)
        if casting or math.abs(side)>.16 then s.sign=side<0 and -1 or 1 end
    end
    s.lastx,s.lastz=x,z
    local sign=s.sign or 1
    local clip,width
    if phase==1 then clip,width="cast_charge",.65
    elseif casting then clip,width="cast_release",.822
    elseif t%.54<.27 then clip,width="idle_1",.585
    else clip,width="idle_2",.591 end
    local anim=s.body.AnimState
    if s.clip~=clip then
        anim:PlayAnimation(clip,true)
        anim:Pause()
        s.clip=clip
    end
    local light=Glow.strength_at(s,x,y,z,s.now,s.ambient)
    anim:SetScale(sign*width,width)
    anim:SetLightOverride(light)
    anim:SetMultColour(1,1,1,.96*light)
    if casting then
        local u=phase==1 and 0 or math.min(1,age/release)
        local w=.23+.38*u
        local heading=math.rad(TheCamera and TheCamera.heading or 0)
        local offset=sign*(.3+.2*u)
        s:draw(1,"cast_ripple",x-offset*math.sin(heading),y,z+offset*math.cos(heading),
            sign*w,w,(1-u)*(phase==1 and math.min(1,age/charge) or 1))
    end
    for i=1,3 do
        local a=t*1.4+i*2.09
        local u=(t*.84+i/3)%1
        s:draw(1+i,"dust"..i,x+.37*math.cos(a),y-.48+u*.58,z+.31*math.sin(a),
            .086,nil,.66*math.sin(u*math.pi),nil,nil,true)
    end
end

local function attach_spirit(inst)
    local s=Layers.attach(inst,bank,spirit)
    if not s then return end
    -- The body inherits the ghost's interpolated physics transform. Only
    -- transient effects use detached world-space layers.
    local body=CreateEntity()
    body.entity:AddTransform()
    body.entity:AddAnimState()
    body.entity:SetParent(inst.entity)
    body:AddTag("FX")
    body:AddTag("NOCLICK")
    body.persists=false
    body.AnimState:SetBank(bank)
    body.AnimState:SetBuild(bank)
    body.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
    body.AnimState:SetFinalOffset(3)
    s.body=body
    inst:ListenForEvent("onremove",function() if body:IsValid() then body:Remove() end end)
end

local function trail(s)
    local x,y,z=s.x,s.y,s.z
    local dx,dy,dz=x-(s.px or x),y-(s.py or y),z-(s.pz or z)
    local len=math.sqrt(dx*dx+dy*dy+dz*dz)
    if len<.0001 then
        local angle=s.inst._heading:value()
        dx,dy,dz=math.cos(angle),0,math.sin(angle)
    else dx,dy,dz=dx/len,dy/len,dz/len end
    s.px,s.py,s.pz=x,y,z
    local dir=Facing.motion_direction(nil,x,y,z,dx,dy,dz,128)
    s:draw(1,s.t%.12<.06 and "bolt_1" or "bolt_2",x,y,z,.83,nil,1,nil,dir)
    s:draw(2,"bolt_tail",x-.56*dx,y-.56*dy,z-.56*dz,1.09,nil,.81,nil,dir,true)
    s.points=s.points or {}
    s.index=(s.index or 0)%4+1
    s.points[s.index]={x=x,y=y,z=z,t=s.t}
    for i,p in pairs(s.points) do
        local u=(s.t-p.t)/.14
        s:draw(i+2,"dust"..(i%3+1),p.x,p.y+.12*u,p.z,.09,nil,.78*(1-u),nil,nil,true)
    end
end

local function hit(s)
    local u=s.t/.23
    s:draw(1,u<.38 and "hit_flash" or "hit_fade",s.x,s.y,s.z,.72+.58*u,nil,1-u^2)
end

local function impact()
    local inst=proxy()
    inst.entity:SetPristine()
    Layers.attach(inst,bank,hit)
    if TheWorld.ismastersim then inst:DoTaskInTime(.23,inst.Remove) end
    return inst
end

local function bolt()
    local inst=proxy()
    inst._heading=net_float(inst.GUID,"nw_spirit_bolt.heading")
    inst.entity:SetPristine()
    Layers.attach(inst,bank,trail)
    if not TheWorld.ismastersim then return inst end
    function inst:Launch(ghost,target,valid,damage)
        local x,y,z=ghost.Transform:GetWorldPosition()
        self.Transform:SetPosition(x,y,z)
        local tx,_,tz=target.Transform:GetWorldPosition()
        self._heading:set(math.atan2(tz-z,tx-x))
        self:ListenForEvent("onremove",function() self:Remove() end,ghost)
        self:DoTaskInTime(.86,self.Remove)
        local last=GetTime()
        self:DoPeriodicTask(FRAMES,function()
            if not valid() then self:Remove();return end
            local now=GetTime()
            local step=speed*(now-last)
            last=now
            local ex,ey,ez=target.Transform:GetWorldPosition()
            local dx,dy,dz=ex-x,ey+.79-y,ez-z
            local distance=math.sqrt(dx*dx+dy*dy+dz*dz)
            if distance<=step then
                self:Remove()
                if damage() then require("nw/spell_effects").fx("nw_spirit_hit",ex,ez,ey+.79) end
                return
            end
            local u=step/distance
            x,y,z=x+dx*u,y+dy*u,z+dz*u
            self.Transform:SetPosition(x,y,z)
        end)
    end
    return inst
end

local function orbit(inst,owner)
    local s={orbit_vx=0,orbit_vz=0}
    local angle=inst.GUID%31*2*math.pi/31
    local start=GetTime()
    local last=start
    local function reset(ox,oz)
        s.ox,s.oz=ox,oz
        s.orbit_vx,s.orbit_vz=0,0
        inst.Physics:Teleport(ox+radius*math.cos(angle),height,oz+radius*math.sin(angle))
        inst.Physics:SetMotorVel(0,0,0)
    end
    local function move()
        if not owner:IsValid() then inst:Remove();return end
        local now=GetTime()
        local elapsed=now-last
        if elapsed<=0 then return end
        last=now
        local ox,_,oz=owner.Transform:GetWorldPosition()
        local dx,dz=ox-s.ox,oz-s.oz
        if dx*dx+dz*dz>Motion.owner_jump_squared then reset(ox,oz);return end
        s.ox,s.oz=ox,oz
        -- Long frames and ordinary lag behind the owner stay on the spring.
        local dt=math.min(elapsed,.25)
        local x,y,z=inst.Transform:GetWorldPosition()
        local qx,qz=radius*math.cos(angle),radius*math.sin(angle)
        local turn=angular_speed*dt
        angle=(angle+turn)%(2*math.pi)
        local nx,nz=radius*math.cos(angle),radius*math.sin(angle)
        local k=-4*math.sin(turn*.5)^2/(dt*dt)
        local vx,vz=Flight.orbit_velocity(s,dt,x,z,ox+nx,oz+nz,
            dx/elapsed+(nx-qx)/dt,dz/elapsed+(nz-qz)/dt,k*qx,k*qz)
        vx,vz=Limits.limit_velocity(vx,vz)
        s.orbit_vx,s.orbit_vz=vx,vz
        local bob=3.51*(now-start)
        local vy=.14*3.51*math.cos(bob)+(height+.14*math.sin(bob)-y)*6
        inst.Transform:SetRotation(-math.atan2(vz,vx)/DEGREES)
        inst.Physics:SetMotorVel(math.sqrt(vx*vx+vz*vz),vy,0)
    end
    local ox,_,oz=owner.Transform:GetWorldPosition()
    reset(ox,oz)
    inst:DoPeriodicTask(FRAMES,move)
end

local function ghost()
    local inst=proxy(true)
    inst._phase=net_tinybyte(inst.GUID,"nw_ghost.phase")
    inst._target=net_entity(inst.GUID,"nw_ghost.target")
    inst.entity:SetPristine()
    attach_spirit(inst)
    if TheWorld.ismastersim then
        inst.Orbit=orbit
        function inst:Strike(target,valid,damage)
            self._target:set(target)
            self._phase:set(1)
            self:DoTaskInTime(charge,function()
                if valid() then
                    self._phase:set(2)
                    SpawnPrefab("nw_spirit_bolt"):Launch(self,target,valid,damage)
                else
                    self._phase:set(0)
                    self._target:set(nil)
                end
            end)
            self:DoTaskInTime(charge+release,function() self._phase:set(0);self._target:set(nil) end)
        end
    end
    return inst
end
return Prefab("nw_passive_ghost",ghost,assets,{"nw_spirit_bolt"}),
    Prefab("nw_spirit_bolt",bolt,assets,{"nw_spirit_hit"}),
    Prefab("nw_spirit_hit",impact,assets)
