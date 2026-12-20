local C=require("nw/constants/combat")
local M = {}
-- One swept segment can be tested against many different target circles.
function M.sweep(ax, az, dx, dz, a, cx, cz, radius)
    local ox, oz = ax-cx, az-cz
    local c = ox*ox+oz*oz-radius*radius
    if c <= 0 then return 0 end
    if a < C.geometry_length_squared_epsilon then return nil end
    local b = 2*(ox*dx+oz*dz)
    local disc = b*b-4*a*c
    if disc < 0 then return nil end
    local t = (-b-math.sqrt(disc))/(2*a)
    return t >= 0 and t <= 1 and t or nil
end
function M.hit(ax, az, bx, bz, cx, cz, radius)
    local dx, dz = bx-ax, bz-az
    return M.sweep(ax, az, dx, dz, dx*dx+dz*dz, cx, cz, radius)
end
return M
