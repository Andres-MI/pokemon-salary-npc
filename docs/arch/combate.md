# Arquitectura — Fase 1: combate y captura (prototipo jugable)

Alcance: título → clase+género → inicial → hub "Ruta 3" (salvaje, entrenador de prueba con límite 2,
Centro Pokémon de pago, ver equipo) → combates singles con captura, Poké Ball/Poción, exp, aprender
movimientos y evolución por nivel. Sin overworld ni guardado (pero `GameState` serializable).
Números y fórmulas: `docs/specs/fase1-combate-captura.md`. Aquí solo **dónde viven**.

## 1. Responsabilidades y límites
- **Core** (autoloads): cargar datos, estado del jugador, navegar entre escenas. Nada de reglas de combate.
- **Modelo de combate puro** (`RefCounted`): estado, resolución de turnos, fórmulas, efectos, IA.
  No toca nodos, ni autoloads, ni texto final. Devuelve **eventos**.
- **UI**: reproduce eventos en orden, recoge input, llama al modelo. No calcula nada.
- Fuera: overworld, guardado a disco, dobles, habilidades, objetos equipados, clima, IVs/EVs/naturalezas.

## 2. Archivos y API pública
```
src/core/data_db.gd        autoload DataDB    (envuelve GameData)
src/core/game_data.gd      class_name GameData      (pura: diccionarios cargados; construible desde fixtures)
src/core/game_state.gd     autoload GameState
src/core/player_state.gd   class_name PlayerState   (pura, serializable)
src/core/scene_router.gd   autoload SceneRouter
src/battle/model/  pokemon_instance.gd  battle_state.gd  battle_action.gd  battle_event.gd  battle_engine.gd
src/battle/calc/   stat_calc.gd  damage_calc.gd  capture_calc.gd  exp_calc.gd  type_chart.gd
src/battle/effects/ move_effect_resolver.gd  status_rules.gd
src/battle/ai/     battle_ai.gd  wild_ai.gd  trainer_ai.gd
src/battle/progression.gd   class_name Progression (exp, level-up, learnset, evolución)
src/battle/battle_factory.gd class_name BattleFactory (salvaje desde encounters, entrenador desde trainers)
src/economy/pokecenter.gd   class_name PokeCenter  (coste de curar; pura)
src/battle/ui/ battle_scene.tscn/.gd  event_player.gd  battle_text.gd  move_menu / bag_menu / party_menu
src/ui/ title.tscn  class_select.tscn  starter_select.tscn  hub.tscn  team_view.tscn  team_picker.tscn
```
Firmas (todas tipadas; `Dictionary` = fila JSON tal cual):
```gdscript
# DataDB (autoload): carga perezosa, cachea por id. Expone el GameData para inyectarlo en lógica pura.
var data: GameData
func species(id: StringName) -> Dictionary
func move(id: StringName) -> Dictionary
func item(id: StringName) -> Dictionary
func classes() -> Array[Dictionary]
func encounters(zone: StringName) -> Dictionary
func trainer(id: StringName) -> Dictionary
func balance(file: StringName) -> Dictionary       # data/balance/<file>.json

# GameData (pura): misma API que arriba; DataDB delega. Tests: GameData.from_dicts({...}).
static func from_dicts(d: Dictionary) -> GameData
func type_multiplier(atk_type: StringName, def_types: Array[StringName]) -> float

# PokemonInstance (pura)
var species_id: StringName; var level: int; var exp: int; var gender: StringName
var stats: Dictionary          # hp/atk/def/spa/spd/spe calculados por StatCalc
var hp: int; var status: StringName   # &"" | par brn psn tox slp frz
var status_counter: int        # turnos de sueño / contador de tox
var moves: Array[MoveSlot]     # MoveSlot { id: StringName, pp: int, max_pp: int }, máx 4
static func create(db: GameData, species_id: StringName, level: int, rng: RandomNumberGenerator) -> PokemonInstance
func recalc_stats(db: GameData) -> void    # conserva el daño recibido
func is_fainted() -> bool
func heal_full() -> void                   # PS, PP y estado
func to_dict() -> Dictionary; static func from_dict(d: Dictionary) -> PokemonInstance

# BattleAction (pura): kind FIGHT|ITEM|SWITCH|RUN + move_index / item_id / target_index / party_index
static func fight(i: int) -> BattleAction   # idem item(), switch_to(), run()

# BattleEvent (pura): type (enum) + data Dictionary. Sin texto: claves + parámetros.
enum Type { MESSAGE, SEND_OUT, MOVE_USED, DAMAGE, HEAL, MISS, EFFECTIVENESS, CRIT, STATUS_SET,
            STATUS_CURED, VOLATILE, STAT_STAGE, FAINT, ITEM_USED, CAPTURE_SHAKE, CAPTURE_RESULT,
            RUN_RESULT, EXP_GAIN, LEVEL_UP, MOVE_LEARNED, MOVE_LEARN_PROMPT, EVOLUTION_READY,
            SWITCH_REQUIRED, BATTLE_END }
var type: Type; var data: Dictionary   # p.ej. DAMAGE {side, hp_before, hp_after, max_hp}

# BattleState (pura): 2 BattleSide {party: Array[PokemonInstance], active: int, stages: Dictionary,
#   volatiles: Dictionary (confusion, flinch...)}, is_wild, turn, outcome (NONE|WIN|LOSE|RUN|CAPTURED)

# BattleEngine (pura)
func _init(db: GameData, state: BattleState, rng: RandomNumberGenerator) -> void
func start() -> Array[BattleEvent]                        # SEND_OUT inicial
func legal_actions(side: int) -> Array[BattleAction]
func resolve_turn(player: BattleAction, enemy: BattleAction) -> Array[BattleEvent]
func resolve_forced_switch(side: int, party_index: int) -> Array[BattleEvent]
func is_over() -> bool

# Calculadoras (static, puras). Constantes en data/balance/battle.json, pasadas como Dictionary.
StatCalc.compute(base: Dictionary, level: int, cfg: Dictionary) -> Dictionary
StatCalc.stage_multiplier(stat: StringName, stage: int, cfg: Dictionary) -> float
DamageCalc.compute(ctx: DamageContext, rng: RandomNumberGenerator) -> DamageResult  # {damage, crit, effectiveness}
CaptureCalc.shake_checks(target: PokemonInstance, catch_rate: int, ball_bonus: float,
                         cfg: Dictionary, rng: RandomNumberGenerator) -> int   # 0..4 (4 = capturado)
ExpCalc.exp_for_level(growth_rate: StringName, level: int) -> int
ExpCalc.exp_gain(defeated: PokemonInstance, base_exp: int, is_trainer: bool, cfg: Dictionary) -> int

# MoveEffectResolver (pura): aplica los campos de moves.json (status, volatile_status, boosts,
# self_boosts, secondary, drain, recoil, heal, multihit, fixed_damage). Un handler por campo, no por movimiento.
func apply(move: Dictionary, user: BattlerRef, target: BattlerRef, damage_dealt: int) -> Array[BattleEvent]
# StatusRules (pura): can_act(), end_of_turn(), inmunidades por tipo; todo parametrizado.

# IA (estrategia)
class BattleAI: func choose_action(state: BattleState, side: int, db: GameData, rng: RandomNumberGenerator) -> BattleAction
WildAI extends BattleAI      # movimiento aleatorio con PP
TrainerAI extends BattleAI   # "jugador típico": prefiere más daño esperado/efectivo; pesos en balance

# Progression (pura)
static func apply_exp(p: PokemonInstance, amount: int, db: GameData) -> Array[BattleEvent]
static func learn_move(p: PokemonInstance, move_id: StringName, replace_slot: int, db: GameData) -> void  # -1 = no aprender
static func pending_evolution(p: PokemonInstance, db: GameData) -> StringName   # &"" si ninguna
static func evolve(p: PokemonInstance, to: StringName, db: GameData) -> void

# GameState (autoload) envuelve PlayerState: class_id, gender, money, bag {item_id: qty},
# party: Array[PokemonInstance] (máx 6), box: Array[PokemonInstance], reputation
func add_money(delta: int) -> bool          # false si no alcanza
func add_item(id: StringName, qty: int) -> void; func use_item(id: StringName) -> bool
func add_pokemon(p: PokemonInstance) -> void   # equipo o, si lleno, caja
func trainer_team_limit() -> int               # por reputación, tabla en data/balance/team_limits.json
func to_dict() -> Dictionary; func from_dict(d: Dictionary) -> void

# SceneRouter (autoload): change_scene_to_file + paso de argumentos
func goto(scene: StringName, args: Dictionary = {}) -> void   # ids -> rutas en un const Dictionary
func take_args() -> Dictionary
```

