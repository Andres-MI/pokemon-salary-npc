# Arquitectura — Fase 4: Elegidos (MC por temporadas)

Reglas, números y textos: `docs/specs/fase4-elegidos.md` (manda en contenido y nombres de datos). Aquí solo **dónde vive**.
GDD: `docs/gdd/07-elegidos.md`. Este doc continúa `fase3.md` (Calendar usa `day_index`/`slot`, franjas `manana/tarde/noche`).

## 1. Responsabilidades y límites
- **Puro** (`RefCounted`/static): estado de temporada, avance diario, agenda, construcción de equipo, dificultad, titulares,
  simulación de duelos. Determinista: todo RNG sale de `McSimulation.rng_for(seed, day, salt)` (mezcla entera propia, **no**
  `hash()` del motor). Cargar y re-simular el mismo día da lo mismo.
- **GameState** sigue siendo el único que avanza el tiempo: en `sleep()` llama a `McSimulation.on_new_day` una vez por día
  pasado (como `Economy.on_new_day`) y emite señales.
- **Nodos**: colocar el MC en el mapa, comando `news` del runner, overlay de historial. No deciden reglas.
- Fuera: MC como retadores del gimnasio (fase gym; la API `appearance_at` ya admite `place:"gym"`), Liga, rivales recurrentes con memoria.
- El código nunca nombra arquetipos ni especies: estrategia de IA y regla de equipo son **ids** que el JSON elige de un registro cerrado.

## 2. Archivos
```
src/league/mc/mc_state.gd         class_name McState        (pura, serializable: seed, temporada, agenda, racha, log, historial)
src/league/mc/mc_simulation.gd    class_name McSimulation   (static: rng_for, start_season, on_new_day, appearance_at, record_battle)
src/league/mc/mc_team_builder.gd  class_name McTeamBuilder  (static: specs de equipo desde arquetipo + roster)
src/league/mc/difficulty_model.gd class_name DifficultyModel(static: nivel objetivo, tamaño, compensación por racha)
src/league/mc/mc_news.gd          class_name McNews         (static: log → titulares)
src/league/mc/mc_script.gd        class_name McScript       (static: entrada de trainer dinámica + cutscene, como TrainerScript)
src/league/mc/mc_duel_sim.gd      class_name McDuelSim      (static: N combates headless con BattleEngine real)
src/battle/ai/mc_ai.gd            class_name McAI extends TrainerAI
src/battle/ai/battle_ai_factory.gd class_name BattleAIFactory (static: id + params → BattleAI)
src/ui/mc_history.gd              (Overlay: temporadas pasadas y actual)
tools/sim/mc_winrate.gd           (extends SceneTree; CLI para el agente balance)
data/mc/<arquetipo>.json  data/balance/mc.json  data/dialogue/mc_es.json  data/dialogue/news_es.json
```
Modificados: `GameData` (`mc(id)`, `mc_ids()`), `PlayerState` (`var mc: McState`), `SaveCodec` (v3), `GameState`, `BattleState`
(`var mc_app: StringName`), `BattleFactory` (`mc`, `rental` con aspirante MC, IA vía factory), `TrainerAI` (umbral virtual),
`ExamShift.start`, `OverworldScene` (spawns), `CutsceneRunner` (`news`, prefijo `mc:`), `OverworldRules` (`kind:"mc"`), `PauseMenu`, `BattleScene`.

