-- Only receivers with a free incoming slot can be sought. Most volleys
-- connect in launch order and never need the spatial index.
local cell_key=require("nw/spatial_key")
local M={}
local PROBES=3

function M.remove(batch,s)
    local key=s.arc_cell
    if not key then return end
    local cell=batch.cells and batch.cells[key]
    if cell then
        local slot,n=s.arc_slot,#cell
        cell[slot]=cell[n]
        cell[slot].arc_slot=slot
        cell[n]=nil
        if n==1 then batch.cells[key]=nil end
    end
    s.arc_cell,s.arc_slot=nil,nil
end

function M.track(batch,s,x,z)
    if not batch.cells or s.arc_in then return end
    local width=batch.width
    local key=cell_key(math.floor(x/width),math.floor(z/width),0,0)
    if key==s.arc_cell then return end
    M.remove(batch,s)
    local cell=batch.cells[key]
    if not cell then cell={};batch.cells[key]=cell end
    local slot=#cell+1
    cell[slot]=s
    s.arc_cell,s.arc_slot=key,slot
end

local function available(other)
    return other and not other.arc_in and not other.arc_suspended and other.inst:IsValid()
        and not (other.inst._nw_stored and other.inst:IsAsleep())
end

local function build(batch,width)
    batch.cells,batch.width={},width
    for i=1,batch.count do
        local other=batch[i]
        if available(other) then
            local x,_,z=other.inst.Transform:GetWorldPosition()
            M.track(batch,other,x,z)
        end
    end
end

-- The original partner's index stays spent after a break. A reverse
-- connection must not turn a broken pair into a second lifetime link.
local function span(s,other,x,z,limit)
    if not available(other) or other.inst==s.inst or other.arc_sent_to==s.arc_index then return end
    local tx,ty,tz=other.inst.Transform:GetWorldPosition()
    local dx,dz=tx-x,tz-z
    if dx*dx+dz*dz<=limit then return other,dx,dz,ty end
end

function M.find(batch,s,x,z,radius)
    local limit=radius*radius
    local index=s.arc_index%batch.count+1
    local other,dx,dz,ty=span(s,batch[index],x,z,limit)
    if other then return other,dx,dz,ty,index end
    if batch.count<=2 then return end
    if not batch.cells then build(batch,radius) end
    local width=batch.width
    local cx,cz=math.floor(x/width),math.floor(z/width)
    -- Rotate a bounded sample within each cell, even if hundreds of
    -- endpoints occupy the same corner just outside the circle.
    local start=s.arc_probe or 0
    s.arc_probe=start+PROBES
    for i=cx-1,cx+1 do
        for j=cz-1,cz+1 do
            local cell=batch.cells[cell_key(i,j,0,0)]
            if cell then
                local n=#cell
                for k=start,start+math.min(n,PROBES)-1 do
                    other,dx,dz,ty=span(s,cell[k%n+1],x,z,limit)
                    if other then return other,dx,dz,ty,other.arc_index end
                end
            end
        end
    end
end

return M
