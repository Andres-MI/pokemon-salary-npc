#!/usr/bin/env python3
"""Genera data/maps/{legend,casa,centro,tienda,pueblo,ruta3}.json con los graficos oficiales de Rojo Fuego.

Los mapas son datos (se pueden editar a mano), pero la leyenda y las casillas salen de aqui:
- Hojas de metatiles en assets/ripped/frlg/tilesets (tools/fetch_frlg.sh). Metatile N = (N % 16, N // 16).
- Interiores (casa, Centro, tienda): se importan los layouts de pret/pokefirered (tools/.cache, los baja
  fetch_frlg.sh) con su colision; cada pareja (metatile, solido) recibe un caracter de la leyenda.
- Exteriores: se construyen con los metatiles identificados a mano (ver EXT_* mas abajo).
Uso: bash tools/fetch_frlg.sh && python3 tools/gen_maps.py
"""
import json, random, os, struct
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'data', 'maps') + '/'
LAYOUTS = os.path.join(HERE, '.cache', 'pokefirered', 'data', 'layouts') + '/'

# ---------------------------------------------------------------- leyenda
LEGEND = {
    'root': 'res://assets/ripped/frlg/tilesets/',
    'tilesets': {  # clave -> PNG. Todas conviven en un TileSet; cada entrada elige la suya con "ts"
        'ext': 'general+pallet_town.png',       # exterior (pueblo y ruta)
        'ext2': 'general+viridian_city.png',    # exterior: tejados del Centro y la tienda
        'house': 'building+generic_building_1.png',
        'pc': 'building+pokemon_center.png',
        'mart': 'building+mart.png',
    },
    'chars': {},
}
LEG = LEGEND['chars']


def E(ch, ts, note, **kw):
    assert ch not in LEG, ch
    d = {'ts': ts}
    d.update(kw)
    d['note'] = note
    LEG[ch] = d
    return ch


_pool = iter(chr(c) for c in range(0x100, 0x2000) if chr(c).isprintable())
_raw = {}


def raw(ts, tile, solid=False):
    """Caracter (auto) para un metatile suelto de un interior."""
    k = (ts, tile, solid)
    if k not in _raw:
        e = {'ts': ts, 'tile': tile}
        if solid:
            e['solid'] = True
        e['note'] = 'interior %s #%d%s' % (ts, tile, ' (solido)' if solid else '')
        ch = next(_pool)
        LEG[ch] = e
        _raw[k] = ch
    return _raw[k]


# --- exterior: hierba, hierba alta, flores
E(',', 'ext', 'hierba', tile=8)
E(';', 'ext', 'hierba (variante)', tile=9)
E('`', 'ext', 'hierba con matas', tile=1)
E('"', 'ext', 'hierba (variante 2)', tile=16)
E(':', 'ext', 'hierba (variante 3)', tile=17)
E('#', 'ext', 'hierba alta (encuentros)', tile=13, under=',', tall_grass=True)
E('*', 'ext', 'flores rojas', tile=4, under=',')
E('b', 'ext', 'arbusto', tile=5, under=',', solid=True)
E('l', 'ext', 'suelo claro del pueblo', tile=662)
E('_', 'ext', 'pavimento gris (bajo el tejado del Centro)', tile=366)
# --- camino de arena (autotile de 3x3 + 4 esquinas concavas)
E('=', 'ext', 'arena (centro)', tile=220)
E('(', 'ext', 'arena borde arriba-izq', tile=211)
E('^', 'ext', 'arena borde arriba', tile=212)
E(')', 'ext', 'arena borde arriba-der', tile=213)
E('<', 'ext', 'arena borde izq', tile=219)
E('>', 'ext', 'arena borde der', tile=221)
E('[', 'ext', 'arena borde abajo-izq', tile=227)
E('v', 'ext', 'arena borde abajo', tile=228)
E(']', 'ext', 'arena borde abajo-der', tile=229)
E('{', 'ext', 'arena, hierba en la diagonal arriba-izq', tile=258)
E('}', 'ext', 'arena, hierba en la diagonal arriba-der', tile=259)
E('|', 'ext', 'arena, hierba en la diagonal abajo-izq', tile=260)
E('/', 'ext', 'arena, hierba en la diagonal abajo-der', tile=261)
# --- agua (estanque con orilla rocosa; abajo, la orilla inferior)
E('7', 'ext', 'estanque arriba-izq', tile=421, solid=True)
E('8', 'ext', 'estanque arriba', tile=422, solid=True)
E('9', 'ext', 'estanque arriba-der', tile=423, solid=True)
E('4', 'ext', 'estanque izq', tile=429, solid=True)
E('~', 'ext', 'agua', tile=430, solid=True)
E('6', 'ext', 'estanque der', tile=431, solid=True)
E('2', 'ext', 'estanque abajo', tile=307, solid=True)
# --- bordes del suelo claro / islas de hierba (pares claro-oscuro)
for ch, t, n in (('q', 678, 'marco arriba-izq'), ('w', 654, 'marco arriba / isla abajo'), ('e', 655, 'marco arriba-der'),
                 ('r', 686, 'marco izq'), ('y', 663, 'marco der / isla izq'), ('u', 694, 'marco abajo-izq'),
                 ('i', 670, 'marco abajo / isla arriba'), ('o', 671, 'marco abajo-der'),
                 ('Q', 711, 'isla arriba-izq'), ('R', 710, 'isla arriba-der'), ('U', 661, 'isla der'),
                 ('I', 703, 'isla abajo-izq'), ('O', 702, 'isla abajo-der')):
    E(ch, 'ext', n, tile=t)
