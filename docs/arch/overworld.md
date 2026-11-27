# Arquitectura — Fase 2: overworld (andar por el mapa)

Contenido (mapas, NPC, textos, precios, reputación): `docs/specs/fase2-overworld.md`. Aquí solo **dónde vive**.
Si la spec contradice este doc en nombres de datos o en contenido, manda la spec.

## 1. Responsabilidades y límites
- **Modelo puro** (`RefCounted`, sin nodos ni autoloads): parseo/validación de mapas, rejilla de colisión y ocupación,
  visión de entrenadores, qué pasa al pisar una casilla, tirada de encuentro, cola de cutscene, estado del mundo y guardado.
- **Nodos**: construir TileMapLayers, actores animados, cámara, caja de diálogo, menús, táctil. No deciden reglas.
- El overworld **no** guarda estado propio: todo lo persistente vive en `WorldState` (dentro de `PlayerState`).
  Cada vez que se entra en la escena se reconstruye desde ahí (tras combate, menú, carga).
- Fuera: música, clima, día/noche, surf, bicicleta, puzles, NPC con rutas largas, autotiles/terrains de Godot.

## 2. Resolución 512×384 y migración de la UI de fase 1
- `project.godot`: viewport 512×384, override 1024×768, `stretch canvas_items`, `aspect keep`, filtro `nearest` (sin cambios).
- Overworld: tiles 16 px, `Camera2D` hija del jugador, `zoom = 2` → se ven 16×12 casillas. `limit_*` = tamaño del mapa en px;
  si el mapa es menor que la vista, se desactivan límites y se centra la cámara en el mapa.
  Diálogo, menús y táctil van en `CanvasLayer` a resolución nativa 512×384 (no sufren el zoom).
- UI fase 1, en dos pasos: (1) mecánico: `UITheme.S := 2`; `FONT_SIZE 10→20`, `FONT_SMALL 8→16`, `UIKit.BTN_H 24→48`,
  márgenes/bordes ×S. Las pantallas `Screen` ya usan anclas FULL_RECT + `VBoxContainer`: funcionan solas.
  (2) `battle_scene.gd` tiene posiciones fijas: reescribir `_build_ui()` con anclas (campo arriba, panel inferior con
  `PRESET_BOTTOM_WIDE`, menús en `GridContainer`). Sprites de combate 80→160 px; `HPBar` y `BattleInfoBox` ×S.
  Prohibido añadir nuevos `position = Vector2(...)` absolutos en UI.

## 3. Archivos
```
src/core/world_state.gd        class_name WorldState   (pura, serializable; campo `world` de PlayerState)
src/core/save_codec.gd         class_name SaveCodec    (pura: versión, migraciones, validación)
src/core/save_system.gd        autoload SaveSystem     (lee/escribe user://save.json)
src/overworld/model/  dir.gd  map_data.gd  map_grid.gd  sight.gd  encounter_check.gd  step_resolver.gd  cutscene_queue.gd
src/overworld/build/  tileset_factory.gd  map_builder.gd  char_frames.gd
src/overworld/overworld.tscn/.gd   OverworldScene (raíz: mapa, actores, cámara, CanvasLayer UI)
src/overworld/actor.gd  player_controller.gd  npc_behavior.gd  cutscene_runner.gd
src/ui/dialogue_box.gd  pause_menu.gd  shop.tscn/.gd  touch_controls.gd
data/maps/legend.json  data/maps/<map_id>.json  data/dialogue/<map_id>_es.json  data/balance/overworld.json
```
`MapGrid`, no `GridMap`: `GridMap` ya es una clase 3D de Godot.

