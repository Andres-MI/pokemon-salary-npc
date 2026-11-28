#!/usr/bin/env python3
"""Genera data/maps/{legend,casa,centro,tienda,pueblo,ruta3}.json con los graficos oficiales de Rojo Fuego.

Los mapas son datos (se pueden editar a mano), pero la leyenda y las casillas salen de aqui:
- Hojas de metatiles en assets/ripped/frlg/tilesets (tools/fetch_frlg.sh). Metatile N = (N % 16, N // 16).
- Interiores (casa, Centro, tienda): se importan los layouts de pret/pokefirered (tools/.cache, los baja
  fetch_frlg.sh) con su colision; cada pareja (metatile, solido) recibe un caracter de la leyenda.
- Exteriores: se construyen con los metatiles identificados a mano (ver EXT_* mas abajo).
Uso: bash tools/fetch_frlg.sh && python3 tools/gen_maps.py
"""
import json, random, os, struct, sys
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_gym_tiles
OUT = os.path.join(HERE, '..', 'data', 'maps') + '/'
LAYOUTS = os.path.join(HERE, '.cache', 'pokefirered', 'data', 'layouts') + '/'

# ---------------------------------------------------------------- datos de los que dependen los mapas (se leen, no se copian)
_data = os.path.join(HERE, '..', 'data')
_b = json.load(open(os.path.join(_data, 'buildings.json')))
RENT_ID = next(iter(_b))
RENT_COST = _b[RENT_ID]['deposit'] + _b[RENT_ID]['weekly_rent']  # fianza + 1a semana
EXAM_SHIFT = json.load(open(os.path.join(_data, 'exam', 'exam.json')))['shift_id']