## 3. Datos (valores en la spec)
```jsonc
// data/mc/<id>.json — un arquetipo (sin especies: filtros sobre el roster)
{ "id":"speedrunner", "weight":1, "sprite":"red_normal", "name_pool":"mc_names_speedrunner", // claves de mc_es.json
  "weakness":"dlg_mc_debil_speedrunner",                                       // pista para noticias/NPC
  "ai":   {"strategy":"speedrunner", "heal_below":0.0, "items":{}},            // strategy ∈ registro de BattleAIFactory
  "team": {"size":"limit_plus_one", "pick":"fastest",                         // size ∈ limit|limit_plus_one|one; pick ∈ fastest|mono_type|varied|strongest
           "filters":{"min_stat":{"spe":0}, "max_bst":0, "types":[]}, "level_delta":0},
  "texts":{"before":"dlg_mc_antes","defeat":"dlg_mc_derrota","win":"dlg_mc_gana"} }
// data/balance/mc.json
{ "season_days":0, "badges_max":0, "badge_chance_per_day":0.0,
  "appearances":{"per_season":0, "places":[{"kind":"route","map":"ruta3","spot":"mc_r3","slots":["tarde"],"weekdays":[]},
                                          {"kind":"exam","slots":["manana","tarde"]}]},
  "difficulty":{"level_band":[0,0],"level_cap":0,"team_max_over_limit":0,"streak_step":0,"streak_max":0},
  "news":{"log_keep":0,"history_keep":0},
  "sim_profiles":[{"id":"preparado","team":{"size":"limit","pick":"varied","filters":{}},"items":{}}] }
// data/maps/<id>.json: "mc_spots":[{"id":"mc_r3","at":[x,y],"facing":"left","sight":0}]  (solo posición; quién = agenda)
// data/dialogue/news_es.json: {"news_badge":["{mc} gana su medalla {n}.", …], "news_new_mc":[…], "news_beaten":[…]}
```
Save `version: 3`: `player.mc = {seed, season, start_day, mc:{archetype, name, sprite, badges, team_seed},
agenda:[{id, day, slot, kind, map, spot, done, won}], loss_streak, log:[{day, kind, args}], history:[{season, mc, badges, result}]}`.
`migrate` v2→v3 pone `{seed: <derivada de saved_at y class_id>, season: -1}`; `GameState.from_dict/new_game` llama a
`McSimulation.ensure_season` si `season < 0` (la migración es pura y no tiene `GameData`). `validate` exige `mc`.

## 4. API pública
```gdscript
# McSimulation (static, pura). cfg = balance/mc.json
static func rng_for(seed: int, day: int, salt: StringName) -> RandomNumberGenerator
static func ensure_season(s: McState, db: GameData, cfg: Dictionary, today: int) -> Array[Dictionary]   # eventos
static func start_season(s: McState, db: GameData, cfg: Dictionary, start_day: int) -> Dictionary      # nuevo MC + agenda
static func on_new_day(s: McState, db: GameData, cfg: Dictionary, day: int) -> Array[Dictionary]
  # [{kind:&"badge"|&"season_end"|&"new_mc"|&"missed", args}] ; también los añade a s.log (recortado a log_keep)
static func appearance_at(s: McState, day: int, slot: StringName, kind: StringName, map_id: StringName = &"") -> Dictionary  # {} si nada
static func record_battle(s: McState, app_id: StringName, won: bool, cfg: Dictionary) -> Dictionary  # marca done, racha, log
# McState: var seed: int; var season: int; var mc: Dictionary; var agenda: Array[Dictionary]; var loss_streak: int
#          var log: Array[Dictionary]; var history: Array[Dictionary]; func to_dict() -> Dictionary; static func from_dict(d: Dictionary) -> McState
# McTeamBuilder (static, pura): specs, no instancias (testeable sin stats aleatorias)
static func candidates(db: GameData, filters: Dictionary) -> Array[StringName]                 # roster filtrado, orden estable
static func build(db: GameData, team_rule: Dictionary, level: int, size: int, rng: RandomNumberGenerator) -> Array[Dictionary]  # [{species, level}]
static func instantiate(db: GameData, specs: Array[Dictionary], rng: RandomNumberGenerator) -> Array[PokemonInstance]
# DifficultyModel (static, pura)
static func target_level(cfg: Dictionary, party_avg: int, badges: int, loss_streak: int, level_delta: int) -> int
static func team_size(cfg: Dictionary, team_limit: int, size_rule: StringName) -> int
static func next_streak(cfg: Dictionary, streak: int, won: bool) -> int
# BattleAIFactory (static): "typical_player"→TrainerAI (igual que hoy), "wild"→WildAI, resto→McAI
static func make(strategy: StringName, params: Dictionary) -> BattleAI
# TrainerAI: se extrae func _heal_threshold(db: GameData) -> float (devuelve lo de hoy); McAI lo sobreescribe con params.
# McAI: var strategy: StringName; var params: Dictionary; choose_action(...) -> BattleAction  (super() para lo común)
# BattleFactory (añadidos)
static func mc(db: GameData, s: McState, app_id: StringName, full_party: Array[PokemonInstance], picked: Array[PokemonInstance],
               bag: Dictionary, team_limit: int, rng: RandomNumberGenerator) -> BattleEngine   # state.mc_app = app_id
static func mc_enemy_side(db: GameData, s: McState, level: int, team_limit: int, rng: RandomNumberGenerator) -> BattleSide  # compartido con rental y sim
# ExamShift.start(db, cfg_exam, rng, mc_app: Dictionary = {})  → si hay cita de examen, aspirante = {elegido:true, mc_app, name, sprite}
# McScript (static): entry = {id:"mc:<app>", sprite, at, facing, sight, before, defeat, app}
static func entry(s: McState, app: Dictionary, spot: Dictionary, db: GameData) -> Dictionary
static func build(entry: Dictionary, steps: int, alert: bool = true) -> Array   # TrainerScript.build + battle{kind:"mc", app}
# McNews (static, pura): texts = news_es.json
static func headlines(s: McState, texts: Dictionary, limit: int) -> PackedStringArray     # más reciente primero, variante por rng_for
# McDuelSim (static, pura salvo GameData)
static func player_team(db: GameData, profile: Dictionary, level: int, limit: int, rng: RandomNumberGenerator) -> Array[PokemonInstance]
static func duel(db: GameData, player: Array[PokemonInstance], bag: Dictionary, enemy: BattleSide, ai: BattleAI,
                 rng: RandomNumberGenerator, max_turns: int) -> StringName      # &"win" | &"lose" | &"timeout"
static func run(db: GameData, opts: Dictionary) -> Dictionary
  # opts {n, seed, archetypes[], levels[], limit, streak, badges, profile}; → {rows:[{archetype, level, wins, losses, timeouts, avg_turns}]}
# GameState (añadidos)
signal mc_events(events: Array)        # tras sleep / ensure_season
signal mc_changed()                    # tras record_battle
func mc_appearance(kind: StringName, map_id: StringName = &"") -> Dictionary   # usa día/franja actuales
func mc_record(app_id: StringName, won: bool) -> void
```

