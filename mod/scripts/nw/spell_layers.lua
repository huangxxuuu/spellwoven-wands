-- World-space layers are independent of a moving root's rotation and scale.
-- A rig owns one clock, including any brief, frozen-in-place release.
local Glow=require("nw/projectile_glow")
local Painted=require("nw/painted_layers")
local M={}
M.__index=M

-- Positions are absolute world coordinates.
-- A non-nil rotation selects a ground layer, frame seeks a compiled pose.
function M:draw(slot,clip,x,y,z,w,h,alpha,rotation,frame,detail)
    if alpha<=0 or w==0 or h==0 then return end
    local layer=self.styles[slot]
    if not layer then
        layer={extra=detail,order=rotation and 1 or 3}
        self.styles[slot]=layer
    end
    layer.depth=h and h/math.abs(w) or 1
    local ink=self.ink
    local p
    if rotation then
        p=ink:ground(slot,clip,w,x-self.x,z-self.z,alpha,rotation,layer)
    else
        p=ink:billboard(slot,clip,math.abs(w),x-self.x,y-self.y,z-self.z,alpha,nil,layer,w<0)
    end
    if p and frame and p.layer_frame~=frame then
        p.fx.AnimState:SetTime((frame+.1)*FRAMES)
        p.layer_frame=frame
    end
end

function M:stop()
    if self.stopped then return end
    self.stopped=true
    if self.task then self.task:Cancel();self.task=nil end
    if self.inst then self.inst:RemoveEventCallback("onremove",self.detach) end
    self.world:RemoveEventCallback("onremove",self.stop_world)
    self.ink:clear()
end

function M.attach(inst,bank,render,fade)
    if TheNet:IsDedicated() then return end
    local s=setmetatable({inst=inst,ink=Painted.new(bank,inst),styles={},world=TheWorld},M)
    local function tick()
        if s.stopped then return end
        s.now=GetTime()
        s.ambient=Glow.ambient_floor()
        if s.inst then
            s.hidden=not s.inst.entity:IsVisible()
            if s.hidden then s.ink:clear();return end
            s.x,s.y,s.z=s.inst.Transform:GetWorldPosition()
            s.start=s.start or s.now
            s.t=s.now-s.start
        else
            s.fade=(s.now-s.endtime)/fade
            if s.fade>=1 then s:stop();return end
        end
        s.ink:begin(s.x,s.y,s.z,s.now,s.ambient)
        render(s)
        s.ink:finish()
    end
    s.stop_world=function() s:stop() end
    s.detach=function()
        s.inst=nil
        s.ink.source=nil
        if fade and s.start and not s.hidden and s.world:IsValid() then
            s.task:Cancel()
            s.endtime=GetTime()
            s.task=s.world:DoPeriodicTask(FRAMES,tick,0)
        else s:stop() end
    end
    inst:ListenForEvent("onremove",s.detach)
    s.world:ListenForEvent("onremove",s.stop_world)
    s.task=inst:DoPeriodicTask(FRAMES,tick,0)
    return s
end

-- The network root plays only an empty normalized one-second timeline.
function M.clock(inst,bank)
    inst.AnimState:SetBank(bank)
    inst.AnimState:SetBuild(bank)
    inst.AnimState:PlayAnimation("clock")
    inst._nw_duration=net_float(inst.GUID,"nw_clock.duration")
    if TheWorld.ismastersim then
        function inst:SetDuration(seconds)
            self._nw_duration:set(seconds)
            self.AnimState:PlayAnimation("clock")
            self.AnimState:SetDeltaTimeMultiplier(1/math.max(FRAMES,seconds))
        end
    end
end

function M:progress()
    local duration=self.inst._nw_duration:value()
    if duration<=0 then return 0 end
    local a=self.inst.AnimState
    local phase=a:GetCurrentAnimationTime()/math.max(FRAMES,a:GetCurrentAnimationLength())
    -- Maintain continuous progress between replicated poses, even for very
    -- long or short lifetimes. A late replica starts at the received phase.
    self.origin=math.min(self.origin or self.now,self.now-phase*duration)
    return math.min(1,(self.now-self.origin)/duration)
end

return M
