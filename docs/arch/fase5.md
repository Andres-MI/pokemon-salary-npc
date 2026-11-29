# Arquitectura — Fase 5: el gimnasio

Reglas, números y textos: `docs/specs/fase5-gimnasio.md` (manda en contenido y nombres de datos). Aquí solo **dónde vive**.
GDD: `docs/gdd/05-gimnasio.md`. Continúa `fase3.md`/`fase4.md` (Calendar `day_index`/`slot`, `McSimulation.rng_for`, `BattleState.rental`).

## 1. Responsabilidades y límites
- **Puro** (`RefCounted`/static, en `src/gym/`): estado del gimnasio, validación de equipos, generación de retadores, simulación de
  ayudantes, jornada (cola del líder), economía del gimnasio. Todo RNG = `McSimulation.rng_for(gym.rng_seed, day, salt)`:
  misma semilla+día ⇒ misma cola y mismos resultados simulados (permite reconstruir la jornada al recargar).
- **GameState** sigue siendo el único que toca dinero/reputación/tiempo y emite señales; los modelos devuelven resultados.
- **Nodos**: mostrador del gimnasio (cutscene), combates manuales, menú de gestión, informe, parches visuales del mapa. No deciden reglas.
- Fuera: mudarse de edificio (la API ya recibe `building_id`), Liga/medallas propias, retadores con memoria, despidos por impago.
- Data-driven: el código no nombra tipos, especies, mejoras ni ayudantes; todo es id de `data/`.

## 2. Archivos
```
src/gym/gym_state.gd           class_name GymState         (pura, serializable; vive en PlayerState.gym)
src/gym/gym_rules.gd           class_name GymRules         (static: clasificar y validar equipos; líder y ayudantes)
src/gym/challenger_generator.gd class_name ChallengerGenerator (static: cola del día, determinista)
src/gym/gym_day_sim.gd         class_name GymDaySim        (static: ayudante-vs-retador headless + run_many para balance)
src/gym/gym_day.gd             class_name GymDay           (pura, transitoria: jornada abierta, cola del líder, informe)
src/gym/gym_economy.gd         class_name GymEconomy       (static: cuotas, patrocinio, sueldos, coste de mejoras)
src/gym/gym_script.gd          class_name GymScript        (static: cutscene de la jornada, prefijo "gym:")
src/battle/battle_sim.gd       class_name BattleSim        (static: `duel` extraído de McDuelSim; ambos lo usan)
src/overworld/model/map_patch.gd class_name MapPatch       (static, pura: aplica parches al dict del mapa antes de parse)
src/ui/gym_menu.gd  src/ui/gym_found.gd  src/ui/gym_report.gd   (Overlays)
tools/sim/gym_day.gd           (extends SceneTree; CLI para el agente balance)
data/balance/gym.json  data/gym/challengers.json  data/gym/helpers.json  data/gym/upgrades.json  data/dialogue/gym_es.json
```
Modificados: `PokemonInstance` (`uid`), `PlayerState` (`gym`, `next_uid`), `SaveCodec` (v4), `GameData` (`gym_cfg`, `challenger`,
`helper`, `upgrades_for`), `GameState`, `BattleState` (`gym_n`), `BattleFactory` (`gym`), `BattleOutcome`, `BattleScene`
(`mode:"gym"`), `McDuelSim` (delega en `BattleSim`), `ElegidoSchedule`/`schedule.json` (lugar `gym`), `MapData.load_map`,
`OverworldScene`, `CutsceneRunner`, `PauseMenu`, `DaySummary`, `calendar.json` (`points.gym_day`), `buildings.json`.