## 5. Señales y flujo
- **Día**: `GameState.sleep()` → por cada día `McSimulation.on_new_day` → `mc_events`. `DaySummary` puede mostrar 1 titular.
  Fin de temporada: el MC va a `history`, `start_season` sortea arquetipo (`weight`), nombre y agenda con `rng_for(seed, start_day, &"season")`.
- **Ruta**: `OverworldScene.load_map` → por cada `mc_spot` del mapa, `GameState.mc_appearance(&"route", map.id)`; si coincide el
  `spot` y `!done`, `McScript.entry()` se añade a una **copia** de `map.trainers` (Sight/StepResolver/actor sin cambios). También al
  `slot_changed` (re-spawn como `refresh_npcs`). Cutscene: `McScript.build`; `pending.script = "mc:<app>"` y `_pending_cmds`
  la regenera por prefijo (como `exam:`). Comando `battle{kind:"mc", app}` → `start_trainer_battle(trainer, {"mode":"mc","app":…})`
  → TeamPicker → `BattleScene._make_engine` → `BattleFactory.mc`. Equipo con `rng_for(seed, mc.team_seed, app)`: reintentar = mismo equipo.
- **Resultado**: `apply_battle_outcome` con `state.mc_app` → `mc_record` (racha vía `DifficultyModel.next_streak`, `done`, log) →
  `mc_changed`. Reputación/gag por `OverworldRules` con `kind:"mc"` (sustituye a `elegido`; flags `elegido_*` siguen para Fase 2).
- **Examen**: `GameState.begin_shift` pasa `mc_appearance(&"exam")` a `ExamShift.start`; sin cita no hay Elegido (desaparece
  `elegido_chance`, el sprite fijo de `exam.json:elegido` y su `level_delta`). `BattleFactory.rental` con `aspirant.mc_app` usa
  `mc_enemy_side` + `BattleAIFactory`; sigue siendo `rental` (sin dinero/exp). `finish_shift` → `mc_record`.
- **Noticias**: comando de runner `news{limit}` → `McNews.headlines` → `say`. TV/tablón = NPC o cartel con `"script":"news"`;
  NPC de pueblo con línea condicionada por `if_mc_badges{n, goto}` (comando puro nuevo en `CutsceneQueue`, lee `player.mc`).
- **Historial**: `PauseMenu` → "Elegidos" → `McHistory` (lee `player.mc.history` + temporada actual; medallas, resultado contra ti).

