# Reutilizar Ruta 3 para otro juego

Guía para arrancar un juego de Pokémon nuevo a partir de este repo, en otra conversación de Claude Code.
Ruta 3 es **data-driven** (el código no nombra especies, mapas ni clases), así que motor, datos y gráficos
sirven tal cual. Lo que hay que hacer es **quitar los sistemas propios de Ruta 3** y **rehacer el contenido**.

## 1. Crear el repo nuevo

1. Mergea en `develop` todo lo que quieras llevarte.
2. En GitHub, en este repo: *Settings → Template repository* (marcar).
3. *Use this template → Create a new repository* → **privado** (contiene gráficos de Nintendo).
4. Abre una conversación nueva de Claude Code con el repo nuevo y pásale este archivo (`docs/REUSO.md`).

## 2. Qué se queda (motor reutilizable)

| Módulo | Ruta | Qué hace |
|---|---|---|
| Combate | `src/battle/` (`calc/`, `effects/`, `model/`, `ai/battle_ai.gd`, `wild_ai.gd`, `trainer_ai.gd`, `battle_engine.gd`, `progression.gd`, `battle_messages.gd`, `battle_sim.gd`) | Daño Gen 5, estados, captura Gen 3/4, EXP y curvas, aprender movimientos, evoluciones, IA, simulación headless |
| UI de combate | `src/battle/ui/` | Pantalla estilo Rojo Fuego: fondos por terreno, cajas de PS/EXP, menús con flecha, táctil |
| Núcleo | `src/core/` | `DataDB`/`GameData` (carga de `data/`), `GameState`/`PlayerState`, `SaveSystem`/`SaveCodec` (versión + migraciones), `Calendar`, `SceneRouter` |
| Economía básica | `src/economy/` (`ledger.gd`, `shop.gd`, `pokecenter.gd`, `item_use.gd`) | Dinero con motivo (Ledger), tienda, Centro, objetos |
| Mundo | `src/overworld/` | Mapas JSON con leyenda → TileMapLayer, movimiento por casillas, puertas, NPC, entrenadores con visión, encuentros por franja, cutscenes (`CutsceneQueue`), día/noche |
| Interfaz | `src/ui/` (theme, `ui_kit.gd`, `screen.gd`, `overlay.gd`, `dialogue_box.gd`, `pause_menu.gd`, `bag`, `pc`, `team_*`, `shop_menu.gd`, `touch_controls.gd`, `title`, `class_select`, `starter_select`, `move_learn_dialog`, `evolution_dialog`, `debug_options`) | Pantallas y menús 512×384, táctil y teclado |
| Datos | `data/species/`, `data/moves.json`, `data/types.json`, `data/roster.json`, `data/sources/`, `data/items.json`, `data/characters.json`, `data/maps/legend.json`, `data/balance/battle.json`, `data/balance/exp_curves.json` | 194 especies con datos oficiales y nombres en español, movimientos, tabla de 18 tipos |
| Gráficos | `assets/sprites/pokemon/` (Gen 5), `assets/ripped/frlg/` (tiles, personajes, combate), `assets/fonts/` | Ver `CREDITS.md` |
| Herramientas | `tools/build_data.mjs`, `fetch_pokeapi.py`, `gba_tiles.py`, `gba_battle.py`, `fetch_frlg.sh`, `gen_maps.py`, `make_theme.gd`, `screenshot.gd`, `setup_input.gd`, `build_region_page.py` | Datos, conversión de gráficos de pret, mapas, capturas, atlas |
| Infra | `.github/workflows/ci.yml`, `export_presets.cfg`, `addons/gut/`, `.claude/agents/`, `CLAUDE.md` | CI con tests y builds web/Android/Windows/Linux/macOS, agentes Sonnet/Haiku |

## 3. Qué se quita (propio de Ruta 3)

