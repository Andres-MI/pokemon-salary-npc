#!/usr/bin/env python3
"""Genera data/maps/{casa,centro,tienda,pueblo,ruta3}.json desde la leyenda (data/maps/legend.json).
Uso: python3 tools/gen_maps.py  (los mapas son datos: se pueden editar a mano igualmente)."""
import json, random, sys
from collections import deque
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'maps') + '/'
LEG = json.load(open(OUT + 'legend.json'))['chars']

class M:
    def __init__(s, w, h, fill, over_empty=' '):
        s.w, s.h, s.fill = w, h, fill
        s.g = [[fill] * w for _ in range(h)]
        s.o = [['.'] * w for _ in range(h)]
        s.reserved = set()
    def gset(s, x, y, c):
        if 0 <= x < s.w and 0 <= y < s.h: s.g[y][x] = c
    def rect(s, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w): s.gset(xx, yy, c)
    def oset(s, x, y, c):
        s.o[y][x] = c
    def stamp(s, x, y, c):
        e = LEG[c]; sz = e.get('size', [1, 1])
        for dy in range(sz[1]):
            for dx in range(sz[0]):
                assert s.o[y + dy][x + dx] == '.', (c, x, y)
        s.o[y][x] = c
    def solid_cells(s):
        out = set()
        for y in range(s.h):
            for x in range(s.w):
                for layer in (s.g[y][x], s.o[y][x]):
                    if layer in LEG and LEG[layer].get('solid'):
                        e = LEG[layer]; sz = e.get('size', [1, 1]); op = [tuple(o) for o in e.get('open', [])]
                        for dy in range(sz[1]):
                            for dx in range(sz[0]):
                                if (dx, dy) not in op: out.add((x + dx, y + dy))
        return out
    def rows(s, which):
        g = s.g if which == 'g' else s.o
        return [''.join(r) for r in g]

def bfs(m, start, extra_block=()):
    solid = m.solid_cells() | set(extra_block)
    seen = {start}; q = deque([start])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < m.w and 0 <= n[1] < m.h and n not in solid and n not in seen:
                seen.add(n); q.append(n)
    return seen

def save(name, m, d):
    d = dict(d)
    d['id'] = name
    d['layers'] = {'ground': m.rows('g'), 'over': m.rows('o')}
    order = ['id', 'name_es', 'encounter_zone', 'outdoor', 'fill', 'respawn_at', 'layers', 'warps', 'npcs', 'trainers', 'signs', 'items', 'triggers', 'scripts']
    d.setdefault('encounter_zone', ''); d.setdefault('fill', m.fill)
    for k in ('warps', 'npcs', 'trainers', 'signs', 'items', 'triggers'): d.setdefault(k, [])
    d.setdefault('scripts', {})
    out = {k: d[k] for k in order if k in d}
    # filas de las capas en una linea cada una
    txt = json.dumps(out, ensure_ascii=False, indent=1)
    open(OUT + name + '.json', 'w').write(txt + '\n')

