-- One compilation owns its hand, discard and RNG. The source deck is read
-- through a cursor and is never modified, including on a failed preview.
local Copy=require("nw/util").copy
local RNG=require("nw/rng")
local D=require("nw/definitions")
local Deck={}
Deck.__index=Deck

function Deck.is_passive(card,definitions)
    local d=(definitions or D.spells)[card.spell_id]
    return d and d.kind=="passive"
end

function Deck.initial(cards,stats,seed,definitions)
    local deck={}
    for _,card in ipairs(cards) do
        if card and not Deck.is_passive(card,definitions) then deck[#deck+1]=card.card_uid end
    end
    local rng=RNG.new(seed or 1)
    if stats.shuffle then rng:shuffle(deck) end
    return {mana=stats.mana_max,deck=deck,discard={},reload_delta=0,
        rng_state=rng.state,remaining_cast=0,remaining_recharge=0}
end

local function register_pile(list,cards,available)
    for _,id in ipairs(list) do
        if not cards[id] or available[id] then return false end
        available[id]=true
    end
    return true
end

function Deck.open(wand,definitions)
    local cards,available={},{}
    for _,card in ipairs(wand.cards) do
        if card then
            local id=card.card_uid
            if cards[id]~=nil then return nil,"DUPLICATE_CARD" end
            -- Passive slots still reserve their UID.
            cards[id]=not Deck.is_passive(card,definitions) and card or false
        end
    end
    local runtime=wand.runtime
    if not register_pile(runtime.deck,cards,available)
        or not register_pile(runtime.discard,cards,available) then return nil,"INVALID_DECK" end
    for id,card in pairs(cards) do
        if card and not available[id] then return nil,"INVALID_DECK" end
    end
    local state={}
    for key,value in pairs(runtime) do
        if key~="deck" then state[key]=Copy(value) end
    end
    return setmetatable({cards=cards,slots=wand.cards,available=available,hand={},
        deck=runtime.deck,first=1,wrapped=false,state=state,
        rng=RNG.new(state.rng_state),shuffle=wand.stats.shuffle},Deck)
end

-- Unique UIDs make a slot scan equivalent to sorting by physical position.
-- Only shuffle after restoring that order, including when wrapping mid-cast.
local function ordered(self,members)
    local deck={}
    for _,card in ipairs(self.slots) do
        if card and members[card.card_uid] then deck[#deck+1]=card.card_uid end
    end
    if self.shuffle then self.rng:shuffle(deck) end
    return deck
end

function Deck:take(allow_wrap)
    local wrapped_now=false
    if self.first>#self.deck then
        if not allow_wrap or self.wrapped or #self.state.discard==0 then return end
        -- With the deck exhausted, every card outside the hand is discarded.
        self.deck=ordered(self,self.available)
        self.state.discard={}
        self.first,self.wrapped,wrapped_now=1,true,true
    end
    local id=self.deck[self.first]
    self.first=self.first+1
    return id,wrapped_now
end

function Deck:hold(id)
    self.available[id]=nil
    self.hand[#self.hand+1]=id
end

function Deck:finish()
    local state=self.state
    local recharge=self.wrapped or self.first>#self.deck
    if recharge then
        state.deck=ordered(self,self.cards)
        state.discard={}
    else
        local deck={}
        for i=self.first,#self.deck do deck[i-self.first+1]=self.deck[i] end
        state.deck=deck
        local discard=state.discard
        for _,id in ipairs(self.hand) do discard[#discard+1]=id end
    end
    state.rng_state=self.rng.state
    return recharge
end

return Deck