# --- objetos (sellos)
E('T', 'ext', 'pino 2x2', tiles=[[14, 15], [38, 39]], solid=True)
E('P', 'ext', 'arbol redondo 2x2', tiles=[[28, 29], [36, 37]], solid=True)
E('H', 'ext', 'casa del pueblo con puerta (dx1,dy4)', tiles=[[641, 642, 642, 642, 643], [649, 650, 650, 650, 651],
  [657, 659, 658, 658, 660], [664, 665, 666, 667, 668], [672, 675, 674, 673, 676]], solid=True, open=[[1, 4]])
E('h', 'ext', 'casa del pueblo sin puerta', tiles=[[641, 642, 642, 642, 643], [649, 650, 650, 650, 651],
  [657, 659, 658, 658, 660], [664, 665, 666, 667, 668], [672, 675, 674, 673, 676]], solid=True)
E('C', 'ext2', 'Centro Pokemon exterior con puerta (dx2,dy4)', tiles=[[688, 689, 690, 691, 692], [72, 73, 74, 75, 391],
  [80, 81, 82, 83, 399], [88, 89, 90, 91, 407], [96, 97, 98, 390, 415]], solid=True, open=[[2, 4]])
E('K', 'ext2', 'Tienda exterior con puerta (dx2,dy3)', tiles=[[40, 41, 42, 43], [48, 49, 50, 51], [56, 57, 58, 59],
  [64, 65, 98, 99]], solid=True, open=[[2, 3]])
E('m', 'ext', 'buzon 1x2', tiles=[[677], [685]], solid=True)
E('S', 'ext', 'cartel de madera', tile=3, under=',', solid=True)
E('F', 'ext', 'valla', tile=231, solid=True)


# ---------------------------------------------------------------- utilidades
def size_of(e):
    if 'tiles' in e:
        return (len(e['tiles'][0]), len(e['tiles']))
    sz = e.get('size', [1, 1])
    return (sz[0], sz[1])


