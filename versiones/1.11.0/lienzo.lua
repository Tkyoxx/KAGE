-- dibujo con kage_ui.dll, sin mimgui
local _, DIR = ...
local ffi = require 'ffi'
local cajanegra = require 'kage.caja'
local bit = require 'bit'

pcall(ffi.cdef, [[
typedef struct { int tipo; float x, y, w, h; float r0, r1, r2, r3; int32_t c0, c1; float gx, gy; float borde; int32_t cb; float suave; int fuente; int ini, len; } kui_cmd;
typedef struct { int llamadas, quads, glifos, pasadas; float cpu_ms, gpu_ms; int vivos, vram_kb, listo, error; } kui_stats;
typedef struct kui_ctx kui_ctx;
int kui_version(void);
double kui_tiempo(void);
kui_ctx* kui_iniciar(void* dev);
int kui_fuente(kui_ctx*, int id, const char* origen, int peso, const char* glifos);
int kui_preparar(kui_ctx*);
int kui_listo(kui_ctx*);
void kui_desenfoque(kui_ctx*, int niveles, float desplaz);
float kui_medir(kui_ctx*, int f, float tam, const char* s, int len, float esp);
void kui_metricas(kui_ctx*, int f, float* m);
int kui_cortar(kui_ctx*, int f, float tam, const char* s, int len, float ancho, int* cortes, int max);
void kui_perdido(kui_ctx*);
void kui_restaurado(kui_ctx*);
int kui_vivos(kui_ctx*);
int kui_dibujar(kui_ctx*, const kui_cmd* cmds, int n, const char* arena, int narena, kui_stats* st);
void kui_cerrar(kui_ctx*);
]])
pcall(ffi.cdef, [[
typedef struct { int ps, vs, vendor, dispositivo, sm3, tijera, etapas, vram_mb, calidad, r0, r1, r2; char nombre[128]; } kui_datos;
int kui_calidad(kui_ctx*, int);
int kui_info(kui_ctx*, kui_datos*);
]])
pcall(ffi.cdef, [[ int kui_imagen(kui_ctx*, int id, void* tex); ]])
pcall(ffi.cdef, [[
    long __stdcall D3DXCreateTextureFromFileExA(void* dev, const char* file, unsigned int w, unsigned int h, unsigned int mips,
        unsigned long usage, int fmt, int pool, unsigned long filter, unsigned long mipfilter, unsigned long key, void* info, void* pal, void** tex);
    long __stdcall D3DXSaveTextureToFileA(const char* file, int fmt, void* tex, void* pal);
]])
pcall(ffi.cdef, [[ long __stdcall D3DXCheckTextureRequirements(void* dev, unsigned int* w, unsigned int* h, unsigned int* mips,
    unsigned long usage, int* fmt, int pool); ]])

local L = {}
local band, bor, lshift, rshift, tobit = bit.band, bit.bor, bit.lshift, bit.rshift, bit.tobit
local floor, cos, sin, max, min = math.floor, math.cos, math.sin, math.max, math.min

local MAXC, MAXA = 16384, 262144
local TAM = ffi.sizeof('kui_cmd')
assert(TAM == 19 * 4, 'kui_cmd no coincide con kage_ui.dll')
local cmds = ffi.new('kui_cmd[?]', MAXC)
local arena = ffi.new('char[?]', MAXA)
local st = ffi.new('kui_stats')
local met = ffi.new('float[4]')
local cortes = ffi.new('int[?]', 257)
local lib, ctx, dev
local n = 0
local G = 1
local aplicar_desenfoque
local S, TX, TY, A = 1, 0, 0, 1
local pS, pX, pY, pA, np = {}, {}, {}, {}, 0

