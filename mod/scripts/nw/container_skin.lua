-- These definitions are shared by both peers. Only the native container's
-- visual callback constructs widgets on the client.
local atlas=require("nw/constants/arcane_ui").atlas
local M={}

function M.slots(positions)
    local backgrounds={}
    for i=1,#positions do backgrounds[i]={atlas=atlas,image="slot.tex"} end
    return backgrounds
end

function M.frame(widget,width,height,offset)
    widget.slotbg=M.slots(widget.slotpos)
    widget.bgatlas,widget.bgimage=atlas,"wand_2_2.tex"
    widget.bganim_visualfn=function(anim)
        local bg=anim.parent.bgimage
        bg:SetPosition(0,offset or 0)
        bg:SetSize(width-32,height-32)
        if not bg.nw_frame then
            bg.nw_frame=bg:AddChild(require("widgets/nw_wandframe")())
        end
        bg.nw_frame:SetSize(width,height)
    end
    return widget
end

return M
