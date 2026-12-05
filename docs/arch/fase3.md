# Arquitectura — Fase 3: economía, calendario y trabajo de funcionario

Reglas y números: `docs/specs/fase3-economia-calendario.md` (manda en contenido y nombres de datos). Aquí solo **dónde vive**.

## 1. Responsabilidades y límites
- **Puro** (`RefCounted`): calendario, libro de cuentas, alquiler, meta de ahorro, generador de examen, turno de trabajo, pago.
  Todo cuelga de `PlayerState` (raíz del save) y recibe `cfg: Dictionary` y `RandomNumberGenerator` inyectados.
- **GameState** (autoload) es el único que avanza el tiempo y **emite** señales; los modelos puros devuelven resultados.
- **Nodos**: tinte, overlay de examen, resumen del día, cabecera del menú de pausa. No deciden reglas.
- Fuera: reloj en tiempo real, eventos por fecha, Elegidos en segundo plano (fase futura; el calendario ya da `day`).

## 2. Archivos
```
src/core/calendar.gd            class_name Calendar      (pura; NO autoload: vive en PlayerState)
src/economy/ledger.gd           class_name Ledger        (pura: movimientos del día abierto)
src/economy/rent_contract.gd    class_name RentContract  (pura, serializable)
src/economy/economy.gd          class_name Economy       (static: alquiler al cambiar de día, meta de ahorro)
src/economy/exam/exam_quiz.gd   class_name ExamQuiz      (static: genera preguntas desde types.json)
src/economy/exam/exam_shift.gd  class_name ExamShift     (pura: estado del turno + pago)
src/economy/exam/exam_script.gd class_name ExamScript    (static: genera la cutscene del turno, como TrainerScript)
src/overworld/day_tint.gd       class_name DayTint       (CanvasModulate)
src/ui/exam_overlay.gd  day_summary.gd  savings_bar.gd   (overlays en el CanvasLayer del overworld)
data/balance/calendar.json  data/balance/economy.json  data/balance/exam.json  data/dialogue/calendar_es.json
```
Modificados: `PlayerState`, `GameState`, `SaveCodec`, `BattleState`, `BattleEngine`, `BattleOutcome`, `BattleFactory`,
`BattleScene._make_engine`, `PokeCenter.visit`, `Shop.buy`, `EncounterCheck`, `MapData`, `CutsceneQueue/Runner`,
`OverworldScene`, `Interaction`, `PauseMenu`.

## 3. Datos (los valores los fija la spec)
```jsonc
// data/balance/calendar.json — ids en inglés; nombres visibles en dialogue/calendar_es.json
{ "periods": [{"id":"morning","points":0},{"id":"afternoon","points":0},{"id":"night","points":0}],
  "weekdays": ["mon","tue","wed","thu","fri","sat","sun"],
  "seasons": [{"id":"spring","days":0}, …],
  "start": {"day":0,"period":"morning"},
  "costs": {"battle":0,"map_change":0,"work_shift":0},      // puntos; "sleep" = siempre a la mañana siguiente
  "night_rollover": false,                                    // true: la noche pasa sola al día siguiente
  "tint": {"morning":"#ffffffff","afternoon":"#…","night":"#…"} }
// data/balance/economy.json
{ "contracts": {"almazara": {"weekly":0,"due_weekday":"mon","deposit":0}},
  "goals": [{"id":"almazara","target":0,"until_flag":"almazara_rented"}, …],  // primera sin flag = meta activa
  "rent_unpaid": {"reputation":0} }
// data/balance/exam.json
{ "shifts": {"convalidacion": {"questions":0,"aspirant_accuracy":0.0,"periods":["morning","afternoon"],
     "battles":[{"trainer":"aspirante_1","rental":"alquiler_a"}], "pay":{"base":0,"per_correct":0,"per_win":0},
     "texts":{"intro":"dlg_examen_intro","outro":"dlg_examen_fin","closed":"dlg_examen_cerrado"}}},
  "rentals": {"alquiler_a": [{"species":"…","level":0}]} }
// data/encounters/<zona>.json: cada entrada admite "periods":["night"] (ausente = todas las franjas)
// data/balance/overworld.json: "encounter_period_mult": {"night":1.0}
// data/maps/<id>.json: warp admite "if_flag":"almazara_rented","locked_text":"dlg_almazara_cerrada"
//   el flag "outdoor" (ya existe) decide si hay tinte
```
Save `version: 2`: `player` gana `calendar {day, period, points}`, `ledger {day, entries:[{amount, reason, detail}]}`,
`rent {}` o `{id, weekly, due_weekday, next_due_day, debt, missed}`. `SaveCodec.migrate` v1→v2 rellena valores de
`calendar.json:start` y vacíos; `validate` exige `calendar`. El turno de examen en curso **no** se guarda (como `pending`).