function L.iniciar(dispositivo, ruta_dll)
    if ctx ~= nil then return true end
    local ok, l = pcall(ffi.load, ruta_dll or ((DIR or (getWorkingDirectory() .. '\\lib\\kage')) .. '\\kage_ui.dll'))
    if not ok then return false, tostring(l) end
    lib = l
    dev = ffi.cast('void*', dispositivo)
    ctx = lib.kui_iniciar(dev)
    if ctx == nil then ctx = nil return false, 'no se pudieron crear los sombreadores' end
    aplicar_desenfoque()
    return true
end
function L.fuente(id, origen, peso, glifos) return lib.kui_fuente(ctx, id, origen, peso or 0, glifos) == 1 end
function L.preparar() return lib.kui_preparar(ctx) == 1 end
function L.estado() return ctx ~= nil and lib.kui_listo(ctx) or -1 end
function L.listo()
    local r = ctx ~= nil and lib.kui_listo(ctx) == 3
    if r then cajanegra.marca('arma su dibujo (Lua)') end
    return r
end
local blur_n, blur_d, blur_puesto = 4, 1, false
aplicar_desenfoque = function()
    if ctx == nil then return end
    if G == 1 and not blur_puesto then return end
    local niv, des = blur_n, blur_d * G
    if G > 1 then
        local e = math.floor(math.log(G) / math.log(2) + 1e-9)
        niv, des = blur_n + e, blur_d * G / 2 ^ e
    end
    lib.kui_desenfoque(ctx, niv, des)
    blur_puesto = not (G == 1 and niv == 4 and des == 1)
end
function L.desenfoque(niveles, desplaz)
    blur_n, blur_d, blur_puesto = niveles, desplaz or 1, true
    aplicar_desenfoque()
end
function L.perdido() if ctx ~= nil then lib.kui_perdido(ctx) end end
function L.restaurado() if ctx ~= nil then lib.kui_restaurado(ctx) end end
function L.vivos() return ctx ~= nil and lib.kui_vivos(ctx) or 0 end
function L.tiempo() return lib.kui_tiempo() end

local v2
local function tiene_v2()
    if v2 == nil then v2 = lib ~= nil and pcall(function() return lib.kui_calidad end) and lib.kui_version() >= 2 end
    return v2
end
function L.calidad(n)
    if ctx == nil or not tiene_v2() then return 2 end
    return lib.kui_calidad(ctx, n or -1)
end
local datos
function L.info()
    if ctx == nil or not tiene_v2() then return nil end
    datos = datos or ffi.new('kui_datos')
    if lib.kui_info(ctx, datos) == 0 then return nil end
    local function ver(v) return ('%d.%d'):format(bit.rshift(v, 8), bit.band(v, 255)) end
    return { nombre = ffi.string(datos.nombre), vendor = datos.vendor, dispositivo = datos.dispositivo, ps = ver(datos.ps), vs = ver(datos.vs),
        sm3 = datos.sm3 ~= 0, vram_mb = datos.vram_mb, etapas = datos.etapas, tijera = datos.tijera ~= 0, calidad = datos.calidad }
end
local v3
function L.registrar_imagen(id, tex)
    if ctx == nil then return false end
    if v3 == nil then v3 = pcall(function() return lib.kui_imagen end) and lib.kui_version() >= 3 end
    if not v3 then return false end
    return lib.kui_imagen(ctx, id, tex and ffi.cast('void*', tex) or nil) == 1
end

local DXT1, DXT5, MANAGED, IFF_DDS = 0x31545844, 0x35545844, 1, 4
local DEF, NP2, FROM_FILE = 0xFFFFFFFF, 0xFFFFFFFE, 0xFFFFFFFD
local d3dx
local function cargar_d3dx()
    if d3dx == nil then
        local ok, l = pcall(ffi.load, 'd3dx9_43')
        d3dx = ok and l or false
    end
    return d3dx
end
local function existe(p) local f = io.open(p, 'rb') if f then f:close() return true end return false end
local function soltar_com(p)
    local vt = ffi.cast('void***', p)[0]
    ffi.cast('unsigned long (__stdcall*)(void*)', vt[2])(p)
