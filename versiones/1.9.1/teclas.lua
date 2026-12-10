-- atajos y combinaciones de teclas
local T = {}
local MODS  = { 0x11, 0x10, 0x12 }
local MOUSE = { 0x04, 0x05, 0x06 }
local SCAN  = {}
for _, k in ipairs(MODS)  do SCAN[#SCAN + 1] = k end
for _, k in ipairs(MOUSE) do SCAN[#SCAN + 1] = k end
for k = 0x41, 0x5A do SCAN[#SCAN + 1] = k end
for k = 0x30, 0x39 do SCAN[#SCAN + 1] = k end
for k = 0x70, 0x7B do SCAN[#SCAN + 1] = k end
for _, k in ipairs({ 0x20, 0x2D, 0x2E, 0x24, 0x23, 0x21, 0x22, 0x09 }) do SCAN[#SCAN + 1] = k end
local NOMBRES = {
    [0x11] = 'Ctrl', [0x10] = 'Shift', [0x12] = 'Alt',
    [0x04] = 'Mouse3', [0x05] = 'Mouse4', [0x06] = 'Mouse5',
    [0x20] = 'Espacio', [0x09] = 'Tab', [0x2D] = 'Ins', [0x2E] = 'Supr',
    [0x24] = 'Inicio', [0x23] = 'Fin', [0x21] = 'RePag', [0x22] = 'AvPag',
}
for k = 0x41, 0x5A do NOMBRES[k] = string.char(k) end
for k = 0x30, 0x39 do NOMBRES[k] = string.char(k) end
for k = 0x70, 0x7B do NOMBRES[k] = 'F' .. (k - 0x6F) end
T.NOMBRES = NOMBRES

local function especial(k) return k == 0x11 or k == 0x10 or k == 0x12 or k == 0x04 or k == 0x05 or k == 0x06 end
local function ordenar(tabla)
    local r = {}
    for _, k in ipairs(MODS)  do if tabla[k] then r[#r + 1] = k end end
    for _, k in ipairs(MOUSE) do if tabla[k] then r[#r + 1] = k end end
    local resto = {}
    for k in pairs(tabla) do if not especial(k) then resto[#resto + 1] = k end end
    table.sort(resto)
    for _, k in ipairs(resto) do r[#r + 1] = k end
    return r
end

function T.nombre(combo)
    if type(combo) ~= 'table' or #combo == 0 then return 'Sin asignar' end
    local p = {}
    for _, k in ipairs(combo) do p[#p + 1] = NOMBRES[k] or ('#' .. tostring(k)) end
    return table.concat(p, ' + ')
end

function T.mantenido(combo)
    if type(combo) ~= 'table' or #combo == 0 then return false end
    for _, k in ipairs(combo) do if not isKeyDown(k) then return false end end
    return true
end

function T.pulsado(combo, estado)
    local ahora = T.mantenido(combo)
    local dispara = ahora and not estado.abajo
    estado.abajo = ahora
    return dispara
end

function T.nueva_captura() return { apretadas = {}, vio = false } end

function T.capturar(cap)
    local alguna = false
    for _, k in ipairs(SCAN) do
        if isKeyDown(k) then alguna = true; cap.apretadas[k] = true end
    end
    if alguna then cap.vio = true; return nil end
    if not cap.vio then return nil end
    return ordenar(cap.apretadas)
end

function T.vista_captura(cap)
    local c = ordenar(cap.apretadas)
    if #c == 0 then return 'Presiona la combinacion...' end
    return T.nombre(c)
end

return T
