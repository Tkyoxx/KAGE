-- botones, campos, scroll y demás, arriba de lienzo
local L = require 'kage.lienzo'
local mov = require 'kage.mov'
local bit = require 'bit'
local ffi = require 'ffi'

local K = {}
local max, min, floor, abs = math.max, math.min, math.floor, math.abs
local an = mov.nuevo()
K.anim = an
local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
K.clamp = clamp

K.tema = {
    acento = 0xFFFA4242, acento2 = 0xFFD42A2A, acento_suave = 0x29FA4242,
    texto = 0xFFF4F4F6, texto2 = 0xFFA6A6B0, texto3 = 0xFF6E6E7A,
    superficie = 0x0CFFFFFF, superficie2 = 0x14FFFFFF, borde = 0x17FFFFFF, campo = 0x40000000,
    ok = 0xFF22C55E, aviso = 0xFFF59E0B, info = 0xFF3B82F6, error = 0xFFEF4444,
    normal = 0, medio = 1, negrita = 2, iconos = 3, logo = 4,
}
local T = K.tema

local E = { x = -1e6, y = -1e6, abajo = false, pulso = false, solto = false, rueda = 0, chars = {}, teclas = {}, tctrl = {}, tshift = {}, t = 0 }
K.e = E
local activo, foco
function K.raton(x, y)
    local g = L.escala_base()
    E.x, E.y = x / g, y / g
end
function K.raton_boton(abajo)
    if abajo and not E.abajo then E.pulso = true end
    if not abajo and E.abajo then E.solto = true end
    E.abajo = abajo