end
local desc = ffi.new('uint32_t[8]')
local function tam_tex(p)
    local vt = ffi.cast('void***', p)[0]
    if ffi.cast('long (__stdcall*)(void*, unsigned int, void*)', vt[17])(p, 0, desc) ~= 0 then return 0, 0 end
    return desc[6], desc[7]
end
local function tam_png(p)
    local f = io.open(p, 'rb')
    if not f then return nil end
    local s = f:read(24)
    f:close()
    if not s or #s < 24 or s:sub(2, 4) ~= 'PNG' then return nil end
    local function u32(o) local a, b, c, d = s:byte(o, o + 3) return ((a * 256 + b) * 256 + c) * 256 + d end
    return u32(17), u32(21)
end
local function abrir_tex(ruta, w, h, mips, fmt)
    local out = ffi.new('void*[1]')
    local hr = d3dx.D3DXCreateTextureFromFileExA(dev, ruta, w or NP2, h or NP2, mips or FROM_FILE, 0, fmt or -3, MANAGED,
        DEF, DEF, 0, nil, nil, out)
    if hr ~= 0 or out[0] == nil then return nil end
    return out[0]
end
local function esperado(w, h, fmt)
    local pw, ph, pm, pf = ffi.new('unsigned int[1]', w), ffi.new('unsigned int[1]', h), ffi.new('unsigned int[1]', 0), ffi.new('int[1]', fmt)
    if d3dx.D3DXCheckTextureRequirements(dev, pw, ph, pm, 0, pf, MANAGED) ~= 0 then return nil end
    return pw[0], ph[0]
end
local function comprimir(origen, destino, fmt)
    local t = abrir_tex(origen, NP2, NP2, 0, fmt)
    if t == nil then return false end
    local listo = d3dx.D3DXSaveTextureToFileA(destino .. '.tmp', IFF_DDS, t, nil) == 0
    soltar_com(t)
    if listo then os.remove(destino) listo = os.rename(destino .. '.tmp', destino) and true or false end
    if not listo then os.remove(destino .. '.tmp') end
    return listo
end

function L.cargar_imagen(id, ruta, o)
    o = o or {}
    if ctx == nil or not cargar_d3dx() then return nil end
    local fmt = o.alfa and DXT5 or DXT1
    local dds = ruta:gsub('%.[^%.\\/]+$', '') .. '.dds'
    local tex
    if dds ~= ruta and existe(dds) then
        tex = abrir_tex(dds)
        local pw, ph = tam_png(ruta)
        if tex ~= nil and pw then
            local ew, eh = esperado(pw, ph, fmt)
            local w, h = tam_tex(tex)
            if ew and (w ~= ew or h ~= eh) then soltar_com(tex) tex = nil end
        end
        if tex == nil then os.remove(dds) end
    end
    if tex == nil and existe(ruta) then
        if dds ~= ruta and comprimir(ruta, dds, fmt) then tex = abrir_tex(dds) end
        if tex == nil then tex = abrir_tex(ruta, NP2, NP2, 0, -3) end
    end
    if tex == nil then return nil end
    local w, h = tam_tex(tex)
    local ok = L.registrar_imagen(id, tex)
    soltar_com(tex)
    if not ok then return nil end
    return w, h
end
function L.soltar_imagen(id, borrar)
    L.registrar_imagen(id, nil)
    if borrar then
        local dds = borrar:gsub('%.[^%.\\/]+$', '') .. '.dds'
        if dds ~= borrar then os.remove(dds) end
    end
end

function L.cerrar()
    if ctx ~= nil then lib.kui_cerrar(ctx) end
    ctx = nil
end

local function alfa(c, a)
    if a >= 1 then return tobit(c) end
    if a <= 0 then return band(c, 0xFFFFFF) end
    return bor(lshift(floor(rshift(c, 24) * a + 0.5), 24), band(c, 0xFFFFFF))