## 3. Datos (valores en la spec)
```jsonc
// data/balance/gym.json
{ "open_slots":["manana","tarde"], "fee":0, "heal_between":true, "carry_hp":true, "max_turns":0,
  "challengers":{"base":0,"per_rep":[{"min_reputation":0,"n":0}]}, "helper":{"team_size_delta":0,"level_delta":0},
  "rep":{"helper_win":0,"leader_win":0,"leader_loss":0}, "sponsor":[{"min_reputation":0,"weekly":0}], "salary_weekday":"mon",
  "sim_profiles":{"leader_default":{"pool":{},"level":0}} }
// data/gym/challengers.json: [{ "id":"novato", "weight":1, "sprites":["…"], "name_pool":"gym_names_novato",
//   "pool":{…McTeamBuilder…}, "size":[1,2], "level_delta":[-2,0], "medals":[0,2], "ai":{"base":"typical_player"} }]
// data/gym/helpers.json:   [{ "id":"ayud_a", "sprite":"…", "name":"gym_helper_a", "salary_weekly":0, "max_mons":0 }]
// data/gym/upgrades.json:  {"almazara":[{ "id":"tejado", "cost":0, "requires":[], "name":"gym_upg_tejado",
//   "effects":{"helper_slots":0,"challengers":0,"fee_mult":1.0}, "patch":{"layers":{"over":{"at":[x,y],"rows":["_x_"]}},
//   "signs_remove":[[x,y]], "npcs_add":[…]} }]}          // "_" = conservar casilla
// data/buildings.json: "almazara" gana "gym":{"helper_slots":0}
// data/maps/almazara.json: "gym_spots":{"desk":[x,y],"leader":[x,y],"challenger":[x,y],"helpers":[[x,y],…]}
// data/elegidos/schedule.json: "visits" gana "gym":{… mismo formato que ruta3 …}
```
Save `version: 4`: `player.gym = {founded, building, type, name, rng_seed, leader:[uid], helpers:[{template, mons:[mon]}],
upgrades:[id], stats:{days, challengers, reached_leader, leader_wins, helper_wins, income}, badges_given, today:{day, leader_done:[bool]}}`;
cada mon gana `uid`; `player.next_uid`. `migrate` v3→v4: `gym = {founded:false}`, uids secuenciales en party+box. `validate` exige `gym`.

