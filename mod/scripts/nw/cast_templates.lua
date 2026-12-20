local Copy=require("nw/util").copy
local Components=require("nw/spell_components")
local M={}
local scale_fields={"damage","jump_damage","burn_damage","end_damage","growth_damage","planar","heal"}

-- Secondary emitters feed the normal executor. Each invocation owns the
-- mutable next state, including when Launch immediately triggers another shot.
function M.single(projectile)
    return {root_block=1,projectile_count=1,next_state={rng_state=1},
        blocks={{projectiles={projectile}}}}
end

-- nil = unseen, false = on the current path, number = completed subtree.
-- A zero-shot payload is valid and its parent still emits a shot.
local function count(blocks,sizes,index)
    local b,n=blocks[index],0
    if not b then return nil end
    sizes[index]=false
    for _,p in ipairs(b.projectiles) do
        local child=0
        if p.payload then
            child=sizes[p.payload]
            if child==nil then child=count(blocks,sizes,p.payload) end
            if not child then return nil end
        end
        n=n+(p.count or 1)*(1+child)
    end
    sizes[index]=n*(b.copies or 1)
    return sizes[index]
end

function M.sizes(blocks)
    local sizes={}
    for i in ipairs(blocks) do
        if not sizes[i] and not count(blocks,sizes,i) then return nil,"INVALID_PLAN" end
    end
    return sizes
end

-- The executor needs only graph validity. Side shots and ordinary single
-- blocks with no payloads have no edges to validate and need no size table.
function M.validate(blocks)
    if blocks[1] and not blocks[2] then
        for _,p in ipairs(blocks[1].projectiles) do
            if p.payload then return M.sizes(blocks) end
        end
        return true
    end
    return M.sizes(blocks)
end

function M.resolver()
    local primary,secondary
    return function(original,fraction,limited)
        if fraction==1 and not limited then return original end
        local templates
        if limited then
            secondary=secondary or {}
            templates=secondary
        else
            primary=primary or {}
            templates=primary
        end
        local variants=templates[original]
        if not variants then variants={};templates[original]=variants end
        if variants[fraction] then return variants[fraction] end
        local p=Copy(original)
        if fraction~=1 then
            p.effect_scale=fraction
            for _,field in ipairs(scale_fields) do
                if p[field] then p[field]=p[field]*fraction end
            end
        end
        if limited then
            p.flags.melee_mark=nil
            p.freeze,p.flags.heal_ally,p.flags.leech,p.flags.knockback=nil,nil,nil,nil
            p.secondary=true
            p.suppress_support=Components.of(p).suppress_secondary==true
        end
        variants[fraction]=p
        return p
    end
end

function M.snapshot(blocks,root,scale,secondary,seed)
    if not root then return end
    local plan={blocks={},next_state={rng_state=seed or 1},payload_root=true,
        payload_scale=scale or 1,payload_secondary=secondary or false}
    local mapped={}
    local function collect(index)
        if mapped[index] then return mapped[index] end
        local n=#plan.blocks+1
        mapped[index]=n
        local b=Copy(blocks[index])
        b.id=n;plan.blocks[n]=b
        for _,p in ipairs(b.projectiles) do
            if p.payload then p.payload=collect(p.payload) end
        end
        return n
    end
    collect(root)
    plan.projectile_count=assert(M.sizes(plan.blocks))[1]
    return plan
end
return M
