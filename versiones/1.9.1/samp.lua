-- cosas de samp envueltas para que no tiren error
local caja = require 'kage.caja'
local S = { MAX_ID = 1003 }

local function es_yo(id)
    local ok, r, mi = pcall(sampGetPlayerIdByCharHandle, PLAYER_PED)
    return ok and r and mi == id
end

function S.nick(id)
    id = tonumber(id)
    if not id or id < 0 or id > S.MAX_ID or id % 1 ~= 0 then return nil end
    local okc, con = pcall(sampIsPlayerConnected, id)
    if not ((okc and con) or es_yo(id)) then return nil end
    local ok, n = pcall(sampGetPlayerNickname, id)
    if ok and type(n) == 'string' and n ~= '' then return n end
    return nil
end

local cache = {}
function S.nombre(id)
    local n = tonumber(id)
    if not n then return tostring(id) end
    local ahora, c = os.clock(), cache[n]
    if c and ahora - c.t < 2 then return c.v end
    local nick = S.nick(n)
    local v = nick and nick:gsub('_', ' ') or ('ID ' .. n)
    cache[n] = { v = v, t = ahora }
    return v
end

function S.comando(nombre, fn)
    return sampRegisterChatCommand(nombre, function(...)
        caja.proteger('/' .. nombre, fn, ...)
    end)
end

function S.esperar()
    while not isSampAvailable() do wait(100) end
end

return S