class M:
    def __init__(s, w, h, fill):
        s.w, s.h, s.fill = w, h, fill
        s.g = [[fill] * w for _ in range(h)]
        s.o = [['.'] * w for _ in range(h)]

    def gset(s, x, y, c):
        if 0 <= x < s.w and 0 <= y < s.h:
            s.g[y][x] = c

    def rect(s, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                s.gset(xx, yy, c)

    def oset(s, x, y, c):
        s.o[y][x] = c

    def stamp(s, x, y, c):
        sw, sh = size_of(LEG[c])
        for dy in range(sh):
            for dx in range(sw):
                assert s.o[y + dy][x + dx] == '.', (c, x, y)
        s.o[y][x] = c

    def solid_cells(s):
        out = set()
        for y in range(s.h):
            for x in range(s.w):
                for layer in (s.g[y][x], s.o[y][x]):
                    if layer in LEG and LEG[layer].get('solid'):
                        e = LEG[layer]
                        sw, sh = size_of(e)
                        op = [tuple(o) for o in e.get('open', [])]
                        for dy in range(sh):
                            for dx in range(sw):
                                if (dx, dy) not in op:
                                    out.add((x + dx, y + dy))
        return out

    def rows(s, which):
        g = s.g if which == 'g' else s.o
        return [''.join(r) for r in g]


def bfs(m, start):
    solid = m.solid_cells()
    seen = {start}
    q = deque([start])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < m.w and 0 <= n[1] < m.h and n not in solid and n not in seen:
                seen.add(n)
                q.append(n)
    return seen


def save(name, m, d):
    d = dict(d)
    d['id'] = name
    d['layers'] = {'ground': m.rows('g'), 'over': m.rows('o')}
    order = ['id', 'name_es', 'encounter_zone', 'outdoor', 'fill', 'respawn_at', 'layers', 'warps', 'npcs', 'trainers',
             'signs', 'items', 'triggers', 'scripts']
    d.setdefault('encounter_zone', '')
    d.setdefault('fill', m.fill)
    for k in ('warps', 'npcs', 'trainers', 'signs', 'items', 'triggers'):
        d.setdefault(k, [])
    d.setdefault('scripts', {})
    out = {k: d[k] for k in order if k in d}
    open(OUT + name + '.json', 'w').write(json.dumps(out, ensure_ascii=False, indent=1) + '\n')


def npc(id, sprite, at, facing, **kw):
    d = {'id': id, 'sprite': sprite, 'at': list(at), 'facing': facing, 'behavior': kw.pop('behavior', 'still')}
    d.update(kw)
    return d


def say(t, who=None):
    c = {'cmd': 'say', 'text': t}
    if who:
        c['who'] = who
    return c


GRASS = ',;,;,;`":'


def grass_noise(m, rnd, x0, y0, x1, y1):
    """Variantes de hierba al azar sobre las casillas de hierba lisa."""
    for y in range(y0, y1):
        for x in range(x0, x1):
            if m.g[y][x] == ',':
                m.g[y][x] = rnd.choice(GRASS)


def autotile_sand(m, cells, virtual=()):
    """Pinta el camino de arena: borde segun los vecinos (caminos de al menos 2 casillas de ancho).
    `virtual` = casillas que cuentan como camino pero no se pintan (la salida del mapa)."""
    def has(x, y):
        return (x, y) in cells or (x, y) in virtual
    for (x, y) in cells:
        u, d, l, r = has(x, y - 1), has(x, y + 1), has(x - 1, y), has(x + 1, y)
        if u and d and l and r:
            ch = '='
            for ch2, (dx, dy) in (('{', (-1, -1)), ('}', (1, -1)), ('|', (-1, 1)), ('/', (1, 1))):
                if not has(x + dx, y + dy):
                    ch = ch2
                    break
        else:
            ch = {(0, 0): '(', (1, 0): '^', (2, 0): ')'}.get(None, None)
            col = 0 if not l else (2 if not r else 1)
            row = 0 if not u else (2 if not d else 1)
            if not l and not r:
                col = 1
            if not u and not d:
                row = 1
            ch = [['(', '^', ')'], ['<', '=', '>'], ['[', 'v', ']']][row][col]
        m.gset(x, y, ch)


def island(m, rnd, x0, y0, x1, y1):
    """Isla de hierba oscura con orilla sobre el suelo claro (rect inclusivo)."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            top, bot, lef, rig = y == y0, y == y1, x == x0, x == x1
            if top and lef: c = 'Q'
            elif top and rig: c = 'R'
            elif bot and lef: c = 'I'
            elif bot and rig: c = 'O'
            elif top: c = 'i'
            elif bot: c = 'w'
            elif lef: c = 'y'
            elif rig: c = 'U'
            else: c = rnd.choice(',;:"')
            m.gset(x, y, c)


def pond(m, x0, y0, w, h):
    """Estanque w x h casillas (h >= 3): orilla arriba, laterales, centro y orilla inferior."""
    for dy in range(h):
        for dx in range(w):
            lef, rig = dx == 0, dx == w - 1
            if dy == 0: c = '7' if lef else '9' if rig else '8'
            elif dy == h - 1: c = '2'
            else: c = '4' if lef else '6' if rig else '~'
            m.gset(x0 + dx, y0 + dy, c)


def trees(m, x0, y0, x1, y1, skip=()):
    pass


# ---------------------------------------------------------------- interiores importados de pret/pokefirered
def load_layout(folder, w, h):
    b = open(LAYOUTS + folder + '/map.bin', 'rb').read()
    v = struct.unpack('<%dH' % (len(b) // 2), b)
    return [[(v[y * w + x] & 0x3ff, bool((v[y * w + x] >> 10) & 3)) for x in range(w)] for y in range(h)]


def interior(folder, w, h, ts, extra_solid=()):
    g = load_layout(folder, w, h)
    m = M(w, h, raw(ts, 8, True))
    for y in range(h):
        for x in range(w):
            t, s = g[y][x]
            m.g[y][x] = raw(ts, t, s or (x, y) in extra_solid)
    return m


# ---------------------------------------------------------------- casa (FRLG: planta baja de la casa del jugador, 13x10)
def casa():
    m = interior('PalletTown_PlayersHouse_1F', 13, 10, 'house',
                 extra_solid=[(1, 2), (2, 2), (3, 2), (4, 2), (6, 2), (11, 2), (12, 2)])
    save('casa', m, {
        'name_es': 'Casa', 'outdoor': False,
        'warps': [{'at': [x, 8], 'to': 'pueblo', 'to_at': [6, 9], 'facing': 'down'} for x in (3, 4, 5)],
        'npcs': [npc('madre', 'mom', (4, 4), 'down', talk='', script='madre')],
        'signs': [{'at': [6, 2], 'text': 'dlg_cartel_casa'}, {'at': [1, 2], 'text': 'dlg_cartel_casa'}, {'at': [3, 2], 'text': 'dlg_cartel_casa'}],
        'triggers': [{'rect': [3, 7, 3, 1], 'script': 'madre', 'if_not_flag': 'got_start_kit'}],
        'scripts': {'madre': [
            {'cmd': 'if_flag', 'flag': 'got_start_kit', 'goto': 'vuelta'},
            say('dlg_madre_inicio', 'madre'), {'cmd': 'start_kit'}, {'cmd': 'set_flag', 'flag': 'got_start_kit'},
            {'cmd': 'goto', 'goto': 'fin'},
            {'cmd': 'label', 'name': 'vuelta'}, say('dlg_madre_vuelta', 'madre'),
            {'cmd': 'label', 'name': 'fin'}]}})


# ---------------------------------------------------------------- centro (FRLG: Centro Pokemon 1F, 15x10)
def centro():
    m = interior('PokemonCenter_1F', 15, 10, 'pc', extra_solid=[(11, 2)])
    save('centro', m, {
        'name_es': 'Centro Pokémon', 'outdoor': False, 'respawn_at': [7, 7],
        'warps': [{'at': [x, 8], 'to': 'pueblo', 'to_at': [7, 17], 'facing': 'down'} for x in (6, 7, 8)],
        'npcs': [npc('enfermera', 'nurse', (7, 2), 'down', script='enfermera'),
                 npc('espera', 'old_man_1', (10, 6), 'left', talk='dlg_centro_espera', behavior='look_around')],
        'signs': [{'at': [11, 2], 'script': 'pc'}],
        'scripts': {
            'pc': [{'cmd': 'pc'}],
            'enfermera': [
                say('dlg_enfermera_saludo', 'enfermera'),
                {'cmd': 'ask', 'text': 'dlg_enfermera_cobro', 'yes': 'curar', 'no': 'adios'},
                {'cmd': 'label', 'name': 'curar'}, {'cmd': 'heal'},
                {'cmd': 'label', 'name': 'adios'}, say('dlg_enfermera_adios', 'enfermera')]}})


# ---------------------------------------------------------------- tienda (FRLG: Tienda Pokemon, 11x9)
def tienda():
    m = interior('Mart', 11, 9, 'mart')
    save('tienda', m, {
        'name_es': 'Tienda', 'outdoor': False,
        'warps': [{'at': [x, 7], 'to': 'pueblo', 'to_at': [20, 16], 'facing': 'down'} for x in (3, 4, 5)],
        'npcs': [npc('dependiente', 'clerk', (1, 3), 'down', script='tienda')],
        'scripts': {'tienda': [
            say('dlg_dependiente_bienvenida', 'dependiente'), {'cmd': 'shop', 'shop': 'tienda_pueblo'},
            say('dlg_dependiente_adios', 'dependiente')]}})


# ---------------------------------------------------------------- pueblo (estilo Pueblo Paleta / Ciudad Verde)
def pueblo():
    W, H = 30, 24
    m = M(W, H, 'l')
    rnd = random.Random(3)
    # suelo claro con marco de hierba oscura (como Pueblo Paleta); fuera del marco, hierba bajo los arboles
    for y in range(H):
        for x in range(W):
            if x < 2 or y < 2 or x > W - 3 or y > H - 3:
                m.gset(x, y, ',')
    for x in range(2, W - 2):
        m.gset(x, 2, 'w'); m.gset(x, H - 3, 'i')
    for y in range(2, H - 2):
        m.gset(2, y, 'r'); m.gset(W - 3, y, 'y')
    m.gset(2, 2, 'q'); m.gset(W - 3, 2, 'e'); m.gset(2, H - 3, 'u'); m.gset(W - 3, H - 3, 'o')
    m.gset(14, 2, 'l'); m.gset(14, 0, 'l'); m.gset(14, 1, 'l')  # paso norte (1 casilla)
    # arboles del borde, con el paso norte en x=14
    for x in range(0, 14, 2): m.stamp(x, 0, 'T' if (x // 2) % 3 else 'P')
    for x in range(15, 27, 2): m.stamp(x, 0, 'T' if (x // 2) % 3 else 'P')
    m.oset(27, 0, 'b'); m.oset(27, 1, 'b')
    m.stamp(28, 0, 'P')
    for y in range(2, H - 2, 2):
        m.stamp(0, y, 'T' if (y // 2) % 3 else 'P'); m.stamp(28, y, 'P' if (y // 2) % 3 else 'T')
    for x in range(0, W, 2): m.stamp(x, H - 2, 'T' if (x // 2) % 3 else 'P')
    # casas con isla de hierba y buzon
    island(m, rnd, 3, 5, 10, 9); m.stamp(5, 4, 'H'); m.stamp(4, 7, 'm')
    island(m, rnd, 17, 5, 24, 9); m.stamp(19, 4, 'h'); m.stamp(18, 7, 'm')
    # Centro Pokemon y tienda
    m.rect(4, 11, 7, 2, '_')  # el borde superior del tejado trae fondo de pavimento
    island(m, rnd, 4, 13, 10, 17); m.stamp(5, 12, 'C')
    island(m, rnd, 17, 13, 22, 16); m.stamp(18, 12, 'K')
    # jardin de flores
    island(m, rnd, 12, 17, 18, 20)
    for y in (18, 19):
        for x in range(13, 18): m.gset(x, y, '*')
    # estanque
    pond(m, 22, 18, 5, 3)
    # cartel del pueblo, junto al jardin (se lee desde la casilla de arriba)
    m.oset(13, 18, 'S')
    save('pueblo', m, {
        'name_es': 'Villanueva del Cupo', 'outdoor': True,
        'warps': [{'at': [6, 8], 'to': 'casa', 'to_at': [4, 7], 'facing': 'up'},
                  {'at': [7, 16], 'to': 'centro', 'to_at': [7, 7], 'facing': 'up'},
                  {'at': [20, 15], 'to': 'tienda', 'to_at': [4, 6], 'facing': 'up'},
                  {'at': [14, 0], 'to': 'ruta3', 'to_at': [10, 38], 'facing': 'up'}],
        'npcs': [npc('sindicalista', 'gym_guy', (13, 13), 'up', script='sindicalista', behavior='look_around'),
                 npc('agente', 'policeman', (14, 1), 'down', script='agente', hide_if_flag='free_movement'),
                 npc('anciano', 'old_man_2', (21, 20), 'down', talk='dlg_anciano', behavior='look_around'),
                 npc('nino', 'little_boy', (20, 18), 'up', talk='dlg_nino')],
        'signs': [{'at': [13, 18], 'text': 'dlg_cartel_pueblo'}],
        'items': [{'id': 'pocion', 'at': [4, 10], 'item': 'potion', 'qty': 1}],
        'triggers': [{'rect': [14, 2, 1, 1], 'script': 'agente', 'if_not_flag': 'free_movement'}],
        'scripts': {
            'sindicalista': [
                {'cmd': 'if_flag', 'flag': 'met_union', 'goto': 'despues'},
                say('dlg_sindicalista', 'sindicalista'), {'cmd': 'set_flag', 'flag': 'met_union'},
                {'cmd': 'goto', 'goto': 'fin'},
                {'cmd': 'label', 'name': 'despues'}, say('dlg_sindicalista_despues', 'sindicalista'),
                {'cmd': 'label', 'name': 'fin'}],
            'agente': [
                {'cmd': 'if_flag', 'flag': 'free_movement', 'goto': 'fin'},
                {'cmd': 'if_flag', 'flag': 'met_union', 'goto': 'licencia'},
                say('dlg_agente_sin_licencia', 'agente'), {'cmd': 'move', 'who': 'player', 'path': 'D'},
                {'cmd': 'goto', 'goto': 'fin'},
                {'cmd': 'label', 'name': 'licencia'}, say('dlg_agente_licencia', 'agente'),
                {'cmd': 'set_flag', 'flag': 'free_movement'},
                {'cmd': 'label', 'name': 'fin'}]}})
    return m




# ---------------------------------------------------------------- ruta 3 (estilo Ruta 1)
def ruta3():
    W, H = 22, 40
    m = M(W, H, ',')
    path = set()

    def seg(x0, y0, x1, y1):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                path.add((x, y))
    seg(10, 28, 11, 39); seg(6, 28, 11, 29); seg(6, 18, 7, 29); seg(6, 18, 15, 19); seg(14, 10, 15, 19)
    seg(10, 10, 15, 11); seg(10, 3, 11, 11)
    autotile_sand(m, path, virtual={(x, y) for x in (10, 11) for y in (40, 41)})
    # hierba alta: 3 tramos
    grass = set()
    for (x0, y0, x1, y1) in ((12, 30, 18, 36), (8, 20, 14, 27), (3, 9, 8, 14)):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if (x, y) not in path:
                    grass.add((x, y))
    for x, y in grass:
        m.gset(x, y, '#')
    # dos estanques con un paso de 2 casillas en x=10..11
    pond(m, 2, 3, 8, 3)
    pond(m, 12, 3, 8, 3)
    # marco: arboles arriba, abajo con paso x=10..11, lados
    for x in range(0, 22, 2): m.stamp(x, 0, 'T' if (x // 2) % 3 else 'P')
    for x in list(range(0, 10, 2)) + list(range(12, 22, 2)): m.stamp(x, 38, 'T' if (x // 2) % 3 else 'P')
    for y in range(2, 38, 2):
        m.stamp(0, y, 'T' if (y // 2) % 3 else 'P'); m.stamp(20, y, 'P' if (y // 2) % 3 else 'T')
    trainers = [('t_ruta3_1', 'hiker', (14, 33), 'left', 4), ('t_ruta3_2', 'little_boy', (3, 24), 'right', 3),
                ('t_ruta3_3', 'channeler', (13, 15), 'down', 5), ('t_ruta3_4', 'camper', (5, 9), 'right', 5)]
    items = [('r3_pocion', (4, 31), 'potion'), ('r3_ball', (18, 14), 'poke_ball')]
    signs = [(12, 37)]
    keep = set(path) | grass | {(12, 6), (11, 6), (10, 6), (9, 6)}
    vec = {'left': (-1, 0), 'right': (1, 0), 'down': (0, 1), 'up': (0, -1)}
    for tid, sp, at, f, s in trainers:
        for i in range(0, s + 1): keep.add((at[0] + vec[f][0] * i, at[1] + vec[f][1] * i))
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1): keep.add((at[0] + dx, at[1] + dy))
    for _, at, _ in items: keep |= {(at[0] + dx, at[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    for at in signs: keep |= {(at[0] + dx, at[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    for x in range(2, 20):
        for y in range(6, 11): keep.add((x, y))   # zona del Elegido despejada
    rnd = random.Random(11)
    placed = 0
    for _ in range(600):
        if placed >= 16: break
        x, y = rnd.randrange(2, 19), rnd.randrange(6, 37)
        cells = {(x + dx, y + dy) for dx in (0, 1) for dy in (0, 1)}
        ring = {(x + dx, y + dy) for dx in range(-1, 3) for dy in range(-1, 3)}
        if cells & keep or any(m.o[cy][cx] != '.' for cx, cy in ring if 0 <= cx < W and 0 <= cy < H): continue
        m.stamp(x, y, 'T' if placed % 3 else 'P'); placed += 1
    # arbustos y flores
    n = 0
    for _ in range(2000):
        if n >= 70: break
        x, y = rnd.randrange(2, 20), rnd.randrange(6, 37)
        if (x, y) in keep or m.g[y][x] != ',' or m.o[y][x] != '.': continue
        if (x, y) in m.solid_cells(): continue
        m.gset(x, y, 'b' if n % 9 == 0 else '*'); n += 1
    grass_noise(m, rnd, 2, 2, 20, 38)
    # cartel de la ruta (sobre la casilla; el texto sale de signs)
    m.stamp(12, 37, 'S')
    reach = bfs(m, (10, 38))
    for tid, sp, at, f, s in trainers: assert any((at[0] + dx, at[1] + dy) in reach for dx, dy in vec.values()), tid
    for _, at, _ in items: assert at in reach or any((at[0] + dx, at[1] + dy) in reach for dx, dy in vec.values()), at
    assert (10, 2) in reach or (10, 3) in reach
    elegido = [
        say('dlg_elegido_pre', 'elegido'),
        {'cmd': 'battle', 'trainer': 'elegido_prueba', 'id': 'elegido', 'kind': 'elegido'},
        {'cmd': 'if_lost', 'goto': 'perdio'},
        say('dlg_elegido_derrota', 'elegido'), {'cmd': 'goto', 'goto': 'fin'},
        {'cmd': 'label', 'name': 'perdio'}, say('dlg_elegido_victoria', 'elegido'),
        {'cmd': 'label', 'name': 'fin'},
        {'cmd': 'set_flag', 'flag': 'elegido_met'}, {'cmd': 'move', 'who': 'elegido', 'path': 'RR'}]
    save('ruta3', m, {
        'name_es': 'Ruta 3', 'encounter_zone': 'ruta3_prueba', 'outdoor': True,
        'warps': [{'at': [10, 39], 'to': 'pueblo', 'to_at': [14, 1], 'facing': 'down'},
                  {'at': [11, 39], 'to': 'pueblo', 'to_at': [14, 1], 'facing': 'down'}],
        'npcs': [npc('elegido', 'red_normal', (10, 6), 'down', talk='dlg_elegido_post', hide_if_flag='elegido_met'),
                 npc('elegido_post', 'red_normal', (12, 6), 'down', talk='dlg_elegido_post', show_if_flag='elegido_met')],
        'trainers': [{'id': tid, 'trainer': tid, 'sprite': sp, 'at': list(at), 'facing': f, 'sight': s,
                      'before': 'dlg_%s_pre' % tid, 'defeat': 'dlg_%s_derrota' % tid,
                      'after': 'dlg_%s_post' % tid} for tid, sp, at, f, s in trainers],
        'signs': [{'at': [12, 37], 'text': 'dlg_cartel_ruta3'}] + [{'at': [x, 2], 'text': 'dlg_fin_prototipo'} for x in (9, 10, 11)],
        'items': [{'id': i, 'at': list(at), 'item': it, 'qty': 1} for i, at, it in items],
        'triggers': [{'rect': [2, 9, 18, 1], 'script': 'elegido_intro', 'if_not_flag': 'elegido_met'}],
        'scripts': {'elegido_intro': elegido}})


casa(); centro(); tienda(); pueblo(); ruta3()
# la leyenda al final: incluye los caracteres automaticos de los interiores
open(OUT + 'legend.json', 'w').write(json.dumps(LEGEND, ensure_ascii=False, indent=1) + '\n')
print('ok: %d entradas de leyenda' % len(LEG))