## 6. Hook de balance (headless)
`godot --headless -s tools/sim/mc_winrate.gd -- --n 500 --seed 1 --archetypes all --levels 10,20,30 --limit 3 --streak 0`
→ `GameData.from_disk()` (sin autoloads) → `McDuelSim.run` → JSON por stdout (una línea) y `quit()`. Jugador: `sim_profiles` con
`McTeamBuilder` + `TrainerAI` en el bando 0; cambios forzados al siguiente vivo; tope de turnos. El MC: el mismo `mc_enemy_side`
y `BattleAIFactory` que el juego, así lo medido es lo jugado. Cero nodos: también se llama desde GUT con `n` pequeño.

## 7. Puro (GUT) vs nodos
Tests: `test_mc_simulation` (misma seed+día → mismo resultado; N días seguidos == día a día; temporada termina en `season_days`;
medallas ≤ `badges_max`; agenda dentro de la temporada y en franjas/días permitidos; `appearance_at`; `record_battle`),
`test_mc_state` (round-trip), `test_mc_team_builder` (tamaño por regla, filtros, `mono_type` un tipo, sin repetidos, roster
vacío → error claro), `test_difficulty_model` (banda, tope, racha baja nivel y se resetea al ganar), `test_battle_ai_factory`
(`typical_player` = TrainerAI de siempre), `test_mc_ai` (sin curas si `heal_below` 0), `test_battle_factory` (`mc`, `rental` con
MC), `test_exam_shift` (Elegido solo con cita), `test_mc_news` (plantillas, orden, límite), `test_mc_script`, `test_mc_duel_sim`
(seed fija reproducible, termina siempre), `test_save_codec` (v2→v3, v3 round-trip), `test_mc_data_valid` (cada `data/mc` tiene
estrategia/regla del registro, sprite y textos existen, `candidates` no vacío), `test_maps_valid` (`mc_spots` transitables).
Nodos (manual): spawn/despawn en mapa, comando `news`, `McHistory`, pausa.

## 8. Orden de implementación
**A. Lógica + save + sim**: 1. `data/balance/mc.json`, 2 arquetipos de prueba, `GameData.mc`. 2. `McState` + `rng_for` + `SaveCodec` v3.
3. `DifficultyModel`. 4. `McTeamBuilder`. 5. `BattleAIFactory`, `_heal_threshold`, `McAI`. 6. `BattleFactory.mc/mc_enemy_side`,
`BattleState.mc_app`. 7. `McSimulation` (temporada, días, agenda, record). 8. `GameState` (sleep, señales, `mc_record`). 9. `McDuelSim`
+ `tools/sim/mc_winrate.gd` → **el agente balance ajusta números aquí, antes de B**. 10. `McNews`. 11. `ExamShift`/`rental` con MC.
**B. Mapas/UI/contenido**: 1. `mc_spots` + spawn dinámico + `McScript` + prefijo `mc:`. 2. `BattleScene` `mode:"mc"` + TeamPicker.
3. `OverworldRules kind:"mc"` + gags. 4. Comando `news`, `if_mc_badges`, tablón/TV en Ruta 3 y Ayuntamiento. 5. `McHistory` + pausa.
6. Resto de arquetipos, nombres y diálogos de la spec.

## 9. Riesgos y alternativas descartadas
- Riesgo: `hash()`/`randi` cambian entre versiones → semilla con mezcla entera propia; test con valores fijos.
- Riesgo: filtros del arquetipo dejan el roster vacío al cambiar a criaturas propias → `test_mc_data_valid` + fallback a roster entero con aviso.
- Riesgo: cita perdida (no fuiste ese día/franja) → `on_new_day` la marca `missed` y genera titular; nunca bloquea.
- Riesgo: recargar en mitad del combate MC → `pending` regenera por prefijo; el equipo se reconstruye igual por semilla.
- Riesgo: sim y juego divergen → comparten `mc_enemy_side` y `BattleAIFactory`; prohibido construir el rival en otro sitio.
- Descartado: autoload `McWorld` (el estado se perdería al cargar; vive en `PlayerState` como `Calendar`).
- Descartado: simular combates MC-vs-gimnasios fuera de escena (las medallas son una tirada por día; barato y legible).
- Descartado: guardar los equipos del MC como `PokemonInstance` (se regeneran por semilla; el save no crece).
- Descartado: escribir MC fijos en cada `data/maps` (la agenda decide quién y cuándo; el mapa solo da el sitio).
- Descartado: subclase de IA por arquetipo en código (la estrategia es un id + params en JSON; pocas variantes en `McAI`).
- Descartado: simulador en Python aparte (duplicaría el motor; el headless de Godot usa el real).