## 4. API pública
```gdscript
# Calendar (pura)
var day: int; var period: int; var points: int                     # day absoluto desde 0
func advance(action: StringName, cfg: Dictionary) -> Dictionary     # {periods_passed: int, days_passed: int}
func sleep(cfg: Dictionary) -> Dictionary                           # salta a la mañana siguiente
func period_id(cfg: Dictionary) -> StringName; func weekday_id(cfg: Dictionary) -> StringName
func season_id(cfg: Dictionary) -> StringName; func week(cfg: Dictionary) -> int
func to_dict() -> Dictionary; static func from_dict(d: Dictionary) -> Calendar
# Ledger (pura). reason: &"prize" &"fine" &"shop" &"center" &"exam" &"rent" &"script"…
func record(amount: int, reason: StringName, detail: String = "") -> void
func totals() -> Dictionary                                          # reason -> suma
func close_day(new_day: int) -> Dictionary                           # {day, entries, totals, net}; vacía
# RentContract (pura)
static func sign(id: StringName, row: Dictionary, today: int, cfg_cal: Dictionary) -> RentContract
func is_due(day: int) -> bool; func to_dict() -> Dictionary; static func from_dict(d: Dictionary) -> RentContract
# Economy (static, pura)
static func on_new_day(p: PlayerState, cfg_eco: Dictionary, cfg_cal: Dictionary) -> Array[Dictionary]  # [{kind:"rent", paid, amount}]
static func active_goal(p: PlayerState, cfg_eco: Dictionary) -> Dictionary  # {id, target, current} o {}
# PlayerState (añadidos)
var calendar: Calendar; var ledger: Ledger; var rent: RentContract   # null = sin contrato
func add_money(delta: int, reason: StringName = &"other") -> bool    # ÚNICO punto que toca money y anota en ledger
# GameState (añadidos)
signal period_changed(period: StringName); signal day_changed(day: int); signal rent_processed(events: Array)
var shift: ExamShift                                                  # transitorio
func advance_time(action: StringName) -> void      # Calendar.advance → Economy.on_new_day por día pasado → señales
func sleep() -> Dictionary                         # devuelve el resumen (Ledger.close_day + eventos de alquiler)
func sign_rent(contract_id: StringName) -> bool    # cobra fianza, crea RentContract
# ExamQuiz (static, pura). types = DataDB.data (usa type_multiplier y la lista de tipos)
static func generate(db: GameData, n: int, accuracy: float, rng: RandomNumberGenerator) -> Array[Dictionary]
  # [{atk: StringName, def: Array[StringName], answer: float (la del aspirante), truth: float}]
static func score(questions: Array[Dictionary], verdicts: Array[bool]) -> int  # verdict = "Correcta" del jugador
# ExamShift (pura)
var shift_id: StringName; var quiz_score: int; var quiz_total: int; var wins: int; var battles_done: int
static func start(shift_id: StringName, cfg_exam: Dictionary) -> ExamShift
func record_battle(won: bool) -> void; func pay(cfg_exam: Dictionary) -> int
static func is_open(cfg_exam: Dictionary, shift_id: StringName, period: StringName) -> bool
# ExamScript (static): [say intro, exam_quiz, rental_battle{n:0}…, exam_pay, say outro]
static func build(shift_id: StringName, cfg_exam: Dictionary) -> Array
# BattleFactory (añadido): equipo nuevo creado desde exam.json:rentals; bolsa vacía o la del turno
static func rental(db: GameData, trainer_id: StringName, rental_team: Array, rng: RandomNumberGenerator) -> BattleEngine
# BattleState (añadido): var rental: bool  → engine no llama a _award_exp; BattleOutcome no toca money ni capturas
# EncounterCheck / BattleFactory.roll_wild (añadido parámetro period: StringName = &"")
static func chance(cfg: Dictionary, running: bool = false, period: StringName = &"") -> float
static func roll_wild(db: GameData, zone: StringName, rng: RandomNumberGenerator, period: StringName = &"") -> PokemonInstance
# MapData (añadido)
static func warp_open(warp: Dictionary, world: WorldState) -> bool
# DayTint (nodo): static func color_for(cfg_cal: Dictionary, period: StringName, outdoor: bool) -> Color  (pura)
func apply(period: StringName, outdoor: bool, instant: bool) -> void                                 # Tween
# ExamOverlay (nodo): func run(shift: ExamShift, questions: Array[Dictionary]) -> void  (await; rellena quiz_score)
# DaySummary (nodo): func show_summary(summary: Dictionary) -> void  (await)
```

