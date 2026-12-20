local M={}

-- Candidates outlive a disabled watcher, but never keep the entity alive.
-- Each shard rebuilds its own transient sets from the normal spawn/load path.
function M.add(world,key,inst)
    if not world then return end
    local sets=world._nw_cleanup_candidates
    if not sets then sets={};world._nw_cleanup_candidates=sets end
    local set=sets[key]
    if not set then
        set={items=setmetatable({},{__mode="k"}),revision=0}
        sets[key]=set
    end
    set.items[inst]=true
end

function M.refresh(world,key,visit)
    local set=world._nw_cleanup_candidates and world._nw_cleanup_candidates[key]
    if not set then return end
    set.revision=set.revision+1
    if not visit then return end
    local revision=set.revision
    -- A removal may register another spell, remove a later item, or trigger
    -- another settings change. New spawns apply the current option themselves.
    local pending={}
    for inst in pairs(set.items) do
        if inst:IsValid() then pending[#pending+1]=inst
        else set.items[inst]=nil end
    end
    for _,inst in ipairs(pending) do
        if TheWorld~=world or set.revision~=revision then return end
        if inst:IsValid() then visit(inst) end
    end
end

return M
