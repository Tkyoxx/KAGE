-- ventanas de mimgui a prueba de crashes (lo de antes de kage ui)
local imgui = require 'mimgui'
local ffi   = require 'ffi'
local caja  = require 'kage.caja'
local U = {}

local function s(x) return tostring(x == nil and '' or x) end
function U.texto(t) imgui.TextUnformatted(s(t)) end
function U.texto_color(col, t)
    imgui.PushStyleColor(imgui.Col.Text, col)
    imgui.TextUnformatted(s(t))
    imgui.PopStyleColor()
end
function U.texto_gris(t)
    local c = imgui.GetStyle().Colors[imgui.Col.TextDisabled]
    U.texto_color(imgui.ImVec4(c.x, c.y, c.z, c.w), t)
end
function U.texto_ajustado(t, ancho)
    imgui.PushTextWrapPos(ancho or 0)
    imgui.TextUnformatted(s(t))
    imgui.PopTextWrapPos()
end
function U.ayuda(t)
    if imgui.IsItemHovered() then
        imgui.BeginTooltip()
        U.texto_ajustado(t, imgui.GetFontSize() * 30)
        imgui.EndTooltip()
    end
end

function U.ventana(o)
    assert(type(o) == 'table' and type(o.mostrar) == 'function' and type(o.dibujar) == 'function',
        'kage.ui.ventana necesita mostrar y dibujar')
    caja.iniciar()
    local v = { nombre = o.nombre or 'ventana', teclado = false, raton = false, t = -1, clave = nil }
    local function al_abrir(clave)
        local extra
        if o.info then local ok, r = pcall(o.info); if ok then extra = r end end
        local okc, carro = pcall(isCharInAnyCar, PLAYER_PED)
        caja.anotar(('ABRE %s%s%s  vehiculo=%s  lua=%d KB'):format(v.nombre,
            clave ~= nil and (' ' .. tostring(clave)) or '', extra and ('  ' .. tostring(extra)) or '',
            tostring(okc and carro), collectgarbage('count')))
        caja.detalle(o.detalle or 8)
    end
    v.frame = imgui.OnFrame(o.mostrar, function(frame)
        local ahora = os.clock()
        local clave = o.clave and o.clave() or nil
        if ahora - v.t > 0.5 or clave ~= v.clave then v.clave = clave; al_abrir(clave) end
        v.t = ahora
        caja.cuadro(v.nombre)
        local ok, err = xpcall(o.dibujar, debug.traceback, frame)
        local io = imgui.GetIO()
        v.teclado, v.raton = io.WantCaptureKeyboard, io.WantCaptureMouse
        caja.fin_cuadro()
        if not ok then
            caja.anotar('ERROR al dibujar ' .. v.nombre .. ': ' .. tostring(err))
            print('[KAGE] error al dibujar ' .. v.nombre .. ': ' .. tostring(err))
            if o.al_fallar then pcall(o.al_fallar, err) end
        end
    end)
    function v:quiere_teclado() return self.teclado and os.clock() - self.t < 0.25 end
    function v:quiere_raton() return self.raton and os.clock() - self.t < 0.25 end
    return v
end

local blur, blur_lib, blur_w, blur_h
local function cargar_blur()
    if blur ~= nil then return blur end
    blur = false
    local ok, b = pcall(require, 'mimgui_blur')
    if not ok then return false end
    local ok2, l = pcall(ffi.load, getWorkingDirectory() .. '\\lib\\mimgui_blur\\mimgui_blur_lib')
    if not ok2 then return false end
    blur, blur_lib = b, l
    return blur
end
function U.hay_desenfoque() return cargar_blur() ~= false end
function U.desenfoque(dl, desde, hasta, radio, color, redondeo)
    if not cargar_blur() then return false end
    local ds = imgui.GetIO().DisplaySize
    if ds.x < 64 or ds.y < 64 then return false end
    if ds.x ~= blur_w or ds.y ~= blur_h then
        blur_lib.mimgui_blur_invalidate()
        blur_w, blur_h = ds.x, ds.y
    end
    blur.applyRect(dl, desde, hasta, radio, color, redondeo)
    return true
end

pcall(ffi.cdef, [[
    long __stdcall D3DXCreateTextureFromFileExA(void* dev, const char* file, unsigned int w, unsigned int h, unsigned int mips,
        unsigned long usage, int fmt, int pool, unsigned long filter, unsigned long mipfilter, unsigned long key, void* info, void* pal, void** tex);
    long __stdcall D3DXSaveTextureToFileA(const char* file, int fmt, void* tex, void* pal);
]])
local DXT1, DXT5, MANAGED, IFF_DDS, DEF = 0x31545844, 0x35545844, 1, 4, 0xFFFFFFFF
local cargadas, viejas = {}, {}
local function existe(p) local f = io.open(p, 'rb'); if f then f:close(); return true end return false end
local function liberar(p)
    local vt = ffi.cast('void***', p)[0]
    ffi.cast('unsigned long (__stdcall*)(void*)', vt[2])(p)
end
local function comprimir(origen, destino, alfa)
    local ok, d3dx = pcall(ffi.load, 'd3dx9_43')
    if not ok then return false end
    local out = ffi.new('void*[1]')
    local hr = d3dx.D3DXCreateTextureFromFileExA(ffi.cast('void*', getD3DDevicePtr()), origen, 0, 0, 0, 0,
        alfa and DXT5 or DXT1, MANAGED, DEF, DEF, 0, nil, nil, out)
    if hr ~= 0 or out[0] == nil then return false end
    local listo = d3dx.D3DXSaveTextureToFileA(destino .. '.tmp', IFF_DDS, out[0], nil) == 0
    liberar(out[0])
    if listo then os.remove(destino); listo = os.rename(destino .. '.tmp', destino) and true or false end
    return listo
end
local function abrir(p)
    local ok, tex = pcall(imgui.CreateTextureFromFile, p)
    return ok and tex or nil
end
local function purgar()
    local ahora = os.clock()
    for i = #viejas, 1, -1 do if ahora - viejas[i].t > 2 then table.remove(viejas, i) end end
end

function U.textura(ruta, o)
    o = o or {}
    local tex = cargadas[ruta]
    if tex then return tex end
    if tex == false then return nil end
    local dds = ruta:gsub('%.[^%.\\/]+$', '') .. '.dds'
    if o.comprimir == false or dds == ruta then
        tex = abrir(ruta)
    else
        if existe(dds) then
            tex = abrir(dds)
            if not tex then os.remove(dds) end
        end
        if not tex and existe(ruta) then
            local ok, listo = pcall(comprimir, ruta, dds, o.alfa ~= false)
            tex = (ok and listo and abrir(dds)) or abrir(ruta)
        end
    end
    cargadas[ruta] = tex or false
    return tex
end
function U.soltar_textura(ruta)
    purgar()
    if cargadas[ruta] then viejas[#viejas + 1] = { tex = cargadas[ruta], t = os.clock() } end
    cargadas[ruta] = nil
    local dds = ruta:gsub('%.[^%.\\/]+$', '') .. '.dds'
    if dds ~= ruta then os.remove(dds) end
end

return U
