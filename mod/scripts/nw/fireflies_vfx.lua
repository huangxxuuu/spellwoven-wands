local C = require("nw/util").copy(require("nw/constants/visuals/fireflies_vfx"))
local Flight = require("nw/elemental_flight")
local jump_squared = require("nw/constants/motion").orbit.owner_jump_squared

-- Remember each mark's actual world-space birth point. The field may be
-- moving independently and a spring-following escort can lag behind it.
local function mark(part, slot, age, elapsed, scale, setback)
    local birth = age-elapsed
    local point = part[slot]
    if not point or math.abs(point.birth-birth)>.001 then
        local dx,dz = part.dx or 1,part.dz or 0
        local length = math.sqrt(dx*dx+dz*dz)
        dx,dz = dx/length,dz/length
        point = {birth=birth,x=part.x-dx*setback*scale,y=part.y-.062*scale,
            z=part.z-dz*setback*scale,dx=dx,dz=dz}
        part[slot] = point
    end
    return point.x-part.x,point.y-part.y,point.z-part.z,point.dx,point.dz
end

local motes = {"mote_warm", "mote_tiny"}
local function hover_detail(part, ink, age, scale)
    local offset = .26*part.phase
    if part.dx and part.dx^2+part.dz^2>jump_squared then
        part.wisp,part[1],part[2]=nil,nil,nil
        part.dx,part.dz=nil,nil
        return
    end
    local wisp = C.wisp
    local elapsed = age - offset - .035
    if elapsed >= 0 and elapsed%wisp.period < wisp.life then
        elapsed = elapsed%wisp.period
        local t = elapsed/wisp.life
        local x,y,z,tx,tz = mark(part, "wisp", age, elapsed, scale, .305)
        local dir = Flight.motion_direction(C.id, part.x+x,part.y+y,part.z+z, tx,0,tz, C.directions)
        local angle = -360*dir/C.directions
        local left = dir>C.directions/4 and dir<3*C.directions/4
        ink:billboard("wisp", "orbit_wisp", wisp.width*scale*(.87+.22*t),
            x,y,z, .62*math.sin(math.pi*t), left and 180-angle or angle, wisp.style, left)
    end
    local dust = C.motes
    for i, clip in ipairs(motes) do
        elapsed = age - offset - (i-1)*dust.period/2
        if elapsed >= 0 and elapsed%dust.period < dust.life then
            elapsed = elapsed%dust.period
            local t = elapsed/dust.life
            local x,y,z = mark(part, i, age, elapsed, scale, .215)
            local drift = t*math.sqrt(scale)
            local sign = i==1 and 1 or -1
            ink:billboard(i, clip, (i==1 and .143 or .089)*scale*(1-.32*t),
                x+sign*.067*drift, y+(.24+.055*i)*drift, z-sign*.041*drift,
                .88*math.sin(math.pi*t), nil, dust.style)
        end
    end
end

local function launch(f)
    return {anim="flutter_glow", angle=f.angle, life=.1, scale=.57,
        finish_scale=1.48, alpha=.69, fade=.19}
end

local function stroke(f)
    local back = .68*f.size
    return {x=-back*f.dx, y=-.155*f.size, z=-back*f.dz, angle=f.angle}
end

local function filament(t)
    return t<.57 and 0 or 1
end

local function dust(f, r)
    local sign = r()<.5 and -1 or 1
    local k = math.sqrt(f.size)
    local side = sign*(.065+.13*r())
    local drift = sign*(.20+.36*r())*k
    return {
        x = (-.37*f.dx-side*f.dz)*f.size, z = (-.37*f.dz+side*f.dx)*f.size,
        y = (.15*r()-.084)*f.size,
        vx = -drift*f.dz, vz = drift*f.dx, vy = (.54+.53*r())*k,
        angle = sign*18*r(), spin = sign*71, tile = math.floor(4*r()),
        life = .275 + .08*r(),
    }
end

local function burst(f, r, emit)
    local sign = r()<.5 and -1 or 1
    local k = math.sqrt(f.size)
    for _, clip in ipairs(motes) do
        local speed = sign*(2.2+1.15*r())*k
        emit({
            anim = clip, delay = .058, life = .141, fade = .32,
            scale = sign>0 and .15 or .12, finish_scale = .48, alpha = .91,
            vx = -speed*f.dz, vz = speed*f.dx, vy = (.72+1.78*r())*k,
        })
        sign = -sign
    end
end

C.hover_detail, C.launch, C.burst = hover_detail, launch, burst
C.tail.spawn, C.tail.tile_at, C.dust.spawn = stroke, filament, dust

return require("nw/flight_vfx_profile").make("fireflies", C)