end
L.alfa = alfa
function L.rgba(r, g, b, a) return bor(lshift(floor((a or 1) * 255 + 0.5), 24), lshift(r, 16), lshift(g, 8), b) end
function L.mezclar(c1, c2, t)
    if t <= 0 then return tobit(c1) end
    if t >= 1 then return tobit(c2) end
    local r = 0
    for s = 0, 24, 8 do
        local x, y = band(rshift(c1, s), 255), band(rshift(c2, s), 255)
        r = bor(r, lshift(floor(x + (y - x) * t + 0.5), s))
    end
    return r
end

function L.empujar(s, tx, ty, a)
    np = np + 1
    pS[np], pX[np], pY[np], pA[np] = S, TX, TY, A
    TX, TY = TX + (tx or 0) * S, TY + (ty or 0) * S
    S, A = S * (s or 1), A * (a or 1)
end
function L.escalar_en(cx, cy, s, dx, dy, a) L.empujar(s, cx - cx * s + (dx or 0), cy - cy * s + (dy or 0), a) end
function L.soltar_transformacion()
    if np == 0 then return end
    S, TX, TY, A = pS[np], pX[np], pY[np], pA[np]
    np = np - 1
end
function L.a_local(x, y) return (x * G - TX) / S, (y * G - TY) / S end
function L.a_pantalla(x, y) return (x * S + TX) / G, (y * S + TY) / G end
function L.opacidad() return A end
function L.escala() return S / G end

function L.escala_auto(sw, sh, minw, minh)
    if not sw or not sh or sw <= 0 or sh <= 0 then return 1 end
    local g = sh / 1080
    if g < 1 then g = 1 end
    if minw and minw > 0 and sw < minw * g then g = sw / minw end
    if minh and minh > 0 and sh < minh * g then g = sh / minh end
    return g
end
local LW, LH = 1920, 1080
function L.pantalla(sw, sh, minw, minh)
    local g = L.escala_auto(sw, sh, minw, minh)
    if g ~= G then
        G = g
        aplicar_desenfoque()
    end
    if np == 0 then S, TX, TY = G, 0, 0 end
    LW, LH = (sw or 0) / G, (sh or 0) / G
    return LW, LH, G
end
function L.escala_base() return G end
function L.tam() return LW, LH end

local F = ffi.cast('float*', cmds)
local I = ffi.cast('int32_t*', cmds)
local NC = 19

local function nuevo(tipo)
    if n >= MAXC then return nil end
    local b = n * NC
    n = n + 1
    I[b] = tipo
    return b
end
local function radios(b, r)
    if type(r) == 'table' then
        F[b + 5], F[b + 6], F[b + 7], F[b + 8] = r[1] * S, r[2] * S, r[3] * S, r[4] * S
    else
        local v = (r or 0) * S
        F[b + 5], F[b + 6], F[b + 7], F[b + 8] = v, v, v, v
    end
end
local function caja(b, x, y, w, h)
    F[b + 1], F[b + 2], F[b + 3], F[b + 4] = x * S + TX, y * S + TY, w * S, h * S
end

function L.rect(x, y, w, h, color, r, borde, cborde)
    local b = nuevo(0)
    if not b then return end
    caja(b, x, y, w, h)
    radios(b, r)
    I[b + 9] = alfa(color, A)
    if borde and borde > 0 then F[b + 13], I[b + 14] = borde * S, alfa(cborde, A) end
end

function L.degradado(x, y, w, h, c1, c2, r, dir, borde, cborde)
    local b = nuevo(0)
    if not b then return end
    caja(b, x, y, w, h)
    radios(b, r)
    I[b + 9], I[b + 10] = alfa(c1, A), alfa(c2, A)
    if dir == 'h' then F[b + 11], F[b + 12] = 1, 0
    elseif dir == nil or dir == 'v' then F[b + 11], F[b + 12] = 0, 1
    else F[b + 11], F[b + 12] = cos(dir), sin(dir) end
    if borde and borde > 0 then F[b + 13], I[b + 14] = borde * S, alfa(cborde, A) end