## 4. API pública
```gdscript
# GymState (pura)
var founded: bool; var building: StringName; var type: StringName; var name: String; var rng_seed: int
var leader: Array[int]; var helpers: Array[Dictionary]; var upgrades: Array[StringName]; var stats: Dictionary
var badges_given: int; var today: Dictionary          # {} si hoy no se abrió
static func found(building: StringName, type: StringName, name: String, seed: int) -> GymState
func helper_slots(db: GameData) -> int                 # edificio + efectos de mejoras
func effect(db: GameData, key: StringName) -> float    # suma/producto de effects de mejoras compradas
func leader_team(p: PlayerState) -> Array[PokemonInstance]   # resuelve uids en party+box; ignora los que falten
func to_dict() -> Dictionary; static func from_dict(d: Dictionary, db: GameData) -> GymState
# GymRules (static, pura). rules = gym_rules.json. Razones = claves de gym_es.json + vars (la UI las formatea)
static func classify(db: GameData, rules: Dictionary, gym_type: StringName, species: StringName, moves: Array[StringName]) -> StringName  # &"type"|&"wildcard"|&"none"
static func validate_entries(db: GameData, rules: Dictionary, gym_type: StringName, entries: Array[Dictionary], max_size: int) -> Dictionary
  # entries [{species, moves}] → {ok: bool, reasons: [{key: StringName, vars: Dictionary}], roles: [StringName]}
static func validate(db: GameData, rules: Dictionary, gym_type: StringName, team: Array[PokemonInstance], max_size: int) -> Dictionary
static func helper_max_size(cfg_gym: Dictionary, leader_limit: int, template: Dictionary) -> int
# ChallengerGenerator (static, pura). Challenger = {id:"d<day>:<i>", kind:&"npc", archetype, name, sprite, medals, specs:[{species, level}], ai}
static func count(cfg_gym: Dictionary, reputation: int, gym: GymState, db: GameData) -> int
static func queue(db: GameData, gym: GymState, cfg_gym: Dictionary, reputation: int, leader_avg: int, day: int) -> Array[Dictionary]
static func enemy_side(db: GameData, ch: Dictionary, rng: RandomNumberGenerator) -> BattleSide   # usado por sim Y por BattleFactory.gym
# BattleSim (static): el antiguo McDuelSim.duel, sin cambios de semántica
static func duel(db: GameData, mine: Array[PokemonInstance], bag: Dictionary, enemy: BattleSide, enemy_ai: BattleAI,
                 my_ai: BattleAI, rng: RandomNumberGenerator, max_turns: int, turns: Array[int] = []) -> StringName
# GymDaySim (static)
static func resolve(db: GameData, gym: GymState, cfg_gym: Dictionary, queue: Array[Dictionary], day: int) -> Array[Dictionary]
  # por retador: {id, beaten_by: int (índice de ayudante, -1 = llega al líder), duels:[{helper, result, turns}]}
  # copias de los mons (to_dict/from_dict); carry_hp del retador entre ayudantes; nivel ayudante = min(nivel, líder+level_delta)
static func run_many(db: GameData, opts: Dictionary) -> Dictionary
  # opts {days, seed, type, reputation, helpers:[template], upgrades:[id], leader_win_rate|profile} → métricas (§6)
# GymDay (pura, transitoria; reconstruible desde gym.today)
var day: int; var queue: Array[Dictionary]; var sim: Array[Dictionary]; var leader_queue: Array[Dictionary]; var leader_done: Array[bool]
static func open(db: GameData, p: PlayerState, cfg_gym: Dictionary, mc_app: Dictionary) -> GymDay  # mc_app {} o visita en "gym"
func next_leader() -> int                              # -1 si no quedan
func record_leader(n: int, won: bool) -> void
func report(db: GameData, gym: GymState, cfg_gym: Dictionary) -> Dictionary
  # {day, challengers, reached, helper_wins, leader_wins, badges, fees, rep, lines:[{key, vars}]}
# GymEconomy (static, pura; usa p.add_money con reason)
static func apply_day(p: PlayerState, report: Dictionary) -> void       # &"gym_fee", stats, badges_given
static func on_new_day(p: PlayerState, db: GameData, day: int) -> Array[Dictionary]   # sueldos y patrocinio: [{kind, amount, paid}]
static func buy_upgrade(p: PlayerState, db: GameData, upgrade_id: StringName) -> bool  # &"gym_upgrade"; requires/coste
static func hire(p: PlayerState, db: GameData, template: StringName) -> bool; static func fire(p: PlayerState, i: int) -> void  # mons → caja
static func hire_candidates(db: GameData, gym: GymState, week: int) -> Array[StringName]  # rng_for(seed, week, &"hire")
# PlayerState: var gym: GymState; var next_uid: int; func assign_to_helper(box_i: int, helper_i: int) -> bool; func unassign(helper_i: int, mon_i: int) -> bool
# MapPatch (static, pura): const KEEP := "_"
static func apply(map_dict: Dictionary, patches: Array[Dictionary]) -> Dictionary     # copia profunda; capas, signs_remove, npcs_add
# MapData: static func load_map(map_id: StringName, patches: Array[Dictionary] = []) -> MapData
# BattleFactory: static func gym(db: GameData, p: PlayerState, day: GymDay, n: int, rng: RandomNumberGenerator) -> BattleEngine
#   npc → ChallengerGenerator.enemy_side; mc → mismo camino que BattleFactory.mc. state.gym_n = n; picked = gym.leader_team
# BattleState: var gym_n: int = -1   → BattleOutcome sin premio/multa; _resume sin defeat_respawn
# GameState (añadidos)
signal gym_changed(); signal gym_day_opened(day: GymDay); signal gym_day_closed(report: Dictionary)
var gym_day: GymDay                                     # transitorio; se reconstruye desde player.gym.today
func found_gym(type: StringName, name: String) -> bool
func gym_availability() -> Dictionary                   # {open: bool, reason: StringName}: franja, ya abierto hoy, equipo inválido
func open_gym_day() -> GymDay; func close_gym_day() -> Dictionary
func gym_map_patches(map_id: StringName) -> Array[Dictionary]
```

## 5. Señales y flujo
- **Fundar**: casero/mostrador con `"script":"gym:desk"` sin `gym.founded` → comando `gym_found` → `GymFound` (tipos de `types.json`,
  nombre con LineEdit y sugerencia del pool) → `GameState.found_gym` → `gym_changed`.
- **Jornada**: `gym:desk` → `GymScript.build(availability, day)`: cerrado → `say reason`. Abierto → `gym_open` (`open_gym_day`:
  `advance_time(&"gym_day")`, cola, `GymDaySim.resolve`, `gym.today` guardado) → `gym_sim_summary` (overlay corto con lo simulado)
  → por cada `leader_queue[n]`: `gym_show{n}` (actor en `gym_spots.challenger`) → `say` → `battle{kind:"gym", n}` → … → `gym_close`
  (`close_gym_day` → `GymEconomy.apply_day` + reputación → `gym_day_closed` → `GymReport`).
- **Combate manual**: `battle{kind:"gym"}` guarda `pending` como `rental_battle`; `SceneRouter.goto(&"battle", {"mode":"gym","n":n})`;
  `apply_battle_outcome` con `gym_n >= 0` → `gym_day.record_leader` (+ `mc_record` si es Elegido/MC). Al volver, `_pending_cmds`
  con prefijo `gym:` regenera `GymScript.build` saltando `leader_done`. Recarga a mitad: `GameState.from_dict` reconstruye
  `gym_day` con `GymDay.open` (determinista) + `today.leader_done`.