## 4. Formato de mapas (texto, lo escribe un agente)
`data/maps/legend.json` (compartida, generada por `tools/gen_maps.py`). Pack gráfico = **hojas de metatiles 16×16 de Rojo Fuego**
(`assets/ripped/frlg/tilesets/`, 16 por fila: metatile N = columna `N % 16`, fila `N // 16`). `root` = carpeta de las hojas; `tilesets`
= clave → PNG. Todas las hojas (exterior e interior) son fuentes del mismo `TileSet`: el «tileset por mapa» lo elige cada entrada con
`ts`. Una entrada se describe con `LegendEntry`: `"tile": N` (un metatile), `"tiles": [[N,…],…]` (sello de metatiles sueltos, `-1` =
hueco, tamaño = el de la matriz) o el formato antiguo `"atlas":[col,fila]` + `"size"`. `solid`, `open` (casillas transitables del
sello, `[dx,dy]`), `under` (carácter de suelo que se pinta debajo) y `tall_grass` como siempre.
```jsonc
{ "root": "res://assets/ripped/frlg/tilesets/",
  "tilesets": { "ext": "general+pallet_town.png", "pc": "building+pokemon_center.png", "mart": "building+mart.png" },
  "chars": { ",": {"ts":"ext","tile":8},                                  // hierba (relleno)
             "#": {"ts":"ext","tile":13,"under":",","tall_grass":true},  // hierba alta → encuentro
             "T": {"ts":"ext","tiles":[[14,15],[38,39]],"solid":true} } }
```
Los interiores se importan de los layouts de pret con su colisión (un carácter automático por pareja metatile+sólido).
`data/maps/<id>.json`:
```jsonc
{ "id":"pueblo", "name_es":"Pueblo", "encounter_zone":"", "outdoor":true, "fill":",",
  "layers": { "ground": [",,,,====,,,", "..."],          // una string por fila, todas de igual ancho
              "over":   ["T.....H...", "..."] },          // ' ' o '.' = vacío; dibujada encima de ground
  "warps":   [{"at":[6,4],"to":"casa","to_at":[3,6],"facing":"up"}],         // la celda del warp es transitable
  "npcs":    [{"id":"vecina","sprite":"OldWoman","at":[4,8],"facing":"down","behavior":"look_around",
               "talk":"vecina_hola","script":"","hide_if_flag":""}],
  "trainers":[{"id":"r3_t1","trainer":"elegido_prueba","sprite":"NinjaBlue","at":[9,3],"facing":"left","sight":4,
               "before":"r3_t1_antes","after":"r3_t1_despues"}],             // derrotado = flag "trainer:<id>"
  "signs":   [{"at":[5,5],"text":"cartel_pueblo"}],
  "items":   [{"id":"r3_pocion","at":[2,2],"item":"potion","qty":1}],       // recogido = flag "item:<map>:<id>"
  "triggers":[{"rect":[0,10,3,1],"script":"elegido_intro","if_not_flag":"met_elegido"}],
  "scripts": {"elegido_intro":[{"cmd":"say","text":"elegido_1","who":"elegido"},{"cmd":"battle","trainer":"elegido_prueba"},
                               {"cmd":"set_flag","flag":"met_elegido"}]} }
```
Comandos de script: `say{text,who?}`, `ask{text,options[],goto[]}`, `move{who,path:"UULL"}`, `face{who,dir}`, `wait{s}`,
`battle{trainer}`, `set_flag{flag}`, `if_flag{flag,goto}`, `goto{label}`, `label{name}`, `give_item{item,qty}`,
`money{delta}`, `reputation{delta}`, `heal`, `shop{shop}`, `pc`, `warp{to,to_at,facing}`, `hide{who}`. `who` = `player` o id de NPC.

