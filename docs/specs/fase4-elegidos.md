# Spec Fase 4: Elegidos y MC en el calendario

PREGUNTA (valor por defecto propuesto, no bloquea):
1. Ciclo de 21 días, independiente de las estaciones de 28. Por defecto: sí (gag "gana la Liga en 3 semanas", GDD 01). Se llama "ciclo" para no confundir con "estación".
2. Rechazar el reto en Ruta 3: no hay botón "No"; el Elegido te reta a 3 casillas como un entrenador. Se evita no yendo al puente norte. En el Ayuntamiento es imposible (es tu turno). Por defecto: sin rechazo.
3. Tope de nivel: absoluto 50 (más allá no hay datos de balance) y siempre `<= media+5`. Por defecto 50.
4. Reputación por Elegido sin tope haría subir el límite de equipo sin fin. Por defecto: máx. +16 de reputación por ciclo por vencer Elegidos/MC; "aguantar" +1 no cuenta para el tope.
5. El Elegido del ciclo 0 es siempre el clásico mudo (premisa de la trama). Los siguientes se sortean. Por defecto: sí.
6. Gag "Charizard nivel 90": el nivel está capado; el gag vive solo en el diálogo. Por defecto: sí.
7. Migración: save v2 con `elegido_beaten` cuenta como victoria del ciclo 0 visita 1 (sin repetir el +8). Por defecto: sí.

## Objetivo
El Elegido deja de ser un cartel fijo: llega, avanza medallas y se corona según el calendario, y te lo cruzas en días concretos como un miniboss justo y ganable. Ves su progreso por el pueblo ("ya lleva 5 medallas") y te sientes parte del paisaje que él atropella.

## Ciclo (lógica pura `ElegidoSchedule`, sin nodos, determinista)
- `cycle = day_index / 21`, `cday = day_index % 21`. Estado derivado de `(day_index, seed)`; `seed` se fija al crear partida y se guarda.
- Medallas ganadas fuera de escena (1-7): la medalla k a partir de `cday = 2k-1` (días 1,3,5,7,9,11,13). Medalla 8 (Hesperia) en la Prueba, `cday 14-15`. Fases: `arriving` cday 0 (llega por el norte, 0 medallas); `touring` 1-13; `hesperia` 14-15; `liga` 16-19; `crowned` cday 20 (se corona al final del día). Al día siguiente `cday 0` del ciclo `cycle+1`.
- `medals(cday)` = nº de k con `2k-1 <= cday`, máx. 7; 8 si `cday >= 14`. Banda de dificultad usa `m = clamp(medals, 1, 7)`.
- **Visitas** (el Elegido se materializa, `data/elegidos/schedule.json`): Ruta 3 en `cday` 2, 6, 10 (medallas 1, 3, 5), franjas mañana/tarde, en el puente norte (el miniboss de fase 2, ahora solo en visita; fuera de visita el paso está libre). Ayuntamiento en `cday` 14 y 15 (medallas 7-8): aparece como aspirante en tu turno (ver Encuentros). Máx. 1 visita por día.
- **MC secundario** (otro arquetipo no clásico, distinto del Elegido; se sortea por ciclo): Ruta 3 en `cday` 4, 8, 12, franjas mañana/tarde, mismo puente. No avanza medallas ni se corona; usa `m` del Elegido de ese día.
- Cierre de ciclo (hook `day_changed` al pasar a `cday 0`): se añade la entrada al historial y se sortea el siguiente. Sorteo: arquetipo con peso `weight` de `data/mc/*.json`, sin repetir el del ciclo anterior; nombre/sprite también por seed.

