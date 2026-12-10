-- caja negra: anota lo último que pasó por si el juego crashea (KAGE\crash.log)
local _, DIR = ...
local ffi = require 'ffi'
pcall(ffi.cdef, [[
    int  kage_iniciar(const char* carpeta);
    void kage_paso(const char* texto);
    void kage_cerrar(int juego);
]])
pcall(ffi.cdef, [[ void kage_marca(const char* texto); ]])

local C = { CARPETA = getWorkingDirectory() .. '\\KAGE' }
local lib, prefijo = nil, '[?] '
local marcar, marcas = nil, {}
local quedan, n, fino = 0, 0, false

local function linea(s) return (tostring(s):gsub('[\r\n\t]+', ' | ')) end

function C.iniciar(nombre)
    if lib then return true end
    if not nombre then
        local ok, s = pcall(thisScript)
        nombre = ok and s and s.name or 'script'
    end
    prefijo = '[' .. nombre .. '] '
    pcall(function() if not doesDirectoryExist(C.CARPETA) then createDirectory(C.CARPETA) end end)
    local ok, l = pcall(ffi.load, (DIR or (getWorkingDirectory() .. '\\lib\\kage')) .. '\\kage_diag.dll')
    if not ok then return false end
    local ok2, r = pcall(function() return l.kage_iniciar(C.CARPETA) end)
    if not (ok2 and r == 1) then return false end
    lib = l
    local okm, f = pcall(function() return l.kage_marca end)
    if okm then marcar = f end
    lib.kage_paso(prefijo .. 'cargado')
    addEventHandler('onScriptTerminate', function(scr, salir)
        if scr == thisScript() and lib then lib.kage_cerrar(salir and 1 or 0) end
    end)
    return true
end

function C.activa() return lib ~= nil end
function C.anotar(s) if lib then lib.kage_paso(prefijo .. linea(s)) end end
function C.paso(s) if fino and lib then lib.kage_paso(prefijo .. linea(s)) end end
function C.detalle(cuadros) quedan, n = cuadros or 8, 0 end
function C.marca(s)
    if not marcar then return end
    if not s then marcar(nil) return end
    local t = marcas[s]
    if not t then t = prefijo .. s; marcas[s] = t end
    marcar(t)
end

function C.cuadro(nombre)
    C.marca(nombre and ('ventana ' .. nombre) or 'ventana')
    fino = quedan > 0
    if fino then n = n + 1 end
end
function C.fin_cuadro()
    C.marca()
    if not fino then return end
    fino = false
    quedan = quedan - 1
    C.anotar(quedan == 0 and ('cuadro ' .. n .. ' listo, estable') or ('cuadro ' .. n .. ' listo'))
end

function C.proteger(nombre, fn, ...)
    local r = { xpcall(fn, debug.traceback, ...) }
    if not r[1] then
        C.anotar('ERROR en ' .. nombre .. ': ' .. tostring(r[2]))
        print('[KAGE] error en ' .. nombre .. ': ' .. tostring(r[2]))
    end
    return unpack(r)
end

return C