**Leyenda inicial** (estimada a ojo sobre los PNG; todo lo marcado `?` lo **verifica godot-dev** con una escena de depuración
`src/overworld/debug/atlas_preview.tscn` que pinta el PNG con rejilla y coords):
| char | uso | ts | atlas / size | notas |
|---|---|---|---|---|
| `,` | hierba | field | [1,4] | centro del bloque 3×3 verde claro (filas 3-5); alternativa plana [3,3] |
| `;` | hierba oscura | field | [1,7] | bloque verde oscuro (filas 6-8) |
| `=` | camino tierra | field | [1,1] | centro del bloque naranja; bordes = resto del 3×3 [0..2,0..2] (`a`..`h` si hacen falta) |
| `#` | hierba alta | nature | [0,10]? | matas pequeñas fila 10 (x 0-112); alternativas [1..6,10]? |
| `~` | agua | water | [1,7]? solid | estanque con borde verde (filas 6-8); bordes = 3×3 [0..2,6..8]? |
| `T` | árbol | nature | [0,0]? size [2,2] solid | fila superior de árboles redondos; grandes 3×3 en filas 18-20? |
| `H` | casa | house | [0,0] size [4,3] solid | tejado naranja; puerta = fila 3 del sello, columna 1-2? (warp encima) |
| `C` | Centro | house | [12,0]? size [4,3] solid | tejado rojo |
| `S` | Tienda | house | [16,0]? size [4,3] solid | fachada con rótulo |
| `_` | suelo interior | water | [1,13]? | tablones de madera (filas 12-16, cols 0-3) |
| `W` | pared interior | house | [18,5]? solid | muro de madera; si no cuadra, usar `floor` marrón oscuro |
| `X` | límite invisible | — | — solid | sin tile; bordes de mapa y mostradores |
Tilesets (px → casillas): Field 80×240 (5×15), Nature 384×336 (24×21), House 528×368 (33×23),
Floor 352×416 (22×26, alternativa para caminos/arena), Water 448×272 (28×17).

## 5. Sprites de personaje
El formato de hoja vive en `data/characters.json` (`root`, `frame_size` 16×32, `fps`, `idle` y `walk` = fotogramas por dirección, `mirror`
= direcciones obtenidas reflejando otra: derecha = izquierda). Hojas de Rojo Fuego en `assets/ripped/frlg/people/<nombre>.png`
(tira horizontal; si la hoja es más baja que `frame_size`, p. ej. 16×16, se usa su alto). Los pies quedan en la casilla: el sprite se
sube `alto - 16` px (`meta "offset"` del `SpriteFrames`). Hojas sin fotogramas de andar (mom, nurse…) caminan sin animar.
`CharFrames.build(path) -> SpriteFrames` (cacheado por ruta): `idle_<dir>` y `walk_<dir>`; `CharFrames.sprite_path(nombre)`,
`layout(tex_size, def)`, `frame_rect(indice, frame)` y `frames_for(def, dir, andando, n)` son puras. El jugador usa el sprite de su
clase/género (`sprite.m/f` en `classes.json`). `OverworldScene.actors` ordena por Y (sprites altos solapan bien).