## Arquetipos (`data/mc/<id>.json`)
Formato exacto:
`{"id":"speedrunner","name_es":"Speedrunner","weight":2,"classic":false,"sprites":["gba_kid"],"names_key":"speedrunner","weakness":"frail","ai":{"base":"typical_player","heal_below":0.5,"items":{}},"team":{"size":"limit","size_plus_from_medals":5,"level_mod":0},"pool":{"filters":[{"min_spe":85,"max_bst":455}],"distinct_types":false,"prefer":[]},"prize_mult":1.0,"exam_skill":0.55,"dlg":{"pre":"dlg_mc_speedrunner_pre","win":"dlg_mc_speedrunner_derrota","lose":"dlg_mc_speedrunner_victoria","post":"dlg_mc_speedrunner_post"}}`
- `size`: `"limit"` (límite de equipo por reputación) o entero fijo. `size_plus_from_medals`: con `m >=` ese valor, +1 (máx. total límite+1). `level_mod` se suma al nivel base.
- `pool.filters`: lista (OR) de filtros AND sobre `data/species`: `types` (algún tipo), `min_spe`, `min_bst`, `max_bst`, `final_only` (sin `evolutions`), `base_game`. Sin nombrar especies salvo `prefer` (datos). Movimientos: los 4 últimos aprendidos por nivel (como el alquiler). La especie por hueco se sortea con el seed de la visita.
- `ai`: `TrainerAI` pasa a aceptar `params` (`heal_below`, `items`); sin params = comportamiento actual (fase 1). Nunca cambia de Pokémon.

| id | sprites | debilidad | equipo y pool | IA |
|---|---|---|---|---|
| `elegido` (clásico mudo, weight 3, `classic:true`) | red_normal, green_normal, rs_brendan, rs_may | ninguna; baseline. Tipos previsibles (triángulo): 1 planta, 1 fuego, 1 agua + 1 normal/volador | `limit`, +1 desde m 5, mod 0; filtros por `types` y `max_bst:420` | `heal_below 0.5`, 1 hiperpoción |
| `speedrunner` (w 2) | gba_kid | frágil y sin curas: caen en 1-2 golpes | `limit`, mod -1; `min_spe 85`, `max_bst 455` | sin items |
| `monotematico` (w 2) | rich_boy | un solo Pokémon; counter por tipo | tamaño fijo 1, mod +3 (dentro de la banda); `min_bst 480`, `final_only`, `prefer` | `heal_below 0.5`, 1 hiperpoción |
| `coleccionista` (w 2) | bug_catcher, cooltrainer_f | muchos débiles: el XP y los PP se te acaban | `limit+1` (siempre), mod -2; `max_bst 400`, `distinct_types:true` | sin items |
| `nuzlocker` (w 2) | lass | cura pronto y gasta turnos; llora al caer un Pokémon (`dlg_mc_nuzlocker_llora`) | `limit`, mod 0; `max_bst 420` | `heal_below 0.7`, 3 pociones |

`exam_skill` = skill como aspirante (Elegido 1.0, fase 3). Premio: `prize_mult` x fórmula de fase 2.

## Dificultad (`data/balance/elegidos.json`)
- `avg` = media de niveles del equipo seleccionable (los `limit` mejores por nivel, aptos). Equipo vacío: `avg = 5`.
- Nivel base `B = clamp(avg + delta[m-1] - comp, 3, cap)`; `delta = [2,2,2,2,2,2,1]` (m 1..7; balanceado, ver tools/sim/RESULTS.md); `comp = min(losses_streak, 3)` (-1 nivel por derrota seguida, oculto); `cap = 50`.
- Cada Pokémon: `lvl = clamp(B + level_mod, 3, min(cap, floor(avg)+5))`.
- Tamaño: `limit` (o +1 si `m >= size_plus_from_medals`; el clásico y el resto nunca superan `limit+1`).
- `losses_streak`: +1 al perder contra un Elegido/MC, a 0 al ganar. No cambia si te lo pierdes.
- Perder: multa 25% (fase 2), warp al Centro, reputación +1 "aguantar" (una vez por visita). Ganar: premio `floor(50 * nivel medio rival * prize_mult)`, reputación +4 (+8 la primera victoria de cada ciclo contra su Elegido) bajo el tope PREGUNTA 4; el MC secundario +2.
- `balance` simula y debe medir (jugador "preparado": equipo = límite de reputación, niveles = media esperada de ese día, mejor tipo, Pociones; "descuidado": -3 niveles, sin curas): victoria al primer intento por arquetipo y por `m` (objetivo 40-60% preparado; ninguna celda <30% ni >70%); victoria tras 1 y 2 derrotas (la compensación sube <=15 puntos); turnos medios por combate (<=25); dinero/reputación esperados por ciclo vs. multas; tamaño de pool válido. Parámetros ajustables: `delta`, `comp`, `cap`, `level_mod`, `heal_below`, `prize_mult`, `size_plus_from_medals`.

