-- guardar archivos de una: primero a .tmp y después se renombra
local ffi = require 'ffi'
pcall(ffi.cdef, 'int __stdcall MoveFileExA(const char*, const char*, unsigned long);')
local A = {}
local REEMPLAZAR = 1 + 2

function A.carpeta(ruta)
    local actual = ''
    for parte in tostring(ruta):gmatch('[^\\/]+') do
        actual = actual == '' and parte or (actual .. '\\' .. parte)
        if not actual:match('^%a:$') and not doesDirectoryExist(actual) then createDirectory(actual) end
    end
    return doesDirectoryExist(actual)
end

function A.leer(ruta)
    local f, err = io.open(ruta, 'rb')
    if not f then return nil, err end
    local s = f:read('*a')
    f:close()
    return s
end

function A.guardar(ruta, texto)
    local carpeta = ruta:match('^(.*)[\\/]')
    if carpeta then A.carpeta(carpeta) end
    local f, err = io.open(ruta .. '.tmp', 'wb')
    if not f then return false, err end
    local bien = f:write(texto)
    f:close()
    if not bien then os.remove(ruta .. '.tmp') return false, 'disco lleno o sin permiso' end
    if ffi.C.MoveFileExA(ruta .. '.tmp', ruta, REEMPLAZAR) == 0 then return false, 'no se pudo reemplazar' end
    return true
end

return A