## 6. API pública (firmas)
```gdscript
# Dir (pura, static): enum D { DOWN, UP, LEFT, RIGHT }; static func vec(d: D) -> Vector2i; static func from_name(s: String) -> D
# MapData (pura)
static func parse(d: Dictionary, legend: Dictionary) -> MapData
var id: StringName; var size: Vector2i; var errors: PackedStringArray   # filas desiguales, char sin leyenda, warp fuera
func tile_at(layer: StringName, cell: Vector2i) -> Dictionary          # entrada de leyenda o {}
func is_solid(cell: Vector2i) -> bool; func is_tall_grass(cell: Vector2i) -> bool
func warp_at(cell: Vector2i) -> Dictionary; func sign_at(cell: Vector2i) -> Dictionary; func triggers_at(cell: Vector2i) -> Array[Dictionary]
# MapGrid (pura): colisión + ocupación
func _init(map: MapData) -> void
func can_enter(cell: Vector2i) -> bool                  # dentro, no sólida, no ocupada
func occupant(cell: Vector2i) -> StringName; func place(id: StringName, cell: Vector2i) -> void
func move(id: StringName, to: Vector2i) -> bool;  func remove(id: StringName) -> void
# Sight (pura)
static func spotter(grid: MapGrid, trainers: Array[Dictionary], player: Vector2i, world: WorldState) -> Dictionary
# EncounterCheck (pura): cfg = balance/overworld.json
static func roll(cfg: Dictionary, rng: RandomNumberGenerator) -> bool
# StepResolver (pura): orden fijo warp > trigger > visión de entrenador > hierba alta
enum Kind { NONE, WARP, SCRIPT, TRAINER, ENCOUNTER }
static func resolve(map: MapData, grid: MapGrid, world: WorldState, cell: Vector2i, cfg: Dictionary,
                    rng: RandomNumberGenerator) -> Dictionary       # {kind: Kind, ...datos}
# CutsceneQueue (pura): resuelve flags/goto/label/set_flag; devuelve los comandos que necesitan nodos
func _init(cmds: Array, world: WorldState, start: int = 0) -> void
func next() -> Dictionary          # {} al terminar; var index: int (para reanudar)
# WorldState (pura)
var map_id: StringName; var cell: Vector2i; var facing: int; var flags: Dictionary   # String -> true
var respawn: Dictionary            # {map, cell} último Centro; var steps: int; var play_time_s: float
var pending: Dictionary            # {map, script, index} cutscene a reanudar tras combate
func has_flag(f: String) -> bool; func set_flag(f: String) -> void
func to_dict() -> Dictionary; static func from_dict(d: Dictionary) -> WorldState
# SaveCodec (pura)
const VERSION := 1
static func encode(player: PlayerState) -> Dictionary; static func migrate(d: Dictionary) -> Dictionary  # v_n → v_n+1
static func validate(d: Dictionary) -> PackedStringArray
# SaveSystem (autoload)
func has_save() -> bool; func save_game() -> bool; func load_game() -> bool; func delete_save() -> void
# GameState (añadidos): var world: WorldState (alias de player.world); func add_reputation(delta: int) -> void
# SceneRouter (añadidos): args {"return_to": StringName}; func go_back(fallback: StringName) -> void
# Nodos
MapBuilder.build(map: MapData, legend: Dictionary, parent: Node2D) -> void     # crea TileMapLayer "ground" y "over"
TilesetFactory.get_tileset(legend: Dictionary) -> TileSet   # 1 TileSetAtlasSource por PNG, crea tiles bajo demanda; cacheado
Actor (Node2D): var actor_id: StringName; var cell: Vector2i; var facing: Dir.D
  func step(d: Dir.D, run: bool) -> void; func face(d: Dir.D) -> void; func walk_path(path: String) -> void
DialogueBox: func say(lines: PackedStringArray) -> void; func ask(text: String, options: PackedStringArray) -> int  # con await
CutsceneRunner: func run(cmds: Array, start: int = 0) -> void
```

## 7. Señales y flujo
- `Actor.step_finished(cell: Vector2i)`, `Actor.turned(d)`. Movimiento: input → si la dirección difiere, solo gira
  (toque corto) → `grid.can_enter()` → `grid.move()` (reserva al empezar) → `Tween` 16 px (`walk_s`/`run_s` de
  `balance/overworld.json`) → `step_finished` → `StepResolver.resolve()` → OverworldScene actúa. Input bloqueado durante tween/cutscene.
- Interacción (A): casilla de enfrente → NPC (gira hacia el jugador, `talk` o `script`) / cartel / objeto (`give_item` + flag).
- Visión: tras cada paso del jugador y al cargar mapa; el entrenador muestra "!", camina hasta la casilla adyacente,
  `say before` y `battle`. Mismo camino que un script → `CutsceneRunner`.
- `CutsceneRunner.finished`, `DialogueBox.closed`, `PauseMenu.closed`, `GameState.reputation_changed(v: int)`,
  `GameState.flag_changed(flag: String)`, `SaveSystem.saved(ok: bool)`.
