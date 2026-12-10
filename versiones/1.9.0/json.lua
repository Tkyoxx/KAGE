-- json que no se rompe si el juego se cierra justo guardando
local dk  = require 'dkjson'
local archivo = require 'kage.archivo'
local J = { carpeta = archivo.carpeta }

function J.leer(ruta)
    local f = io.open(ruta, 'rb')
    if not f then return nil, 'no existe' end
    local raw = f:read('*a'); f:close()
    local ok, d = pcall(dk.decode, raw)
    if ok and type(d) == 'table' then return d end
    if raw and raw:match('%S') then
        os.remove(ruta .. '.danado')
        os.rename(ruta, ruta .. '.danado')
        print('[KAGE] ' .. ruta .. ' estaba danado; quedo apartado como .danado')
    end
    return nil, 'danado'
end

function J.guardar(ruta, datos, opciones)
    local ok, raw = pcall(dk.encode, datos, opciones or { indent = true })
    if not ok or type(raw) ~= 'string' then return false, 'no se pudo convertir a json: ' .. tostring(raw) end
    return archivo.guardar(ruta, raw)
end

return J
