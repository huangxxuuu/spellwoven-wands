-- Both arc styles use the current camera heading and sample pixel density
-- at both endpoints. Keep the authored section lengths in each profile.
local Electric=require("nw/electric_visual")
local M={}

-- Select one of the authored spans before stretching the drawing.
function M.fit(C,length,size)
    local ratio=length/(C.section*size)
    local prefix="arc_"
    if ratio<.75 then
        prefix="short_"
        ratio=ratio/.6
        if ratio<.75 then size=size*ratio/.75;ratio=.75 end
    elseif ratio>1.35 then
        prefix="long_"
        ratio=ratio/1.2
        if ratio>1.35 then size=size*ratio/1.35;ratio=1.35 end
    end
    return prefix,ratio,size
end

function M.span(C,length,size)
    local n=math.max(1,math.floor(length/(C.section*size)+.5))
    return n,M.fit(C,length/n,size)
end

local function screen_point(C,sim,x,y,z,rx,rz)
    local px,py=sim:GetScreenPos(x,y,z)
    local right,up=sim:GetScreenPos(x+rx,y,z+rz)
    if not (px and py and right and up) then return end
    local dx,dy=right-px,up-py
    local ppu=math.sqrt(dx*dx+dy*dy)/C.ruler
    if ppu>.001 and ppu<math.huge then return px,py,ppu end
end

function M.screen(C,x0,y0,z0,dx,dy,dz,heading)
    local sim=TheSim
    if not (sim and sim.GetScreenPos) then return end
    local rx,rz=-math.sin(heading)*C.ruler,math.cos(heading)*C.ruler
    local x,y,a=screen_point(C,sim,x0,y0,z0,rx,rz)
    local tx,ty,b=screen_point(C,sim,x0+dx,y0+dy,z0+dz,rx,rz)
    if not (a and b) then return end
    local sx,sy=tx-x,y-ty
    local pixels=math.sqrt(sx*sx+sy*sy)
    if pixels<.5 then return 0,0,1,1,0 end
    local distance=math.sqrt(dx*dx+dy*dy+dz*dz)
    if pixels<=(a+b)*distance+1 then return sx,sy,a,b,pixels end
end

function M.project(C,x0,y0,z0,dx,dy,dz,heading,pitch)
    local sx,sy,ppu0,ppu1,pixels=M.screen(C,x0,y0,z0,dx,dy,dz,heading)
    if not sx then
        sx,sy=Electric.project(dx,dy,dz,heading,pitch)
        ppu0,ppu1=1,1
        pixels=math.sqrt(sx*sx+sy*sy)
    end
    return sx,sy,ppu0,ppu1,pixels,pixels*2/(ppu0+ppu1)
end

return M
