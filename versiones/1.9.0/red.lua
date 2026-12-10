-- pedidos https en otro hilo (kage_red.dll) para que no se congele el juego
local _, DIR = ...
local ffi = require 'ffi'
pcall(ffi.cdef, [[
    int  red_pedir(const char* metodo, const char* url, const char* cabeceras, const char* cuerpo, int n, int espera_ms);
    int  red_estado(int id, int* http, int* error);
    int  red_cuerpo(int id, char* buf, int cap);
    void red_soltar(int id);
]])
local R = {}
local lib
local http, err = ffi.new('int[1]'), ffi.new('int[1]')

local MOTIVOS = { [12002] = 'se agotó el tiempo', [12007] = 'sin internet o no se encontró el servidor', [12029] = 'no se pudo conectar',
    [12030] = 'se cortó la conexión', [12152] = 'respuesta inválida', [12175] = 'error de seguridad (TLS)', [12005] = 'dirección inválida',
    [12006] = 'dirección inválida', [12044] = 'el servidor pidió un certificado' }

local function cargar()
    if lib then return true end
    local ok, l = pcall(ffi.load, (DIR or (getWorkingDirectory() .. '\\lib\\kage')) .. '\\kage_red.dll')
    if ok then lib = l end
    return ok, ok and nil or tostring(l)
end

function R.pedir(o)
    local r = { listo = false }
    local ok, e = cargar()
    if not ok then
        r.listo, r.error = true, 'falta kage_red.dll: ' .. tostring(e)
        return r
    end
    local cab = {}
    for k, v in pairs(o.cabeceras or {}) do
        cab[#cab + 1] = tostring(k):gsub('[\r\n]', '') .. ': ' .. tostring(v):gsub('[\r\n]', '')
    end
    local cuerpo = o.cuerpo or ''
    r.id = lib.red_pedir(o.metodo or 'GET', o.url, table.concat(cab, '\r\n'), cuerpo, #cuerpo, math.floor((o.espera or 15) * 1000))
    if r.id == 0 then r.listo, r.error = true, 'demasiados pedidos a la vez' end
    return r
end

function R.revisar(r)
    if r.listo then return true end
    http[0], err[0] = 0, 0
    if lib.red_estado(r.id, http, err) == 0 then return false end
    r.listo = true
    if err[0] ~= 0 then
        r.error = MOTIVOS[err[0]] or ('error ' .. err[0])
    else
        r.codigo = http[0]
        local n = lib.red_cuerpo(r.id, nil, 0)
        if n > 0 then
            local buf = ffi.new('char[?]', n)
            lib.red_cuerpo(r.id, buf, n)
            r.cuerpo = ffi.string(buf, n)
        else
            r.cuerpo = ''
        end
    end
    lib.red_soltar(r.id)
    return true
end

function R.esperar(r)
    while not R.revisar(r) do wait(30) end
    return r
end

return R
