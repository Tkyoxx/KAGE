-- KAGE, el motor de mis mods de MoonLoader. require 'kage' y cada parte se carga cuando la usas
local _, carpeta = ...
local kage = { NOMBRE = 'KAGE', VERSION = '1.11.0', CARPETA = carpeta }

local ACTUALIZAR = 'https://raw.githubusercontent.com/Tkyoxx/KAGE/main/'
if carpeta then
    pcall(function()
        local raiz = carpeta:match('^(.*)\\lib\\kage\\versiones\\[^\\]+$')
        if not raiz then return end
        local f = io.open(raiz .. '\\KAGE\\no_actualizar', 'rb')
        if f then f:close() return end
        local ffi = require 'ffi'
        pcall(ffi.cdef, 'int kage_actualizar(const char* versiones, const char* url, const char* registro, int espera_ms);')
        ffi.load(carpeta .. '\\kage_act.dll').kage_actualizar(raiz .. '\\lib\\kage\\versiones', ACTUALIZAR,
            raiz .. '\\KAGE\\actualizacion.log', 20000)
    end)
end

if carpeta and lua_thread then
    pcall(lua_thread.create, function()
        wait(0)
        local ok, e = pcall(function()
            local raiz = carpeta:match('^(.*)\\lib\\kage\\versiones\\[^\\]+$')
            if not raiz then return end
            local reg = raiz .. '\\KAGE\\version.txt'
            local f = io.open(reg, 'rb')
            local antes = f and f:read('*l')
            if f then f:close() end
            if antes == kage.VERSION then return end
            local A = require 'kage.aviso'
            local vers = raiz .. '\\lib\\kage\\versiones'
            if not (antes and antes:match('^%d+%.%d+%.%d+$')) then
                antes = nil
                for _, v in ipairs(A.versiones(vers)) do
                    if A.comparar(v.v, kage.VERSION) < 0 and not v.descartada and (not antes or A.comparar(v.v, antes) > 0) then antes = v.v end
                end
            end
            local ffi = require 'ffi'
            pcall(ffi.cdef, 'int __stdcall kagein_carpeta(const char*, void*) __asm__("CreateDirectoryA");')
            ffi.C.kagein_carpeta(raiz .. '\\KAGE', nil)
            local w = io.open(reg, 'wb')
            if w then w:write(kage.VERSION, '\n') w:close() end
            if not antes then return end
            if A.comparar(kage.VERSION, antes) < 0 and A.causa(antes, vers) ~= 'descartada' then return end
            A.novedad(antes, kage.VERSION, carpeta)
        end)
        if not ok then print('[KAGE] no pude mostrar el aviso de version nueva: ' .. tostring(e)) end
    end)
end

local function partes(v)
    local a, b, c = tostring(v):match('^(%d+)%.?(%d*)%.?(%d*)')
    return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
end

function kage.requiere(minima)
    local a1, b1, c1 = partes(kage.VERSION)
    local a2, b2, c2 = partes(minima)
    local ok = a1 > a2 or (a1 == a2 and (b1 > b2 or (b1 == b2 and c1 >= c2)))
    if not ok then
        print(('[KAGE] este mod necesita KAGE %s o mas nuevo; instalado: %s'):format(minima, kage.VERSION))
        if carpeta and coroutine.running() then
            local bien, e = pcall(function() return require('kage.aviso').version(minima, kage.VERSION, carpeta) end)
            if not bien then print('[KAGE] no pude mostrar el cartel: ' .. tostring(e)) end
        end
    end
    return ok
end

return setmetatable(kage, { __index = function(t, k)
    local m = require('kage.' .. k)
    rawset(t, k, m)
    return m
end })