## Encuentros
- **Ruta 3**: en día de visita, mañana/tarde, el Elegido (o MC) está en el puente norte; al estar a 3 casillas: "!", camina, cartel de reto (nombre, "Elegido nº{cycle+1}", medallas), `dlg pre`, combate de fase 1 sin captura, `dlg win/lose`, recompensa, se marcha al norte. Una vez por visita: `visit_id = "c{cycle}:{kind}:{cday}"` queda en `elegidos.visits_done` al acabar el combate (gane o pierda). Revancha = la siguiente visita (no hay reintento el mismo día). En noche el puente está libre. Al cambiar de día la visita caduca (sin penalización; historial "no te cruzaste").
- **Ayuntamiento**: `elegido_chance` de `exam.json` pasa a 0; el Elegido sustituye a un aspirante en tu primer turno de `cday` 14 o 15 (prob. 1; solo uno de los dos días). Combate y examen como en fase 3 (alquiler `L+2`, sin premio ni rep); se registra como visita `c{cycle}:ayto:{cday}` con resultado. Gana su medalla 8 el primer día en que ocurra, hagas o no turno. Aspirante MC (prob. 0.10 por aspirante en otros días de turno, máx. 1 por turno, 1 por ciclo): solo piel, quote y `exam_skill`.
- **Casos de tiempo**: si no hay Elegido en visita en el mapa, el puente de fase 2 queda libre y no pasa nada.

## UI / feedback
- **Pausa**: línea "Elegido: {n} medallas - día {cday+1}/21" (o "Campeón" en `crowned`).
- **Tele de casa** (objeto `tv`): `dlg_news_*` según fase y medallas. **Tablón Pokénews** (objeto `pokenews_board` en el Centro): pestañas Actual (nombre, arquetipo, medallas, día, próxima visita conocida, última noticia) e Historial (por ciclo: arquetipo, medallas, día de coronación, resultados `ganado/perdido/no te cruzaste`, nº de victorias). **NPC**: Sindicalista y Anciano usan `dlg_rumor_{bucket}` con bucket `0, 1-3, 4-7, 8, liga, campeon`.

## Datos nuevos
- `data/mc/{elegido,speedrunner,monotematico,coleccionista,nuzlocker}.json` (formato arriba).
- `data/elegidos/schedule.json`: `{"cycle_days":21,"medal_day":[1,3,5,7,9,11,13],"hesperia_days":[14,15],"liga_from":16,"crown_day":20,"visits":{"ruta3":{"elegido":[2,6,10],"mc":[4,8,12],"slots":["manana","tarde"],"spot":{"map":"ruta3","cell":[11,6],"trigger_dist":3}},"ayuntamiento":{"elegido":[14,15],"mc_chance":0.10}},"first_cycle_archetype":"elegido"}` (la celda se ajusta al puente real).
- `data/balance/elegidos.json`: `{"delta":[2,2,2,2,2,2,1],"comp_per_loss":1,"comp_max":3,"cap":50,"min_level":3,"band_max":5,"prize_per_level":50,"fine_pct":25,"reputation":{"win":4,"win_first_of_cycle":8,"win_mc":2,"loss":1,"cycle_cap":16}}`.
- `data/dialogue/elegidos_es.json` (los escribe narrativa) con `names` por arquetipo (>=6 cada uno; clásico: solo "el de la gorra"). Aplicar `exam.json`: `elegido_chance` 0, `elegido.sprite` desde `data/mc`.
- Guardado `version` 3: `elegidos{seed, losses_streak, visits_done[], history[{cycle,archetype,name,medals,crowned,results:{visit_id:"win|loss|missed"}}], rep_cycle{cycle,gained}}`. Migra v2 (PREGUNTA 7). Se retira `data/trainers/elegido_prueba.json` (el equipo se genera).
- Diálogos (IDs e intención): `dlg_reto_cartel` (tarjeta del reto); por arquetipo `dlg_mc_<id>_{pre,derrota,victoria,post}` (frase marca de cada MC; "derrota" = pierde él); `dlg_elegido_{pre,derrota,victoria,post}` mudo ("..."); `dlg_mc_nuzlocker_llora`; `dlg_mc_ayto_{elegido,mc}` (el aspirante se cuela); `dlg_news_{llegada,medalla_1_3,medalla_4_7,hesperia,liga,coronado,nuevo}`; `dlg_rumor_{0,1_3,4_7,8,liga,campeon}`; `dlg_madre_elegido` (compara contigo según medallas); `ui_pokenews_{actual,historial,sin_datos}`, `ui_pausa_elegido`.