- **Elegidos/MC**: `schedule.json` gana visitas en `gym`; `open_gym_day` pasa `mc_appearance(&"gym")`; siempre a la cola del líder
  (nunca simulado). Gimnasio no abierto ese día ⇒ la visita queda `missed` por la lógica existente.
- **Día**: `GameState.sleep()` llama `GymEconomy.on_new_day` por día (como `Economy`); eventos al resumen (`DaySummary`) y `gym.today = {}`.
- **Mapa**: `OverworldScene.load_map` → `MapData.load_map(id, GameState.gym_map_patches(id))`: parches de mejoras compradas en orden
  de `upgrades.json`; `MapBuilder` no cambia. Ayudantes contratados: actores en `gym_spots.helpers` (como `_spawn_npcs`).
  `gym_changed` → recargar el mapa si es el interior (tras comprar una mejora: fundido y `load_map`).
- **Gestión**: `PauseMenu` → "Gimnasio" (solo con `founded`) y comando `gym_menu` en el mostrador → `GymMenu` con pestañas
  Equipo (líder: elige uids de party+caja, muestra `validate().reasons`), Ayudantes (contratar candidatos, despedir, asignar/retirar
  mons de la caja, validación por ayudante), Mejoras (comprar con confirmación). Abrir jornada exige equipos válidos.

## 6. Hook de balance (headless)
`godot --headless -s tools/sim/gym_day.gd -- --days 60 --seed 1 --type fire --rep 0,20,40 --helpers ayud_a,ayud_a --upgrades tejado`
→ `GameData.from_disk()` → `GymDaySim.run_many` → una línea JSON: `{rows:[{rep, challengers_day, reach_leader_rate, helper_win_rate,
income_day, salary_day, sponsor_day, net_day, rep_day}]}`. Equipos de líder/ayudantes sintéticos con `sim_profiles` + `McTeamBuilder`
filtrado por tipo y validados con `GymRules`; combates del líder = probabilidad `--leader_win_rate` o duelo con perfil. Misma
`ChallengerGenerator.enemy_side` y `BattleSim.duel` que el juego. Sin nodos: también desde GUT con `days` pequeño.

## 7. Puro (GUT) vs nodos
Tests: `test_gym_rules` (tipo primario/secundario, comodín por movimiento, máx comodines, mayoría estricta/no estricta, tamaño, razones),
`test_gym_state` (round-trip, `helper_slots`/`effect` con mejoras, `leader_team` ignora uids perdidos), `test_challenger_generator`
(misma seed+día ⇒ misma cola, cantidad por reputación, especies del roster, sin nombres en código), `test_gym_day_sim` (reproducible,
termina, no muta los mons originales, `carry_hp`), `test_gym_day` (cola del líder, MC siempre manual, reconstrucción = original),
`test_gym_economy` (cuotas, sueldo en su día, sin dinero ⇒ evento impagado, mejora con `requires`, despedir devuelve mons a caja),
`test_map_patch` (`_` conserva, solapes en orden, `signs_remove`), `test_battle_factory` (`gym`), `test_battle_outcome` (sin premio),
`test_save_codec` (v3→v4 con uids únicos, v4 round-trip), `test_gym_data_valid` (upgrades con parches dentro del mapa, plantillas con
pools no vacíos, `gym_spots` transitables), `test_mc_duel_sim` intacto tras extraer `BattleSim`.
Nodos (manual): `GymFound`, `GymMenu`, `GymReport`, actores de ayudantes/retador, recarga del interior tras mejora.

## 8. Orden de implementación
**A. Lógica + save + sim**: 1. `uid` + `next_uid` + `SaveCodec` v4. 2. `GymRules` (+ `gym_es.json` claves de razones). 3. `GymState`,
`gym.json`, `GameData` getters. 4. `BattleSim` (extraer de McDuelSim). 5. `challengers.json` + `ChallengerGenerator`. 6. `GymDaySim.resolve`.
7. `GymDay` + `GymEconomy` + `GameState` (found/open/close, sleep, señales). 8. `run_many` + `tools/sim/gym_day.gd` → **el agente
balance ajusta números aquí, antes de B**. 9. `BattleState.gym_n`, `BattleFactory.gym`, `BattleOutcome`.
**B. Mapas/UI/contenido**: 1. `MapPatch` + `load_map(patches)` + `gym_spots`. 2. `GymScript` + comandos `gym_found/gym_open/gym_show/
gym_close/gym_menu` + `mode:"gym"` + reanudación por prefijo. 3. `GymFound`, `GymReport`, `DaySummary`. 4. `GymMenu` + pausa.
5. Visitas `gym` en `schedule.json`. 6. Mejoras, ayudantes, arquetipos y diálogos de la spec.

