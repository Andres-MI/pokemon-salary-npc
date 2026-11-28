#!/usr/bin/env python3
"""Genera assets/ripped/frlg/tilesets/gym_extras.png: baldosas 16x16 del gimnasio (almazara) derivadas de las hojas de Rojo Fuego.

Parten de building+generic_building_1.png (suelo de madera, paredes) y building+pewter_gym.png (arena, alfombra) y las
recolorean o les dibujan encima (charcos, palomas, banderines...). Las usa tools/gen_maps.py; el PNG se versiona.
Uso: python3 tools/gen_gym_tiles.py   (necesita Pillow)
"""
import os, random
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
TS = os.path.join(HERE, '..', 'assets', 'ripped', 'frlg', 'tilesets') + '/'
OUT = TS + 'gym_extras.png'

FAMILIES = ['flame', 'aqua', 'leaf', 'volt', 'stone', 'mystic']
# paleta de 4 tonos (oscuro -> claro) por familia de decoracion; 'dirty' / 'clean' = arena sin decorar
PAL = {
    'flame': [(150, 50, 40), (205, 82, 65), (230, 110, 80), (255, 180, 150)],
    'aqua': [(50, 90, 150), (80, 140, 210), (100, 170, 230), (190, 230, 255)],
    'leaf': [(50, 120, 60), (90, 170, 80), (120, 200, 100), (200, 245, 170)],
    'volt': [(170, 140, 30), (225, 190, 50), (245, 215, 80), (255, 245, 170)],
    'stone': [(110, 85, 60), (150, 120, 85), (175, 145, 105), (215, 195, 160)],
    'mystic': [(100, 60, 140), (140, 95, 185), (165, 125, 210), (220, 195, 245)],
    'clean': [(120, 120, 110), (165, 165, 150), (185, 185, 170), (225, 225, 210)],
    'dirty': [(88, 84, 70), (120, 112, 92), (134, 126, 104), (160, 152, 126)],
}
ARENA_SRC = [(123, 172, 148), (148, 213, 164), (164, 230, 148), (213, 255, 197)]
ARENA_TILES = [[706, 707, 707, 708], [714, 715, 715, 716], [722, 723, 723, 724]]  # 4x3 de pewter_gym

_house = Image.open(TS + 'building+generic_building_1.png').convert('RGBA')
_gym = Image.open(TS + 'building+pewter_gym.png').convert('RGBA')


