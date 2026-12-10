-- resortes para animar, quedan igual a 30, 60 o 144 fps
local exp, cos, sin, sqrt, abs, pi = math.exp, math.cos, math.sin, math.sqrt, math.abs, math.pi
local M = {}
local LN2x2 = 2 * math.log(2)

function M.paso(x, v, meta, vida, dt)
    local y = LN2x2 / (vida + 1e-5)
    local j0 = x - meta
    local j1 = v + j0 * y
    local e = exp(-y * dt)
    return e * (j0 + j1 * dt) + meta, e * (v - j1 * y * dt)
end

function M.paso_rebote(x, v, meta, hz, amort, dt)
    local w0 = 2 * pi * hz
    local y0 = x - meta
    if amort >= 0.999 then
        local e = exp(-w0 * dt)
        local j1 = v + w0 * y0
        return e * (y0 + j1 * dt) + meta, e * (v - w0 * j1 * dt)
    end
    local a = amort * w0
    local wd = w0 * sqrt(1 - amort * amort)
    local e = exp(-a * dt)
    local c, s = cos(wd * dt), sin(wd * dt)
    return e * (y0 * c + (v + a * y0) / wd * s) + meta, e * (v * c - (a * v + w0 * w0 * y0) / wd * s)
end

local Conjunto = {}
Conjunto.__index = Conjunto
function M.nuevo() return setmetatable({ x = {}, v = {}, uso = {}, dt = 0, t = 0, limpio = 0 }, Conjunto) end
function Conjunto:cuadro(dt)
    self.dt = dt
    self.t = self.t + dt
    if self.t - self.limpio > 2 then
        self.limpio = self.t
        local viejo = self.t - 10
        for id, u in pairs(self.uso) do
            if u < viejo then self.x[id], self.v[id], self.uso[id] = nil, nil, nil end
        end
    end
end
function Conjunto:cuantos()
    local n = 0
    for _ in pairs(self.x) do n = n + 1 end
    return n
end
function Conjunto:hacia(id, meta, vida, inicial)
    self.uso[id] = self.t
    local x = self.x[id]
    if x == nil then
        x = inicial or meta
        self.v[id] = 0
    end
    local v = self.v[id]
    if x ~= meta or v ~= 0 then
        x, v = M.paso(x, v, meta, vida or 0.08, self.dt)
        if abs(x - meta) < 1e-3 and abs(v) < 1e-3 then x, v = meta, 0 end
        self.v[id] = v
    end
    self.x[id] = x
    return x
end
function Conjunto:rebote(id, meta, hz, amort, inicial)
    self.uso[id] = self.t
    local x = self.x[id]
    if x == nil then
        x = inicial or meta
        self.v[id] = 0
    end
    local v = self.v[id]
    if x ~= meta or v ~= 0 then
        x, v = M.paso_rebote(x, v, meta, hz, amort, self.dt)
        if abs(x - meta) < 1e-3 and abs(v) < 1e-3 then x, v = meta, 0 end
        self.v[id] = v
    end
    self.x[id] = x
    return x
end
function Conjunto:fijar(id, valor) self.x[id], self.v[id], self.uso[id] = valor, 0, self.t end
function Conjunto:valor(id) return self.x[id] end
function Conjunto:empujon(id, velocidad) self.v[id] = (self.v[id] or 0) + velocidad end

return M
