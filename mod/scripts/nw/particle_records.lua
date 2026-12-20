-- Free records never cross emitters. Channels own their motion fields and
-- overwrite them at birth. Light history, UV and size belong to one lifetime.
local M={}

function M.take(s)
    local free=s.free
    if not free or #free==0 then return {} end
    local p=free[#free]
    free[#free]=nil
    p.strength,p.dark_since,p.dark_from=nil,nil,nil
    p.birth_size,p.u_frame,p.v_frame=nil,nil,nil
    return p
end

function M.keep(s,p,capacity)
    local free=s.free
    if not free then free={};s.free=free end
    if not capacity or #free<capacity then free[#free+1]=p end
end

return M
