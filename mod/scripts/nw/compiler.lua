local Bounds=require("nw/constants/limits")
local Modifier=require("nw/constants/modifiers")
local U=require("nw/util")
local D=require("nw/definitions")
local Deck=require("nw/compile_deck")
local Block=require("nw/compile_block")
local Templates=require("nw/cast_templates")
local Components=require("nw/spell_components")
local M={is_passive=Deck.is_passive,initial=Deck.initial}
local default_limits={}

local function compile_once(wand, definitions, limits)
    local builtin=definitions==D.spells
    local card_limit=#wand.cards*Bounds.compile_card_factor
    local max_steps=limits.steps or math.max(Bounds.compile_min_steps,card_limit)
    local max_nodes=limits.nodes or math.max(Bounds.compile_min_nodes,card_limit)
    local max_depth, max_projectiles = limits.depth or 0, limits.projectiles or 0
    if max_depth==0 then max_depth=math.huge end
    if max_projectiles==0 then max_projectiles=math.huge end
    local deck,invalid=Deck.open(wand,definitions)
    if not deck then return nil,invalid end
    local stats,state,cards=wand.stats,deck.state,deck.cards
    local trace,blocks={},{}
    local mana_required, next_afford = 0, math.huge
    local steps,nodes,error_code=0,0,nil
    -- Built-in fans are small integer offsets. Carry them down the current
    -- block once. External definitions may use fractional angles and retain
    -- the original inside-out addition order to avoid rounding differences.
    local function draw(b,allow_wrap,formation)
        while not error_code do
            local id,wrapped_now=deck:take(allow_wrap)
            if id==nil then return end
            if wrapped_now then trace[#trace+1]={event="wrap",block=b.id} end
            steps = steps + 1
            if steps > max_steps then error_code = "COMPILE_LIMIT"; return end
            local d = definitions[cards[id].spell_id]
            if not d or state.mana < d.mana then
                if d then next_afford=math.min(next_afford, wand.runtime.mana-state.mana+d.mana) end
                state.discard[#state.discard+1] = id
                trace[#trace+1] = { event = d and "skip_mana" or "skip_unknown", card = id, block = b.id }
            else
                nodes = nodes + 1
                if nodes > max_nodes then error_code = "COMPILE_LIMIT"; return end
                state.mana = state.mana - d.mana
                mana_required = math.max(mana_required, wand.runtime.mana - state.mana)
                state.reload_delta = state.reload_delta + (d.recharge or 0)
                deck:hold(id)
                b.delay = b.delay + d.delay
                trace[#trace+1] = { event = "execute", card = id, block = b.id, mana = state.mana }
                local c=d.components
                if c.modify then
                    Block.modify(b,d,max_projectiles)
                    if not c.draw then allow_wrap=true end
                end
                if c.draw then
                    for lane=1,c.draw do
                        local first,offset=nil,formation
                        if d.fan then
                            if builtin then offset=(formation or 0)+d.fan[lane]
                            else first=#b.projectiles+1 end
                        end
                        if not draw(b,true,offset) then break end
                        if first then
                            for i=first,#b.projectiles do
                                local p=b.projectiles[i]
                                p.formation=(p.formation or 0)+d.fan[lane]
                            end
                        end
                    end
                    return true
                elseif c.prepare then
                    -- Nested recipe data is immutable. The compiler only writes
                    -- this descriptor's own fields and its fresh block flags.
                    local p = U.shallow(d)
                    p.journal_id=cards[id].spell_id
                    if formation then p.formation=(p.formation or 0)+formation end
                    b.projectiles[#b.projectiles+1] = p
                    if c.accept_imprint==true or c.accept_imprint and c.accept_imprint==b.imprint then
                        p.event=p.event or b.imprint
                        if p.event=="timer" then p.time=p.time or Modifier.trigger.time end
                        b.imprint=nil
                    end
                    if p.event then
                        if b.depth >= max_depth then error_code = "COMPILE_LIMIT"; return end
                        local child = Block.new(blocks,b.depth + 1)
                        p.payload = child.id
                        draw(child, true)
                    end
                    return true
                elseif not c.modify then error_code = "INVALID_SPELL" end
            end
        end
    end
    local root = Block.new(blocks,0)
    if wand.always_cast then
        local d = definitions[wand.always_cast]
        if not d or d.kind ~= "modifier" then return nil, "INVALID_ALWAYS_CAST" end
        Block.modify(root,d,max_projectiles)
        root.delay = root.delay + d.delay
        state.reload_delta = state.reload_delta + (d.recharge or 0)
    end
    for _ = 1, stats.draw_count do
        if not draw(root,false) then break end
    end
    if error_code then return nil, error_code end
    local cooldown_floor=Block.finalize(blocks,stats)
    local sizes,err=Templates.sizes(blocks)
    if not sizes then return nil,err end
    for _,count in ipairs(sizes) do
        if count>max_projectiles then return nil,"PROJECTILE_LIMIT" end
    end
    local recharge=deck:finish()
    state.remaining_cast = math.max(0, cooldown_floor, stats.cast_delay + root.delay)
    state.remaining_recharge = recharge and math.max(0, stats.recharge + state.reload_delta) or 0
    if recharge then state.reload_delta=0 end
    local mana_spent = wand.runtime.mana - state.mana
    state.mana = math.min(stats.mana_max, state.mana)
    return { next_state = state, root_block = root.id, blocks = blocks, trace = trace,
        wrapped = deck.wrapped, recharged = recharge, projectile_count = sizes[1],
        mana_spent = mana_spent, mana_required = mana_required, next_afford = next_afford,
        cooldown = math.max(state.remaining_cast, state.remaining_recharge) }
end

-- A dry preview normally waits for mana. At full mana a partly spent deck
-- can instead be stuck forever behind modifiers that consume the entire
-- allowance. Try one normal reload, discarding every speculative change.
function M.compile(wand, definitions, limits)
    definitions=definitions or D.spells
    if definitions~=D.spells then definitions=Components.catalog(definitions) end
    limits=limits or default_limits
    local plan,err=compile_once(wand,definitions,limits)
    if not plan then return nil,err end
    local r,stats=wand.runtime,wand.stats
    if plan.projectile_count>0 or not plan.recharged or plan.next_afford==math.huge
        or #r.discard==0 then return plan end
    if r.mana<stats.mana_max then
        plan.next_afford=math.min(plan.next_afford,stats.mana_max)
        return plan
    end

    local fresh=U.shallow(wand)
    fresh.runtime=Deck.initial(wand.cards,stats,r.rng_state,definitions)
    local retry,why=compile_once(fresh,definitions,limits)
    if not retry then return nil,why end
    if retry.projectile_count==0 then return plan end
    local state=retry.next_state
    state.remaining_recharge=math.max(state.remaining_recharge,stats.recharge+r.reload_delta)
    retry.cooldown=math.max(state.remaining_cast,state.remaining_recharge)
    retry.ready_min_mana=stats.mana_max
    return retry
end
return M
