-- el cartel que explica por qué un mod no arrancó (le falta una versión de KAGE) y qué hacer
local _, DIR = ...
local ffi = require 'ffi'
local bit = require 'bit'
local mov = require 'kage.mov'

local A = { reloj = os.clock }

pcall(ffi.cdef, [[
    typedef struct { unsigned long atrib, tiempos[6], alto, bajo, res0, res1; char nombre[260], corto[14]; } kageav_hallado;
    void* __stdcall kageav_primero(const char* patron, kageav_hallado* h) __asm__("FindFirstFileA");
    int __stdcall kageav_siguiente(void* b, kageav_hallado* h) __asm__("FindNextFileA");
    int __stdcall kageav_terminar(void* b) __asm__("FindClose");
    unsigned long __stdcall kageav_leer(const char* n, char* v, unsigned long t) __asm__("GetEnvironmentVariableA");
    int __stdcall kageav_poner(const char* n, const char* v) __asm__("SetEnvironmentVariableA");
    typedef struct { long x, y; } kageav_punto;
    typedef struct { long l, t, r, b; } kageav_rect;
    int __stdcall kageav_cursor(kageav_punto* p) __asm__("GetCursorPos");
    int __stdcall kageav_a_ventana(void* w, kageav_punto* p) __asm__("ScreenToClient");
    int __stdcall kageav_area(void* w, kageav_rect* r) __asm__("GetClientRect");
]])
pcall(ffi.cdef, 'int kage_actualizar_estado(void);')
local C = ffi.C
local NINGUNO = ffi.cast('void*', -1)

local function numeros(v)
    local a, b, c = tostring(v):match('^(%d+)%.?(%d*)%.?(%d*)')
    return { tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0 }
end
local function comparar(x, y)
    for i = 1, 3 do if x[i] ~= y[i] then return x[i] < y[i] and -1 or 1 end end
    return 0
end
A.comparar = function(a, b) return comparar(numeros(a), numeros(b)) end
local function existe(r)
    local f = io.open(r, 'rb')
    if f then f:close() end
    return f ~= nil
end

