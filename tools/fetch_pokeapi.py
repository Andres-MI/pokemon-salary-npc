"""Descarga datos oficiales (CSV de PokeAPI) y sprites Gen 5 (Negro/Blanco) para el roster.

Salida:
  data/sources/pokeapi_extract.json   nombres ES, capture_rate, base_exp, growth_rate (solo lo que usamos)
  assets/sprites/pokemon/{front,back}/<id>.png

Requiere haber ejecutado antes tools/build_data.mjs (lee data/species y data/moves.json).
Uso: python3 tools/fetch_pokeapi.py [--skip-sprites]
"""
import csv, io, json, shutil, subprocess, sys, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CSV = "https://raw.githubusercontent.com/PokeAPI/pokeapi/master/data/v2/csv/"
SPRITES_REPO = "https://github.com/PokeAPI/sprites"
SPRITES_DIR = "sprites/pokemon/versions/generation-v/black-white"
CACHE = ROOT / "tools/.cache/sprites"
MOVE_ALIASES = {"visegrip": "vicegrip"}  # id @pkmn -> id PokeAPI
LANG_ES = "7"


def get(url: str) -> bytes:
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read()


def rows(name: str) -> list[dict]:
    return list(csv.DictReader(io.StringIO(get(CSV + name).decode("utf-8"))))


species = [json.loads(p.read_text()) for p in sorted((ROOT / "data/species").glob("*.json"))]
moves = json.loads((ROOT / "data/moves.json").read_text())
nums = {str(s["num"]) for s in species}

sp_rows = {r["id"]: r for r in rows("pokemon_species.csv") if r["id"] in nums}
growth = {r["id"]: r["identifier"].replace("-", "_") for r in rows("growth_rates.csv")}
base_exp = {r["species_id"]: r["base_experience"] for r in rows("pokemon.csv") if r["is_default"] == "1" and r["species_id"] in nums}
sp_names = {r["pokemon_species_id"]: r for r in rows("pokemon_species_names.csv") if r["local_language_id"] == LANG_ES}

move_ids = {r["identifier"].replace("-", ""): r["id"] for r in rows("moves.csv")}
move_names = {r["move_id"]: r["name"] for r in rows("move_names.csv") if r["local_language_id"] == LANG_ES}

out = {"_doc": "Extracto de PokeAPI (github.com/PokeAPI/pokeapi, data/v2/csv). Generado por tools/fetch_pokeapi.py",
       "species": {}, "moves": {}}
missing = []
for s in species:
    n = str(s["num"])
    r = sp_rows.get(n)
    if not r:
        missing.append(f"especie {s['id']}")
        continue
    out["species"][s["id"]] = {
        "name_es": sp_names.get(n, {}).get("name"),
        "genus_es": sp_names.get(n, {}).get("genus"),
        "capture_rate": int(r["capture_rate"]),
        "base_exp": int(base_exp[n]) if base_exp.get(n) else None,
        "growth_rate": growth[r["growth_rate_id"]],
        "base_happiness": int(r["base_happiness"]) if r["base_happiness"] else None,
    }
for mid in sorted(moves):
    pid = move_ids.get(MOVE_ALIASES.get(mid, mid))
    name = move_names.get(pid) if pid else None
    if not name:
        missing.append(f"movimiento {mid}")
    out["moves"][mid] = {"name_es": name}

dst = ROOT / "data/sources/pokeapi_extract.json"
dst.parent.mkdir(parents=True, exist_ok=True)
dst.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n")
print(f"extracto: {len(out['species'])} especies, {len(out['moves'])} movimientos")
if missing:
    print("SIN DATOS:", ", ".join(missing))

if "--skip-sprites" not in sys.argv:
    # Clon parcial (solo la carpeta BW, sin animados ni shiny): evita el rate limit de raw.githubusercontent
    if not (CACHE / ".git").exists():
        subprocess.run(["git", "clone", "-q", "--depth", "1", "--filter=blob:none", "--no-checkout", SPRITES_REPO, str(CACHE)], check=True)
        subprocess.run(["git", "-C", str(CACHE), "sparse-checkout", "set", "--no-cone", f"/{SPRITES_DIR}/*.png", f"/{SPRITES_DIR}/back/*.png"], check=True)
        subprocess.run(["git", "-C", str(CACHE), "checkout", "-q"], check=True)
    src = CACHE / SPRITES_DIR
    count = 0
    for view, sub in (("front", src), ("back", src / "back")):
        d = ROOT / "assets/sprites/pokemon" / view
        d.mkdir(parents=True, exist_ok=True)
        for s in species:
            shutil.copyfile(sub / f"{s['num']}.png", d / f"{s['id']}.png")
            count += 1
    print(f"sprites: {count} (front + back)")