def cut(sheet, n):
    return sheet.crop(((n % 16) * 16, (n // 16) * 16, (n % 16) * 16 + 16, (n // 16) * 16 + 16)).copy()


def recolor(img, src, dst):
    m = {s: d + (255,) for s, d in zip(src, dst)}
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            c = px[x, y][:3]
            if c in m and px[x, y][3] > 0:
                px[x, y] = m[c]
    return img


def blank():
    return Image.new('RGBA', (16, 16), (0, 0, 0, 0))


def build():
    """Devuelve (hoja, nombres) con nombres: nombre -> indice de metatile (16 por fila)."""
    tiles = []
    names = {}

    def add(name, img):
        names[name] = len(tiles)
        tiles.append(img)

    rnd = random.Random(7)
    # --- suelo en ruinas: madera con tierra y grietas
    for i, base in enumerate((1, 2, 3)):
        t = cut(_house, base)
        d = ImageDraw.Draw(t)
        for _ in range(26):
            x, y = rnd.randrange(16), rnd.randrange(16)
            d.point((x, y), fill=(128, 100, 62, 255) if i != 1 else (96, 78, 52, 255))
        if i == 1:  # grietas
            pts = [(3, 2), (5, 5), (4, 8), (7, 10), (9, 14)]
            d.line(pts, fill=(60, 44, 30, 255))
            d.line([(5, 5), (10, 6), (13, 9)], fill=(60, 44, 30, 255))
        add('floor_ruin_%d' % i, t)
    dirt = cut(_gym, 659)  # tierra
    add('floor_dirt', dirt)
    add('floor_dirt2', cut(_gym, 688))
    # --- arena (4x3): sucia, limpia y una por familia
    for key in ('dirty', 'clean') + tuple(FAMILIES):
        for ry, row in enumerate(ARENA_TILES):
            for rx, n in enumerate(row):
                t = recolor(cut(_gym, n), ARENA_SRC, PAL[key])
                if key == 'dirty':
                    d = ImageDraw.Draw(t)
                    for _ in range(9):
                        d.point((rnd.randrange(16), rnd.randrange(16)), fill=(60, 52, 40, 255))
                add('arena_%s_%d%d' % (key, rx, ry), t)
    # --- alfombra, banderines y estatua por familia
    for fam in FAMILIES:
        pal = PAL[fam]
        c = recolor(cut(_gym, 737), [(205, 82, 65), (255, 131, 115)], [pal[1], pal[3]])
        add('carpet_' + fam, c)
        top, bot = blank(), blank()
        d = ImageDraw.Draw(top)
        d.rectangle([2, 1, 13, 2], fill=(90, 62, 36, 255))  # barra
        d.rectangle([4, 3, 11, 15], fill=pal[1] + (255,))
        d.rectangle([4, 3, 5, 15], fill=pal[0] + (255,))
        d.rectangle([7, 5, 8, 9], fill=pal[3] + (255,))
        d = ImageDraw.Draw(bot)
        d.rectangle([4, 0, 11, 8], fill=pal[1] + (255,))
        d.rectangle([4, 0, 5, 8], fill=pal[0] + (255,))
        d.polygon([(4, 9), (11, 9), (11, 11), (8, 14), (4, 11)], fill=pal[1] + (255,))
        d.polygon([(4, 9), (5, 9), (5, 12), (4, 11)], fill=pal[0] + (255,))
        add('banner_%s_top' % fam, top)
        add('banner_%s_bot' % fam, bot)
        st_top, st_bot = blank(), blank()
        d = ImageDraw.Draw(st_top)
        d.ellipse([5, 2, 10, 7], fill=(222, 230, 230, 255), outline=(123, 123, 123, 255))  # cabeza
        d.rectangle([4, 8, 11, 15], fill=(222, 230, 230, 255), outline=(123, 123, 123, 255))  # torso
        d.rectangle([4, 8, 11, 10], fill=pal[1] + (255,))  # capa
        d = ImageDraw.Draw(st_bot)
        d.rectangle([3, 0, 12, 4], fill=(222, 230, 230, 255), outline=(123, 123, 123, 255))
        d.rectangle([2, 5, 13, 11], fill=(180, 180, 164, 255), outline=(82, 82, 106, 255))
        d.rectangle([4, 7, 11, 8], fill=pal[2] + (255,))  # placa
        add('statue_%s_top' % fam, st_top)
        add('statue_%s_bot' % fam, st_bot)
    # --- ruinas (superpuestas, con alfa)
    t = blank()
    d = ImageDraw.Draw(t)
    d.ellipse([1, 4, 14, 13], fill=(70, 120, 190, 255), outline=(40, 80, 150, 255))
    d.ellipse([4, 6, 9, 9], fill=(150, 200, 245, 255))
    add('puddle', t)
    t = blank()
    d = ImageDraw.Draw(t)
    d.rectangle([4, 5, 11, 13], fill=(150, 150, 165, 255), outline=(82, 82, 106, 255))
    d.rectangle([5, 6, 10, 8], fill=(70, 120, 190, 255))
    d.line([(4, 5), (7, 2), (11, 5)], fill=(82, 82, 106, 255))
    add('bucket', t)
    t = blank()  # mancha de humedad en la pared
    d = ImageDraw.Draw(t)
    for x, h in ((2, 9), (5, 14), (8, 7), (11, 12), (13, 5)):
        d.rectangle([x, 0, x + 1, h], fill=(110, 112, 96, 200))
    add('stain_wall', t)
    t = blank()
    d = ImageDraw.Draw(t)
    d.line([(1, 3), (4, 6), (3, 9), (7, 12)], fill=(70, 66, 56, 255))
    d.line([(4, 6), (9, 5)], fill=(70, 66, 56, 255))
    add('crack_wall', t)
    for k in range(2):  # paloma (2 posturas)
        t = blank()
        d = ImageDraw.Draw(t)
        gx = 0 if k == 0 else 1
        d.ellipse([3 + gx, 6, 11 + gx, 12], fill=(150, 152, 166, 255), outline=(86, 88, 104, 255))
        d.ellipse([9 + gx, 3, 13 + gx, 7], fill=(176, 178, 192, 255), outline=(86, 88, 104, 255))
        d.point((12 + gx, 4), fill=(20, 20, 20, 255))
        d.polygon([(13 + gx, 5), (15, 5), (13 + gx, 6)], fill=(240, 170, 60, 255))
        d.polygon([(3 + gx, 8), (0, 10), (3 + gx, 11)], fill=(120, 122, 140, 255))
        d.line([(6 + gx, 12), (6 + gx, 14)], fill=(220, 120, 120, 255))
        d.line([(9 + gx, 12), (9 + gx, 14)], fill=(220, 120, 120, 255))
        add('pigeon_%d' % k, t)
    t = blank()
    d = ImageDraw.Draw(t)
    for a, b in (((3, 4), (6, 3)), ((10, 8), (13, 10)), ((5, 11), (8, 13))):
        d.line([a, b], fill=(235, 235, 240, 255))
        d.point(b, fill=(160, 160, 175, 255))
    add('feathers', t)
    # --- mobiliario nuevo (alfa sobre el suelo)
    t = blank()  # cartel "Libre de palomas": sobre la pared
    d = ImageDraw.Draw(t)
    d.rectangle([1, 4, 14, 12], fill=(245, 245, 235, 255), outline=(90, 62, 36, 255))
    d.line([(3, 6), (12, 6)], fill=(60, 60, 70, 255))
    d.line([(3, 8), (10, 8)], fill=(60, 60, 70, 255))
    d.line([(3, 10), (8, 10)], fill=(200, 60, 60, 255))
    add('sign_birds', t)
    for k in range(2):  # panel de turnos (2x1)
        t = blank()
        d = ImageDraw.Draw(t)
        d.rectangle([0 if k == 0 else 0, 3, 15 if k == 1 else 15, 13], fill=(230, 224, 196, 255), outline=(90, 62, 36, 255))
        for j, col in enumerate(((220, 80, 70), (80, 140, 210), (240, 200, 70), (110, 180, 100))):
            x0 = 2 + 3 * j + (0 if k == 0 else 0)
            d.rectangle([x0, 5, x0 + 2, 11], fill=col + (255,))
        add('panel_%d' % k, t)
    add('table_l', cut(_house, 16))  # mesa con mantel (2x1)
    add('table_r', cut(_house, 17))
    sheet = Image.new('RGBA', (16 * 16, ((len(tiles) + 15) // 16) * 16), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % 16) * 16, (i // 16) * 16))
    return sheet, names


if __name__ == '__main__':
    img, nm = build()
    img.save(OUT)
    print('ok: %s (%d baldosas, hoja %s)' % (OUT, len(nm), img.size))