def border_trees(m, x0, y0, x1, y1, skip=()):
    """Marco de arboles 2x2 (alterna T/P) en el borde del rectangulo [x0,x1)x[y0,y1) de 2 casillas de grosor."""
    i = 0
    for x in range(x0, x1, 2):
        for y in (y0, y1 - 2):
            if (x, y) in skip: continue
            m.stamp(x, y, 'T' if (i + x // 2) % 3 else 'P'); i += 1
    for y in range(y0 + 2, y1 - 2, 2):
        for x in (x0, x1 - 2):
            m.stamp(x, y, 'T' if (i + y // 2) % 3 else 'P'); i += 1

def npc(id, sprite, at, facing, **kw):
    d = {'id': id, 'sprite': sprite, 'at': list(at), 'facing': facing, 'behavior': kw.pop('behavior', 'still')}
    d.update(kw); return d

def say(t, who=None):
    c = {'cmd': 'say', 'text': t}
    if who: c['who'] = who
    return c

# ---------------------------------------------------------------- casa
def casa():
    m = M(10, 8, '_')
    m.rect(0, 0, 10, 1, 'W'); m.rect(0, 1, 10, 1, 'w')
    for x, c in ((1, 'e'), (2, 'a'), (7, 't'), (8, 'e')): m.oset(x, 2, c)
    m.stamp(5, 4, 'M')
    save('casa', m, {
        'name_es': 'Casa', 'outdoor': False,
        'warps': [{'at': [4, 7], 'to': 'pueblo', 'to_at': [4, 16], 'facing': 'down'}],
        'npcs': [npc('madre', 'Woman', (4, 4), 'down', talk='', script='madre')],
        'signs': [{'at': [7, 2], 'text': 'dlg_cartel_casa'}, {'at': [1, 2], 'text': 'dlg_cartel_casa'}, {'at': [8, 2], 'text': 'dlg_cartel_casa'}],
        'triggers': [{'rect': [3, 6, 3, 1], 'script': 'madre', 'if_not_flag': 'got_start_kit'}],
        'scripts': {'madre': [
            {'cmd': 'if_flag', 'flag': 'got_start_kit', 'goto': 'vuelta'},
            say('dlg_madre_inicio', 'madre'), {'cmd': 'start_kit'}, {'cmd': 'set_flag', 'flag': 'got_start_kit'},
            {'cmd': 'goto', 'goto': 'fin'},
            {'cmd': 'label', 'name': 'vuelta'}, say('dlg_madre_vuelta', 'madre'),
            {'cmd': 'label', 'name': 'fin'}]}})

# ---------------------------------------------------------------- centro
def centro():
    m = M(12, 10, '_')
    m.rect(0, 0, 12, 1, 'W'); m.rect(0, 1, 12, 1, 'w')
    m.stamp(3, 3, 'M'); m.stamp(6, 3, 'M')
    m.oset(2, 2, 'u'); m.oset(9, 2, 'u'); m.oset(2, 3, 'X'); m.oset(9, 3, 'X')
    m.oset(10, 2, 't')
    m.stamp(8, 6, 'o')
    save('centro', m, {
        'name_es': 'Centro Pokémon', 'outdoor': False, 'respawn_at': [5, 8],
        'warps': [{'at': [5, 9], 'to': 'pueblo', 'to_at': [10, 11], 'facing': 'down'},
                  {'at': [6, 9], 'to': 'pueblo', 'to_at': [10, 11], 'facing': 'down'}],
        'npcs': [npc('enfermera', 'Princess', (5, 2), 'down', script='enfermera'),
                 npc('espera', 'OldMan3', (7, 6), 'right', talk='dlg_centro_espera', behavior='look_around')],
        'signs': [{'at': [10, 2], 'script': 'pc'}],
        'scripts': {
            'pc': [{'cmd': 'pc'}],
            'enfermera': [
                say('dlg_enfermera_saludo', 'enfermera'),
                {'cmd': 'ask', 'text': 'dlg_enfermera_cobro', 'yes': 'curar', 'no': 'adios'},
                {'cmd': 'label', 'name': 'curar'}, {'cmd': 'heal'},
                {'cmd': 'label', 'name': 'adios'}, say('dlg_enfermera_adios', 'enfermera')]}})

# ---------------------------------------------------------------- tienda
def tienda():
    m = M(10, 8, '_')
    m.rect(0, 0, 10, 1, 'W'); m.rect(0, 1, 10, 1, 'w')
    for x, c in ((1, 'q'), (2, 'u'), (3, 'v'), (6, 'u'), (7, 'v'), (8, 'Q')): m.oset(x, 2, c)
    m.stamp(2, 3, 'M'); m.stamp(5, 3, 'M'); m.oset(1, 3, 'X'); m.oset(8, 3, 'X')
    save('tienda', m, {
        'name_es': 'Tienda', 'outdoor': False,
        'warps': [{'at': [4, 7], 'to': 'pueblo', 'to_at': [20, 14], 'facing': 'down'},
                  {'at': [5, 7], 'to': 'pueblo', 'to_at': [20, 14], 'facing': 'down'}],
        'npcs': [npc('dependiente', 'OldMan2', (4, 2), 'down', script='tienda')],
        'scripts': {'tienda': [
            say('dlg_dependiente_bienvenida', 'dependiente'), {'cmd': 'shop', 'shop': 'tienda_pueblo'},
            say('dlg_dependiente_adios', 'dependiente')]}})

# ---------------------------------------------------------------- pueblo
def pueblo():
    W, H = 30, 24
    m = M(W, H, ',')
    # suelo: caminos
    for y in range(0, 18): m.gset(14, y, '=')
    for x in range(4, 26): m.gset(x, 17, '=')
    m.gset(4, 16, '='); 
    for x in range(10, 15): m.gset(x, 11, '=')
    for y in range(14, 17): m.gset(20, y, '=')
    m.gset(25, 16, '=')
    # estanque
    for r, row in enumerate(['78889', '4~~~6', '4~~~6', '12223']):
        for i, c in enumerate(row): m.gset(21 + i, 3 + r, c)
    # cesped oscuro (prado)
    pass
    # marco de arboles con salida norte en x=14
    for x in range(0, 14, 2): m.stamp(x, 0, 'T' if (x // 2) % 3 else 'P')
    for x in range(15, 28, 2): m.stamp(x, 0, 'T' if (x // 2) % 3 else 'P')
    m.gset(29, 0, 'b'); m.gset(29, 1, 'b')
    for y in range(2, 22, 2):
        m.stamp(0, y, 'T' if (y // 2) % 3 else 'P'); m.stamp(28, y, 'P' if (y // 2) % 3 else 'T')
    for x in range(0, 30, 2): m.stamp(x, 22, 'T' if (x // 2) % 3 else 'P')
    # edificios
    m.stamp(3, 13, 'H'); m.stamp(9, 8, 'C'); m.stamp(19, 11, 'S'); m.stamp(24, 13, 'H')
    # decoracion: arboles sueltos, arbustos (valla), flores
    m.stamp(5, 4, 'T'); m.stamp(8, 3, 'P'); m.stamp(2, 8, 'T'); m.stamp(17, 5, 'T'); m.stamp(25, 9, 'P'); m.stamp(2, 15, 'P')
    m.stamp(22, 19, 'T') if False else None
    for x in range(15, 26): m.gset(x, 20, 'b')
    m.gset(7, 12, 'b'); m.gset(8, 12, 'b'); m.gset(2, 12, 'b')
    rnd = random.Random(3)
    taken = lambda x, y: m.o[y][x] != '.' or m.g[y][x] not in (',', ';') or (x, y) in m.solid_cells()
    flowers = '**fgcfg*c'
    n = 0
    while n < 30:
        x, y = rnd.randrange(2, 28), rnd.randrange(2, 22)
        if taken(x, y) or (x, y) in ((4, 5), (6, 16), (12, 12), (25, 16), (18, 19), (14, 1)): continue
        # mantiene libres las casillas de delante de las puertas y personajes
        if any(abs(x - a) + abs(y - b) < 1 for a, b in ((4, 16), (10, 11), (20, 14), (25, 16))): continue
        m.gset(x, y, flowers[n % len(flowers)]); n += 1
    save('pueblo', m, {
        'name_es': 'Villanueva del Cupo', 'outdoor': True,
        'warps': [{'at': [4, 15], 'to': 'casa', 'to_at': [4, 6], 'facing': 'up'},
                  {'at': [10, 10], 'to': 'centro', 'to_at': [5, 8], 'facing': 'up'},
                  {'at': [20, 13], 'to': 'tienda', 'to_at': [4, 6], 'facing': 'up'},
                  {'at': [14, 0], 'to': 'ruta3', 'to_at': [10, 38], 'facing': 'up'}],
        'npcs': [npc('sindicalista', 'Inspector', (12, 12), 'up', script='sindicalista', behavior='look_around'),
                 npc('agente', 'Master', (14, 1), 'down', script='agente', hide_if_flag='free_movement'),
                 npc('anciano', 'OldMan', (18, 19), 'down', talk='dlg_anciano', behavior='look_around'),
                 npc('nino', 'Child', (25, 16), 'up', talk='dlg_nino')],
        'signs': [{'at': [6, 16], 'text': 'dlg_cartel_pueblo'}],
        'items': [{'id': 'pocion', 'at': [4, 5], 'item': 'potion', 'qty': 1}],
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

# ---------------------------------------------------------------- ruta 3
def ruta3():
    W, H = 22, 40
    m = M(W, H, ',')
    path = set()
    def seg(x0, y0, x1, y1):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): path.add((x, y))
    seg(10, 28, 11, 37); seg(6, 28, 11, 29); seg(6, 18, 7, 29); seg(6, 18, 15, 19); seg(14, 10, 15, 19)
    seg(10, 10, 15, 11); seg(10, 6, 11, 11); seg(10, 3, 10, 5)
    for x, y in path: m.gset(x, y, '=')
    # hierba alta: 3 tramos
    grass = set()
    for (x0, y0, x1, y1) in ((12, 30, 18, 36), (8, 20, 14, 27), (3, 9, 8, 14)):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if (x, y) not in path: grass.add((x, y))
    for x, y in grass: m.gset(x, y, '#')
    # rio con paso en x=10
    for x in range(2, 20):
        if x == 10: continue
        left_end = x in (2, 11); right_end = x in (9, 19)
        for r, (a, b, c) in enumerate(('789', '4~6', '123')):
            ch = b
            if left_end: ch = a
            elif right_end: ch = c
            elif r == 0: ch = '8'
            elif r == 2: ch = '2'
            else: ch = '~'
            if left_end and not right_end: ch = (a)
            m.gset(x, 3 + r, ch)
    # arreglo de esquinas del rio: se escribe explicito
    for r, (l, mid, rr) in enumerate((('7', '8', '9'), ('4', '~', '6'), ('1', '2', '3'))):
        for x in range(2, 20):
            if x == 10: continue
            if x in (2, 11): ch = l
            elif x in (9, 19): ch = rr
            else: ch = mid
            m.gset(x, 3 + r, ch)
    # marco: arboles arriba (y 0-1), abajo con paso x=10..11, lados
    for x in range(0, 22, 2): m.stamp(x, 0, 'T' if (x // 2) % 3 else 'P')
    for x in list(range(0, 10, 2)) + list(range(12, 22, 2)): m.stamp(x, 38, 'T' if (x // 2) % 3 else 'P')
    for y in range(2, 38, 2):
        m.stamp(0, y, 'T' if (y // 2) % 3 else 'P'); m.stamp(20, y, 'P' if (y // 2) % 3 else 'T')
    trainers = [('t_ruta3_1', 'Hunter', (14, 33), 'left', 4), ('t_ruta3_2', 'Child', (3, 24), 'right', 3),
                ('t_ruta3_3', 'Monk', (13, 15), 'down', 5), ('t_ruta3_4', 'CamouflageGreen', (5, 9), 'right', 5)]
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
    # arboles 2x2 sueltos, pinos y bosquecillos en zonas libres
    placed = 0
    for _ in range(600):
        if placed >= 16: break
        x, y = rnd.randrange(2, 19), rnd.randrange(6, 37)
        cells = {(x + dx, y + dy) for dx in (0, 1) for dy in (0, 1)}
        ring = {(x + dx, y + dy) for dx in range(-1, 3) for dy in range(-1, 3)}
        if cells & keep or any(m.o[cy][cx] != '.' for cx, cy in ring if 0 <= cx < W and 0 <= cy < H): continue
        m.stamp(x, y, 'T' if placed % 3 else 'P'); placed += 1
    # arbustos y flores
    fl = '**fgcfg*c'
    n = 0
    for _ in range(2000):
        if n >= 70: break
        x, y = rnd.randrange(2, 20), rnd.randrange(6, 37)
        if (x, y) in keep or m.g[y][x] != ',' or m.o[y][x] != '.' or any(m.o[y + dy][x + dx] != '.' for dx in (-1, 0, 1) for dy in (-1, 0, 1) if 0 <= x + dx < W and 0 <= y + dy < H and (dx or dy) and False):
            continue
        # no pisar casillas cubiertas por arboles
        if (x, y) in m.solid_cells(): continue
        m.gset(x, y, 'b' if n % 9 == 0 else fl[n % len(fl)]); n += 1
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
        'npcs': [npc('elegido', 'NinjaBlue', (10, 6), 'down', talk='dlg_elegido_post', hide_if_flag='elegido_met'),
                 npc('elegido_post', 'NinjaBlue', (12, 6), 'down', talk='dlg_elegido_post', show_if_flag='elegido_met')],
        'trainers': [{'id': tid, 'trainer': tid, 'sprite': sp, 'at': list(at), 'facing': f, 'sight': s,
                      'before': 'dlg_%s_pre' % tid.replace('t_ruta3', 't_ruta3'), 'defeat': 'dlg_%s_derrota' % tid,
                      'after': 'dlg_%s_post' % tid} for tid, sp, at, f, s in trainers],
        'signs': [{'at': [12, 37], 'text': 'dlg_cartel_ruta3'}] + [{'at': [x, 2], 'text': 'dlg_fin_prototipo'} for x in (9, 10, 11)],
        'items': [{'id': i, 'at': list(at), 'item': it, 'qty': 1} for i, at, it in items],
        'triggers': [{'rect': [2, 9, 18, 1], 'script': 'elegido_intro', 'if_not_flag': 'elegido_met'}],
        'scripts': {'elegido_intro': elegido}})

casa(); centro(); tienda(); pueblo(); ruta3()
print('ok')