## 5. Señales y flujo
- **Tiempo**: `warp_to` entre mapas → `advance_time(&"map_change")`; `apply_battle_outcome` → `&"battle"` (rental no:
  cuenta el turno); `exam_pay` → `&"work_shift"`; comando `sleep` → `GameState.sleep()` → `DaySummary`.
  `OverworldScene` conecta `period_changed` → `DayTint.apply(period, map.outdoor, false)`; `load_map` → `apply(…, true)`.
  `CanvasModulate` solo tiñe el canvas 0: diálogo/menús en `CanvasLayer` quedan intactos.
- **Dinero**: `BattleOutcome`, `PokeCenter.visit`, `Shop.buy`, comando `money` pasan a `player.add_money(delta, reason)`.
- **Encuentros**: `StepResolver` pasa `calendar.period_id()` a `EncounterCheck`; `start_wild_battle` añade `"period"` a los args.
- **Turno de examen** (mismo patrón que entrenadores): NPC con `"script":"exam:convalidacion"` → `run_script` detecta el
  prefijo → `ExamScript.build`; `_pending_cmds` regenera igual. Si `!ExamShift.is_open` → `say closed`. Comandos nuevos del runner:
  `exam_quiz{shift}` → `GameState.shift = ExamShift.start()` + `ExamOverlay` (await, como `ShopMenu`);
  `rental_battle{shift,n}` → `world.pending` igual que `battle` → `SceneRouter.goto(&"battle", {"mode":"rental", "shift", "n",
  "return_to": &"overworld"})`; `apply_battle_outcome` con `state.rental` → `shift.record_battle(won)` y
  `last_battle = {won, lost, rental: true}`; `_resume` **no** hace `defeat_respawn` si `rental`. `exam_pay{shift}` →
  `add_money(shift.pay(), &"exam")`, `vars.price` para el diálogo, `shift = null`. Si no hay turno vivo al reanudar
  (se recargó), `rental_battle`/`exam_pay` se saltan y se muestra `closed`.
- **Almazara**: comandos puros nuevos en `CutsceneQueue` (recibe `player: PlayerState` opcional en `_init`):
  `if_money{amount, goto}`, `if_period{period, goto}`. Comando de nodos `rent{contract}` → `GameState.sign_rent()`.
  Script del casero: `if_money` → `ask` → `rent` → `set_flag almazara_rented`. Warps con `if_flag` sin cumplir: `load_map`
  ocupa la celda con `lock:<i>` en `MapGrid`; `Interaction` con prefijo `lock:` dice `locked_text` (como `item:`).
  `refresh_npcs()` tras la cutscene también recalcula candados.
