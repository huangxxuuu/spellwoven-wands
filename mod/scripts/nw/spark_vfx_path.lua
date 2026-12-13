-- Client-only reconstruction from observed positions.
local Spark = require("nw/constants/visuals/spark_vfx_trail")
local Path = {}
Path.__index = Path
local Curve = {}
Curve.__index = Curve
local STEPS = 12
function Path.new(reuse, profile)
    local C = profile or Spark
    local self = setmetatable({
        epsilon = C.movement_epsilon,
        straight = math.cos(math.rad(C.curve.straight_degrees)),
        correction = C.curve.max_correction,
        kick = C.outer.turn_drift * C.outer.drag / FRAMES,
    }, Path)
    if reuse then
        self.current = setmetatable({}, Curve)
        self.previous = setmetatable({}, Curve)
    end
    return self
end

function Path:reset()
    self.dx = nil
end

local function offset(c, t)
    return ((c.ax * t + c.bx) * t + c.cx) * t,
           ((c.ay * t + c.by) * t + c.cy) * t,
           ((c.az * t + c.bz) * t + c.cz) * t
end

-- Both sides of a joint use the same measured tangent. The raw chord is kept
-- separately because the outer sparks are generated in its cross-section.
local function segment(buffer, x, y, z, ex, ey, ez, ux, uy, uz, sx, sy, sz, tx, ty, tz)
    local c = buffer or setmetatable({}, Curve)
    local dx, dy, dz = ex - x, ey - y, ez - z
    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    c.x, c.y, c.z = x, y, z
    c.dx, c.dy, c.dz = ux, uy, uz
    c.nx, c.ny, c.nz = 0, 0, 0
    c.cx, c.cy, c.cz = sx * distance, sy * distance, sz * distance
    c.ax = c.cx + tx * distance - 2 * dx
    c.ay = c.cy + ty * distance - 2 * dy
    c.az = c.cz + tz * distance - 2 * dz
    c.bx, c.by, c.bz = dx - c.cx - c.ax, dy - c.cy - c.ay, dz - c.cz - c.az

    local lx, ly, lz, length = 0, 0, 0, 0
    c[0] = 0
    for i = 1, STEPS do
        local qx, qy, qz = offset(c, i / STEPS)
        local vx, vy, vz = qx - lx, qy - ly, qz - lz
        length = length + math.sqrt(vx * vx + vy * vy + vz * vz)
        c[i] = length
        lx, ly, lz = qx, qy, qz
    end
    c.length = length
    return c
end

-- Draw up to the real head immediately. When one more position arrives, finish
-- the preceding inner segment once. No future direction is extrapolated.
function Path:step(x, y, z, dx, dy, dz, distance, dt)
    if distance <= self.epsilon or dt <= 0 then
        self:reset()
        return
    end
    local ux, uy, uz = dx / distance, dy / distance, dz / distance
    local px, py, pz = self.dx, self.dy, self.dz
    local jx, jy, jz = x - dx, y - dy, z - dz
    local tx, ty, tz = ux, uy, uz
    local current, previous
    local dot = px and (px * ux + py * uy + pz * uz) or 1
    -- Separate real reversals and keep the straight path allocation-free.
    if dot > 0 and dot < self.straight then
        -- Blend the two chord midpoints by their lengths. For equal steps
        -- this gives weights 1/4, 1/2, 1/4, cancelling alternating positions
        -- without a timing lag or a longitudinal shift during acceleration.
        local blend = .5 * self.distance * distance / (self.distance + distance)
        blend = math.min(blend, self.correction / math.sqrt(2 * (1 - dot)))
        jx, jy, jz = jx + (ux - px) * blend, jy + (uy - py) * blend, jz + (uz - pz) * blend
        local norm = math.sqrt(2 + 2 * dot)
        tx, ty, tz = (px + ux) / norm, (py + uy) / norm, (pz + uz) / norm

        previous = segment(self.previous, self.x, self.y, self.z, jx, jy, jz,
            px, py, pz, self.tx, self.ty, self.tz, tx, ty, tz)
        current = segment(self.current, jx, jy, jz, x, y, z, ux, uy, uz, tx, ty, tz, ux, uy, uz)
        current.kick = self.kick
        local weight = math.min(1, 2 * FRAMES / (self.dt + dt))
        current.nx = (py * uz - pz * uy) * weight
        current.ny = (pz * ux - px * uz) * weight
        current.nz = (px * uy - py * ux) * weight
    end
    self.x, self.y, self.z = jx, jy, jz
    self.tx, self.ty, self.tz = tx, ty, tz
    self.dx, self.dy, self.dz = ux, uy, uz
    self.distance, self.dt = distance, dt
    return current, previous
end

-- The caller supplies a fraction of distance, not the Hermite parameter.
function Curve:sample(fraction)
    local target = self.length * fraction
    local lo, hi = 0, STEPS
    while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if self[mid] < target then lo = mid else hi = mid end
    end
    local t = (lo + (target - self[lo]) / (self[hi] - self[lo])) / STEPS
    local x, y, z = offset(self, t)
    local tx = (3 * self.ax * t + 2 * self.bx) * t + self.cx
    local ty = (3 * self.ay * t + 2 * self.by) * t + self.cy
    local tz = (3 * self.az * t + 2 * self.bz) * t + self.cz
    local norm = math.sqrt(tx * tx + ty * ty + tz * tz)
    return self.x + x, self.y + y, self.z + z, tx / norm, ty / norm, tz / norm
end

-- Rotate an offset from the chord's cross-section to the sampled tangent.
local function rotate(c, tx, ty, tz, scale, x, y, z)
    local along = c.dx * x + c.dy * y + c.dz * z
    local d = (along + tx * x + ty * y + tz * z) * scale
    return x + 2 * along * tx - d * (c.dx + tx),
           y + 2 * along * ty - d * (c.dy + ty),
           z + 2 * along * tz - d * (c.dz + tz)
end

-- World-space velocity is fixed at birth. The tangent crossed with the turn
-- normal points outside the bend for both left and right turns.
function Curve:release(tx, ty, tz, velocity, x, y, z, vx, vy, vz)
    local scale = 1 / (1 + self.dx * tx + self.dy * ty + self.dz * tz)
    x, y, z = rotate(self, tx, ty, tz, scale, x, y, z)
    vx, vy, vz = rotate(self, tx, ty, tz, scale, vx, vy, vz)
    local kick = math.min(self.kick, 2 * math.abs(velocity))
    return x, y, z,
        vx + tx * velocity + (ty * self.nz - tz * self.ny) * kick,
        vy + ty * velocity + (tz * self.nx - tx * self.nz) * kick,
        vz + tz * velocity + (tx * self.ny - ty * self.nx) * kick
end

return Path