# ---------------------------------------------------------------- leyenda
LEGEND = {
    'root': 'res://assets/ripped/frlg/tilesets/',
    'tilesets': {  # clave -> PNG. Todas conviven en un TileSet; cada entrada elige la suya con "ts"
        'ext': 'general+pallet_town.png',       # exterior (pueblo y ruta)
        'ext2': 'general+viridian_city.png',    # exterior: tejados del Centro y la tienda
        'house': 'building+generic_building_1.png',
        'pc': 'building+pokemon_center.png',
        'mart': 'building+mart.png',
        'lab': 'building+lab.png',              # ayuntamiento (laboratorio de Pueblo Paleta)
        'school': 'building+school.png',        # sala de examen (escuela de Ciudad Verde)
        'gym': 'building+pewter_gym.png',       # gimnasio (Ciudad Plateada): baldosa lisa, arena
        'gymx': 'gym_extras.png',               # baldosas derivadas del gimnasio (tools/gen_gym_tiles.py)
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
E('L', 'ext', 'Ayuntamiento exterior con puerta (dx2,dy4)', tiles=[[680, 681, 681, 681, 681, 701, 693], [688, 689, 689, 689, 689, 691, 692],
  [696, 697, 697, 697, 697, 699, 700], [704, 705, 720, 706, 707, 708, 709], [712, 713, 728, 684, 715, 716, 717]], solid=True, open=[[2, 4]])
E('Z', 'ext2', 'Almazara exterior (casa verde) con puerta (dx1,dy3)', tiles=[[680, 681, 682, 683, 684], [648, 649, 650, 651, 652],
  [656, 657, 658, 659, 660], [669, 665, 677, 678, 679]], solid=True, open=[[1, 3]])
E('B', 'house', 'cama 3x3', tiles=[[643, 644, 645], [651, 652, 653], [659, 660, 661]])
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
        s.dd = [['.'] * w for _ in range(h)]  # capa opcional "deco" (sobre el suelo)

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
                for layer in (s.g[y][x], s.o[y][x], s.dd[y][x]):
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
        g = {'g': s.g, 'o': s.o, 'd': s.dd}[which]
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
    if any(c != '.' for r in m.dd for c in r):
        d['layers']['deco'] = m.rows('d')
    order = ['id', 'name_es', 'encounter_zone', 'outdoor', 'battle_bg', 'fill', 'respawn_at', 'gym_spots', 'layers', 'warps', 'npcs', 'trainers',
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
                 extra_solid=[(1, 2), (2, 2), (3, 2), (4, 2), (6, 2), (11, 2), (12, 2), (1, 4), (2, 4), (1, 5), (2, 5)])
    m.stamp(1, 3, 'B')  # cama contra la pared norte; se duerme desde las casillas de delante y de la derecha
    save('casa', m, {
        'name_es': 'Casa', 'outdoor': False,
        'warps': [{'at': [x, 8], 'to': 'pueblo', 'to_at': [6, 9], 'facing': 'down'} for x in (3, 4, 5)],
        'npcs': [npc('madre', 'mom', (4, 4), 'down', talk='', script='madre')],
        'signs': [{'at': [6, 2], 'script': 'tv'}] + [{'at': [x, y], 'script': 'cama'} for x in (1, 2) for y in (4, 5)],
        'triggers': [{'rect': [3, 7, 3, 1], 'script': 'madre', 'if_not_flag': 'got_start_kit'}],
        'scripts': {'madre': [
            {'cmd': 'if_flag', 'flag': 'got_start_kit', 'goto': 'vuelta'},
            say('dlg_madre_inicio', 'madre'), {'cmd': 'start_kit'}, {'cmd': 'set_flag', 'flag': 'got_start_kit'},
            {'cmd': 'goto', 'goto': 'fin'},
            {'cmd': 'label', 'name': 'vuelta'}, say('dlg_madre_vuelta', 'madre'), {'cmd': 'mc_say', 'kind': 'mother'},
            {'cmd': 'if_flag', 'flag': 'gym_open', 'goto': 'gimnasio'}, {'cmd': 'goto', 'goto': 'fin'},
            {'cmd': 'label', 'name': 'gimnasio'}, say('dlg_madre_gimnasio', 'madre'),
            {'cmd': 'label', 'name': 'fin'}],
            'tv': [{'cmd': 'mc_say', 'kind': 'news'}],
            'cama': [{'cmd': 'ask', 'text': 'dlg_cama_confirmar', 'yes': 'dormir', 'no': 'fin'},
                     {'cmd': 'label', 'name': 'dormir'}, {'cmd': 'sleep'}, {'cmd': 'label', 'name': 'fin'}]}})


# ---------------------------------------------------------------- centro (FRLG: Centro Pokemon 1F, 15x10)
def centro():
    m = interior('PokemonCenter_1F', 15, 10, 'pc', extra_solid=[(11, 2)])
    save('centro', m, {
        'name_es': 'Centro Pokémon', 'outdoor': False, 'respawn_at': [7, 7],
        'warps': [{'at': [x, 8], 'to': 'pueblo', 'to_at': [7, 17], 'facing': 'down'} for x in (6, 7, 8)],
        'npcs': [npc('enfermera', 'nurse', (7, 2), 'down', script='enfermera'),
                 npc('espera', 'old_man_1', (10, 6), 'left', talk='dlg_centro_espera', behavior='look_around')],
        'signs': [{'at': [11, 2], 'script': 'pc'}, {'at': [12, 1], 'script': 'pokenews_board'}, {'at': [13, 1], 'script': 'pokenews_board'}],
        'scripts': {
            'pc': [{'cmd': 'pc'}],
            'pokenews_board': [{'cmd': 'mc_board'}],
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


# ---------------------------------------------------------------- ayuntamiento (FRLG: laboratorio de Oak, 13x14)
def ayuntamiento():
    m = interior('PalletTown_ProfessorOaksLab', 13, 14, 'lab',
                 extra_solid=[(x, 2) for x in range(2, 6)] + [(1, 3), (2, 3)] + [(x, 5) for x in (8, 9, 10)] + [(x, 2) for x in range(9, 13)])
    # puerta a la sala de examen: hueco oscuro en la pared norte con alfombrilla (bloqueada fuera de turno)
    for x in (6, 7):
        m.g[1][x] = raw('lab', 665, True)
        m.g[2][x] = raw('lab', 657)
    save('ayuntamiento', m, {
        'name_es': 'Ayuntamiento', 'outdoor': False,
        'warps': [{'at': [x, 12], 'to': 'pueblo', 'to_at': [20, 9], 'facing': 'down'} for x in (5, 6, 7)] +
                 [{'at': [x, 2], 'to': 'ayuntamiento_sala', 'to_at': [4, 5], 'facing': 'up', 'if_flag': 'exam_room_open',
                   'locked_text': 'dlg_sala_ocupada'} for x in (6, 7)],
        'npcs': [npc('jefe', 'balding_man', (4, 3), 'down', script='exam:' + EXAM_SHIFT),
                 npc('ventanilla', 'woman_2', (9, 3), 'down', talk='dlg_ventanilla'),
                 npc('ciudadano_1', 'fat_man', (9, 6), 'up', talk='dlg_ciudadano_1'),
                 npc('ciudadano_2', 'old_woman', (10, 6), 'left', talk='dlg_ciudadano_2', behavior='look_around')],
        'scripts': {}})


# ---------------------------------------------------------------- sala de examen (FRLG: escuela de Ciudad Verde, 10x9)
def sala():
    m = interior('ViridianCity_School', 10, 9, 'school', extra_solid=[(4, 3), (5, 3)])
    save('ayuntamiento_sala', m, {
        'name_es': 'Sala de exámenes', 'outdoor': False,
        'warps': [{'at': [x, 7], 'to': 'ayuntamiento', 'to_at': [6, 3], 'facing': 'down'} for x in (3, 4, 5)],
        'scripts': {'orphan': [{'cmd': 'say', 'text': 'dlg_sala_ocupada'},
                               {'cmd': 'warp', 'to': 'ayuntamiento', 'to_at': [4, 4], 'facing': 'up'}]}})


# ---------------------------------------------------------------- almazara / gimnasio (14x10, ruinosa; casa vacia con ventanas)
# Mapa base = el local en ruinas (charcos, palomas, tierra). Cada mejora de data/gym/upgrades.json es un parche
# (data/gym/map_patches.json, generado aqui) que MapPatch aplica sobre este mapa al cargarlo.
GX, GXN = gen_gym_tiles.build()
GYM_FAMILIES = gen_gym_tiles.FAMILIES


def gx(name, solid=False):
    return raw('gymx', GXN[name], solid)


_ent_cache = {}


def ent(ts, tiles, solid, note):
    """Sello de metatiles (ancho x alto) con caracter automatico de la leyenda."""
    k = (ts, str(tiles), solid, note)
    if k not in _ent_cache:
        ch = next(_pool)
        e = {'ts': ts, 'tiles': tiles}
        if solid:
            e['solid'] = True
        e['note'] = note
        LEG[ch] = e
        _ent_cache[k] = ch
    return _ent_cache[k]


# posiciones (x, y) de la almazara; las leen tambien los parches y los scripts (gym_spots)
GW, GH = 14, 10
G_DESK, G_LEADER, G_CHALLENGER = (2, 3), (6, 3), (6, 6)
G_HELPERS = [(4, 5), (9, 5), (8, 3)]
G_WAIT = [(10, 7), (11, 7), (12, 7), (10, 6), (11, 6), (12, 6)]
G_DOOR = (7, 8)
G_ARENA = (5, 4, 4, 3)  # x, y, ancho, alto
G_LEAKS = [(3, 6), (8, 2), (12, 4)]
G_BUCKETS = [(4, 6), (9, 2), (12, 5)]
G_PIGEONS = [(4, 2), (10, 3), (1, 7), (5, 8)]
G_FEATHERS = [(4, 3), (10, 4), (2, 7), (5, 7)]
G_STAINS = [(6, 1), (11, 1)]
G_CRACKS = [(2, 0), (8, 0)]
G_DOORMATS = [(6, 8), (7, 8), (8, 8)]


def g_floor_cells():
    """Casillas de suelo interior (x1..12, y2..8) sin la arena ni las alfombrillas de la puerta."""
    ax, ay, aw, ah = G_ARENA
    return [(x, y) for y in range(2, 9) for x in range(1, 13)
            if not (ax <= x < ax + aw and ay <= y < ay + ah) and (x, y) not in G_DOORMATS]


def almazara():
    W, H = GW, GH
    rnd = random.Random(5)
    m = M(W, H, raw('house', 8, True))
    wall_top, wall_low = raw('house', 32, True), raw('house', 40, True)
    for x in range(1, W - 1):
        m.g[0][x] = wall_top
        m.g[1][x] = wall_low
    for x0 in (3, 9):  # dos ventanas
        for dx, (t0, t1) in enumerate(((33, 41), (34, 42))):
            m.g[0][x0 + dx] = raw('house', t0, True)
            m.g[1][x0 + dx] = raw('house', t1, True)
    ruin = [gx('floor_ruin_0')] * 6 + [gx('floor_ruin_1')] * 2 + [gx('floor_ruin_2')] * 2 + [gx('floor_dirt'), gx('floor_dirt2')]
    for (x, y) in g_floor_cells():
        m.g[y][x] = rnd.choice(ruin)
    ax, ay, aw, ah = G_ARENA
    for ry in range(ah):
        for rx in range(aw):
            m.g[ay + ry][ax + rx] = gx('arena_dirty_%d%d' % (rx, ry))
    for dx, (t0, t1) in enumerate(((18, 26), (19, 27), (20, 28))):
        m.g[8][6 + dx] = raw('house', t0)
        m.g[9][6 + dx] = raw('house', t1, True)
    # mostrador y banco viejo (sellos solidos)
    counter = ent('house', [[56, 57, 58]], True, 'mostrador del despacho (3x1)')
    bench = ent('house', [[88, 89, 90]], True, 'banco largo (3x1)')
    m.stamp(1, 4, counter)
    m.stamp(10, 8, bench)
    # ruinas en la capa deco: charcos, cubos, manchas, grietas, palomas y plumas
    for (x, y) in G_LEAKS:
        m.dd[y][x] = gx('puddle')
    for (x, y) in G_BUCKETS:
        m.dd[y][x] = gx('bucket')
    for (x, y) in G_STAINS:
        m.dd[y][x] = gx('stain_wall', True)
    for (x, y) in G_CRACKS:
        m.dd[y][x] = gx('crack_wall', True)
    for i, (x, y) in enumerate(G_PIGEONS):
        m.dd[y][x] = gx('pigeon_%d' % (i % 2))
    for (x, y) in G_FEATHERS:
        m.dd[y][x] = gx('feathers')
    spots = {'desk': list(G_DESK), 'leader': list(G_LEADER), 'challenger': list(G_CHALLENGER), 'door': list(G_DOOR),
             'helpers': [list(c) for c in G_HELPERS], 'wait': [list(c) for c in G_WAIT]}
    # todo punto de interes debe ser transitable y alcanzable desde la puerta (con el mapa base)
    solid = m.solid_cells()
    reach = bfs(m, G_DOOR)
    for c in [G_LEADER, G_CHALLENGER, G_DOOR] + G_HELPERS + G_WAIT:
        assert c not in solid and c in reach, c
    assert (G_DESK[0], G_DESK[1] + 2) in reach  # delante del mostrador (mostrador solido entre medias)
    gag = lambda x, y, t: {'at': [x, y], 'text': t}
    save('almazara', m, {
        'name_es': 'Almazara en ruinas', 'outdoor': False, 'battle_bg': 'cave', 'gym_spots': spots,
        'warps': [{'at': [x, 8], 'to': 'pueblo', 'to_at': [PUEBLO_ALMAZARA_EXIT[0], PUEBLO_ALMAZARA_EXIT[1]], 'facing': 'down'} for x in (6, 7, 8)],
        'npcs': [npc('mostrador', 'clerk', G_DESK, 'down', script='gym:desk')],
        # sin sprites de pajaro en FRLG: las palomas y las goteras son baldosas con punto de interaccion
        'signs': [gag(x, y, 'dlg_almazara_palomas') for (x, y) in G_PIGEONS] + [gag(x, y, 'dlg_almazara_goteras') for (x, y) in G_LEAKS],
        'scripts': {}})
    gym_patches()


def _grid(base, changes):
    """Filas de W x H con '_' (conservar) salvo las casillas de `changes` {(x, y): char}."""
    rows = [['_'] * GW for _ in range(GH)]
    for (x, y), c in changes.items():
        rows[y][x] = c
    return {'at': [0, 0], 'rows': [''.join(r) for r in rows]}


def gym_patches():
    """data/gym/map_patches.json: parche del mapa por `visual` de cada mejora (MapPatch).
    Claves: layers {capa: {at, rows}} ('_' = conservar, '.' = vacio), signs_remove [[x, y]], signs_add, npcs_add, battle_bg.
    `by_family` (solo decoracion): un parche por familia de data/gym/config.json -> deco_family."""
    bench = ent('house', [[88, 89, 90]], True, 'banco largo (3x1)')
    P = {}
    # --- goteras: sin charcos, cubos ni manchas oscuras; el techo se arregla
    ch = {c: '.' for c in G_LEAKS + G_BUCKETS + G_STAINS + G_CRACKS}
    P['goteras'] = {'layers': {'deco': _grid(None, ch)}, 'signs_remove': [list(c) for c in G_LEAKS], 'battle_bg': 'indoor'}
    # --- palomas: fuera palomas y plumas; cartel "Libre de palomas (casi)" en la pared
    ch = {c: '.' for c in G_PIGEONS + G_FEATHERS}
    ch[(7, 1)] = gx('sign_birds', True)
    P['palomas'] = {'layers': {'deco': _grid(None, ch)}, 'signs_remove': [list(c) for c in G_PIGEONS],
                    'signs_add': [{'at': [7, 1], 'text': 'dlg_palomas_adios'}]}
    # --- suelo: baldosa lisa (color arena) y arena limpia
    ch = {c: raw('gym', 712) for c in g_floor_cells()}
    ax, ay, aw, ah = G_ARENA
    for ry in range(ah):
        for rx in range(aw):
            ch[(ax + rx, ay + ry)] = gx('arena_clean_%d%d' % (rx, ry))
    P['suelo'] = {'layers': {'ground': _grid(None, ch)}}
    # --- decoracion: alfombra, banderines, estatua y arena en la paleta de la familia
    by_family = {}
    for fam in GYM_FAMILIES:
        g = {}
        for ry in range(ah):
            for rx in range(aw):
                g[(ax + rx, ay + ry)] = gx('arena_%s_%d%d' % (fam, rx, ry))
        for x in (6, 7, 8):
            g[(x, 7)] = gx('carpet_' + fam)
        d = {}
        for x in (2, 5, 11):  # banderines colgados en la pared
            d[(x, 0)] = gx('banner_%s_top' % fam, True)
            d[(x, 1)] = gx('banner_%s_bot' % fam, True)
        statue = ent('gymx', [[GXN['statue_%s_top' % fam]], [GXN['statue_%s_bot' % fam]]], True, 'estatua %s (1x2)' % fam)
        o = {(1, 5): statue, (1, 6): '.'}
        by_family[fam] = {'layers': {'ground': _grid(None, g), 'deco': _grid(None, d), 'over': _grid(None, o)}}
    P['decoracion'] = {'by_family': by_family}
    # --- ayudantes: puestos (mesa) del 2o y 3er ayudante; panel de turnos en la pared
    table = ent('house', [[16, 17]], True, 'mesa con mantel (2x1)')
    P['ayudantes_1'] = {'layers': {'over': _grid(None, {(10, 4): table, (11, 4): '.'})}}
    table3 = ent('house', [[16, 17]], True, 'mesa con mantel (2x1)')
    panel = ent('gymx', [[GXN['panel_0'], GXN['panel_1']]], True, 'panel de turnos (2x1)')
    P['ayudantes_2'] = {'layers': {'over': _grid(None, {(8, 2): table3, (9, 2): '.'}), 'deco': _grid(None, {(7, 0): panel, (8, 0): '.'})},
                        'signs_add': [{'at': [7, 0], 'text': 'dlg_almazara_panel'}]}
    # --- sala de espera: bancos, maquina de cafe + revistero, ficus
    P['sala_1'] = {'layers': {'over': _grid(None, {(10, 5): bench, (11, 5): '.', (12, 5): '.'})}}
    P['sala_2'] = {'layers': {'over': _grid(None, {(12, 2): raw('house', 53, True), (11, 2): raw('house', 115, True)})}}
    P['sala_3'] = {'layers': {'over': _grid(None, {(12, 3): raw('house', 71, True)})}}
    out = {'_doc': 'Parches de mapa por `visual` de cada mejora (generado por tools/gen_maps.py). Ver MapPatch.', 'almazara': P}
    open(os.path.join(_data, 'gym', 'map_patches.json'), 'w').write(json.dumps(out, ensure_ascii=False, indent=1) + '\n')


# ---------------------------------------------------------------- pueblo (estilo Pueblo Paleta / Ciudad Verde)
PUEBLO_ALMAZARA_EXIT = (27, 15)


def pueblo():
    W, H = 36, 24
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
    for x in range(15, W - 3, 2): m.stamp(x, 0, 'T' if (x // 2) % 3 else 'P')
    m.oset(W - 3, 0, 'b'); m.oset(W - 3, 1, 'b')
    m.stamp(W - 2, 0, 'P')
    for y in range(2, H - 2, 2):
        m.stamp(0, y, 'T' if (y // 2) % 3 else 'P'); m.stamp(W - 2, y, 'P' if (y // 2) % 3 else 'T')
    for x in range(0, W, 2): m.stamp(x, H - 2, 'T' if (x // 2) % 3 else 'P')
    # casa del jugador con isla de hierba y buzon
    island(m, rnd, 3, 5, 10, 9); m.stamp(5, 4, 'H'); m.stamp(4, 7, 'm')
    # Ayuntamiento (antes la casa gemela): isla mas ancha, puerta en (20,8)
    island(m, rnd, 17, 5, 25, 9); m.stamp(18, 4, 'L')
    # Centro Pokemon y tienda
    m.rect(4, 11, 7, 2, '_')  # el borde superior del tejado trae fondo de pavimento
    island(m, rnd, 4, 13, 10, 17); m.stamp(5, 12, 'C')
    island(m, rnd, 17, 13, 22, 16); m.stamp(18, 12, 'K')
    # Almazara en alquiler (casa verde): puerta en (27,14), cartel en (26,15)
    island(m, rnd, 25, 12, 31, 15); m.stamp(26, 11, 'Z')
    m.rect(26, 11, 5, 1, '_')  # el borde superior del tejado trae fondo de pavimento
    m.oset(26, 15, 'S')
    # jardin de flores
    island(m, rnd, 12, 17, 18, 20)
    for y in (18, 19):
        for x in range(13, 18): m.gset(x, y, '*')
    # estanque
    pond(m, 22, 18, 5, 3)
    # cartel del pueblo, junto al jardin (se lee desde la casilla de arriba)
    m.oset(13, 18, 'S')
    # cartel del Ayuntamiento, a la derecha de la puerta
    m.oset(23, 9, 'S')
    reach = bfs(m, (14, 3))
    for at in ((6, 9), (7, 17), (20, 16), (20, 9), (27, 15), (28, 16), (14, 3), (24, 10), (26, 16)):
        assert at in reach, at
    assert (4, 10) in reach
    inmo = [
        {'cmd': 'if_flag', 'flag': 'gym_rented', 'goto': 'firmado'},
        {'cmd': 'rent_info', 'contract': RENT_ID},
        {'cmd': 'if_flag', 'flag': 'inmo_met', 'goto': 'oferta'},
        say('dlg_inmo_info', 'agente_inmo'), {'cmd': 'set_flag', 'flag': 'inmo_met'},
        {'cmd': 'label', 'name': 'oferta'},
        {'cmd': 'if_money', 'amount': RENT_COST, 'goto': 'firmar'},
        say('dlg_inmo_sin_dinero', 'agente_inmo'), {'cmd': 'goto', 'goto': 'fin'},
        {'cmd': 'label', 'name': 'firmar'},
        {'cmd': 'ask', 'text': 'dlg_inmo_firmar', 'yes': 'si', 'no': 'fin'},
        {'cmd': 'label', 'name': 'si'}, {'cmd': 'rent', 'contract': RENT_ID}, {'cmd': 'if_flag', 'flag': 'gym_rented', 'goto': 'ok'},
        say('dlg_inmo_sin_dinero', 'agente_inmo'), {'cmd': 'goto', 'goto': 'fin'},
        {'cmd': 'label', 'name': 'ok'}, say('dlg_inmo_firmado', 'agente_inmo'), {'cmd': 'goto', 'goto': 'fin'},
        {'cmd': 'label', 'name': 'firmado'}, say('dlg_inmo_firmado', 'agente_inmo'),
        {'cmd': 'label', 'name': 'fin'}]
    save('pueblo', m, {
        'name_es': 'Villanueva del Cupo', 'outdoor': True, 'battle_bg': 'grass',
        'warps': [{'at': [6, 8], 'to': 'casa', 'to_at': [4, 7], 'facing': 'up'},
                  {'at': [7, 16], 'to': 'centro', 'to_at': [7, 7], 'facing': 'up'},
                  {'at': [20, 15], 'to': 'tienda', 'to_at': [4, 6], 'facing': 'up'},
                  {'at': [20, 8], 'to': 'ayuntamiento', 'to_at': [6, 11], 'facing': 'up'},
                  {'at': [27, 14], 'to': 'almazara', 'to_at': [7, 7], 'facing': 'up', 'if_flag': 'gym_rented',
                   'locked_text': 'dlg_almazara_cerrada'},
                  {'at': [14, 0], 'to': 'ruta3', 'to_at': [10, 38], 'facing': 'up'}],
        'npcs': [npc('sindicalista', 'gym_guy', (13, 13), 'up', script='sindicalista', behavior='look_around'),
                 npc('agente', 'policeman', (14, 1), 'down', script='agente', hide_if_flag='free_movement'),
                 npc('anciano', 'old_man_2', (21, 20), 'down', script='anciano', behavior='look_around'),
                 npc('nino', 'little_boy', (20, 18), 'up', talk='dlg_nino'),
                 npc('agente_inmo', 'gentleman', (28, 16), 'left', script='inmo')],
        'signs': [{'at': [13, 18], 'text': 'dlg_cartel_pueblo'}, {'at': [23, 9], 'text': 'dlg_cartel_ayuntamiento'},
                  {'at': [26, 15], 'script': 'gym:sign'}],
        'items': [{'id': 'pocion', 'at': [4, 10], 'item': 'potion', 'qty': 1}],
        'triggers': [{'rect': [14, 2, 1, 1], 'script': 'agente', 'if_not_flag': 'free_movement'}],
        'scripts': {
            'inmo': inmo,
            'sindicalista': [
                {'cmd': 'if_flag', 'flag': 'met_union', 'goto': 'despues'},
                say('dlg_sindicalista', 'sindicalista'), {'cmd': 'set_flag', 'flag': 'met_union'},
                {'cmd': 'goto', 'goto': 'fin'},
                {'cmd': 'label', 'name': 'despues'}, say('dlg_sindicalista_despues', 'sindicalista'),
                {'cmd': 'mc_say', 'kind': 'rumor'},
                {'cmd': 'label', 'name': 'fin'}],
            'anciano': [say('dlg_anciano', 'anciano'), {'cmd': 'mc_say', 'kind': 'rumor'}],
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
        for y in range(6, 11): keep.add((x, y))   # zona del puente despejada (el Elegido/MC la ocupa segun la agenda: data/elegidos/schedule.json)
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
    save('ruta3', m, {
        'name_es': 'Ruta 3', 'encounter_zone': 'ruta3_prueba', 'outdoor': True, 'battle_bg': 'longgrass',
        'warps': [{'at': [10, 39], 'to': 'pueblo', 'to_at': [14, 1], 'facing': 'down'},
                  {'at': [11, 39], 'to': 'pueblo', 'to_at': [14, 1], 'facing': 'down'}],
        'trainers': [{'id': tid, 'trainer': tid, 'sprite': sp, 'at': list(at), 'facing': f, 'sight': s,
                      'before': 'dlg_%s_pre' % tid, 'defeat': 'dlg_%s_derrota' % tid,
                      'after': 'dlg_%s_post' % tid} for tid, sp, at, f, s in trainers],
        'signs': [{'at': [12, 37], 'text': 'dlg_cartel_ruta3'}] + [{'at': [x, 2], 'text': 'dlg_fin_prototipo'} for x in (9, 10, 11)],
        'items': [{'id': i, 'at': list(at), 'item': it, 'qty': 1} for i, at, it in items],
        })


casa(); centro(); tienda(); ayuntamiento(); sala(); almazara(); pueblo(); ruta3()
# la leyenda al final: incluye los caracteres automaticos de los interiores
open(OUT + 'legend.json', 'w').write(json.dumps(LEGEND, ensure_ascii=False, indent=1) + '\n')
print('ok: %d entradas de leyenda' % len(LEG))
