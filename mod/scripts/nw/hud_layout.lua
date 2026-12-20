local UI=require("nw/constants/ui")
local C,Panel,Status=UI.hud_layout,UI.nw_wandpanel,UI.nw_wandstatus
local mana_range=require("nw/constants/wands").generation.bounds.mana_max
local min_root=math.sqrt(mana_range[1])
local root_span=math.sqrt(mana_range[2])-min_root
local M={slot=C.slot,slot_step=C.slot-C.slot_inset+C.slot_gap,
    mana_width=C.mana_width,mana_height=C.mana_height,status_y=C.status_y}
local before_mana=Panel.manual_width+Status.edit_size[1]+2*Status.side_gap
local after_mana=Status.cast_size[1]+Status.side_gap
function M.mana_width_for(maximum)
    if not maximum or maximum<=0 then return M.mana_width end
    -- A square-root scale keeps low-capacity wands visually distinct.
    local value=math.max(mana_range[1],math.min(mana_range[2],maximum))
    local t=(math.sqrt(value)-min_root)/root_span
    return math.floor(C.mana_min_width+(C.mana_max_width-C.mana_min_width)*t+.5)
end
function M.frame_width(count,mana_width)
    local header_width=before_mana+(mana_width or M.mana_width)+after_mana
    local row_width=(count-1)*M.slot_step+M.slot
    return math.max(header_width,row_width)+C.horizontal_padding
end
function M.status_positions(width,mana_width)
    local half=(width-C.horizontal_padding)/2
    local bar_half=(mana_width or M.mana_width)/2
    -- Keep the bar on the frame centre unless a control would overlap it.
    local min_x=-half+before_mana+bar_half
    local max_x=half-after_mana-bar_half
    return math.max(min_x,math.min(0,max_x)),-half+Panel.manual_width/2
end
function M.bounds(count,mana_width)
    return M.frame_width(count,mana_width)+C.bounds_padding,C.bottom,C.top
end
function M.slot_at(x,y,count)
    if math.abs(y)>(M.slot-C.slot_inset)/2 then return nil end
    local i=math.floor((x+count*M.slot_step/2)/M.slot_step)+1
    if i<1 or i>count then return nil end
    local cx=(i-(count+1)/2)*M.slot_step
    return math.abs(x-cx)<=(M.slot-C.slot_inset)/2 and i or nil
end
function M.state(mana,maximum,cooling,total,cancast)
    local fill=maximum>0 and math.max(0,math.min(1,mana/maximum)) or 0
    local progress=cooling>0 and 1-math.min(1,cooling/math.max(1,total)) or 1
    return fill,progress,cooling>0 and "cooling" or cancast and "ready" or "blocked"
end
return M
