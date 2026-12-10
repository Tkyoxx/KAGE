-- lo mismo pero con .ini, compatible con inicfg
local archivo = require 'kage.archivo'
local I = {}

function I.interpretar(texto)
    local t, sec = {}, nil
    for linea in (texto or ''):gsub('^\239\187\191', ''):gmatch('[^\r\n]+') do
        if not linea:match('^%s*[;#]') then
            local nombre = linea:match('^%s*%[([^%[%]]+)%]%s*$')
            if nombre then
                sec = t[nombre] or {}
                t[nombre] = sec
            elseif sec then
                local k, v = linea:match('^%s*([%w_%.%-|]+)%s*=%s*(.-)%s*$')
                if k then sec[k] = v end
            end
        end
    end
    return t
end

function I.leer(ruta)
    local s = archivo.leer(ruta)
    if not s then return nil end
    return I.interpretar(s)
end

local function convertir(crudo, defecto)
    local tipo = type(defecto)
    if tipo == 'number' then return tonumber(crudo) end
    if tipo == 'boolean' then
        local v = crudo:lower()
        if v == 'true' or v == '1' then return true elseif v == 'false' or v == '0' then return false end
        return nil
    end
    return crudo
end

function I.cargar(ruta, defecto)
    local t = I.leer(ruta)
    local falto = t == nil
    t = t or {}
    for sec, claves in pairs(defecto) do
        local s = t[sec]
        if not s then s, falto = {}, true t[sec] = s end
        for k, d in pairs(claves) do
            local v
            if s[k] ~= nil then v = convertir(s[k], d) end
            if v == nil then
                if s[k] == nil then falto = true end
                v = d
            end
            s[k] = v
        end
    end
    return t, falto
end

local function claves_ordenadas(t)
    local l = {}
    for k in pairs(t) do l[#l + 1] = k end
    table.sort(l, function(a, b) return tostring(a) < tostring(b) end)
    return l
end

function I.texto(t)
    local r = {}
    for _, sec in ipairs(claves_ordenadas(t)) do
        r[#r + 1] = '[' .. sec .. ']'
        for _, k in ipairs(claves_ordenadas(t[sec])) do
            r[#r + 1] = k .. '=' .. (tostring(t[sec][k]):gsub('[\r\n]+', ' '))
        end
    end
    return table.concat(r, '\r\n') .. '\r\n'
end

function I.guardar(ruta, t) return archivo.guardar(ruta, I.texto(t)) end

return I
