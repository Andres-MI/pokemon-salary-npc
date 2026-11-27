"""Convierte tilesets de pret/pokefirered (formato GBA) a hojas PNG de metatiles 16x16.

Formato de origen (por tileset de pret):
  tiles.png         tiles 8x8 indexados (4bpp), 16 por fila
  palettes/NN.pal   paletas JASC-PAL de 16 colores (índice 0 = transparente)
  metatiles.bin     por metatile 8 u16 (4 capa inferior + 4 capa superior, orden TL TR BL BR)
                    bits: 0-9 tile, 10 hflip, 11 vflip, 12-15 paleta
FRLG: primario = tiles/metatiles 0-639 y paletas 0-6; secundario = desde 640 y paletas 7-12.

Salida: <out>/<primario>+<secundario>.png con TODOS los metatiles (primario + secundario),
16 por fila; el metatile N está en (N % 16, N // 16). Capas inferior y superior compuestas.

Uso: python3 tools/gba_tiles.py <pret_dir> <out_dir> <primario> <secundario> [<secundario>...]
"""
import struct
import sys
from pathlib import Path

from PIL import Image

NUM_PRIMARY = 640
PALS_PRIMARY = 7
COLS = 16


def load_pals(d: Path) -> list[list[tuple[int, int, int, int]]]:
    pals = []
    for i in range(16):
        f = d / "palettes" / f"{i:02}.pal"
        cols = [(0, 0, 0, 0)] * 16
        if f.exists():
            lines = f.read_text().split()
            vals = list(map(int, lines[3:3 + 48]))
            cols = [(vals[j * 3], vals[j * 3 + 1], vals[j * 3 + 2], 255) for j in range(16)]
        pals.append(cols)
    return pals


def load_tiles(d: Path) -> list[list[int]]:
    im = Image.open(d / "tiles.png")
    w, h = im.size
    px = im.load()
    tiles = []
    for ty in range(h // 8):
        for tx in range(w // 8):
            tiles.append([px[tx * 8 + x, ty * 8 + y] & 0xF for y in range(8) for x in range(8)])
    return tiles


def load_metatiles(d: Path) -> list[tuple[int, ...]]:
    data = (d / "metatiles.bin").read_bytes()
    return [struct.unpack_from("<8H", data, i) for i in range(0, len(data), 16)]


def render(primary: Path, secondary: Path) -> Image.Image:
    tiles = load_tiles(primary)[:NUM_PRIMARY]
    tiles += [[0] * 64] * (NUM_PRIMARY - len(tiles))
    tiles += load_tiles(secondary)
    p_pals, s_pals = load_pals(primary), load_pals(secondary)
    pals = p_pals[:PALS_PRIMARY] + s_pals[PALS_PRIMARY:]
    metas = load_metatiles(primary)[:NUM_PRIMARY]
    metas += [(0,) * 8] * (NUM_PRIMARY - len(metas))
    metas += load_metatiles(secondary)
    rows = (len(metas) + COLS - 1) // COLS
    out = Image.new("RGBA", (COLS * 16, rows * 16), (0, 0, 0, 0))
    opx = out.load()
    for n, meta in enumerate(metas):
        mx, my = (n % COLS) * 16, (n // COLS) * 16
        for k, entry in enumerate(meta):  # 0-3 inferior, 4-7 superior
            idx, hf, vf, pal = entry & 0x3FF, (entry >> 10) & 1, (entry >> 11) & 1, entry >> 12
            if idx >= len(tiles):
                continue
            q = k % 4
            ox, oy = mx + (q % 2) * 8, my + (q // 2) * 8
            t, colors = tiles[idx], pals[pal]
            for y in range(8):
                for x in range(8):
                    c = t[(7 - y if vf else y) * 8 + (7 - x if hf else x)]
                    if c:  # 0 = transparente
                        opx[ox + x, oy + y] = colors[c]
    return out


def main() -> None:
    pret, out_dir, prim, *secs = sys.argv[1:]
    pret_p, out_p = Path(pret), Path(out_dir)
    out_p.mkdir(parents=True, exist_ok=True)
    pdir = pret_p / "data/tilesets/primary" / prim
    for s in secs:
        img = render(pdir, pret_p / "data/tilesets/secondary" / s)
        dst = out_p / f"{prim}+{s}.png"
        img.save(dst)
        print(dst, img.size)


if __name__ == "__main__":
    main()
