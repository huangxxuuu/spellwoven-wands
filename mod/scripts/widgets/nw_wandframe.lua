local C=require("nw/constants/arcane_ui")
local Widget=require("widgets/widget")
local Image=require("widgets/image")

local Frame=Class(Widget,function(self,style,edge)
    Widget._ctor(self,"nw_wandframe")
    style=style or "wand"
    self.edge=edge or C.edges[style]
    self.pieces={}
    for row=1,3 do
        for col=1,3 do
            local piece=self:AddChild(Image(C.atlas,string.format("%s_%d_%d.tex",style,row,col)))
            piece:SetClickable(false)
            self.pieces[#self.pieces+1]=piece
        end
    end
end)
function Frame:SetSize(width,height)
    local edge=math.min(self.edge,(width-1)/2,(height-1)/2)
    local widths={edge,width-edge*2,edge}
    local heights={edge,height-edge*2,edge}
    local xs={-width/2+edge/2,0,width/2-edge/2}
    local ys={height/2-edge/2,0,-height/2+edge/2}
    for row=1,3 do
        for col=1,3 do
            local piece=self.pieces[(row-1)*3+col]
            piece:SetSize(widths[col],heights[row])
            piece:SetPosition(xs[col],ys[row])
        end
    end
end
return Frame