## Notas de implementacion (bloque A)
- Umbrales de pool validados con jq (>= 8 especies del juego base por filtro): `elegido` fuego sube a `max_bst 500` (con 420 solo hay 6; con 500 hay 9). El resto se queda como en la tabla: planta 9, agua 16, normal/volador 17, speedrunner 23, monotematico 54, coleccionista 90, nuzlocker 102.
- Extensiones de `pool` (solo datos): `slot_per_filter:true` (el hueco i usa el filtro i % n; da el triangulo del Elegido) y `prefer_chance` (por defecto 0.5: prob. de sortear entre `prefer` si hay alguno en el pool). `base_game` por defecto true.
- `size_plus_from_medals`: elegido, speedrunner y nuzlocker 7 (balanceado); coleccionista 1 (siempre limit+1); monotematico tamano fijo 1 (99).
- Sprites de los MC: ya existen en `assets/ripped/frlg/people/<id>.png`; el formato por defecto de `data/characters.json` los cubre, no hace falta registrarlos.
- `data/balance/elegidos.json` anade `sim_profiles` (jugador sintetico `prepared`/`careless`: `level_delta`, curva de bst por nivel, `best_type`, `heal_below`, `items`) y `sim_max_turns`. Los usa solo el simulador (`tools/sim/README.md`).
- Guardado: clave `elegidos` {seed, losses_streak, visits_done, results (ciclo en curso), history, rep_cycle}; en codigo `PlayerState.mc: McState`. Visita: `c{cycle}:{ruta3|ayto}:{cday}`; aspirante MC solo piel: `c{cycle}:ayto_mc`.
- Reputacion: la primera victoria del ciclo contra su Elegido da 8 en total (no 4+8). El aguantar (+1) queda fuera del tope. En el Ayuntamiento no hay rep ni racha.

## Notas de implementacion (bloque B)
- El MC de la Ruta 3 se crea en `OverworldScene._refresh_mc` (al cargar el mapa y al volver el control) desde `McScript.entry` con la celda de `schedule.visits.ruta3.spot`; no hay `mc_spots` en los mapas. `sight 0` (lo ignora `Sight`): el reto lo lanza `McScript.spot_check` a `trigger_dist` casillas Manhattan, asi cubre los dos carriles del puente. Reanuda por prefijo `mc:<visit_id>`.
- Comandos de runner: `mc_say {kind: news|rumor|mother}` y `mc_board`; `battle {kind:"mc", visit}`. Tele = cartel `tv` en la casa; tablon = carteles `pokenews_board` en el Centro; rumores en `sindicalista` y `anciano`; la madre comenta al volver.
- `OverworldRules` kind `mc`: sin flag de derrotado ni reputacion (la lleva `McSimulation.record_visit`). `data/trainers/elegido_prueba.json` se conserva solo como entrenador de pruebas/tests; el juego ya no lo usa.
- Textos de UI propios en `data/dialogue/elegidos_ui_es.json` (`ui_mc_*`, `ui_pausa_campeon`); `dlg.faint` (opcional) en `data/mc/<id>.json` para el MC que llora.
- `tools/screenshot_fase4.gd` genera las capturas (reto, combate, tv, tablon, pausa, resumen, ayuntamiento).

