"""Genera una página HTML con el mapa de Hesperia y las tablas de encuentros (para revisión de diseño).

Entrada: docs/design/encuentros_hesperia.json + data/species/*.json + sprites de combate.
Salida:  <out>/index.html y <out>/sprites/<id>.png (copias de los sprites usados)
Uso: python3 tools/build_region_page.py <out_dir> [--embed]
"""
import base64
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
out = Path(sys.argv[1])
EMBED = "--embed" in sys.argv  # sprites dentro del HTML (un solo archivo)
(out / "sprites").mkdir(parents=True, exist_ok=True)

region = json.loads((ROOT / "docs/design/encuentros_hesperia.json").read_text())
types_es = json.loads((ROOT / "data/dialogue/ui_es.json").read_text())["types"]

used = set()
for z in region["zones"]:
    for k in ("dia", "noche"):
        for e in z.get("encounters", {}).get(k, []):
            used.add(e["species"])
    for e in z.get("fishing", []) or []:
        used.add(e["species"])

species = {}
for sid in sorted(used):
    f = ROOT / "data/species" / f"{sid}.json"
    if not f.exists():
        print("AVISO: especie desconocida", sid)
        continue
    s = json.loads(f.read_text())
    species[sid] = {"n": s["name_es"], "t": s["types"]}
    if EMBED:
        species[sid]["img"] = "data:image/png;base64," + base64.b64encode(
            (ROOT / "assets/sprites/pokemon/front" / f"{sid}.png").read_bytes()).decode()
        continue
    shutil.copyfile(ROOT / "assets/sprites/pokemon/front" / f"{sid}.png", out / "sprites" / f"{sid}.png")

data = json.dumps({"region": region, "species": species, "types_es": types_es}, ensure_ascii=False, separators=(",", ":"))
tpl = (ROOT / "tools/region_page_template.html").read_text()
(out / "index.html").write_text(tpl.replace("/*__DATA__*/null", data))
print(f"OK: {len(region['zones'])} zonas, {len(species)} especies -> {out}")