- **Pausa**: cabecera con fecha (`calendar_es.json`: `"{weekday} {day} · {season} · {period}"`) y `SavingsBar` con
  `Economy.active_goal()`; se refresca con `money_changed`/`period_changed`.

## 6. Puro (GUT) vs nodos
Tests `tests/unit/`: `test_calendar` (puntos → franja → día → semana → estación, sleep, `night_rollover`, round-trip),
`test_ledger` (record, totals, close_day), `test_rent_contract`, `test_economy` (vence en `due_weekday`, sin dinero → deuda,
varios días de golpe, meta activa por flags), `test_exam_quiz` (seed fija, `truth` == `type_multiplier`, accuracy 1.0/0.0,
score), `test_exam_shift` (pago, `is_open` por franja), `test_exam_script`, `test_battle_factory` (rental: equipo del jugador
intacto), `test_battle_engine` (rental sin EXP_GAIN), `test_battle_outcome` (rental sin dinero), `test_encounter_check` y
`roll_wild` por franja, `test_cutscene_queue` (`if_money`, `if_period`), `test_map_data` (`warp_open`), `test_day_tint`
(`color_for`), `test_save_codec` (v1→v2, v2 round-trip), `test_maps_valid` ampliado (flags de warp, `exam:` existe en exam.json).
Nodos (manual): DayTint, ExamOverlay, DaySummary, SavingsBar, PauseMenu, comandos del runner.

## 7. Orden de implementación
**A. Lógica pura + save** (cada paso con su test): 1. `calendar.json` + `Calendar`. 2. `Ledger` + `PlayerState.add_money(reason)`
y refactor de `BattleOutcome/PokeCenter/Shop`. 3. `RentContract` + `Economy`. 4. `GameState.advance_time/sleep/sign_rent` +
señales. 5. `SaveCodec` v2 + migración. 6. `ExamQuiz`, `ExamShift`, `ExamScript`. 7. `BattleState.rental`, `BattleFactory.rental`,
engine/outcome. 8. Encuentros por franja. 9. `CutsceneQueue` `if_money/if_period`, `MapData.warp_open`.
**B. Mapas/UI/contenido**: 1. `DayTint` en `OverworldScene` + `advance_time` en warps/combates. 2. Comando `sleep` + `DaySummary`.
3. Cabecera de pausa + `SavingsBar`. 4. `ExamOverlay` + comandos `exam_quiz/rental_battle/exam_pay` + `mode:"rental"` en BattleScene.
5. Candados de warp en grid/Interaction + comando `rent`. 6. Mapas/diálogos de la spec (oficina, almazara, casero, cama).

## 8. Riesgos y alternativas descartadas
- Riesgo: se olvida una vía de dinero sin `reason` → `money` privado de facto: grep de `.money +=` en el test de humo/revisión.
- Riesgo: varios días pasan de golpe (`night_rollover`) → `on_new_day` se llama una vez por día, test dedicado.
- Riesgo: recargar a mitad de turno pierde `GameState.shift` → aceptado; el turno se cierra sin pago y se avisa.
- Riesgo: preguntas sin sentido con tipos raros del roster → `ExamQuiz` solo usa tipos presentes en `types.json:chart`.
- Descartado: `Calendar` como autoload (el estado se perdería al cargar; vive en `PlayerState` y GameState emite).
- Descartado: reloj en tiempo real o por pasos (castiga explorar; acciones discretas son deterministas y testeables).
- Descartado: escena `exam` propia con vuelta desde combate (duplica `return_to`/reanudar; el overlay + `pending` ya existe).
- Descartado: shader de post-proceso para la noche (`CanvasModulate` basta y funciona en `gl_compatibility`).
- Descartado: historial completo de movimientos en el save (crece sin límite; solo el día abierto).
- Descartado: equipos de alquiler como `PokemonInstance` guardados (se crean al vuelo desde `exam.json`).