end

function L.sombra(x, y, w, h, r, desenfoque, color, dx, dy, expandir)
    local b = nuevo(1)
    if not b then return end
    local e = expandir or 0
    caja(b, x - e + (dx or 0), y - e + (dy or 0), w + 2 * e, h + 2 * e)
    radios(b, type(r) == 'table' and r or (r or 0) + e)
    F[b + 15] = desenfoque * S
    I[b + 9] = alfa(color, A)
end

function L.vidrio(x, y, w, h, r, tinte, borde, cborde)
    local b = nuevo(3)
    if not b then return end
    caja(b, x, y, w, h)
    radios(b, r)
    I[b + 9] = tobit(tinte)
    F[b + 15] = A
    if borde and borde > 0 then F[b + 13], I[b + 14] = borde * S, tobit(cborde) end
end

function L.linea(x1, y1, x2, y2, grosor, color)
    local b = nuevo(4)
    if not b then return end
    F[b + 1], F[b + 2], F[b + 3], F[b + 4] = x1 * S + TX, y1 * S + TY, x2 * S + TX, y2 * S + TY
    F[b + 13] = grosor * S
    I[b + 9] = alfa(color, A)
end

function L.arco(cx, cy, radio, grosor, inicio, barrido, color, plano)
    local b = nuevo(5)
    if not b then return end
    F[b + 1], F[b + 2], F[b + 3] = cx * S + TX, cy * S + TY, radio * S
    F[b + 13] = grosor * S
    F[b + 5], F[b + 6], F[b + 7] = inicio, barrido, plano and 1 or 0
    I[b + 9] = alfa(color, A)
end

function L.sector(cx, cy, radio, inicio, barrido, color) L.arco(cx, cy, radio, radio, inicio, barrido, color, true) end

function L.triangulo(x1, y1, x2, y2, x3, y3, color)
    local b = nuevo(8)
    if not b then return end
    F[b + 1], F[b + 2], F[b + 3], F[b + 4] = x1 * S + TX, y1 * S + TY, x2 * S + TX, y2 * S + TY
    F[b + 5], F[b + 6] = x3 * S + TX, y3 * S + TY
    I[b + 9] = alfa(color, A)
end

function L.circulo(cx, cy, r, color, borde, cborde)
    if n >= MAXC then return end
    local b = n * NC
    n = n + 1
    I[b] = 0
    local d, rr = 2 * r * S, r * S
    F[b + 1], F[b + 2], F[b + 3], F[b + 4] = (cx - r) * S + TX, (cy - r) * S + TY, d, d
    F[b + 5], F[b + 6], F[b + 7], F[b + 8] = rr, rr, rr, rr
    I[b + 9] = alfa(color, A)
    if borde and borde > 0 then F[b + 13], I[b + 14] = borde * S, alfa(cborde, A) end
end

function L.bloque_inicio() return n end
function L.bloque_fin(desde, bloque)
    bloque = bloque or {}
    local cant = n - desde
    if (bloque.cap or 0) < cant then
        bloque.cap = math.max(cant, 64) * 2
        bloque.buf = ffi.new('kui_cmd[?]', bloque.cap)
    end
    if cant > 0 then ffi.copy(bloque.buf, cmds + desde, cant * TAM) end
    bloque.n = cant
    bloque.g = G
    return bloque
end
function L.bloque_repetir(bloque)
    if not bloque or not bloque.n or bloque.g ~= G then return false end
    local cant = bloque.n
    if n + cant > MAXC then return false end
    if cant > 0 then ffi.copy(cmds + n, bloque.buf, cant * TAM) end
    n = n + cant
    return true
end

function L.imagen(id, x, y, w, h, tinte, r, u0, v0, u1, v1)
    local b = nuevo(9)
    if not b then return end
    caja(b, x, y, w, h)
    radios(b, r)
    I[b + 9] = alfa(tinte or 0xFFFFFFFF, A)
    F[b + 11], F[b + 12] = u0 or 0, v0 or 0
    F[b + 17], F[b + 18] = u1 or 1, v1 or 1
    I[b + 16] = id
