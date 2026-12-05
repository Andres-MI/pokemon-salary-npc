"""Convierte los gráficos de combate de pret/pokefirered (formato GBA) a PNG.

Entrada (en <pret_dir>/graphics/):
  battle_terrain/<t>/terrain.png|terrain.bin|terrain.pal   fondo: tiles 4bpp + tilemap de 32 entradas de ancho
        (u16: bits 0-9 tile, 10 hflip, 11 vflip, 12-15 paleta; la paleta de pret empieza en el slot 2)
  battle_terrain/indoor/terrain.png|bin + plain.pal        (el interior tiene una paleta por entrenador)
  battle_interface/healthbox_singles_*.png, healthbox.pal  cajas de PS (sprites 64x64 con tiles en orden 1D)
  battle_interface/healthbox_elements.png, healthbar.pal   etiqueta HP y colores de la barra
  battle_interface/textbox.png|bin, textbox1.pal           barra inferior de mensajes

Salida (<out_dir>):
  bg_<terreno>.png        240x112, zona de campo (las 6 filas inferiores las ocupa la caja de texto); incluye plataformas
  healthbox_player.png    128x40 (caja del jugador con barra de EXP), healthbox_opponent.png 128x32
  hpbar_label.png         etiqueta "HP" 16x7 (los colores de la barra salen de healthbar.pal, ver FrlgHpBar)
  textbox.png             240x48 barra inferior

Uso: python3 tools/gba_battle.py <pret_dir> <out_dir>
"""
import struct
import sys
from pathlib import Path

from PIL import Image

TERRAINS = ["grass", "longgrass", "building", "indoor", "cave", "mountain", "pond", "sand", "underwater", "water"]


def load_pal(f: Path) -> list[tuple[int, int, int, int]]:
    v = list(map(int, f.read_text().split()[3:]))
    return [(v[i * 3], v[i * 3 + 1], v[i * 3 + 2], 255) for i in range(len(v) // 3)]


def tile_grid(png: Path) -> list[list[int]]:
    im = Image.open(png)
    px = im.load()
    out = []
    for ty in range(im.height // 8):
        for tx in range(im.width // 8):
            out.append([px[tx * 8 + x, ty * 8 + y] & 0xF for y in range(8) for x in range(8)])
    return out


def entries(f: Path) -> list[int]:
    d = f.read_bytes()
    return list(struct.unpack("<%dH" % (len(d) // 2), d))


def draw_map(tiles, ents, pals, cols, rows, pal_base, w=32, opaque=False) -> Image.Image:
    out = Image.new("RGBA", (cols * 8, rows * 8), (0, 0, 0, 0))
    o = out.load()
    for r in range(rows):
        for c in range(cols):
            e = ents[r * w + c]
            idx, hf, vf, p = e & 0x3FF, (e >> 10) & 1, (e >> 11) & 1, (e >> 12) - pal_base
            if idx >= len(tiles) or not 0 <= p < len(pals):
                continue
            t, colors = tiles[idx], pals[p]
            for y in range(8):
                for x in range(8):
                    ci = t[(7 - y if vf else y) * 8 + (7 - x if hf else x)]
                    if ci or opaque:
                        o[c * 8 + x, r * 8 + y] = colors[ci]
    return out


def terrain(g: Path, out: Path) -> None:
    for t in TERRAINS:
        d = g / "battle_terrain" / t
        pal_file = d / "terrain.pal" if (d / "terrain.pal").exists() else d / "plain.pal"
        cols = load_pal(pal_file)
        pals = [cols[i * 16:(i + 1) * 16] for i in range(len(cols) // 16)]
        img = draw_map(tile_grid(d / "terrain.png"), entries(d / "terrain.bin"), pals, 30, 14, 2, opaque=True)
        img.save(out / f"bg_{t}.png")


def compose_1d(png: Path, pal: list, cols_per_sprite: int) -> Image.Image:
    """Reordena los tiles del PNG (secuencia 1D de sprite) en una rejilla de `cols_per_sprite` tiles de ancho."""
    tiles = tile_grid(png)
    rows = (len(tiles) + cols_per_sprite - 1) // cols_per_sprite
    out = Image.new("RGBA", (cols_per_sprite * 8, rows * 8), (0, 0, 0, 0))
    o = out.load()
    for i, t in enumerate(tiles):
        for y in range(8):
            for x in range(8):
                if t[y * 8 + x]:
                    o[(i % cols_per_sprite) * 8 + x, (i // cols_per_sprite) * 8 + y] = pal[t[y * 8 + x]]
    return out


def interface(g: Path, out: Path) -> None:
    b = g / "battle_interface"
    hb = load_pal(b / "healthbox.pal")
    # cada caja son dos sprites de 64 de ancho: mitad izquierda y mitad derecha
    pl = compose_1d(b / "healthbox_singles_player.png", hb, 8)
    box = Image.new("RGBA", (128, 40), (0, 0, 0, 0))
    box.paste(pl.crop((0, 0, 64, 40)), (0, 0))
    box.paste(pl.crop((0, 64, 64, 104)), (64, 0))
    box.save(out / "healthbox_player.png")
    op = compose_1d(b / "healthbox_singles_opponent.png", hb, 8)
    box = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    box.paste(op.crop((0, 0, 64, 32)), (0, 0))
    box.paste(op.crop((0, 32, 64, 64)), (64, 0))
    box.save(out / "healthbox_opponent.png")
    # elementos de barra: etiqueta HP (en raster) y colores
    hbar = load_pal(b / "healthbar.pal")
    px = Image.open(b / "healthbox_elements.png").load()
    lab = Image.new("RGBA", (16, 7), (0, 0, 0, 0))
    for y in range(7):
        for x in range(16):
            c = px[8 + x, 1 + y] & 0xF
            if c:
                lab.putpixel((x, y), hbar[c])
    lab.save(out / "hpbar_label.png")

    # barra de texto inferior: filas 14-19 del tilemap (240x48)
    tb = draw_map(tile_grid(b / "textbox.png"), entries(b / "textbox.bin")[14 * 32:], [load_pal(b / "textbox1.pal")], 30, 6, 0)
    tb.save(out / "textbox.png")


def main() -> None:
    pret, out_dir = Path(sys.argv[1]), Path(sys.argv[2])
    out_dir.mkdir(parents=True, exist_ok=True)
    g = pret / "graphics"
    terrain(g, out_dir)
    interface(g, out_dir)
    print(f"OK: {len(list(out_dir.glob('*.png')))} PNG en {out_dir}")


if __name__ == "__main__":
    main()