## 9. Riesgos y alternativas descartadas
- Riesgo: sim y juego divergen → ambos construyen al retador con `ChallengerGenerator.enemy_side` y combaten con `BattleSim.duel`.
- Riesgo: la sim muta mons reales (HP, PP) → siempre copias; test dedicado.
- Riesgo: `_` usado en la leyenda → `test_gym_data_valid` lo prohíbe.
- Riesgo: el jugador suelta/mueve un mon del líder → `leader_team` ignora uids perdidos y `gym_availability` lo detecta.
- Riesgo: jornada larga en móvil → el número de combates manuales lo limita la sim (balance) y `gym_close` admite cerrar antes (qué pasa con los pendientes: spec).
- Descartado: guardar la cola/resultados simulados (se regeneran por semilla+día; el save solo guarda `today.leader_done`).
- Descartado: equipo del líder por índices de party (cambian al reordenar) → `uid` estable.
- Descartado: mapas completos por combinación de mejoras (explosión combinatoria) → parches sobre un mapa base.
- Descartado: `TeamPicker` antes de cada retador (pesado en cola) → alineación fija en `GymMenu`.
- Descartado: autoload `GymWorld` (estado perdido al cargar; vive en `PlayerState` como `McState`).
- Descartado: simular también los combates del líder (pierde la gracia; solo en `run_many` para balance).

## 10. Bloque B implementado (mapas, escenas y UI)
Lo hecho difiere del plan solo en nombres; manda el código.
- **Mapa**: `almazara` 14x10 (`tools/gen_maps.py`), puntos en `gym_spots` (`desk`, `leader`, `challenger`, `door`, `helpers[]`, `wait[]`; `MapData.spot/spots`).
  Mejoras = parches de `data/gym/map_patches.json` (generado por `gen_maps.py`, clave = `visual` de `upgrades.json`; `decoracion` usa `by_family`
  según `config.deco_family`). `MapPatch.apply` (puro) + `MapData.load_map(id, patches)` + `GameState.gym_map_patches(id)`; el battle_bg también
  cambia (`cave` en ruinas, `indoor` con goteras arregladas).
- **Gráficos**: `tools/fetch_frlg.sh` baja también `pewter_gym`; `tools/gen_gym_tiles.py` deriva `assets/ripped/frlg/tilesets/gym_extras.png`
  (charcos, palomas, arena y alfombra/banderines/estatua por familia) de las hojas de Rojo Fuego.
- **Scripts**: `GymScript` (puro) genera las cutscenes `gym:desk`, `gym:day`, `gym:sign`, `gym:helper:<i>` y los actores dinámicos del interior.
  Comandos nuevos en `CutsceneRunner`: `gym_found`, `gym_menu`, `gym_open` (sustituye el resto del script por `GymScript.day`), `gym_vars`,
  `gym_sim_summary`, `gym_show`, `gym_leave`, `gym_close`, `battle {kind:"gym", n}`. Al volver del combate `OverworldScene._resume` regenera
  `GymScript.day(..., after=n)` (empieza por los comentarios del combate recién jugado y salta `leader_done`); los combates se encadenan.
- **Combate**: `BattleScene` `mode:"gym"` (`BattleFactory.gym`); sin premio ni multa; el botiquín del local cura gratis (`GameState.heal_gym_free`).
- **UI** (`src/ui/`): `GymFound` (tipo, equipo, nombre), `GymMenu` (Equipo, Ayudantes, Mejoras, Tipo, Informe), `GymReport` (resumen de ayudantes e
  informe), `GymTeamEditor` (roles y razones de `GymRules`), estado del gimnasio en `PauseMenu` (la lista de botones ahora se desplaza) y líneas de
  gimnasio en `DaySummary`. Textos nuevos en `data/dialogue/gym_ui_es.json`; gag de Sanidad en `data/gym/events.json`.
- **Pruebas**: Opciones de prueba "Firmar almazara ya", "Abrir gimnasio rápido (tipo del inicial)", "Saltar a día de Elegido en el gimnasio"
  (`GameState.debug_*`). Capturas: `tools/screenshot_fase5.gd`.