- **Combate**: el runner guarda `world.cell/facing` y `world.pending = {map, script, index+1}` →
  `SceneRouter.goto(&"battle", {mode, trainer_id|zone, "return_to": &"overworld"})`. `BattleScene` termina en
  `SceneRouter.go_back(&"hub")`. Al volver, `OverworldScene._ready()` reconstruye el mapa desde `GameState.world`; si
  `pending` existe y no se perdió, reanuda la cutscene; si se perdió → `pending` = {}, warp a `respawn`, `heal`.
  `trainer:<id>` se marca en `BattleOutcome`/runner solo con WIN. Encuentro salvaje: igual sin `pending`.
- NPC: no persisten su posición; vuelven a su `at` al recargar. Solo persisten flags.

## 8. Diálogos
`data/dialogue/<map_id>_es.json`: `{ "vecina_hola": ["Línea 1.", "Línea 2 con {player}."] }` (string o array). Se busca en
el del mapa actual y luego en `common_es.json`. Placeholders `{player} {money} {item}` con la misma función que usa
`UIKit.msg`. `DialogueBox`: panel inferior anclado (`PRESET_BOTTOM_WIDE`, 2 líneas), texto letra a letra, A avanza/acelera.

## 9. Menú de pausa, Tienda, Centro, PC
- `PauseMenu` (overlay en el `CanvasLayer`, botón Menú): Equipo, Mochila, Guardar, Opciones, Volver al título.
  Equipo/Mochila/Opciones reutilizan `team_view`/`bag`/`debug_options` vía `SceneRouter.goto(x, {"return_to": &"overworld"})`;
  esas pantallas cambian su "atrás" a `SceneRouter.go_back(&"hub")`. Guardar llama a `SaveSystem.save_game()` y confirma.
- Centro: NPC con `script` → `heal` (usa `GameState.visit_center()`) y fija `world.respawn`. PC: comando `pc` → pantalla `pc`.
- Tienda: `src/ui/shop.tscn` (lista + cantidad); compra pura en `src/economy/shop.gd` `static func buy(p: PlayerState,
  item_id: StringName, qty: int, price: int) -> bool`. Catálogo/precios en datos según la spec.
- `hub` queda como pantalla de depuración (accesible desde `debug_options`). Nueva partida: starter → `overworld` (casa).

## 10. Guardado
`user://save.json`: `{"version":1, "saved_at":<unix>, "player":{class_id, gender, money, bag, party, box, reputation,
"world":{map_id, cell:[x,y], facing, flags, respawn, steps, play_time_s}}}`. No se guarda `pending` (se guarda solo fuera
de cutscene). Escritura a `save.tmp` + `rename` (no corromper). Al cargar: `migrate` → `validate` → si falla, aviso y no carga.
Título: "Continuar" solo si `has_save()`.

## 11. Entrada
InputMap en `project.godot`: `move_up/down/left/right` (flechas, WASD), `a` (Z, Espacio), `b` (X, Retroceso),
`menu` (Enter, C), `run` (Shift; en táctil = mantener B). Añadir Z a `ui_accept` y X a `ui_cancel` y quitar los
`keycode` fijos de `Screen`. `TouchControls` (CanvasLayer 10): `TouchScreenButton` con `action` asignada (cruceta 4 botones,
A, B, Menú) → generan las mismas acciones. Visible si `DisplayServer.is_touchscreen_available()` u opción de depuración.

## 12. Puro (GUT) vs nodos
Tests `tests/unit/`: `test_map_data` (parseo, errores), `test_map_grid` (bordes, sólidos, ocupación, warp transitable),
`test_sight` (alcance, bloqueo, derrotado no ve), `test_encounter_check` (seed fija), `test_step_resolver` (prioridades),
`test_cutscene_queue` (flags, goto, reanudar por índice), `test_world_state` y `test_save_codec` (round-trip, versión,
migración, corrupto), `test_char_frames` (rects), `test_shop`, y **`test_maps_valid`**: carga todos los `data/maps` reales,
`errors` vacío, warps a mapas existentes y celdas destino transitables, textos referenciados existen.
Nodos (prueba manual): MapBuilder, TilesetFactory, Actor, cámara, DialogueBox, menús, táctil, SaveSystem (I/O).