function A.versiones(dir)
    local r, h = {}, ffi.new('kageav_hallado')
    local b = C.kageav_primero(dir .. '\\*', h)
    if b == NINGUNO then return r end
    repeat
        local nombre = ffi.string(h.nombre)
        if bit.band(h.atrib, 0x10) ~= 0 and nombre:match('^%d+%.%d+%.%d+$') and existe(dir .. '\\' .. nombre .. '\\init.lua') then
            r[#r + 1] = { v = nombre, n = numeros(nombre), descartada = existe(dir .. '\\' .. nombre .. '\\descartada') }
        end
    until C.kageav_siguiente(b, h) == 0
    C.kageav_terminar(b)
    return r
end

function A.causa(minima, dir)
    local pide, sirve, desc = numeros(minima), nil, nil
    for _, v in ipairs(A.versiones(dir)) do
        if comparar(v.n, pide) >= 0 then
            if v.descartada then desc = desc or v.v else sirve = sirve or v.v end
        end
    end
    if sirve then return 'reiniciar', sirve end
    if desc then return 'descartada', desc end
    return nil
end

function A.actualizador(carpeta)
    local ok, e = pcall(function() return ffi.load(carpeta .. '\\kage_act.dll').kage_actualizar_estado() end)
    return ok and tonumber(e) or 0
end

local COL = {
    oscuro = 0xBA020305, banda = 0xF20A0C10, vidrio = 0xB80A0C10, linea = 0x24FFFFFF, riel = 0x30FFFFFF,
    texto = 0xFFF3F5F8, texto2 = 0xFFA6AEBA, texto3 = 0xFF666E7B, tecla = 0x38FFFFFF,
}
local ESTADO = {
    reiniciar = { color = 0xFFFFC65A, nodo = 'ya está en tu PC', hacer = 'Cierra el juego y vuelve a abrirlo.',
                  nota = 'Reconectar al servidor no alcanza: KAGE elige su versión al abrir el juego.' },
    listo = { color = 0xFF6FE3A1, nodo = 'se acaba de descargar', hacer = 'Cierra el juego y vuelve a abrirlo.',
              nota = 'Ya se descargó sola. Reconectar al servidor no alcanza: KAGE elige su versión al abrir el juego.' },
    buscando = { color = 0xFF5CC6FF, nodo = 'buscándola...', hacer = 'Espera unos segundos.',
                 nota = 'KAGE la está buscando. Si la encuentra, este cartel te dice qué hacer.' },
    descartada = { color = 0xFFFF6B6B, nodo = 'se desactivó sola', hacer = 'No tienes que hacer nada.',
                   nota = 'Hacía cerrar el juego. Se arregla con la próxima actualización, que llega sola; hasta entonces %s queda apagado.' },
    falta = { color = 0xFFFF9F45, nodo = 'no está en tu PC', hacer = 'Vuelve a instalar %s desde su .zip.',
              nota = 'El .zip trae la versión de KAGE que necesita. Si ya lo hiciste, revisa que el antivirus no la haya borrado.' },
    actualizado = { color = 0xFF6FE3A1, titulo = 'KAGE se actualizó', etiqueta = 'QUÉ HAY DE NUEVO',
                    sub = 'Ahora usas la %s; antes tenías la %s.', izq = 'la de antes', der = 'la de ahora',
                    fin = 'No tienes que hacer nada: tus mods ya la usan.' },
    volvio = { color = 0xFFFF6B6B, titulo = 'KAGE volvió a la versión anterior', etiqueta = 'QUÉ PASÓ',
               sub = 'La %s hacía cerrar el juego; ahora usas la %s.', izq = 'la de ahora', der = 'se desactivó sola',
               hacer = 'No tienes que hacer nada.',
               nota = 'KAGE volvió solo a la versión que andaba bien. Cuando salga una arreglada, llega sola.' },
}
A.ESTADO = ESTADO
local F_TIT, F_TXT, F_FUE, F_MONO = 0, 1, 2, 3
local DURA = 12

local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function salida(t) t = clamp(t, 0, 1) return 1 - (1 - t) ^ 3 end
local function suave(t) t = clamp(t, 0, 1) return t < 0.5 and 4 * t * t * t or 1 - (-2 * t + 2) ^ 3 / 2 end

local V = { vivo = false }
A.V = V
local L
local an = mov.nuevo()
local E = { x = -1e6, y = -1e6, abajo = false, pulso = false, solto = false }

local function lienzo_propio()
    local ruta = DIR and (DIR .. '\\lienzo.lua') or package.searchpath('kage.lienzo', package.path)
    return assert(loadfile(ruta))('kage.lienzo', DIR)
end
local function iniciar_ui()
    V.iniciado = true
    local ok, e = L.iniciar(getD3DDevicePtr())
    if not ok then V.fallo = e return end
    L.fuente(F_TIT, 'Franklin Gothic Medium', 400)
    L.fuente(F_TXT, 'Segoe UI', 400)
    L.fuente(F_FUE, 'Segoe UI', 600)
    L.fuente(F_MONO, 'Consolas', 700)
    L.preparar()
end
local function zona(id, x, y, w, h)
    local sx, sy = L.a_pantalla(x, y)
    local s = L.escala()
    local over = E.x >= sx and E.y >= sy and E.x < sx + w * s and E.y < sy + h * s
    if KAGE_KIT_ZONAS then
        local cx, cy = L.a_pantalla(x + w / 2, y + h / 2)
        local g = L.escala_base()
        KAGE_KIT_ZONAS[id] = { cx * g, cy * g }
    end
    if over and E.pulso then E.activo = id end
    return over, over and E.solto and E.activo == id
end

local pt, rc = ffi.new('kageav_punto'), ffi.new('kageav_rect')
local hwnd
local function raton(sw, sh)
    if KAGE_SIM_RATON then return KAGE_SIM_RATON[1], KAGE_SIM_RATON[2] end
    local ok = pcall(function() hwnd = hwnd or ffi.cast('void*', readMemory(0xC8CF88, 4, false)) end)
    if not ok or C.kageav_cursor(pt) == 0 or C.kageav_a_ventana(hwnd, pt) == 0 then return -1e6, -1e6 end
    C.kageav_area(hwnd, rc)
    local cw, ch = rc.r - rc.l, rc.b - rc.t
    if cw <= 0 or ch <= 0 then return pt.x, pt.y end
    return pt.x * sw / cw, pt.y * sh / ch
end
local function cursor(ver)
    if ver == V.cursor then return end
    pcall(showCursor, ver)
    pcall(lockPlayerControl, ver)
    V.cursor = ver
end

local function nodo_destino(x, y, est, color, t, aparece)
    local s = 0.4 + 0.6 * aparece
    if est == 'reiniciar' or est == 'listo' then
        local p = (t % 1.8) / 1.8
        L.circulo(x, y, 10 + 16 * p, 0, 1.5, L.alfa(color, 0.5 * (1 - p) * aparece))
        L.circulo(x, y, 9 * s, L.alfa(color, aparece))
        L.circulo(x, y, 3.2 * s, L.alfa(0xFF0A0C10, aparece))
    elseif est == 'actualizado' then
        local p = (t % 2.4) / 2.4
        L.circulo(x, y, 11 + 18 * p, 0, 1.5, L.alfa(color, 0.45 * (1 - p) * aparece))
        L.circulo(x, y, 11 * s, L.alfa(color, aparece))
        L.linea(x - 4.6 * s, y + 0.2 * s, x - 1.4 * s, y + 3.4 * s, 2.3, L.alfa(0xFF0A0C10, aparece))
        L.linea(x - 1.4 * s, y + 3.4 * s, x + 4.8 * s, y - 3.6 * s, 2.3, L.alfa(0xFF0A0C10, aparece))
    elseif est == 'buscando' then
        L.circulo(x, y, 10 * s, 0, 1.5, L.alfa(COL.riel, aparece))
        L.arco(x, y, 11.5 * s, 2.6, t * 5.2, 1.7, L.alfa(color, aparece))
    elseif est == 'descartada' or est == 'volvio' then
        L.circulo(x, y, 10 * s, L.alfa(0x22FF6B6B, aparece), 1.5, L.alfa(color, aparece))
        L.linea(x - 5.5 * s, y + 5.5 * s, x + 5.5 * s, y - 5.5 * s, 2.2, L.alfa(color, aparece))
    else
        for i = 0, 5 do L.arco(x, y, 10.5 * s, 1.8, t * 0.6 + i * math.pi / 3, 0.62, L.alfa(color, aparece)) end
    end
end

local function eje(lw, y, xa, xb, bx, bx2, est, color, t, avance, a)
    local fin = lw * avance
    L.degradado(0, y - 0.5, math.min(xa, fin), 1, 0x00FFFFFF, L.alfa(COL.riel, a), 0, 'h')
    local x2 = math.min(bx - 14, fin)
    if x2 > xb then L.rect(xb, y - 0.5, x2 - xb, 1, L.alfa(COL.riel, a)) end
    if fin > bx2 + 14 then L.degradado(bx2 + 14, y - 0.5, fin - bx2 - 14, 1, L.alfa(COL.riel, a), 0x00FFFFFF, 0, 'h') end
    for x = 20, lw - 20, 40 do
        if x < fin and (x < xa - 18 or (x > xb + 18 and x < bx - 24) or x > bx2 + 24) then
            local lejos = math.abs(x - lw / 2) / (lw / 2)
            L.rect(x, y - 3, 1, 6, L.alfa(0x1CFFFFFF, a * (1 - lejos * 0.85)))
        end
    end
    local hasta = math.min(xb - 14, fin)
    if hasta > xa + 14 then
        if est == 'actualizado' then
            L.rect(xa + 12, y - 1, hasta - xa - 12, 2, L.alfa(color, 0.9 * a), 1)
        else
            local fase = (est == 'descartada' or est == 'volvio') and 0 or (t * 34) % 18
            L.recortar(xa + 14, y - 4, hasta - xa - 14, 8)
            local gx = xa + 14 - 18 + fase
            while gx < hasta do
                L.rect(gx, y - 1.5, 9, 3, L.alfa(color, 0.85 * a), 1.5)
                gx = gx + 18
            end
            L.fin_recorte()
        end
    end
    if (est == 'reiniciar' or est == 'listo' or est == 'actualizado' or est == 'volvio') and avance >= 1 then
        local p = ((t - 1.6) % 2.2) / 1.1
        if p >= 0 and p <= 1 then
            local q = est == 'volvio' and 1 - suave(p) or suave(p)
            local px = xa + (xb - xa) * q
            local v = 1 - math.abs(p - 0.5) * 1.6
            L.sombra(px - 3, y - 3, 6, 6, 3, 12, L.alfa(color, 0.6 * a * v))
            L.circulo(px, y, 3, L.alfa(0xFFFFFFFF, a * v))
        end
    end
end

local function marca(x, y, color, a)
    for i = 0, 2 do
        local h = 6 + i * 4
        L.rect(x + i * 5, y - h, 3, h, L.alfa(i == 2 and color or COL.texto2, a), 1)
    end
end

local function boton(x, y, w, h, color, a)
    local over, click = zona('kav:ok', x, y, w, h)
    local hv = an:hacia('ok:h', over and 1 or 0, 0.05)
    local pr = an:rebote('ok:p', (over and E.abajo) and 1 or 0, 7, 0.6)
    L.escalar_en(x + w / 2, y + h / 2, 1 - 0.035 * pr, 0, 0, a)
    L.sombra(x, y, w, h, 10, 22, L.alfa(color, 0.10 + 0.25 * hv), 0, 4)
    L.rect(x, y, w, h, L.mezclar(0xFF0D1015, color, hv), 10, 1.3, color)
    local tc = L.mezclar(COL.texto, 0xFF0A0C10, hv)
    local tw = L.medir(F_FUE, 16, 'Entendido')
    local kw = L.medir(F_MONO, 11, 'Enter') + 14
    local sx = x + (w - tw - 12 - kw) / 2
    L.texto_medio(F_FUE, 16, sx, y + h / 2, tc, 'Entendido')
    L.rect(sx + tw + 12, y + h / 2 - 10, kw, 20, 0, 5, 1, L.mezclar(COL.tecla, 0x550A0C10, hv))
    L.texto_medio(F_MONO, 11, sx + tw + 19, y + h / 2, L.mezclar(COL.texto2, 0xCC0A0C10, hv), 'Enter')
    L.soltar_transformacion()
    return click, over
end

local function texto_lineas(f, tam, x, y, ancho, alto_linea, color, s, max_lineas)
    local ls = L.cortar(f, tam, s, ancho)
    local n = math.min(#ls, max_lineas or #ls)
    for i = 1, n do L.texto(f, tam, x, y + (i - 1) * alto_linea, color, ls[i]) end
    return n
end

local BANDA = 304
local function dibujar(lw, lh, dt)
    local t = A.reloj() - V.abre
    local cierra = V.cierra and salida((A.reloj() - V.cierra) / 0.32) or 0
    local vis = 1 - cierra
    local est = ESTADO[V.estado]
    local novedad = V.modo == 'novedad'
    local nuevo = V.cambio > V.abre and salida((A.reloj() - V.cambio) / 0.35) or 1
    local color = L.mezclar(V.color_antes or est.color, est.color, salida((A.reloj() - V.cambio) / 0.5))
    L.rect(0, 0, lw, lh, L.alfa(COL.oscuro, salida(t / 0.4) * vis))
    local cy = math.floor(lh * 0.48)
    local abre = V.cierra and an:hacia('banda', 0, 0.05) or clamp(an:rebote('banda', 1, 2.4, 0.72, 0), 0, 1.06)
    local h = math.max(1, BANDA * abre)
    local yt, yb = cy - h / 2, cy + h / 2
    local alcance = salida(t / 0.55) * (1 - suave(cierra * 1.4 - 0.4))
    L.vidrio(0, yt, lw, h, 0, COL.vidrio)
    L.degradado(0, yt, lw, h, L.alfa(0xF20E1116, vis), L.alfa(COL.banda, vis), 0, 'v')
    L.rect(lw / 2 * (1 - alcance), yt, lw * alcance, 1, L.alfa(COL.linea, vis))
    L.rect(lw / 2 * (1 - alcance), yb - 1, lw * alcance, 1, L.alfa(COL.linea, vis))
    local CW = math.min(1100, lw - 96)
    local x0 = math.floor((lw - CW) / 2)
    local raya = salida((t - 0.2) / 0.8)
    if novedad then raya = raya * clamp(V.queda / DURA, 0, 1) end
    L.rect(x0, yt - 1, CW * raya, 2, L.alfa(color, vis))
    if h < 8 then return end
    L.recortar(0, yt + 1, lw, h - 2)
    local top = cy - BANDA / 2
    local function d(desde, dura) return salida((t - desde) / (dura or 0.45)) * vis end
    local izq = math.min(560, CW - 480)
    local xr = x0 + izq + 64
    local wr = x0 + CW - xr
    local a1 = d(0.25)
    L.empujar(1, -12 * (1 - a1), 0, a1)
    marca(x0, top + 52, color, 1)
    local kx = x0 + 24
    L.texto_medio(F_TIT, 13, kx, top + 46, COL.texto, 'KAGE', nil, 4)
    kx = kx + L.medir(F_TIT, 13, 'KAGE', 4) + 11
    L.circulo(kx, top + 46, 1.6, COL.texto3)
    L.texto_medio(F_TIT, 13, kx + 14, top + 46, COL.texto3, 'EL MOTOR DE TUS MODS', nil, 3)
    L.soltar_transformacion()
    local a2 = d(0.3, 0.6)
    local titulo = novedad and est.titulo or (V.mod .. ' no pudo arrancar')
    L.recortar(x0 - 4, top + 66, (L.medir(F_TIT, 38, titulo) + 12) * a2, 56)
    L.texto(F_TIT, 38, x0, top + 108, COL.texto, titulo)
    L.fin_recorte()
    local a3 = d(0.42)
    local sub
    if not novedad then sub = ('Necesita KAGE %s, pero este juego abrió con la %s.'):format(V.pide, V.actual)
    elseif V.estado == 'actualizado' then sub = est.sub:format(V.ahora, V.antes)
    else sub = est.sub:format(V.antes, V.ahora) end
    L.empujar(1, 0, 8 * (1 - a3), a3)
    L.texto(F_TXT, 16.5, x0, top + 140, COL.texto2, sub)
    L.soltar_transformacion()
    local a5 = d(0.6, 0.5)
    L.rect(xr - 32, top + 34, 1, 132, L.alfa(COL.linea, a5))
    L.empujar(1, 16 * (1 - a5), 0, a5)
    L.texto_medio(F_TIT, 12.5, xr, top + 46, L.alfa(color, nuevo), novedad and est.etiqueta or 'QUÉ HACER', nil, 3)
    if V.estado == 'actualizado' and #V.novedades > 0 then
        local y, lineas = top + 92, 0
        for i, s in ipairs(V.novedades) do
            if lineas >= 4 then break end
            local ai = salida((t - 0.7 - i * 0.12) / 0.4) * vis
            L.rect(xr, y - 6, 8, 2.5, L.alfa(color, ai), 1.2)
            local n = texto_lineas(F_TXT, 15.5, xr + 20, y, wr - 20, 22, L.alfa(COL.texto, ai), s, 4 - lineas)
            lineas = lineas + n
            y = y + n * 22 + 6
        end
        if lineas <= 3 then L.texto(F_TXT, 13.5, xr, y + 6, L.alfa(COL.texto3, salida((t - 1.1) / 0.4) * vis), est.fin) end
    else
        local hacer, nota
        if novedad and V.estado == 'actualizado' then hacer, nota = 'No tienes que hacer nada.', 'Tus mods ya la están usando.'
        else
            hacer = est.hacer:find('%s', 1, true) and est.hacer:format(V.mod) or est.hacer
            nota = est.nota:find('%s', 1, true) and est.nota:format(V.mod) or est.nota
        end
        local n1 = texto_lineas(F_FUE, 23, xr, top + 108, wr, 30, L.alfa(COL.texto, nuevo), hacer)
        texto_lineas(F_TXT, 14.5, xr, top + 140 + (n1 - 1) * 30, wr, 21, L.alfa(COL.texto2, nuevo), nota)
    end
    L.soltar_transformacion()
    local ey = top + 218
    local xa, xb = x0 + 8, x0 + izq
    local bw, bh = math.min(wr, 220), 46
    local bx = x0 + CW - bw
    local avance = suave((t - 0.45) / 1.0)
    eje(lw, ey, xa, xb, bx, bx + bw, V.estado, color, t, avance, vis)
    local pa = an:rebote('nodo_a', avance * lw > xa and 1 or 0, 3.2, 0.55, 0)
    local pb = an:rebote('nodo_b', avance * lw > xb and 1 or 0, 2.8, 0.5, 0)
    L.circulo(xa, ey, 7 * clamp(pa, 0, 1.3), L.alfa(COL.texto, vis))
    local apb = clamp(pb, 0, 1.25) * vis
    if V.estado ~= 'descartada' and V.estado ~= 'falta' and V.estado ~= 'volvio' then
        local resp = 0.55 + 0.45 * math.sin(t * 2.4)
        L.sombra(xb - 12, ey - 12, 24, 24, 12, 30, L.alfa(color, 0.28 * resp * clamp(apb, 0, 1)))
    end
    nodo_destino(xb, ey, V.estado, color, t, apb)
    local ta, tb = clamp(pa, 0, 1) * vis, clamp(pb, 0, 1) * vis
    local va, vb, ca, cb, cb2
    if not novedad then va, vb, ca, cb, cb2 = V.actual, V.pide, 'con la que abrió el juego', est.nodo, 'la que pide ' .. V.mod
    elseif V.estado == 'actualizado' then va, vb, ca, cb = V.antes, V.ahora, est.izq, est.der
    else va, vb, ca, cb = V.ahora, V.antes, est.izq, est.der end
    L.texto(F_MONO, 17, xa - 7, ey - 20, L.alfa(COL.texto, ta), va)
    L.texto(F_TXT, 13, xa - 7, ey + 32, L.alfa(COL.texto3, ta), ca)
    L.texto(F_MONO, 17, xb + 9 - L.medir(F_MONO, 17, vb), ey - 20, L.alfa(color, tb), vb)
    L.texto(F_FUE, 13, xb + 9 - L.medir(F_FUE, 13, cb), ey + 32, L.alfa(color, tb * nuevo), cb)
    if cb2 then L.texto(F_TXT, 13, xb + 9 - L.medir(F_TXT, 13, cb2), ey + 50, L.alfa(COL.texto3, tb), cb2) end
    local ab = an:hacia('boton', avance * lw > bx and 1 or 0, 0.06, 0) * vis
    local click, encima = boton(bx, ey - bh / 2, bw, bh, color, ab)
    if novedad then
        if t > 1.2 and not encima and not V.cierra then V.queda = V.queda - dt end
        local s = ('se cierra solo en %d s'):format(math.max(0, math.ceil(V.queda)))
        L.texto(F_TXT, 12, bx + (bw - L.medir(F_TXT, 12, s)) / 2, ey + bh / 2 + 22, L.alfa(COL.texto3, ab), s)
        if V.queda <= 0 and not V.cierra then A.cerrar() end
    end
    L.fin_recorte()
    if click and not V.cierra then A.cerrar() end
end

local function cuadro(sw, sh)
    local lw, lh = L.pantalla(sw, sh, 1100, 420)
    local t = A.reloj()
    local dt = V.ultimo and math.min(t - V.ultimo, 0.1) or 1 / 60
    V.ultimo = t
    local rx, ry = raton(sw, sh)
    local g = L.escala_base()
    E.x, E.y = rx / g, ry / g
    an:cuadro(dt)
    dibujar(lw, lh, dt)
    if E.solto then E.activo = nil end
    E.pulso, E.solto = false, false
end

local function presente()
    if not V.vivo or not L then return end
    if isPauseMenuActive and isPauseMenuActive() then L.descartar() return end
    if not V.iniciado then iniciar_ui() end
    if V.fallo then return end
    if L.listo() then
        if not V.abre then V.abre, V.cambio = A.reloj(), A.reloj() cursor(true) end
        local ok, e = pcall(cuadro, getScreenResolution())
        if not ok then
            print('[KAGE] el cartel fallo: ' .. tostring(e))
            V.fallo = e
            L.descartar()
            A.cerrar(true)
        end
    end
    L.dibujar()
end

local function mensaje(msg, wparam)
    if not V.vivo or not V.abre then return end
    if msg == 0x201 or msg == 0x203 then
        if not E.abajo then E.pulso = true end
        E.abajo = true
        consumeWindowMessage(true, true)
    elseif msg == 0x202 then
        if E.abajo then E.solto = true end
        E.abajo = false
        consumeWindowMessage(true, true)
    elseif msg == 0x20A or msg == 0x204 or msg == 0x205 or msg == 0x207 or msg == 0x208 then consumeWindowMessage(true, true)
    elseif msg == 0x100 then
        if wparam == 0x0D or wparam == 0x1B then A.cerrar() end
        consumeWindowMessage(true, true)
    elseif msg == 0x101 or msg == 0x102 then consumeWindowMessage(true, true)
    end
end

local function turno(tomar)
    if tomar then
        local b = ffi.new('char[8]')
        if C.kageav_leer('KAGE_AVISO', b, 8) > 0 then return false end
        C.kageav_poner('KAGE_AVISO', '1')
        V.turno = true
        return true
    elseif V.turno then
        C.kageav_poner('KAGE_AVISO', nil)
        V.turno = false
    end
end

function A.cerrar(ya)
    if not V.vivo then return end
    V.cierra = V.cierra or A.reloj()
    if ya then V.cierra = A.reloj() - 10 end
end

local function jugable()
    if isSampAvailable and not isSampAvailable() then return false end
    if sampIsLocalPlayerSpawned and not sampIsLocalPlayerSpawned() then return false end
    if isPauseMenuActive and isPauseMenuActive() then return false end
    return true
end

local registrado = false
local function registrar()
    if registrado then return end
    registrado = true
    addEventHandler('onD3DPresent', presente)
    addEventHandler('onWindowMessage', mensaje)
    addEventHandler('onD3DDeviceLost', function() if L then L.perdido() end end)
    addEventHandler('onD3DDeviceReset', function() if L then L.restaurado() end end)
    addEventHandler('onScriptTerminate', function(s)
        if s == thisScript() and V.vivo then cursor(false) turno(false) if L then pcall(L.cerrar) end end
    end)
end

local function mostrar(cada_vuelta)
    local listo_desde
    while true do
        if jugable() then
            listo_desde = listo_desde or A.reloj()
            local dialogo = sampIsDialogActive and sampIsDialogActive()
            if A.reloj() - listo_desde > 1.5 and (not dialogo or A.reloj() - listo_desde > 25) and turno(true) then break end
        else
            listo_desde = nil
        end
        wait(200)
    end
    registrar()
    L = lienzo_propio()
    an = mov.nuevo()
    E.x, E.y, E.abajo, E.pulso, E.solto, E.activo = -1e6, -1e6, false, false, false, nil
    V.iniciado, V.fallo, V.color_antes = false, nil, nil
    V.vivo, V.abre, V.cierra, V.ultimo, V.queda = true, nil, nil, nil, DURA
    while true do
        if cada_vuelta then cada_vuelta() end
        if V.cierra and A.reloj() - V.cierra > 0.45 then break end
        wait(0)
    end
    V.vivo = false
    cursor(false)
    turno(false)
    pcall(L.cerrar)
    L = nil
    return true
end

function A.version(minima, actual, carpeta)
    local versiones = carpeta and carpeta:match('^(.*)\\[^\\]+$')
    if not versiones then return false end
    local okn, nombre = pcall(function() return thisScript().name end)
    V.modo, V.mod = 'version', (okn and nombre and nombre ~= '') and nombre or 'Este mod'
    V.pide, V.actual = tostring(minima), tostring(actual)
    local causa = A.causa(minima, versiones)
    V.estado = causa or (A.actualizador(carpeta) == 1 and 'buscando' or 'falta')
    return mostrar(function()
        if V.estado == 'buscando' and A.actualizador(carpeta) ~= 1 then
            V.color_antes, V.cambio = ESTADO.buscando.color, A.reloj()
            V.estado = A.causa(minima, versiones) == 'reiniciar' and 'listo' or 'falta'
        end
    end)
end

function A.novedad(antes, ahora, carpeta)
    V.modo, V.antes, V.ahora = 'novedad', tostring(antes), tostring(ahora)
    V.estado = A.comparar(ahora, antes) > 0 and 'actualizado' or 'volvio'
    V.novedades = {}
    local f = carpeta and io.open(carpeta .. '\\novedades.txt', 'rb')
    if f then
        for l in f:lines() do
            l = l:gsub('^\239\187\191', ''):gsub('^%s+', ''):gsub('%s+$', '')
            if l ~= '' and #V.novedades < 3 then V.novedades[#V.novedades + 1] = l end
        end
        f:close()
    end
    return mostrar()
end

return A