| Sistema | Archivos propios |
|---|---|
| Gimnasio | `src/gym/`, `data/gym/`, `src/ui/gym_*.gd`, `data/dialogue/gym*_es.json` |
| Elegidos y MC | `src/league/mc/`, `src/battle/ai/mc_ai.gd`, `battle_ai_factory.gd` (simplificar), `data/mc/`, `data/elegidos/`, `src/ui/mc_board.gd`, `data/dialogue/elegidos*_es.json` |
| Funcionario y examen | `src/economy/exam/`, `src/ui/exam_overlay.gd`, `data/exam/`, `data/rental/`, `data/dialogue/exam_es.json`, `fase3_es.json` |
| Alquiler y ahorro | `src/economy/economy.gd`, `rent_contract.gd`, `src/ui/savings_bar.gd`, `data/buildings.json`, `data/balance/economy.json` |
| Contenido | `data/maps/*.json` (salvo `legend.json`), `data/encounters/`, `data/trainers/`, `data/shops/`, `data/classes.json`, `data/gym_rules.json`, `data/dialogue/overworld_es.json`, `docs/gdd/`, `docs/specs/`, `docs/arch/`, `docs/design/`, `tools/sim/` (salvo lo genérico), `tools/gen_gym_tiles.py`, `tools/screenshot_fase*.gd` |

### Acoplamientos a limpiar (no basta con borrar carpetas)
Estos archivos compartidos llaman a los sistemas de arriba; hay que quitar esas ramas con cuidado:
- `src/core/game_state.gd`, `player_state.gd`, `save_codec.gd`, `game_data.gd`: campos y funciones de gym, mc, exam, rent.
  **Empezar el save del nuevo juego en versión 1** (sin migraciones de Ruta 3).
- `src/battle/battle_factory.gd`, `battle_outcome.gd`, `model/battle_state.gd`, `battle_sim.gd`, `ui/battle_scene.gd`:
  modos `rental`, `mc`, `gym` (dejar `wild` y `trainer`).
- `src/overworld/overworld.gd`, `cutscene_runner.gd`, `model/map_data.gd`, `model/overworld_rules.gd`:
  comandos `exam_*`, `rent*`, `mc_*`, `gym*`, `civil_*`, prefijos `exam:`/`mc:`/`gym:`.
- `src/ui/pause_menu.gd`, `day_summary.gd`, `debug_options.gd`, `team_picker.gd`: entradas de gimnasio, Elegidos, ahorro.
- `src/economy/ledger.gd`: motivos (`exam`, `rent`...) — dejar los genéricos.

Procedimiento recomendado: **un sistema cada vez** (gimnasio → MC → examen → alquiler), ejecutando GUT tras cada uno
y borrando los tests de lo que se quita. Así siempre hay un estado verde al que volver.

## 4. Cambios obligatorios de identidad

- `project.godot`: `config/name` y descripción (si no, las partidas de ambos juegos comparten carpeta `user://`).
- `export_presets.cfg`: `package/unique_name="com.andresmi.ruta3"` → otro (si no, **el APK nuevo reemplaza a Ruta 3** en el móvil);
  también `application/bundle_identifier` (macOS) y `product_name` (Windows).
- `CLAUDE.md`: reescribir la descripción del juego; **conservar** las reglas (data-driven, lectura mínima de docs, gitflow,
  agentes y modelos, `Co-Authored-By: Claude`, tono sin romper la cuarta pared si aplica).
- `README.md` y `CREDITS.md`.
- `.claude/agents/narrativa.md`: tono del juego nuevo.

## 5. Prompt sugerido para la nueva conversación

> Este repo es una copia de mi juego "Ruta 3" (Godot 4.7). Quiero hacer un juego nuevo de Pokémon reutilizando
> motor, datos y gráficos. Sigue `docs/REUSO.md`: quita los sistemas propios de Ruta 3 uno a uno con los tests
> en verde, cambia la identidad del proyecto (nombre y package de Android) y reescribe CLAUDE.md conservando
> sus reglas. Usa agentes Sonnet/Haiku para ahorrar tokens. Después discutimos trama y mecánicas: [tu idea].

## 6. Si los dos juegos siguen vivos

Los arreglos del motor no se propagan solos. Si se mantienen ambos a largo plazo, extraer el motor
(`src/battle`, `src/overworld`, `src/core` genérico, `src/ui` base, `tools/`) a un repo compartido usado
como addon de Godot o submódulo git. Hasta entonces, copiar a mano los arreglos importantes.