## 13. Orden de implementación
**A. Núcleo** (cada paso con su test): 1. Resolución 512×384 + migración UI (paso mecánico, luego `battle_scene`).
2. `Dir`, `MapData`, `MapGrid`, legend + `atlas_preview` para fijar coords. 3. `TilesetFactory` + `MapBuilder` + un mapa de
prueba. 4. `CharFrames`, `Actor`, `PlayerController`, cámara. 5. `StepResolver` (warps, hierba → combate y vuelta).
6. `WorldState` en `PlayerState`, `SaveCodec`, `SaveSystem`, "Continuar". 7. InputMap.
**B. Contenido**: 1. `DialogueBox` + carteles + NPC. 2. `CutsceneQueue/Runner`. 3. Entrenadores con visión + Elegido.
4. Objetos. 5. `PauseMenu` + `go_back`. 6. Centro, PC, Tienda. 7. Mapas de la spec (casa, pueblo, Ruta 3). 8. `TouchControls`. 9. Reputación.

## 14. Riesgos y alternativas descartadas
- Riesgo: coords de atlas estimadas → `atlas_preview` antes de escribir mapas; la leyenda es el único sitio a corregir.
- Riesgo: rehacer la escena tras cada combate pierde estado efímero (NPC movidos) → aceptado; lo importante va en flags.
- Riesgo: la migración a 512×384 rompe pantallas de fase 1 → paso mecánico ×2 primero, revisión visual de cada pantalla.
- Riesgo: crear TileSet en runtime en web es lento → cachear por sesión; mapas pequeños.
- Descartado: mapas en `.tscn` pintados en el editor (un agente no los escribe bien como texto).
- Descartado: Tiled/LDtk + plugin importador (dependencia extra para un proyecto de una persona).
- Descartado: terrains/autotile de Godot (opacos en JSON); bordes como caracteres explícitos.
- Descartado: física (`CharacterBody2D`) para colisiones; la rejilla es determinista y testeable.
- Descartado: combate como hijo del overworld sin cambiar de escena (más acoplamiento; el guardado ya obliga a reconstruir).
- Descartado: plugin de diálogos (Dialogic); un JSON por mapa y una cola de comandos bastan.

## 15. Notas de implementación del bloque B (manda el código)
- Flags: `defeated:<id>` (entrenador/Elegido), `item:<mapa>:<id>`, `got_start_kit`, `met_union`, `free_movement`, `elegido_met`,
  `elegido_beaten`, `elegido_loss_rep`. Reglas puras en `OverworldRules` (reputación, derrotado, regreso tras perder).
- Entrenadores: entrada de mapa `{id, trainer, sprite, at, facing, sight, before, defeat, after}`; su cutscene la genera `TrainerScript`.
  El Elegido es un `trigger` + script con `battle {trainer, id, kind:"elegido"}`; NPC con `hide_if_flag` / `show_if_flag`.
- Comandos extra de script: `alert`, `approach`, `start_kit`, `if_won`, `if_lost` (resueltos por `CutsceneQueue`); `ask {text, yes, no}` usa una página `?`.
- Combate desde el overworld: `world.pending` guarda mapa/script/índice y el comando `battle`; `GameState.apply_battle_outcome` deja
  `world.last_battle`; al volver `OverworldScene._resume()` aplica reputación, reanuda la cutscene y, si se perdió, `defeat_respawn()`.
- `new_game` ya no da dinero ni mochila: los entrega la madre (`start_kit`). Mapas generados por `tools/gen_maps.py` (editables a mano).
- `hub` eliminado; las pantallas de fase 1 vuelven con `SceneRouter.go_back(&"overworld")`.
- Táctil: opción `TouchControls.force_visible` en Opciones de prueba (no se guarda).
