local C=require("nw/constants/ui_misc").ground_card
local Cards=require("nw/cards")
local Visual=require("nw/card_visuals")
local M={}
local shapes={"R","H","N"}
local single,pairs_by_layout={},{}
for _,shape in ipairs(shapes) do single[shape]="single_"..shape end
for layout=0,8 do
    pairs_by_layout[layout]=shapes[layout%3+1]..shapes[math.floor(layout/3)+1]
end
local banks,symbols={},{}

function M.assets()
    local assets={Asset("ANIM","anim/nw_card_piles.zip")}
    local pages={}
    for _,id in ipairs(Cards.order) do
        local art_id=Visual.cards[id].art_id or id
        local page=math.floor((Cards.codes[art_id]-1)/Visual.page_size)
        if not pages[page] then
            pages[page]=true
            assets[#assets+1]=Asset("ANIM","anim/nw_card_faces_"..page..".zip")
        end
    end
    return assets
end

function M.surface(box,count)
    local top,layout,seen,hexes=nil,0,0,0
    for slot=1,box:GetNumSlots() do
        local card=box:GetItemInSlot(slot)
        if card then
            seen=seen+1
            if seen==1 then top=Cards.codes[card.spell_id] or 0
            elseif seen<=3 then
                local row=Visual.cards[card.spell_id]
                local digit=row and (row.shape=="H" and 1 or row.shape=="N" and 2) or 0
                layout=layout+digit*(seen==2 and 1 or 3)
            else
                local row=Visual.cards[card.spell_id]
                if row and row.shape=="H" then hexes=hexes+1 end
            end
            -- No trailing slot can affect the face after two extra hexes.
            if seen==count or hexes==2 then break end
        end
    end
    return top,layout+hexes*9
end

function M.sequence(count,layout)
    layout=layout or 0
    return count==2 and shapes[layout%3+1] or pairs_by_layout[layout%9]
end

function M.pose(code,count,layout,separated)
    local id=Cards.bycode[code] or "spark"
    local shape=Visual.cards[id].shape
    if count<=1 then return single[shape] or "single_"..shape,id end
    local prefix=shape..M.sequence(count,layout)
    if count==2 then return "two_"..prefix,id end
    if count==3 then return "three_"..prefix,id end
    local hexes=math.floor((layout or 0)/9)
    if count<=C.medium_max_count then return "medium_"..prefix..(hexes>0 and "_hex" or "_plain"),id end
    local style=hexes==0 and "plain" or hexes==1 and "one_hex" or separated and "hex_separated" or "hex_adjacent"
    return "large_"..prefix.."_"..style,id
end

function M.show(inst,code,count,layout,separated)
    local pose,id=M.pose(code,count,layout,separated)
    id=Visual.cards[id].art_id or id
    if not banks[id] then
        banks[id]="nw_card_faces_"..math.floor((Cards.codes[id]-1)/Visual.page_size)
        symbols[id]="face_"..id
    end
    local anim=inst.AnimState
    anim:SetBuild("nw_card_piles")
    anim:SetOrientation(ANIM_ORIENTATION.BillBoard)
    anim:SetLayer(LAYER_BACKGROUND)
    anim:SetSortOrder(C.sort_order)
    anim:OverrideSymbol("face",banks[id],symbols[id])
    anim:SetBankAndPlayAnimation("nw_card_piles",pose)
end

return M