## Casos borde
- Dormir salta 1 día a la vez; si en un día no estás en el mapa (turno de trabajo) el puente ya no te espera: visita perdida "no te cruzaste".
- Cruce de día con el Elegido a 3 casillas en noche: no hay reto en noche; si estás en combate al cambiar franja, el combate termina normal.
- Perder 2+ veces seguidas: comp máx. -3. Ganar resetea. Equipo recién curado con 0 aptos: sin reto (aviso) y la visita se queda abierta.
- Filtro con pool < tamaño del equipo: se rellenan huecos con el pool sin `max_bst` y se avisa en tests de datos, nunca en juego.
- Monotemático con `limit` 1 o 3: siempre 1.
- Cargar save en cday 20 o ciclo avanzado: estado recalculado igual. `day_index` cambia por sueño forzado: igual que dormir.
- Reputación máxima de ciclo alcanzada: sigue premio de dinero, rep +0.

## Criterios de aceptación (GUT, sin nodos)
1. `medals(cday)` para 0,1,2,13,14,20 = 0,1,1,7,8,8; fases correctas; `cycle` con `day_index` 20, 21, 41, 42.
2. Mismos `(seed, day_index)` dan mismo arquetipo/nombre/equipo; distinto seed, distinto resultado.
3. Ciclo 0 = clásico; siguientes no repiten arquetipo del anterior; el MC secundario no coincide con el Elegido ni es clásico.
4. Visitas Ruta 3 solo en cday 2,6,10 (Elegido) y 4,8,12 (MC), franja mañana/tarde; noche y otros días sin presencia.
5. `visit_id` se marca al acabar el combate (gane/pierda), no se repite el mismo día; caduca al cambiar de día.
6. Nivel: tabla (avg 10, m 1..7, streak 0..4) -> `B` = 10+delta-comp, nunca < 3, nunca > min(50, avg+5); equipo vacío avg 5.
7. `losses_streak`: +1 al perder, 0 al ganar, intacto si caduca.
8. Tamaño: `limit`, +1 con m>=5 (sin superar limit+1); monotemático 1; coleccionista limit+1.
9. Cada `data/mc/*.json` valida (campos, sprite existe, diálogos existen, `weight>0`); cada filtro devuelve >= 8 especies (jq/test de datos); ninguna especie nombrada en `src/`.
10. `TrainerAI` con `params {heal_below:0.7, items}` cura a <70%; `items {}` nunca cura; sin params = fase 1 (regresión).
11. Premio `floor(50*media*prize_mult)`; derrota +1 una vez por visita; tope de reputación por ciclo 16; +8 solo en la 1ª victoria del ciclo.
12. Ayuntamiento: Elegido solo en cday 14/15 y solo una vez; `elegido_chance` 0; medalla 8 se concede sin turno.
13. Historial: al pasar a cday 0 se añade 1 entrada con resultados; v2->v3 migra; round-trip de `elegidos`.
14. Pokénews: texto de estado coincide con `medals`/`cday`; historial muestra ganado/perdido/no te cruzaste.
15. Simulación (balance, no GUT): ver Dificultad.

## Fuera de alcance
Gimnasio y Elegido como retador (fase 5), Liga y Alto Mando, finales (dejarlo ganar/frenarlo/entrenarlo), IA con cambio de Pokémon, rechazar el reto, minijuego de periódico, música/sfx, estaciones con efectos, MC como equipo rival en gimnasio.

## Balance aplicado (agente balance, ver `tools/sim/RESULTS.md`)
`delta` [2,2,2,2,2,2,1]; `level_mod`: elegido -2, nuzlocker +1, monotemático +2, speedrunner 0, coleccionista 0;
`size_plus_from_medals` 7 (elegido, speedrunner, nuzlocker). Resultado "prepared" racha 0: media 50,6% (celdas 35-61%);
racha 1: 60,9%; racha 2: 70,9%. Los equipos de MC llevan al menos 2 ataques (`ensure_attacks`). Manda `data/`.
