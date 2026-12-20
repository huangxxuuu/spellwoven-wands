-- The server publishes one immutable chord per hop.
-- Clients draw it without target searches, RNG or damage callbacks.
local C=require("nw/constants/visuals/chain")
local View=require("nw/arc_view")
local Chord=require("nw/arc_geometry")
local Electric=require("nw/electric_visual")
local M={}
local TAU=2*math.pi

-- Zero belongs to other nw_arc_fx users. The hit flag outlives net_entity.
function M.encode(hop,hit,backfire)
    return hop+(backfire and 8 or hit and 4 or 0)
end

local function saturate(t) return math.max(0,math.min(1,t)) end

function M.span(length,size)
    return Chord.span(C,length,size)
end

local function fleck(put,id,kind,seed,age,x,y,z,size,brightness)
    local life=kind=="fleck" and C.fleck_life or C.filament_life
    if age>=life then return end
    local t=age/life
    local angle=(seed%29)*TAU/29
    local r=(.12+.72*t*(2-t))*size
    put(id,kind,kind,seed%12,x+r*math.cos(angle),y+size*(.09+.39*t-.25*t*t),
        z+r*math.sin(angle),size*(.27-.09*t),brightness,saturate((1-t)*1.75),true)
end

function M.frame(s,age,heading,pitch,put,sx,sy,ppu0,ppu1,pixels)
    if age<0 or age>=C.ground_life then return end
    local hop=s.hop
    local brightness=C.brightness[hop]
    local size=math.sqrt(math.max(1,math.min(5,s.size or 1)))
    local seed=(s.seed or 0)+hop*17
    local tx,ty,tz=s.x+s.dx,s.y+s.dy,s.z+s.dz
    local echo_end=C.echo_start+C.echo_life
    if age<echo_end then
        if not sx then
            sx,sy=Electric.project(s.dx,s.dy,s.dz,heading,pitch)
            ppu0,ppu1=1,1
        end
        pixels=pixels or math.sqrt(sx*sx+sy*sy)
        local length=pixels*2/(ppu0+ppu1)
        if length>.001 then
            local dir=math.floor(math.atan2(sy,sx)*C.directions/TAU+.5)%C.directions
            local n,prefix,stretch,base=M.span(length,size)
            local clip,scale=prefix..dir,stretch*base
            local tick=math.floor(age/C.frame+.00001)
            local echo=.87*saturate((echo_end-age)/C.echo_fade)
                *saturate((age-C.echo_start+.012)/.032)
            for i=1,n do
                local u=(i-.5)/n
                -- Pixel density varies linearly along the projected chord.
                -- Invert perspective to place each billboard at its screen
                -- midpoint, then use that midpoint's own pixels/world unit.
                if ppu0~=ppu1 then
                    local density=ppu0+(ppu1-ppu0)*u
                    u=u*ppu1/density
                    prefix,stretch,base=Chord.fit(C,pixels/(n*density),size)
                    clip,scale=prefix..dir,stretch*base
                end
                local x,y,z=s.x+s.dx*u,s.y+s.dy*u,s.z+s.dz*u
                local mirror=(seed+i)%2*5
                local wet=s.backfire and i==1
                if age<C.flash then
                    local pose=wet and 4 or (tick>=3 and 2 or (seed+i+tick)%3)
                    put("arc"..i,wet and "hook" or "arc",clip,mirror+pose,x,y,z,
                        scale,brightness,saturate((C.flash-age)/.046),false)
                end
                if age>=C.echo_start then
                    put("echo"..i,"echo",clip,mirror+3,x,y,z,scale,1,echo,true)
                end
                if i<n and age<C.filament_life then
                    local v=i/n
                    v=v*ppu1/(ppu0+(ppu1-ppu0)*v)
                    local jx,jy,jz=s.x+s.dx*v,s.y+s.dy*v,s.z+s.dz*v
                    if age<C.flash then
                        put("seam"..i,"seam","glow",0,jx,jy,jz,.19*size,brightness,
                            .63*saturate((C.flash-age)/.055),true)
                    end
                    if s.hit then
                        fleck(put,"branch"..i,"filament",seed+i*5,age,jx,jy,jz,size,brightness)
                    end
                end
            end
        end
    end

    -- Empty landings never leave a scorch, an impact flare or a wrapping net.
    if not s.hit then return end
    if age<C.contact then
        local pose=(seed+math.floor(age/C.frame+.00001))%8
        put("net","shock","shock",pose,s.net_x or tx,s.net_y or ty,s.net_z or tz,
            .84*size,brightness,saturate((C.contact-age)/.068),false)
        if age<C.flare_life then
            put("flare","glow","glow",0,tx,ty,tz,.64*size,brightness,
                .86*saturate((C.flare_life-age)/.114),false)
        end
    end
    put("scorch","scorch","scorch",0,tx,C.ground_offset,tz,.86*size,1,
        .87*saturate((C.ground_life-age)/C.ground_fade),true)
    if age<C.sparks_life then
        local t=age/C.sparks_life
        put("sparks","sparks","sparks",seed%12,tx,ty+.16*t*size,tz,
            size*(.64+.82*t),brightness,saturate((1-t)*1.67),true)
    end
    fleck(put,"filament","filament",seed+3,age,tx,ty,tz,size,brightness)
    fleck(put,"fleck","fleck",seed+18,age,tx,ty,tz,size,brightness)
end

M.clear=View.clear
M.glow_envelopes=View.glow_envelopes
M.make_glow=View.make_glow
function M.view(source) return View.new(source,C) end

function M.draw(v,s,age)
    if TheNet and TheNet:IsDedicated() then return end
    local heading,pitch=View.begin(v,C)
    local sx,sy,ppu0,ppu1,pixels
    if age>=0 and age<C.echo_start+C.echo_life then
        sx,sy,ppu0,ppu1,pixels=Chord.screen(C,s.x,s.y,s.z,s.dx,s.dy,s.dz,heading)
    end
    M.frame(s,age,heading,pitch,v.put,sx,sy,ppu0,ppu1,pixels)
    View.finish_frame(v)
end

local function capture(s,inst,age)
    local code=inst._chain_step:value()
    s.hop=(code-1)%4+1
    s.hit=code>4;s.backfire=code>8
    s.size=inst._chain_size:value()
    s.userid=inst._nw_trail_userid:value()
    s.x,s.y,s.z=inst.Transform:GetWorldPosition()
    s.dx,s.dy,s.dz=inst._dx:value(),inst._dy:value(),inst._dz:value()
    local target=inst._contact:value()
    if s.hit and age<C.contact and target and target:IsValid() then
        local x,y,z=target.Transform:GetWorldPosition()
        s.net_lift=s.net_lift or s.y+s.dy-y
        s.net_x,s.net_y,s.net_z=x,y+s.net_lift,z
    else
        s.net_x,s.net_y,s.net_z=nil,nil,nil
    end
end

local function can_detach(s,world,age)
    -- Late replicas finish the contact even if the proxy was already removed.
    return s.hop and (not world.ismastersim or age>=C.contact)
end

function M.attach(inst)
    return View.attach(inst,C,C.ground_life,capture,M.draw,can_detach)
end

return M