end
function K.rueda(d) E.rueda = E.rueda + d end
function K.caracter(s) E.chars[#E.chars + 1] = s end
pcall(ffi.cdef, 'short __stdcall GetKeyState(int);')
function K.abajo(vk)
    if KAGE_SIM_TECLAS then return KAGE_SIM_TECLAS[vk] == true end
    local ok, v = pcall(function() return ffi.C.GetKeyState(vk) end)
    if ok then return bit.band(v, 0x8000) ~= 0 end
    return isKeyDown ~= nil and isKeyDown(vk) or false
end
function K.tecla(vk, ctrl, shift)
    if ctrl == nil then ctrl = K.abajo(0x11) end
    if shift == nil then shift = K.abajo(0x10) end
    local n = #E.teclas + 1
    E.teclas[n], E.tctrl[n], E.tshift[n] = vk, ctrl and true or false, shift and true or false
end
function K.quiere_teclado() return foco ~= nil end
function K.soltar_foco() foco = nil end
function K.enfocar(id) foco = id end
function K.cuadro(dt)
    an:cuadro(dt)
    E.t = E.t + dt
    K._sobre_algo = false
end
function K.fin_cuadro()
    if E.solto then activo = nil end
    if E.pulso and not K._sobre_algo then foco = nil end
    E.pulso, E.solto, E.rueda = false, false, 0
    for i = #E.chars, 1, -1 do E.chars[i] = nil end
    for i = #E.teclas, 1, -1 do E.teclas[i], E.tctrl[i], E.tshift[i] = nil, nil, nil end
end
function K.raton_local() return L.a_local(E.x, E.y) end

local cx0, cy0, cx1, cy1, nclip = {}, {}, {}, {}, 0
function K.recortar(x, y, w, h)
    local x0, y0 = L.a_pantalla(x, y)
    local x1, y1 = L.a_pantalla(x + w, y + h)
    if nclip > 0 then x0, y0, x1, y1 = max(x0, cx0[nclip]), max(y0, cy0[nclip]), min(x1, cx1[nclip]), min(y1, cy1[nclip]) end
    nclip = nclip + 1
    cx0[nclip], cy0[nclip], cx1[nclip], cy1[nclip] = x0, y0, x1, y1
    L.recortar(x, y, w, h)
end
function K.fin_recorte()
    if nclip > 0 then nclip = nclip - 1 end
    L.fin_recorte()
end

local function dentro(x, y, w, h)
    local sx, sy = L.a_pantalla(x, y)
    local s = L.escala()
    if E.x < sx or E.y < sy or E.x >= sx + w * s or E.y >= sy + h * s then return false end
    if nclip > 0 and (E.x < cx0[nclip] or E.y < cy0[nclip] or E.x >= cx1[nclip] or E.y >= cy1[nclip]) then return false end
    return true
end
K.dentro = dentro

function K.zona(id, x, y, w, h)
    local over = dentro(x, y, w, h)
    local z = KAGE_KIT_ZONAS
    if z then
        local sx, sy = L.a_pantalla(x + w / 2, y + h / 2)
        local g = L.escala_base()
        sx, sy = sx * g, sy * g
        local e = z[id]
        if e then e[1], e[2] = sx, sy else z[id] = { sx, sy } end
    end
    if over and E.pulso then activo = id end
    local held = activo == id and E.abajo
    local click = over and E.solto and activo == id
    return over, click, held
end

function K.texto(f, tam, x, cy, color, s, maxw) L.texto_medio(f, tam, x, cy, color, s, maxw) end
function K.texto_centrado(f, tam, cx, cy, color, s)
    L.texto_medio(f, tam, cx - L.medir(f, tam, s) * 0.5, cy, color, s)
end

function K.boton(id, x, y, w, h, texto, o)
    o = o or {}
    local over, click, held = K.zona(id, x, y, w, h)
    local hv = an:hacia(id .. ':h', over and 1 or 0, 0.05)
    local pr = an:rebote(id .. ':p', held and 1 or 0, 6, 0.6)
    local r = o.radio or 10
    L.escalar_en(x + w / 2, y + h / 2, 1 - 0.035 * pr)
    local var = o.variante or 'suave'
    if var == 'primario' then
        local c1 = o.color or T.acento
        local c2 = o.color2 or T.acento2
        L.sombra(x, y, w, h, r, 18 + 10 * hv, L.alfa(c1, 0.28 + 0.3 * hv), 0, 6)
        L.degradado(x, y, w, h, L.mezclar(c1, 0xFFFFFFFF, 0.12 * hv), c2, r, 1.2, 1, 0x33FFFFFF)
    elseif var == 'suave' then
        L.rect(x, y, w, h, L.mezclar(T.superficie2, 0x24FFFFFF, hv), r, 1, L.mezclar(T.borde, 0x33FFFFFF, hv))
    else
        if hv > 0.01 then L.rect(x, y, w, h, L.alfa(0x14FFFFFF, hv), r) end
    end
    local col = o.texto_color or (var == 'primario' and 0xFFFFFFFF or L.mezclar(T.texto2, T.texto, hv))
    local tam = o.tam or 14
    local wt = texto ~= '' and L.medir(T.medio, tam, texto) or 0
    local wi = o.icono and L.medir(T.iconos, tam, o.icono) or 0
    local gap = (o.icono and texto ~= '') and 8 or 0
    local x0 = o.izquierda and (x + 14) or (x + (w - wt - wi - gap) / 2)
    if o.icono then L.texto_medio(T.iconos, tam, x0, y + h / 2, o.icono_color or col, o.icono) end
    if texto ~= '' then L.texto_medio(T.medio, tam, x0 + wi + gap, y + h / 2, col, texto) end
    L.soltar_transformacion()
    return click, over
end

function K.interruptor(id, x, y, on)
    local w, h = 44, 24
    local over, click = K.zona(id, x - 4, y - 4, w + 8, h + 8)
    if click then on = not on end
    local t = an:rebote(id, on and 1 or 0, 3.4, 0.68)
    local hv = an:hacia(id .. ':h', over and 1 or 0, 0.05)
    local tc = clamp(t, 0, 1)
    L.rect(x, y, w, h, L.mezclar(L.mezclar(0x2EFFFFFF, 0x40FFFFFF, hv), T.acento, tc), h / 2)
    if tc > 0.01 then L.sombra(x, y, w, h, h / 2, 14, L.alfa(T.acento, 0.35 * tc), 0, 2) end
    local d = h - 6
    local kx = x + 3 + t * (w - h)
    L.sombra(kx, y + 3, d, d, d / 2, 6, 0x66000000, 0, 1.5)
    L.circulo(kx + d / 2, y + h / 2, d / 2, 0xFFFFFFFF)
    return on, click
end

function K.deslizador(id, x, y, w, v, a, b)
    local h = 24
    local over, _, held = K.zona(id, x - 8, y, w + 16, h)
    if held then
        local mx = K.raton_local()
        v = a + clamp((mx - x) / w, 0, 1) * (b - a)
    end
    local t = clamp((v - a) / (b - a), 0, 1)
    local cy = y + h / 2
    L.rect(x, cy - 3, w, 6, 0x24FFFFFF, 3)
    if t > 0 then L.degradado(x, cy - 3, w * t, 6, T.acento2, T.acento, 3, 'h') end
    local r = an:rebote(id .. ':k', (over or held) and 9 or 7, 5, 0.6)
    local kx = x + w * t
    if held then L.circulo(kx, cy, r + 7, L.alfa(T.acento, 0.18)) end
    L.sombra(kx - r, cy - r, 2 * r, 2 * r, r, 8, 0x77000000, 0, 2)
    L.circulo(kx, cy, r, 0xFFFFFFFF)
    return v, held
end

local CP1252 = { [0x80] = 0x20AC, [0x82] = 0x201A, [0x84] = 0x201E, [0x85] = 0x2026, [0x91] = 0x2018, [0x92] = 0x2019,
    [0x93] = 0x201C, [0x94] = 0x201D, [0x95] = 0x2022, [0x96] = 0x2013, [0x97] = 0x2014, [0x99] = 0x2122 }
local A_CP1252 = {}
for b, cp in pairs(CP1252) do A_CP1252[cp] = b end
function K.utf8(cp)
    if cp < 0x80 then return string.char(cp) end
    if cp < 0x800 then return string.char(0xC0 + bit.rshift(cp, 6), 0x80 + bit.band(cp, 63)) end
    return string.char(0xE0 + bit.rshift(cp, 12), 0x80 + bit.band(bit.rshift(cp, 6), 63), 0x80 + bit.band(cp, 63))
end
function K.cp1252(b) return CP1252[b] or b end
function K.de_ansi(s) return (s:gsub('[\128-\255]', function(c) return K.utf8(K.cp1252(c:byte())) end)) end
function K.a_ansi(s)
    local r, i, n = {}, 1, #s
    while i <= n do
        local b = s:byte(i)
        local cp, l = b, 1
        if b >= 0xF0 then cp, l = -1, 4
        elseif b >= 0xE0 then cp, l = bit.bor(bit.lshift(bit.band(b, 15), 12), bit.lshift(bit.band(s:byte(i + 1) or 0, 63), 6), bit.band(s:byte(i + 2) or 0, 63)), 3
        elseif b >= 0xC0 then cp, l = bit.bor(bit.lshift(bit.band(b, 31), 6), bit.band(s:byte(i + 1) or 0, 63)), 2 end
        if cp >= 0 and cp < 0x80 then r[#r + 1] = string.char(cp)
        elseif cp >= 0xA0 and cp < 0x100 then r[#r + 1] = string.char(cp)
        elseif A_CP1252[cp] then r[#r + 1] = string.char(A_CP1252[cp])
        else r[#r + 1] = '?' end
        i = i + l
    end
    return table.concat(r)
end
local function cortar_utf8(s, n)
    if #s <= n then return s end
    while n > 0 and bit.band(s:byte(n + 1) or 0, 0xC0) == 0x80 do n = n - 1 end
    return s:sub(1, n)
end
K.cortar_utf8 = cortar_utf8
local function letra_antes(s, i)
    i = i - 1
    while i > 0 and bit.band(s:byte(i + 1) or 0, 0xC0) == 0x80 do i = i - 1 end
    return max(i, 0)
end
local function letra_despues(s, i)
    i = i + 1
    while i < #s and bit.band(s:byte(i + 1) or 0, 0xC0) == 0x80 do i = i + 1 end
    return min(i, #s)
end
local function palabra_antes(s, i)
    while i > 0 and s:byte(i) == 32 do i = i - 1 end
    while i > 0 and s:byte(i) ~= 32 do i = i - 1 end
    return i
end
local function palabra_despues(s, i)
    while i < #s and s:byte(i + 1) ~= 32 do i = i + 1 end
    while i < #s and s:byte(i + 1) == 32 do i = i + 1 end
    return i
end

local function normalizar(e)
    if e._visto ~= e.texto then
        e._visto, e.cur, e.anc = e.texto, #e.texto, nil
    end
    e.cur = clamp(e.cur or #e.texto, 0, #e.texto)
    if e.anc and (e.anc == e.cur or e.anc > #e.texto) then e.anc = nil end
end
function K.seleccion(e)
    normalizar(e)
    if not e.anc then return nil end
    return min(e.anc, e.cur), max(e.anc, e.cur)
end
local function marcar(e)
    e._visto = e.texto
    e.sel = e.anc ~= nil and e.texto ~= '' and min(e.anc, e.cur) == 0 and max(e.anc, e.cur) == #e.texto
end
local function reemplazar(e, nuevo, maxlen)
    local a, b = e.cur, e.cur
    if e.anc then a, b = min(e.anc, e.cur), max(e.anc, e.cur) end
    local izq, der = e.texto:sub(1, a), e.texto:sub(b + 1)
    nuevo = cortar_utf8(nuevo, max(0, maxlen - #izq - #der))
    e.texto = izq .. nuevo .. der
    e.cur, e.anc = #izq + #nuevo, nil
    return a ~= b or nuevo ~= ''
end

function K.editar(e, maxlen, secreto)
    maxlen = maxlen or 120
    normalizar(e)
    local cambio, enter = false, false
    local function mover(i, shift)
        if shift then e.anc = e.anc or e.cur else e.anc = nil end
        e.cur = i
        if e.anc == e.cur then e.anc = nil end
        e.mov_t = E.t
    end
    for i, vk in ipairs(E.teclas) do
        local ctrl, shift = E.tctrl[i], E.tshift[i]
        local t = e.texto
        if ctrl and vk == 0x41 then
            e.anc, e.cur = 0, #t
            if t == '' then e.anc = nil end
        elseif ctrl and (vk == 0x43 or vk == 0x58) then
            if e.anc and not secreto and setClipboardText then
                local a, b = min(e.anc, e.cur), max(e.anc, e.cur)
                setClipboardText(K.a_ansi(t:sub(a + 1, b)))
                if vk == 0x58 then cambio = reemplazar(e, '', maxlen) or cambio end
            end
        elseif ctrl and vk == 0x56 then
            local s = getClipboardText and getClipboardText() or ''
            s = K.de_ansi(s or ''):gsub('%c+', ' ')
            if s ~= '' then cambio = reemplazar(e, s, maxlen) or cambio e.mov_t = E.t end
        elseif vk == 0x08 or vk == 0x2E then
            if e.anc then
                cambio = reemplazar(e, '', maxlen) or cambio
            else
                local otra
                if vk == 0x08 then otra = ctrl and palabra_antes(t, e.cur) or letra_antes(t, e.cur)
                else otra = ctrl and palabra_despues(t, e.cur) or letra_despues(t, e.cur) end
                if otra ~= e.cur then
                    e.anc = otra
                    cambio = reemplazar(e, '', maxlen) or cambio
                end
            end
            e.mov_t = E.t
        elseif vk == 0x0D then
            enter = true
        elseif vk == 0x25 then
            if e.anc and not shift and not ctrl then mover(min(e.anc, e.cur), false)
            else mover(ctrl and palabra_antes(t, e.cur) or letra_antes(t, e.cur), shift) end
        elseif vk == 0x27 then
            if e.anc and not shift and not ctrl then mover(max(e.anc, e.cur), false)
            else mover(ctrl and palabra_despues(t, e.cur) or letra_despues(t, e.cur), shift) end
        elseif vk == 0x24 then
            mover(0, shift)
        elseif vk == 0x23 then
            mover(#t, shift)
        end
    end
    for _, ch in ipairs(E.chars) do
        cambio = reemplazar(e, ch, maxlen) or cambio
        e.mov_t = E.t
    end
    marcar(e)
    return cambio, enter
end
function K.indice_en(f, tam, s, x)
    local i, ant = 0, 0
    while i < #s do
        local j = letra_despues(s, i)
        local w = L.medir(f, tam, s:sub(1, j))
        if x < (ant + w) * 0.5 then return i end
        i, ant = j, w
    end
    return #s
end
function K.clic_campo(e, ya_tenia_foco, indice)
    normalizar(e)
    if ya_tenia_foco and E.t - (e.clic_t or -9) < 0.4 then
        e.anc, e.cur, e.doble = 0, #e.texto, true
        if e.texto == '' then e.anc = nil end
    else
        e.anc, e.doble = nil, false
        e.cur = indice and clamp(indice, 0, #e.texto) or #e.texto
    end
    e.clic_t, e.mov_t = E.t, E.t
    marcar(e)
end
function K.arrastre_campo(e, indice)
    normalizar(e)
    if e.doble then return end
    indice = clamp(indice, 0, #e.texto)
    if indice ~= e.cur then
        e.anc = e.anc or e.cur
        e.cur = indice
        if e.anc == e.cur then e.anc = nil end
        e.mov_t = E.t
    end
    marcar(e)
end

function K.hsv_a_rgb(h, s, v)
    local i = floor(h * 6) % 6
    local f = h * 6 - floor(h * 6)
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local r, g, b
    if i == 0 then r, g, b = v, t, p
    elseif i == 1 then r, g, b = q, v, p
    elseif i == 2 then r, g, b = p, v, t
    elseif i == 3 then r, g, b = p, q, v
    elseif i == 4 then r, g, b = t, p, v
    else r, g, b = v, p, q end
    return floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5)
end
function K.rgb_a_hsv(r, g, b)
    r, g, b = r / 255, g / 255, b / 255
    local mx, mn = max(r, g, b), min(r, g, b)
    local d = mx - mn
    local h = 0
    if d > 0 then
        if mx == r then h = ((g - b) / d) % 6
        elseif mx == g then h = (b - r) / d + 2
        else h = (r - g) / d + 4 end
        h = h / 6
    end
    return h, mx > 0 and d / mx or 0, mx
end
function K.color_a_st(c, st)
    st = st or {}
    local a, r, g, b = bit.band(bit.rshift(c, 24), 255), bit.band(bit.rshift(c, 16), 255), bit.band(bit.rshift(c, 8), 255), bit.band(c, 255)
    local h, s, v = K.rgb_a_hsv(r, g, b)
    if s > 0 and v > 0 then st.h = h else st.h = st.h or h end
    st.s, st.v, st.a = s, v, a / 255
    return st
end
function K.st_a_color(st)
    local r, g, b = K.hsv_a_rgb(st.h, st.s, st.v)
    return L.rgba(r, g, b, st.a)
end
local ARCO = { 0xFFFF0000, 0xFFFFFF00, 0xFF00FF00, 0xFF00FFFF, 0xFF0000FF, 0xFFFF00FF, 0xFFFF0000 }
function K.selector_color(id, x, y, w, h, st)
    local cambio = false
    local bar = 14
    local ch = h - 2 * (bar + 10)
    local mx, my = K.raton_local()
    local r, g, b = K.hsv_a_rgb(st.h, 1, 1)
    L.rect(x, y, w, ch, L.rgba(r, g, b, 1), 4)
    L.degradado(x, y, w, ch, 0xFFFFFFFF, 0x00FFFFFF, 4, 'h')
    L.degradado(x, y, w, ch, 0x00000000, 0xFF000000, 4, 'v')
    local _, _, t1 = K.zona(id .. ':sv', x, y, w, ch)
    if t1 then st.s, st.v, cambio = clamp((mx - x) / w, 0, 1), 1 - clamp((my - y) / ch, 0, 1), true end
    local ty = y + ch + 10
    for i = 1, 6 do
        local x0 = x + (i - 1) * w / 6
        L.degradado(x0, ty, w / 6 + (i < 6 and 0.6 or 0), bar, ARCO[i], ARCO[i + 1], { i == 1 and 4 or 0, i == 6 and 4 or 0, i == 6 and 4 or 0, i == 1 and 4 or 0 }, 'h')
    end
    local _, _, t2 = K.zona(id .. ':h', x - 6, ty - 3, w + 12, bar + 6)
    if t2 then st.h, cambio = clamp((mx - x) / w, 0, 0.9999), true end
    L.rect(x + st.h * w - 3, ty - 2, 6, bar + 4, L.rgba(r, g, b, 1), 3, 1.5, 0xFFFFFFFF)
    local ay = ty + bar + 10
    K.recortar(x, ay, w, bar)
    L.rect(x, ay, w, bar, 0xFF5A5A62)
    local d = bar / 2
    for k = 0, floor(w / d) do L.rect(x + k * d, ay + (k % 2) * d, d, d, 0xFF2E2E34) end
    K.fin_recorte()
    local cr, cg, cb = K.hsv_a_rgb(st.h, st.s, st.v)
    L.degradado(x, ay, w, bar, L.rgba(cr, cg, cb, 0), L.rgba(cr, cg, cb, 1), 4, 'h')
    local _, _, t3 = K.zona(id .. ':a', x - 6, ay - 3, w + 12, bar + 6)
    if t3 then st.a, cambio = clamp((mx - x) / w, 0, 1), true end
    L.rect(x + st.a * w - 3, ay - 2, 6, bar + 4, 0xFFFFFFFF, 3, 1, 0xFF000000)
    local px, py = x + st.s * w, y + (1 - st.v) * ch
    L.circulo(px, py, t1 and 8 or 6.5, L.rgba(cr, cg, cb, 1), 2, 0xFFFFFFFF)
    return cambio, t1 or t2 or t3
end

function K.campo(id, x, y, w, h, est, placeholder, icono)
    local over, _, held = K.zona(id, x, y, w, h)
    if over then K._sobre_algo = true end
    local tx = x + 12 + (icono and 24 or 0)
    local disp = w - (tx - x) - 12
    local mx = K.raton_local()
    if over and E.pulso then
        K.clic_campo(est, foco == id, K.indice_en(T.normal, 14, est.texto, mx - tx + (est.desp or 0)))
        foco = id
    elseif held and foco == id then
        K.arrastre_campo(est, K.indice_en(T.normal, 14, est.texto, mx - tx + (est.desp or 0)))
    end
    local enf = foco == id
    local cambio = false
    if enf then
        local enter
        cambio, enter = K.editar(est, 120)
        for _, vk in ipairs(E.teclas) do if vk == 0x1B then enter = true end end
        if enter then foco = nil end
    end
    local fv = an:hacia(id .. ':f', enf and 1 or 0, 0.06)
    local hv = an:hacia(id .. ':h', over and 1 or 0, 0.05)
    if fv > 0.01 then L.rect(x - 3, y - 3, w + 6, h + 6, L.alfa(T.acento, 0.16 * fv), 12) end
    L.rect(x, y, w, h, T.campo, 10, 1, L.mezclar(L.mezclar(T.borde, 0x30FFFFFF, hv), L.alfa(T.acento, 0.9), fv))
    if icono then L.texto_medio(T.iconos, 13, x + 12, y + h / 2, L.mezclar(T.texto3, T.texto2, fv), icono) end
    local cx = enf and L.medir(T.normal, 14, est.texto:sub(1, est.cur or #est.texto)) or 0
    local d = enf and (est.desp or 0) or 0
    if enf then
        if cx - d > disp then d = cx - disp end
        if cx < d then d = cx end
    end
    est.desp = d
    K.recortar(tx - 1, y, disp + 4, h)
    if enf then
        local a, b2 = K.seleccion(est)
        if a then
            local xa = L.medir(T.normal, 14, est.texto:sub(1, a))
            local xb = L.medir(T.normal, 14, est.texto:sub(1, b2))
            L.rect(tx - d + xa - 1, y + h / 2 - 10, xb - xa + 2, 20, L.alfa(T.acento, 0.35), 3)
        end
    end
    if est.texto == '' then
        if placeholder then L.texto_medio(T.normal, 14, tx, y + h / 2, T.texto3, placeholder) end
    else
        L.texto_medio(T.normal, 14, tx - d, y + h / 2, T.texto, est.texto)
    end
    if enf and not est.anc and (((E.t - (est.mov_t or 0)) * 1.6) % 1) < 0.6 then
        L.rect(tx - d + cx, y + h / 2 - 9, 1.5, 18, T.acento, 0.75)
    end
    K.fin_recorte()
    return est.texto, cambio
end

function K.segmentado(id, x, y, w, h, opciones, sel)
    local n = #opciones
    local sw = w / n
    L.rect(x, y, w, h, 0x38000000, 11, 1, T.borde)
    local ix = an:rebote(id, (sel - 1) * sw, 3.2, 0.78)
    L.sombra(x + ix + 3, y + 3, sw - 6, h - 6, 8, 14, L.alfa(T.acento, 0.35), 0, 3)
    L.degradado(x + ix + 3, y + 3, sw - 6, h - 6, T.acento, T.acento2, 8, 1.3, 1, 0x30FFFFFF)
    for i = 1, n do
        local zx = x + (i - 1) * sw
        local over, click = K.zona(id .. i, zx, y, sw, h)
        if click then sel = i end
        local on = clamp(1 - abs(ix - (i - 1) * sw) / sw, 0, 1)
        local hv = an:hacia(id .. ':h' .. i, over and 1 or 0, 0.05)
        local col = L.mezclar(L.mezclar(T.texto2, T.texto, hv), 0xFFFFFFFF, on)
        K.texto_centrado(T.medio, 13.5, zx + sw / 2, y + h / 2, col, opciones[i])
    end
    return sel
end

local scrolls = {}
local p_id, p_x, p_y, p_w, p_h, p_over, np = {}, {}, {}, {}, {}, {}, 0
local BARRA = 14
local function barra_medidas(s, y, h)
    local th = max(40, h * h / max(s.alto, 1))
    return th, h - th, max(1, s.alto - h)
end
function K.desplazable(id, x, y, w, h, teclado)
    local s = scrolls[id]
    if not s then
        s = { meta = 0, alto = 0, visto = -9 }
        scrolls[id] = s
    end
    local over = dentro(x, y, w, h)
    if over and E.rueda ~= 0 then
        s.meta = s.meta - E.rueda * 110
        s.visto = E.t
        E.rueda = 0
    end
    if teclado then
        for _, vk in ipairs(E.teclas) do
            if vk == 0x22 then s.meta = s.meta + h * 0.85
            elseif vk == 0x21 then s.meta = s.meta - h * 0.85
            elseif vk == 0x24 then s.meta = 0
            elseif vk == 0x23 then s.meta = s.alto end
            if vk >= 0x21 and vk <= 0x24 then s.visto = E.t end
        end
    end
    if s.agarre and E.abajo and s.alto > h + 1 then
        local _, my = L.a_local(E.x, E.y)
        local _, libre, rango = barra_medidas(s, y, h)
        s.meta = clamp((my - s.agarre - y) / max(libre, 1), 0, 1) * rango
        s.visto = E.t
    elseif not E.abajo then
        s.agarre = nil
    end
    s.meta = clamp(s.meta, 0, max(0, s.alto - h))
    local off = s.agarre and s.meta or an:hacia(id, s.meta, 0.06)
    if s.agarre then an:fijar(id, off) end
    K.recortar(x, y, w, h)
    L.empujar(1, 0, -off)
    np = np + 1
    p_id[np], p_x[np], p_y[np], p_w[np], p_h[np], p_over[np] = id, x, y, w, h, over
    return off
end
function K.fin_desplazable(alto)
    local id, x, y, w, h, over = p_id[np], p_x[np], p_y[np], p_w[np], p_h[np], p_over[np]
    np = np - 1
    L.soltar_transformacion()
    K.fin_recorte()
    local s = scrolls[id]
    s.alto = alto
    if alto > h + 1 then
        local th, libre, rango = barra_medidas(s, y, h)
        local off = an:valor(id) or 0
        local ty = y + libre * clamp(off / rango, 0, 1)
        local zid = id .. ':barra'
        local over_b = K.zona(zid, x + w - BARRA, y, BARRA, h)
        if over_b and E.pulso then
            local _, my = L.a_local(E.x, E.y)
            s.agarre = (my >= ty and my < ty + th) and (my - ty) or th / 2
            if not (my >= ty and my < ty + th) then
                s.meta = clamp((my - th / 2 - y) / max(libre, 1), 0, 1) * rango
            end
            s.visto = E.t
        end
        if over_b then K._sobre_algo = true end
        local tomada = s.agarre ~= nil
        local hv = an:hacia(zid .. 'h', (over_b or tomada) and 1 or 0, 0.05)
        local vis = an:hacia(id .. ':sb', (over or tomada or E.t - s.visto < 0.9) and 1 or 0, 0.12)
        local bw = 4 + 4 * hv
        local bx = x + w - 4 - bw
        if hv > 0.01 then L.rect(bx, y + 2, bw, h - 4, L.alfa(0xFFFFFFFF, 0.05 * hv), bw / 2) end
        L.rect(bx, ty, bw, th, L.alfa(0xFFFFFFFF, 0.13 + 0.12 * vis + 0.2 * hv + (tomada and 0.1 or 0)), bw / 2)
    end
end
function K.ir_arriba(id) local s = scrolls[id] if s then s.meta, s.agarre = 0, nil an:fijar(id, 0) end end
function K.arrastrando_barra(id) local s = scrolls[id] return s ~= nil and s.agarre ~= nil end

return K
