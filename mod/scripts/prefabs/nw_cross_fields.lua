local Fields=require("nw/expanded_fields")
local Physics=require("nw/constants/native").physics
local Layers=require("nw/spell_layers")
local ice_bank="nw_freeze_field_layers"
local cross_bank="nw_death_cross_layers"
local burst_time=.32
local TAU=2*math.pi

local function frost(s)
    local inst=s.inst
    local x,y,z,t=s.x,s.y+.02,s.z,s.t
    if inst then s.radius=inst._nw_radius:value() end
    local r=s.radius
    if not r or r<=0 then return end
    local fade=s.fade or 0
    local growth=math.min(1,t/.14)*(1-fade)
    local d=2*r
    local ring=fade>0 and "frost_fade" or math.sin(5*t)>0 and "frost_ring_a" or "frost_ring_b"
    s:draw("ring",ring,x,y,z,d,d,(.85+.1*math.sin(5*t))*(1-fade),0)
    for i=1,6 do
        local a=i*TAU/6+.18
        local w=r*(.21+.036*(i%3))
        s:draw(i,i%2==0 and "crystal_a" or "crystal_b",x+r*.96*math.cos(a),y,z+r*.96*math.sin(a),
            i%3==0 and -w or w,w*growth,growth)
    end
    if not inst then
        s:draw("ends","end_dust",x,y,z,d*(.88+.23*fade),nil,1-fade,0,nil,true)
        return
    end
    for i=1,2 do
        local a=t*.91+i*math.pi
        s:draw(6+i,i==1 and "wind_arc_a" or "wind_arc_b",x+.47*r*math.cos(a),y+.05,
            z+.47*r*math.sin(a),r*1.13,nil,.58,90-math.deg(a),nil,true)
    end
    for i=1,9 do
        local u=(t*.72+i*.371)%1
        local a=t*.39+i*2.4
        local radius=r*(.26+(i*.193)%.64)
        local flake=i%2==1
        local key=(flake and "flake" or "ice")..(1+i%3)
        s:draw(8+i,key,x+radius*math.cos(a),y+r*(.04+.52*(1-u)),z+radius*math.sin(a),
            r*(flake and .073 or .04),nil,.86*math.sin(math.pi*u),nil,nil,true)
    end
    -- Preserve every increment even if multiple pulses arrive in one packet.
    local count=inst._nw_pulse:value()
    s.waves=s.waves or {}
    local life=math.min(.38,math.max(FRAMES,inst._nw_duration:value()/6))
    for i=(s.count or 0)+1,count do s.waves[i]=t-(count-i)*life*.27 end
    s.count=count
    for i,born in pairs(s.waves) do
        local u=(t-born)/life
        if u>=1 then s.waves[i]=nil
        else
            s:draw(20+i,"pulse_wave",x,y+.01,z,d*(1-.9*(1-u)^2),nil,1-u^4,0)
            s:draw(24+i,"pulse_flash",x,y+.23,z,r*(.42+.39*u),nil,1-2*u)
        end
    end
end

local function cross(s)
    local inst=s.inst
    local r,w=inst._nw_radius:value(),2*inst._nw_width:value()
    if r<=0 or w<=0 then return end
    local x,y,z,t=s.x,s.y+.02,s.z,s.t
    local burst=inst.prefab=="nw_death_cross_burst"
    local u=s:progress()
    local energy=not burst and u>=.75
    local fade=burst and math.max(0,(u*burst_time-.18)/.14) or 0
    local phase=math.floor(t*18)%2+1
    local arm=fade>0 and "fade_arm" or burst and "strike_arm_"..phase
        or energy and "charge_arm" or "warn_arm_"..phase
    local width=w*(fade>0 and .34*(1-fade) or burst and 1 or energy and .49 or .29)
    local alpha=burst and 1-fade or energy and .92+.08*math.sin(62*t) or .65+.17*math.sin(16*t)
    -- Gameplay uses the union of two world-aligned rectangles. Never inherit
    -- field velocity heading, caster facing, camera rotation or parent scale.
    s:draw(1,arm,x,y,z,2*r,width,alpha,0)
    s:draw(2,arm,x,y,z,2*r,width,alpha,90)
    local core=fade>0 and "fade_cross" or burst and "strike_core" or "warn_core"
    s:draw(3,core,x,y+.01,z,w*(burst and 1.43 or energy and .97 or .64),nil,alpha,0)
    if not burst then s:draw(4,"warn_diamond",x,y+.015,z,.42*w,nil,alpha,0) end
    for i=0,3 do
        local axis=i%2
        local a=burst and u or 1-(t*(energy and 3.8 or 1.9)+i*.26)%1
        local offset=r*a*(i<2 and 1 or -1)
        local key=(burst and "spark" or "filament")..(1+i%3)
        s:draw(5+i,key,x+(axis==0 and offset or 0),y+.02,z+(axis==1 and offset or 0),
            w*(burst and .27 or .59),nil,math.sin(math.pi*a)*alpha,axis*90,nil,true)
    end
end

local function make(name,ice,burst)
    local bank=ice and ice_bank or cross_bank
    return Prefab(name,function()
        local inst=CreateEntity()
        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddNetwork()
        Layers.clock(inst,bank)
        if not burst then
            MakeProjectilePhysics(inst,Physics.mass,Physics.radius)
            inst._nw_ground_mask=true
        end
        inst.entity:SetCanSleep(false)
        inst:AddTag("FX");inst:AddTag("NOCLICK");inst.persists=false
        inst._nw_radius=net_float(inst.GUID,"nw_cross.radius")
        if ice then inst._nw_pulse=net_tinybyte(inst.GUID,"nw_cross.pulse")
        else inst._nw_width=net_float(inst.GUID,"nw_cross.width") end
        inst.entity:SetPristine()
        Layers.attach(inst,bank,ice and frost or cross,ice and .21 or nil)
        if not TheWorld.ismastersim then return inst end
        if not ice then
            function inst:SetFootprint(radius,width,delay)
                self._nw_radius:set(radius);self._nw_width:set(width)
                self:SetDuration(delay or burst_time)
            end
        end
        if burst then inst:DoTaskInTime(burst_time,inst.Remove)
        else inst.Launch=Fields.launch end
        return inst
    end,{Asset("ANIM","anim/"..bank..".zip")},not ice and not burst and {"nw_death_cross_burst"} or nil)
end
return make("nw_freeze_field",true,false),make("nw_death_cross",false,false),make("nw_death_cross_burst",false,true)
