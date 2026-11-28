#!/usr/bin/env bash
# Descarga tilesets y sprites de mapa oficiales de Rojo Fuego (pret/pokefirered) y los convierte a PNG.
# Uso: bash tools/fetch_frlg.sh   (requiere git y python3 con Pillow)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="$ROOT/tools/.cache/pokefirered"
OUT="$ROOT/assets/ripped/frlg"
SECONDARY_OUT=(pallet_town viridian_city cave)
SECONDARY_IN=(pokemon_center mart generic_building_1 lab school pewter_gym)
if [ ! -d "$CACHE/.git" ]; then
  git clone -q --depth 1 --filter=blob:none --no-checkout https://github.com/pret/pokefirered "$CACHE"
fi
# layouts: los usa tools/gen_maps.py para importar los interiores (casa, Centro, tienda, ayuntamiento = laboratorio, sala de examen = escuela)
PATHS=('/data/tilesets/primary/' '/graphics/object_events/pics/people/' '/data/layouts/layouts.json' '/data/layouts/PalletTown_PlayersHouse_1F/' '/data/layouts/PokemonCenter_1F/' '/data/layouts/Mart/' '/data/layouts/PalletTown_ProfessorOaksLab/' '/data/layouts/ViridianCity_School/' '/data/layouts/PalletTown_PlayersHouse_2F/' '/data/layouts/PalletTown/' '/data/layouts/ViridianCity/' '/graphics/battle_terrain/' '/graphics/battle_interface/')
for s in "${SECONDARY_OUT[@]}" "${SECONDARY_IN[@]}"; do PATHS+=("/data/tilesets/secondary/$s/"); done
git -C "$CACHE" sparse-checkout set --no-cone "${PATHS[@]}"
git -C "$CACHE" checkout -q
python3 "$ROOT/tools/gba_tiles.py" "$CACHE" "$OUT/tilesets" general "${SECONDARY_OUT[@]}"
python3 "$ROOT/tools/gba_tiles.py" "$CACHE" "$OUT/tilesets" building "${SECONDARY_IN[@]}"
python3 "$ROOT/tools/gba_battle.py" "$CACHE" "$OUT/battle"
mkdir -p "$OUT/people"
cp "$CACHE"/graphics/object_events/pics/people/*.png "$OUT/people/"
echo "OK: $(ls "$OUT/tilesets" | wc -l) hojas de metatiles, $(ls "$OUT/people" | wc -l) sprites de personaje, $(ls "$OUT/battle" | wc -l) gráficos de combate"