## 3. Datos
Consume tal cual: `data/species/<id>.json` (types, base_stats, catch_rate, base_exp, growth_rate,
learnset_level, evolutions[method="level"]), `data/moves.json` (campos de efecto listados arriba),
`data/types.json` (`chart[atk][def]`), `data/classes.json` (`starters`, `name.m/f`). Nuevos:
```jsonc
// data/items.json
{ "pokeball": {"name_es":"Poké Ball","kind":"ball","ball_bonus":1.0,"price":0},
  "potion":   {"name_es":"Poción","kind":"heal_hp","amount":0,"price":0} }
// data/encounters/route3.json
{ "zone":"route3", "slots":[{"species":"pidgey","weight":0,"min_level":0,"max_level":0}] }
// data/trainers/route3_test.json
{ "id":"route3_test","class":"gambler","name_es":"…","party":[{"species":"rattata","level":0}],
  "reward_money":0, "ai":"trainer" }
// data/balance/battle.json  (constantes de StatCalc/DamageCalc/CaptureCalc/ExpCalc/StatusRules/TrainerAI)
// data/balance/team_limits.json  {"by_reputation":[[0,2],[20,3],[40,4],[60,5],[80,6]]}
// data/balance/economy.json      {"start_money":0,"pokecenter":{...},"start_bag":{...}}
// data/dialogue/battle_es.json   {"move_used":"¡{user} usó {move}!", ...}  claves de BattleEvent
```
Los `0` los fija la spec. Las tablas de crecimiento de exp viven en `exp_calc.gd` como fórmulas por
`growth_rate` (son estándar, no contenido).

