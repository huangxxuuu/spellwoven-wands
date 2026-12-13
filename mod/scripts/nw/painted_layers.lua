-- Reusable, local sprites for painted fields, shields and escorts. A slot
-- keeps its entity while drawn on consecutive frames. Detached pieces never
-- acquire a network transform, collision mask or simulation task.
local Budget = require("nw/trail_budget")
local Glow = require("nw/projectile_glow")
local M = {}
M.__index = M

function M.new(bank, source)
    return setmetatable({bank=bank, source=source, slots={}, total=0, frame=0}, M)
end

function M:begin(x, y, z, now, ambient)
    self.x, self.y, self.z, self.now = x, y, z, now
    self.ambient = ambient or Glow.ambient_floor()
    self.frame = self.frame+1
end

local function dispose(part)
    local owner = part.owner
    owner.slots[part.slot] = nil
    owner.total = owner.total-1
    if part.fx:IsValid() then part.fx:Remove() end
end

local function release(part)
    if part.extra then Budget.remove(part) else dispose(part) end
end

local function create(self, slot, ground, style)
    if TheNet:IsDedicated() then return end
    local extra = style.extra
    if extra and not Budget.can_emit(self.source, style.reserve or 2) then return end
    local fx = CreateEntity()
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX")
    fx:AddTag("NOCLICK")
    fx.persists = false
    local a = fx.AnimState
    local bank = style.bank or self.bank
    a:SetBank(bank)
    a:SetBuild(style.build or bank)
    a:SetOrientation(ground and ANIM_ORIENTATION.OnGround or ANIM_ORIENTATION.BillBoard)
    if ground==true then a:SetLayer(LAYER_BACKGROUND) end
    local part = {owner=self, slot=slot, fx=fx, extra=extra, ground=ground, bank=bank}
    self.slots[slot] = part
    self.total = self.total+1
    if extra then Budget.track(part, self.now, dispose) end
    return part
end

local DEFAULT = {}
local function paint(self, slot, clip, width, x, y, z, alpha, angle, style, ground, mirror)
    style = style or DEFAULT
    if width <= 0 or (alpha and alpha <= 0) then return end
    local part = self.slots[slot]
    if part and (not part.fx:IsValid() or part.ground~=ground or part.extra~=style.extra
            or part.bank~=(style.bank or self.bank)) then
        release(part)
        part = nil
    end
    if not part then
        part = create(self, slot, ground, style)
        if not part then return end
    end
    part.frame = self.frame
    local fx = part.fx
    local a = fx.AnimState
    if part.clip ~= clip then
        a:PlayAnimation(clip, true)
        a:Pause()
        part.clip, part.pose = clip, nil
    end
    local order = style.order or (ground and 1 or 0)
    if order ~= part.order then
        part.order = order
        -- A raised orbit can cross both sides of its caster in one sprite.
        -- Sort the whole horizontal stroke before the bodies, not by its tip.
        if ground then a:SetSortOrder(order) else a:SetFinalOffset(order) end
    end
    fx.Transform:SetPosition(x, y, z)
    a:SetScale(mirror and -width or width, width*(style.depth or 1))
    if ground then
        if part.angle ~= (angle or 0) then
            part.angle = angle or 0
            fx.Transform:SetRotation(part.angle)
        end
    elseif angle or part.pose then
        -- Positive angles are counter-clockwise on screen. Billboards need
        -- the pre-rotated clip; transform yaw alone has no effect on them.
        local pose = math.floor(-(angle or 0)*32/360+.5)%32
        if part.pose ~= pose then
            part.pose = pose
            a:SetTime((pose+.1)/30)
        end
    end
    local strength = Glow.strength_at(part, x, y, z, self.now, self.ambient)
    a:SetLightOverride((style.light or 1)*strength)
    a:SetMultColour(1, 1, 1, (alpha or 1)*strength)
    return part
end

-- Offsets and visible widths are in world units. No parent size is inherited:
-- ground rings take the actual diameter, even when the spell is shrunk.
function M:ground(slot, clip, width, dx, dz, alpha, yaw, style)
    return paint(self, slot, clip, width, self.x+(dx or 0), 0, self.z+(dz or 0), alpha, yaw, style, true)
end

-- Horizontal art on the shield's raised orbit follows continuous world
-- yaw. Keep it out of the terrain layer and sample light at its own height.
function M:orbit(slot, clip, width, dx, dy, dz, alpha, yaw, style)
    return paint(self, slot, clip, width, self.x+(dx or 0), self.y+(dy or 0), self.z+(dz or 0),
        alpha, yaw, style, "orbit")
end

function M:billboard(slot, clip, width, dx, dy, dz, alpha, angle, style, mirror)
    return paint(self, slot, clip, width, self.x+(dx or 0), self.y+(dy or 0), self.z+(dz or 0),
        alpha, angle, style, false, mirror)
end

function M:finish()
    for _, part in pairs(self.slots) do
        if part.frame ~= self.frame then release(part) end
    end
end

function M:clear()
    for _, part in pairs(self.slots) do release(part) end
end

return M