end

local MITAD = MAXA / 2
local pool, pool_n, pool_lleno, temp = {}, 0, false, MAXA / 2
local function en_arena(s, len)
    local off = pool[s]
    if off then return off end
    if not pool_lleno and pool_n + len <= MITAD then
        ffi.copy(arena + pool_n, s, len)
        pool[s], off = pool_n, pool_n
        pool_n = pool_n + len
        return off
    end
    pool_lleno = true
    if temp + len > MAXA then return nil end
    ffi.copy(arena + temp, s, len)
    off, temp = temp, temp + len
    return off
end
local function fin_arena()
    temp = MITAD
    if pool_lleno then pool, pool_n, pool_lleno = {}, 0, false end
end

function L.texto(f, tam, x, y, color, s, maxw, esp, grosor)
    local len = #s
    if len == 0 then return end
    local off = en_arena(s, len)
    if not off then return end
    local b = nuevo(2)
    if not b then return end
    F[b + 1], F[b + 2] = x * S + TX, y * S + TY
    F[b + 5], F[b + 6], F[b + 7], F[b + 8] = tam * S, (maxw or 0) * S, (esp or 0) * S, (grosor or 0) * G
    I[b + 9] = alfa(color, A)
    I[b + 16], I[b + 17], I[b + 18] = f, off, len
end

function L.recortar(x, y, w, h)
    local b = nuevo(6)
    if b then caja(b, x, y, w, h) end
end
function L.fin_recorte() nuevo(7) end

function L.medir(f, tam, s, esp)
    if ctx == nil or s == '' then return 0 end
    return lib.kui_medir(ctx, f, tam, s, #s, esp or 0)
end
local metricas = {}
function L.metricas(f)
    local m = metricas[f]
    if not m and L.listo() then
        lib.kui_metricas(ctx, f, met)
        m = { met[0], met[1], met[2], met[3] }
        metricas[f] = m
    end
    if not m then return 0.9, 0.25, 0.7, 0.5 end
    return m[1], m[2], m[3], m[4]
end
function L.texto_medio(f, tam, x, cy, color, s, maxw, esp, grosor)
    local _, _, cap = L.metricas(f)
    L.texto(f, tam, x, cy + cap * tam * 0.5, color, s, maxw, esp, grosor)
end

local cache, ncache = {}, 0
function L.cortar(f, tam, s, ancho)
    local e = cache[s]
    if e and e.f == f and e.tam == tam and e.ancho == ancho then return e.lineas end
    if ctx == nil or not L.listo() then return { s } end
    local k = lib.kui_cortar(ctx, f, tam, s, #s, ancho, cortes, 256)
    local lineas = {}
    for i = 0, k - 1 do
        local l = s:sub(cortes[i] + 1, cortes[i + 1]):gsub('[%s]+$', '')
        lineas[#lineas + 1] = l
    end
    if ncache > 600 then cache, ncache = {}, 0 end
    cache[s] = { f = f, tam = tam, ancho = ancho, lineas = lineas }
    ncache = ncache + 1
    return lineas
end

function L.dibujar()
    local r = 0
    if ctx ~= nil then cajanegra.marca('dibuja (kage_ui.dll)'); r = lib.kui_dibujar(ctx, cmds, n, arena, MAXA, st) end
    if n > 0 then ffi.fill(cmds, n * TAM) end
    n = 0
    fin_arena()
    S, TX, TY, A, np = G, 0, 0, 1, 0
    cajanegra.marca()
    return r
end
function L.descartar()
    if n > 0 then ffi.fill(cmds, n * TAM) end
    n = 0
    fin_arena()
    S, TX, TY, A, np = G, 0, 0, 1, 0
end
function L.stats() return st end
function L.comandos() return n end
function L._cmds() return cmds end

return L