## 4. Señales y conexiones
- `GameState`: `money_changed(total: int)`, `party_changed()`, `bag_changed()`.
- `EventPlayer` (nodo hijo de BattleScene): `play(events: Array[BattleEvent])`; señales
  `event_started(e: BattleEvent)`, `queue_finished()`, `prompt_requested(e: BattleEvent)` (MOVE_LEARN_PROMPT,
  SWITCH_REQUIRED). Las animaciones de barra de PS y textos esperan a input/timer antes del siguiente evento.
- `BattleScene`: `battle_finished(outcome: int)`. Al terminar aplica efectos fuera del combate
  (dinero, capturado → `GameState.add_pokemon`, evoluciones pendientes) y `SceneRouter.goto(&"hub")`.
- Flujo de un turno: menú → `BattleAction` → `ai.choose_action()` → `engine.resolve_turn()` →
  `EventPlayer.play()` → `queue_finished` → menú o fin.
- El engine recibe copias de referencia de los `PokemonInstance` del jugador: PS/PP/estado/exp persisten.
- Hub: buscar salvaje = `BattleFactory.wild(db, "route3", rng)`; entrenador = TeamPicker (elige
  `GameState.trainer_team_limit()`) → `BattleFactory.trainer(db, "route3_test", picked, rng)`.
