local C=require("nw/constants/dark_fog").sources
local spatial_key=require("nw/spatial_key")
local CELL=C.cell
local CELL_PAD=CELL/math.sqrt(2)
local M={}

function M.new()
    return {sources={},members={},cells={},columns={},large={},owners={},merge={},count=0,serial=0}
end

-- Keep the original string-keyed cells for refresh traversal. Point lookups
-- can use the same cells by integer coordinates without allocating nine keys.
local function add_cell(pool,source,rec)
    local ix,iz=math.floor(rec.x/CELL),math.floor(rec.z/CELL)
    local column=pool.columns[ix]
    if not column then column={};pool.columns[ix]=column end
    local cell=column[iz]
    if not cell then
        local key=ix..":"..iz
        cell={ix=ix,iz=iz,key=key,x=(ix+.5)*CELL,z=(iz+.5)*CELL,radius=0,max_count=0,sources={}}
        pool.cells[key]=cell
        column[iz]=cell
    end
    if rec.radius>cell.radius then cell.radius=rec.radius;cell.max_count=0 end
    if rec.radius==cell.radius then cell.max_count=cell.max_count+1 end
    cell.query_radius=cell.radius+CELL_PAD
    cell.sources[source]=true
    rec.cell=cell.key
    if rec.radius>CELL then pool.large[source]=true end
end

local function remove_cell(pool,source,rec)
    local cell=pool.cells[rec.cell]
    cell.sources[source]=nil
    pool.large[source]=nil
    if rec.radius~=cell.radius then return end
    cell.max_count=cell.max_count-1
    if cell.max_count>0 then return end
    -- Losing one of several equal maxima does not require a rescan.
    cell.radius=0
    for other in pairs(cell.sources) do
        local r=pool.sources[other].radius
        if r>cell.radius then cell.radius=r;cell.max_count=0 end
        if r==cell.radius then cell.max_count=cell.max_count+1 end
    end
    if cell.max_count==0 then
        pool.cells[rec.cell]=nil
        local column=pool.columns[cell.ix]
        column[cell.iz]=nil
        if not next(column) then pool.columns[cell.ix]=nil end
    else
        cell.query_radius=cell.radius+CELL_PAD
    end
end

function M.covers(pool,cell,x,z,live)
    for source in pairs(cell.sources) do
        local rec=pool.sources[source]
        if rec and (not live or rec.radius<=CELL)
            and (rec.x-x)^2+(rec.z-z)^2<=rec.radius_squared
            and (not live or source:IsValid() and not source._nw_dark_inactive) then return true end
    end
    return false
end

function M.contains(pool,x,z)
    local cx,cz=math.floor(x/CELL),math.floor(z/CELL)
    for ix=cx-1,cx+1 do
        local column=pool.columns[ix]
        if column then
            for iz=cz-1,cz+1 do
                local cell=column[iz]
                if cell and M.covers(pool,cell,x,z,true) then return true end
            end
        end
    end
    for source in pairs(pool.large) do
        local rec=pool.sources[source]
        if rec and (rec.x-x)^2+(rec.z-z)^2<=rec.radius_squared
            and source:IsValid() and not source._nw_dark_inactive then return true end
    end
    return false
end

-- Preserve the original tostring(radius) grouping, including rounding. The
-- quantization width still uses the actual radius of each incoming cloud.
local function group_for(owner,r,create)
    if owner.last_group and owner.last_group.radius==r then return owner.last_group end
    local label=tostring(r)
    local group=owner.groups[label]
    if not group and create then
        group={label=label,radius=r,slots={},count=0}
        owner.groups[label]=group
    end
    owner.last_group=group
    return group
end

local function merge_key(x,z,r)
    local width=math.min(C.merge_max_width,r/C.merge_radius_divisor)
    return spatial_key(math.floor(x/width+.5),math.floor(z/width+.5),0,0)
end

function M.lookup(pool,key,x,z,r)
    local owner=pool.merge[key]
    local group=owner and group_for(owner,r,false)
    return group and group.slots[merge_key(x,z,r)]
end

-- Two intrusive queues share each record. Expiry and Boss dispersal may
-- remove a middle entry from both queues before either cap is reached.
function M.add(pool,source,key,x,z,r,expires)
    local owner=pool.merge[key]
    if not owner then owner={groups={}};pool.merge[key]=owner end
    local group=group_for(owner,r,true)
    local slot=merge_key(x,z,r)
    pool.serial=pool.serial+1
    local rec={source=source,owner=key,x=x,z=z,radius=r,radius_squared=r^2,group=group,merge=slot,
        order=pool.serial,expires=expires,prev=pool.tail,owner_prev=owner.tail}
    if pool.tail then pool.tail.next=rec else pool.head=rec end
    if owner.tail then owner.tail.owner_next=rec else owner.head=rec end
    pool.tail,owner.tail=rec,rec
    group.count=group.count+1
    group.slots[slot]=source
    pool.sources[source]=rec
    pool.count=pool.count+1
    pool.owners[key]=(pool.owners[key] or 0)+1
    add_cell(pool,source,rec)
end

function M.oldest(pool,key,source,own_over)
    local rec
    if own_over then
        local owner=pool.merge[key]
        rec=owner and owner.head
        if rec and rec.source==source then rec=rec.owner_next end
    else
        rec=pool.head
        if rec and rec.source==source then rec=rec.next end
    end
    return rec and rec.source
end

function M.remove(pool,source,rec)
    local owner=pool.merge[rec.owner]
    if rec.prev then rec.prev.next=rec.next else pool.head=rec.next end
    if rec.next then rec.next.prev=rec.prev else pool.tail=rec.prev end
    if rec.owner_prev then rec.owner_prev.owner_next=rec.owner_next else owner.head=rec.owner_next end
    if rec.owner_next then rec.owner_next.owner_prev=rec.owner_prev else owner.tail=rec.owner_prev end
    rec.next,rec.prev,rec.owner_next,rec.owner_prev=nil,nil,nil,nil
    pool.sources[source]=nil
    pool.count=pool.count-1
    pool.owners[rec.owner]=pool.owners[rec.owner]-1
    remove_cell(pool,source,rec)
    local group=rec.group
    -- A newer short-lived replacement owns the slot. Never resurrect an
    -- earlier cloud when that replacement is removed.
    if group.slots[rec.merge]==source then group.slots[rec.merge]=nil end
    group.count=group.count-1
    if group.count==0 then
        owner.groups[group.label]=nil
        if owner.last_group==group then owner.last_group=nil end
    end
    if not owner.head then pool.merge[rec.owner]=nil end
end

return M