- Centro: `PokeCenter.cost(party, cfg) -> int` → `GameState.add_money(-cost)` → `heal_full()`.

## 5. Puro (GUT, `tests/unit/`) vs nodos
Puro y testeado con `GameData.from_dicts()` y `RandomNumberGenerator` con `seed` fija:
`test_stat_calc`, `test_damage_calc` (tipos, STAB, crítico, inmunidad), `test_capture_calc`,
`test_exp_calc`, `test_type_chart`, `test_status_rules`, `test_move_effect_resolver` (un caso por campo),
`test_battle_engine` (orden por prioridad/velocidad, faint, cambio forzado, huida, captura, fin; se
comprueba la **secuencia de tipos de evento**), `test_progression` (level-up, learnset, prompt con 4
movimientos, evolución), `test_ai`, `test_player_state` (round-trip `to_dict/from_dict`, dinero, mochila),
`test_pokecenter`, `test_battle_factory`. Un test de humo carga los JSON reales vía DataDB.
Depende de nodos (prueba manual): autoloads, EventPlayer, todas las escenas, `BattleText`.

## 6. Orden de implementación
**A. Lógica pura + tests** (cada paso con su test antes de seguir)
1. `GameData` + `DataDB` (carga perezosa) + `type_chart`.  2. `StatCalc`, `ExpCalc`.
3. `PokemonInstance` (create con learnset, to/from_dict).  4. `BattleEvent`, `BattleAction`, `BattleState`.
5. `DamageCalc`.  6. `StatusRules` + `MoveEffectResolver`.  7. `BattleEngine` (luchar, faint, cambio, huir).
8. Objetos en combate + `CaptureCalc`.  9. `Progression`.  10. `WildAI`, `TrainerAI`.
11. `PlayerState`/`GameState`, `PokeCenter`, `BattleFactory`, JSON nuevos (items, encounters, trainers, balance).
**B. Escenas/UI** (256×192, botones grandes ≥ 32 px de alto, `nearest`)
1. `SceneRouter` + `title`.  2. `class_select` (clase + género) → `starter_select`.  3. `hub` + `team_view`.
4. `battle_scene` con `EventPlayer` y `BattleText`, solo luchar.  5. Menús mochila y equipo, captura.
6. Prompts de aprender movimiento y evolución.  7. `team_picker` + entrenador de prueba.  8. Centro Pokémon.

## 7. Riesgos y alternativas descartadas
- Riesgo: efectos raros de moves.json sin handler → el resolver los ignora y registra `push_warning`; restringir learnsets de fase 1 si molesta.
- Riesgo: eventos demasiado finos complican la UI → mantener el enum corto; MESSAGE como comodín.
- Riesgo: mutar PokemonInstance compartidos → solo el engine y Progression mutan; la UI solo lee.
- Descartado: lógica de combate en nodos/escenas (no testeable, acopla UI).
- Descartado: señales emitidas por el engine en lugar de lista de eventos (orden y tests más frágiles).
- Descartado: clase GDScript por movimiento (rompe data-driven; 1 handler por campo basta).
- Descartado: `Resource` .tres para especies (el pipeline ya genera JSON).
- Descartado: SceneRouter con transiciones/stack; basta `change_scene_to_file` + args.

## Reconciliación con la spec (manda la spec)
- Nombres de datos: los de `docs/specs/fase1-combate-captura.md` (`encounters/ruta3_prueba.json`,
  `trainers/elegido_prueba.json`, `balance/battle.json`, `balance/exp_curves.json`, `items.json`).
  `economy.json` no se crea: dinero inicial, centro y multas viven en `balance/battle.json` como dice la spec.
- Límite de equipo: NO crear `team_limits.json`/`team_limit.json`; usar el existente
  `data/gym_rules.json` → `team_size_by_reputation` (`min_reputation`, `team_size`).
- Las PREGUNTAS de la spec se aceptan con su valor por defecto.
