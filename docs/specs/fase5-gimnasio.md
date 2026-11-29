# Spec Fase 5: gimnasio (almazara)

PREGUNTA (valor por defecto propuesto, no bloquea):
1. El trabajo de funcionario desaparece al abrir el gimnasio (GDD 09). El Ayuntamiento queda como gag (`dlg_jefe_convalidado`, sin sala de examen). Por defecto: sí.
2. Medalla 8: el Elegido la gana en tu gimnasio (cday 14-15). Si le ganas, la recibe igual "por vía administrativa" (el calendario de fase 4 es determinista); ganarle da la rep de Elegido. Por defecto: sí.
3. Perder en tu gimnasio (retador o Elegido): sin multa ni warp; el botiquín del local cura gratis. Por defecto: sí.
4. Los ayudantes traen sus propios Pokémon (generados por tipo del gimnasio y nivel relativo al tuyo). Prestarles los de la PC: fuera de alcance. Por defecto: traen los suyos.
5. Nombre del gimnasio: 3 propuestas generadas (prefijo + tipo + sufijo), "otra tanda" gratis; sin teclado. Por defecto: sí.
6. Cambiar de tipo: permitido, cuesta 1000 y regenera ayudantes y equipo de gimnasio (se vacía). Por defecto: sí.
7. Impago: sueldos/alquiler atrasados se pagan solos al día siguiente en cuanto haya dinero (orden: deuda de alquiler, alquiler, sueldos). 3 alquileres impagados seguidos: aviso de desalojo, gimnasio cerrado hasta saldar `rent_debt` (mejoras se conservan). Por defecto: sí.
8. Máx. 1 jornada por día, en mañana o tarde (de noche cerrado). Domingos abren. Por defecto: sí.

## Objetivo
Dejas de ser el NPC que se examina y pasas a ser el que cobra: eliges tipo, montas un equipo legal, contratas ayudantes que se pelean con los retadores por ti y sales al combate solo cuando alguien les gana. Cada semana cuadras alquiler y sueldos y reinviertes en un local que deja de ser una ruina.

## Abrir el gimnasio (`gym_rented` -> `gym_open`)
- Objeto `gym_desk` (despacho) en la almazara: "Registro del gimnasio". Pasos: (1) tipo de los 18; (2) equipo de gimnasio; (3) nombre; (4) confirmar -> `gym_open = true`. Gratis. Fija el tipo; el funcionario se cierra (PREGUNTA 1).
- **Equipo de gimnasio**: `gym_team` = uids de Pokémon del equipo o de la PC, tamaño `min_team_size` (2) .. `limit` (`gym_rules.team_size_by_reputation`). Reglas (`GymRules.validate(team, type)`, pura): por Pokémon: `counts` si tiene el tipo (primario/secundario); `wildcard` si no cuenta y conoce un `signature_moves[type]`; solo el 1º comodín (orden del equipo) cuenta, los demás son `extra_wildcard` (no cuentan); resto `no_count`. Válido si `(counts + min(wildcards,1)) / n > 0.5` (estricto; mínimo `floor(n*0.5)+1`): n=2 -> 2, 3 -> 2, 4 -> 3, 5 -> 3, 6 -> 4.
- **UI de validación**: lista del equipo con etiqueta por Pokémon ("Cuenta: tipo", "Comodín: {movimiento}", "Comodín sobrante: no cuenta", "No cuenta: sin tipo ni movimiento"), contador "Cuentan 2 de 4 - necesitas 3" y motivo en rojo si falla (`ui_gym_equipo_*`: mayoría, tamaño > límite, tamaño < 2, comodín sobrante). Botón Confirmar solo si válido. Se re-valida al abrir cada jornada y al cambiar el equipo (movimiento olvidado, Pokémon liberado, rep que baja el límite): si invalida, no se puede abrir hasta arreglarlo.
- Nombre: `"{prefijo} {Tipo} {sufijo}"` de `data/dialogue/gym_es.json` (`name_prefixes`, `name_suffixes`, >= 8 cada uno; narrativa). Ej.: "Gimnasio Fuego 'El Aceite Virgen'".

## Jornada
Desde `gym_desk` -> "Abrir jornada". Condiciones: `gym_open`, franja mañana/tarde, `jornada_done_day != day_index`, equipo válido, sin desalojo, no `league_active`. Consume la franja (`slot+1`, `points=0`); no suma puntos de acción. Cerrado ese día = sin ingresos.
1. **Cola**: `N = challengers_base(3) + sala_espera(0..3)`. Cada retador se sortea de `challengers.json` (perfil por peso, `min_rep`): medallas `m` uniforme en su rango; nivel `lvl = clamp(avg + rand_int(delta) , 3, min(50, floor(avg)+5))` donde `avg` = nivel medio del equipo de gimnasio y `delta` del perfil sube con `m`; tamaño `rand_int(size)` limitado a tu `limit`; Pokémon por filtros `pool` (como `data/mc`), tipos libres. Nombre/sprite por seed (`seed + day_index + i`).
2. **Goteras**: sin reparar, cada retador se va sin pagar con prob. 0,20 (`penalties.goteras`).
3. **Cobro**: `fee` por retador que llega (60; ver mejoras), fijo, no ajustable.
4. **Reparto**: ayudantes activos en orden; cada uno defiende hasta `cap_per_helper` (2) retadores; el retador `i` va al ayudante `i // 2`. Sin ayudante libre -> te toca a ti.
5. **Simulación** (`GymSim`, lógica pura, motor real `BattleEngine` + `TrainerAI` con `ai` del ayudante y del retador; sin UI): 1 combate por pareja, equipos curados antes; tope `sim.max_turns` 60 (empate = gana el ayudante). Determinista por `(seed, day_index)`. Pantalla "Resumen de ayudantes": una línea por combate ("{retador} ({m} med.) vs {ayudante}: defendió / pasó").
6. **Manual**: los retadores que ganan al ayudante y los sin ayudante combaten contra ti uno a uno, tu `gym_team` (curado gratis antes de cada uno; objetos permitidos), IA de fase 1, sin captura, sin premio en dinero. Elegido/MC siempre manual, al final (abajo). Salida del combate: resumen.
7. **Informe del día** (`GymDayReport`): ingresos (tarifas, patrocinio), retadores, resultados, rep delta, medallas "ganadas" por retadores, eventos (goteras, Elegido). Se guarda en `gym.history` (últimos 14).

## Reputación e ingresos (`data/gym/config.json`)
- Defiende un ayudante: +1 (cada victoria, sin tope propio). Ganas tú: +2. Pierdes tú (retador "gana medalla"): -1. Tope de ganancia por jornada +8, sin piso extra. Medalla "entregada" (Elegido sin gimnasio abierto en cday 14-15): -3.
- Cerrado: tras `closed_grace_days` (3) días seguidos sin jornada (con `gym_open`), -1 rep por día más; no aplica en la Liga (fase 6) ni con el local cerrado por desalojo.
- **Patrocinio** por jornada: `round(sponsor_per_rep(3) * reputación * sponsor_mult)`; `sponsor_mult` = 1 x(0,75 si palomas) x(1,25 si decoración).
- **Gastos semanales** al cruzar `rent_next_due` (hook `day_changed`): alquiler 600 + sueldos de ayudantes activos. Dinero nunca < 0 (PREGUNTA 7).
- Fin de jornada típica (rep 25, 1 ayudante): 3x60 + 75 = 255. 5 jornadas/semana = 1275 - 600 - 150 = ~525 netos.

## Ayudantes (`data/gym/helpers.json`)
- Cupo base 1; mejoras +1, +1 (máx. 3). Tablón en el despacho: 3 candidatos por semana (`week = day_index/7`, sorteo por seed, perfil sin repetir) con nivel/estilo/sueldo visibles. Contratar = sueldo de la 1ª semana por adelantado. Despedir gratis. Sueldo impagado: en huelga (no defiende; su cola va a ti) hasta cobrar.
- Equipo (regenerado por `(seed, uid, tipo)`, estable): `n = max(1, tamaño de tu gym_team - size_minus)`; `floor(n/2)+1` Pokémon del tipo del gimnasio (filtro `types`+`max_bst`), el resto del pool; cumple siempre la mayoría. Nivel: `clamp(avg + level_offset, 3, avg)`; siempre menor que tu `avg`. Movimientos: 4 últimos aprendidos, >= 2 ataques.
- Objetivo de la simulación: un ayudante gana a un retador de su banda ~55%; cap 2/ayudante hace que con N=6 necesites 3.

## Mejoras (`data/gym/upgrades.json`; cada una se compra una vez, `requires` previas)
| id | coste | efecto | cambio visual del interior |
|---|---|---|---|
| goteras | 600 | quita penalización goteras | desaparecen charcos y cubos; techo y manchas oscuras arreglados |
| palomas | 300 | quita sponsor x0,75 | desaparecen las palomas decorativas y los plumas del suelo; cartel "Libre de palomas (casi)" |
| suelo | 800 (requiere goteras) | `fee` +10 (70) | losas rotas y tierra pasan a baldosa lisa; se ve el color de arena |
| decoracion | 1000 (requiere suelo, palomas) | sponsor x1,25 | alfombra, banderines, estatuas y paleta de la familia de tu tipo (abajo) |
| ayudantes_1 | 700 (requiere goteras) | +1 cupo | aparece la mesa/puesto del 2º ayudante |
| ayudantes_2 | 1400 (requiere ayudantes_1, suelo) | +1 cupo | puesto del 3º ayudante y panel de turnos |
| sala_1 / sala_2 / sala_3 | 500 / 900 / 1400 (cada una requiere la anterior; sala_1 requiere goteras) | +1 retador por jornada cada una | bancos extra, máquina de café, revistero, ficus; zona de espera pasa de 3 a 6 plazas |
- Familias de decoración (`config.deco_family`): flame {fire, dragon, fighting}, aqua {water, ice, flying}, leaf {grass, bug, poison}, volt {electric, steel, normal}, stone {rock, ground, dark}, mystic {psychic, ghost, fairy}.
- Sin mejoras de pago de bonus: `fee` solo sube vía `suelo`. Comprar en `gym_desk`; efecto visual al entrar de nuevo al mapa.

## Elegidos y MC en el gimnasio
- `data/elegidos/schedule.json` añade `visits.gimnasio {"elegido":[14,15],"mc":[17],"slots":["manana","tarde"]}`; con `gym_open` sustituye a `ayuntamiento` (el aspirante-Elegido en el turno de fase 4 desaparece y `elegido_chance` sigue 0). `visit_id = "c{cycle}:gym:{cday}"`.
- Se materializa en tu primera jornada de ese día (una vez; si abres cday 14 no vuelve el 15). Llega al final de la cola, combate manual con tu `gym_team` (`avg` = el del equipo de gimnasio; dificultad de fase 4 sin cambios, `m` = 7 tope). Ganar/perder: rep de `elegidos.json` (cap 16 por ciclo) en vez de +2/-1; sin multa (PREGUNTA 3).
- No abrir en cday 14 ni 15: medalla 8 "entregada" (rep -3), historial `missed`. Abrir tras ya tomarla en el Ayuntamiento (sin gym aún): no cambia nada.
- MC secundario: cday 17, mismo flujo, +2/0 de rep.

## Datos nuevos (`data/gym/*.json`)
`config.json`:
`{"jornada":{"slots":["manana","tarde"],"max_per_day":1},"min_team_size":2,"challengers_base":3,"fee":60,"cap_per_helper":2,"sponsor_per_rep":3,"rep":{"helper_defends":1,"player_win":2,"player_loss":-1,"day_gain_cap":8,"given_medal":-3,"closed_grace_days":3,"closed_penalty":-1},"penalties":{"goteras":{"flee_chance":0.2},"palomas":{"sponsor_mult":0.75}},"decoration_sponsor_mult":1.25,"sim":{"max_turns":60},"type_change_cost":1000,"eviction_missed":3,"history_days":14,"deco_family":{"fire":"flame","dragon":"flame","fighting":"flame","water":"aqua","ice":"aqua","flying":"aqua","grass":"leaf","bug":"leaf","poison":"leaf","electric":"volt","steel":"volt","normal":"volt","rock":"stone","ground":"stone","dark":"stone","psychic":"mystic","ghost":"mystic","fairy":"mystic"}}`
`challengers.json`:
`{"profiles":[{"id":"novato","weight":5,"min_rep":0,"badges":[0,1],"delta":[-5,-3],"size":[2,3],"sprites":["camper","little_boy"],"ai":{"base":"typical_player","heal_below":0,"items":{}},"pool":{"filters":[{"max_bst":380}]}},{"id":"aficionado","weight":4,"min_rep":10,"badges":[2,4],"delta":[-3,-1],"size":[3,4],"sprites":["hiker","channeler"],"ai":{"base":"typical_player","heal_below":0.5,"items":{"potion":1}},"pool":{"filters":[{"max_bst":450}]}},{"id":"veterano","weight":2,"min_rep":30,"badges":[5,7],"delta":[-1,1],"size":[4,5],"sprites":["cooltrainer_f"],"ai":{"base":"typical_player","heal_below":0.5,"items":{"hyper_potion":1}},"pool":{"filters":[{"min_bst":400,"max_bst":520}]}},{"id":"casi_campeon","weight":1,"min_rep":50,"badges":[8,8],"delta":[1,2],"size":[5,6],"sprites":["rich_boy"],"ai":{"base":"typical_player","heal_below":0.5,"items":{"hyper_potion":2}},"pool":{"filters":[{"min_bst":450,"final_only":true}]}}]}` (`delta`/`badges` = [min,max]; nivel interpola `delta` según `m`).
`helpers.json`:
`{"profiles":[{"id":"becario","weight":3,"wage":100,"level_offset":-5,"size_minus":2,"style":"ofensivo","sprites":["camper"],"ai":{"base":"typical_player","heal_below":0,"items":{}},"max_bst":380,"names_key":"becario"},{"id":"cunado","weight":3,"wage":150,"level_offset":-3,"size_minus":1,"style":"defensivo","sprites":["hiker"],"ai":{"base":"typical_player","heal_below":0.5,"items":{"potion":2}},"max_bst":430,"names_key":"cunado"},{"id":"jubilado","weight":2,"wage":200,"level_offset":-2,"size_minus":1,"style":"ofensivo","sprites":["channeler"],"ai":{"base":"typical_player","heal_below":0.5,"items":{"hyper_potion":1}},"max_bst":470,"names_key":"jubilado"}]}`
`upgrades.json`: `{"upgrades":[{"id":"goteras","name_es":"Reparar goteras","cost":600,"requires":[],"effect":{"remove_penalty":"goteras"},"visual":"goteras","dlg":"dlg_mejora_goteras"}, ...]}` con el resto de la tabla; `effect` admite `remove_penalty`, `fee_add`, `sponsor_mult`, `helper_slots_add`, `challengers_add`. `visual` = clave de capa del mapa (`decoracion` usa `deco_family`).
- `data/elegidos/schedule.json` (arriba). Diálogos y tipos: `data/dialogue/gym_es.json`.
- Guardado `version` 4: `gym{open, type, name, team_uids[], helpers[{uid,profile,seed,hired_day,wage_unpaid}], upgrades[], jornada_done_day, closed_streak, wage_debt, medals_lost, history[]}`; `seed` de `elegidos`. Migra v3 (`gym_open=false`).

## Mapas (`tools/gen_maps.py`)
- `almazara` pasa de 10x8 a 14x10 (base: ruinosa). Objetos: `gym_desk` (norte-oeste), `leader_spot` (norte-centro, tu posición ya no se muestra; al abrir jornada se coloca aquí), `helper_spot_1..3` (ante la arena, en abanico), `arena` (4x3 de suelo marcado en el centro), `wait_spot_1..6` (zona de espera al sureste: 3 plazas base, 6 con sala_3), `door` al sur, `pigeon_1..4` (decorativas con gag, solo sin `palomas`), `leak_1..3` (charcos, solo sin `goteras`).
- Capas por mejora (`visual`): cada una sustituye celdas/objetos; el juego las aplica según `gym.upgrades` y `deco_family` (6 variantes de la capa de decoración). Ayudantes: NPC en `helper_spot_i` solo si contratado. Durante la jornada, retadores aparecen en `wait_spot` y caminan a la arena para el combate manual.
- Cartel exterior en el `pueblo`: "Se alquila" cambia a nombre del gimnasio al abrirse.

## UI
- **Pausa**: línea "Gimnasio {nombre}: rep {r} - semana: -{gasto} / +{ingreso}" y "Jornada: hecha/pendiente".
- **Pantalla de gestión** (`gym_desk`), pestañas: Tipo y nombre; Equipo (validación arriba); Ayudantes (plantilla, tablón, despedir, sueldo semanal total); Mejoras (lista, coste, requisitos, descripción del efecto, bloqueadas en gris); Informe (último día con desglose y ver historial 14 días); botón "Abrir jornada".

## Diálogos (IDs e intención; los escribe narrativa)
`dlg_gym_abrir_intro` (el agente te entrega las llaves, burocracia), `dlg_gym_tipo_confirma`, `dlg_gym_nombre_gag`, `dlg_gym_abierto` (primer día), `dlg_gym_cerrado_{noche,hecho,equipo,desalojo}`, `dlg_jornada_{inicio,fin}`, `dlg_ayudante_{contratar,despedir,huelga,defiende,pierde}`, `dlg_retador_{pre,gana,pierde}` por perfil, `dlg_gotera_huye`, `dlg_palomas_{echar,adios}`, `dlg_mejora_<id>`, `dlg_jefe_convalidado` (el Ayuntamiento ya no te necesita), `dlg_gym_elegido_{llega,medalla8,entregada}`, `dlg_gym_mc_llega`, `dlg_madre_gimnasio`, `dlg_news_gimnasio`; UI `ui_gym_*` (equipo, informe, pestañas, resumen de ayudantes).

## Casos borde
- Equipo de gimnasio inválido a mitad (Pokémon liberado/movimiento olvidado): jornada bloqueada, la UI dice qué Pokémon; no se pierde la franja.
- Equipo de gimnasio = Pokémon del equipo de aventura: el mismo uid (comparten XP); en jornada se curan solos.
- 0 ayudantes o todos en huelga: N retadores van a ti (puede ser largo; sin tope extra).
- `limit` baja por rep < umbral tras perder: equipo > límite = inválido; recortar en la UI.
- Cambiar tipo: vacía `gym_team`, regenera ayudantes; cobra 1000 solo si hay dinero.
- Elegido llega el día que cierras por desalojo: visita perdida, "entregada".
- Combate manual con `gym_team` sin Pokémon aptos tras derrota en cadena: curación gratis entre retadores, no hay "sin aptos".
- Sueño forzado a media noche no afecta (jornada solo mañana/tarde); jornada que cruza franja: el consumo es fijo.
- Alquiler y sueldos vencen el mismo día: orden deuda alquiler, alquiler, sueldos; dinero >= 0.
- Save a mitad de jornada: no se guarda (solo desde menú); resultado ya simulado se reproduce con la misma seed.

## Criterios de aceptación (GUT, sin nodos)
1. `GymRules.validate`: mayoría estricta para n=2..6 (mínimos 2,2,3,3,4); 50% exacto (1 de 2) inválido.
2. Comodín: cuenta solo si no tiene el tipo y conoce un `signature_moves`; el 2º comodín es `extra_wildcard` y no suma; todos los 18 tipos tienen lista.
3. Motivos de fallo devueltos: mayoría, tamaño > `limit`, < 2; etiquetas por Pokémon correctas.
4. `limit` por rep: 0,19,20,39,40,60,80 -> 2,2,3,3,4,5,6.
5. Cola: `N = 3 + sala`; perfiles filtrados por `min_rep`; `lvl` dentro de `[3, min(50,floor(avg)+5)]`; mismo `(seed, día)` mismo resultado.
6. Reparto: retador `i` a ayudante `i//2`; sin ayudantes todos a ti; huelga = sin cupo.
7. `GymSim` determinista (misma seed, mismo resultado), termina <= 60 turnos, empate gana ayudante.
8. Ayudante: equipo cumple mayoría de tipo; nivel < `avg`; `n` correcto; estable entre llamadas.
9. Ingresos: `3 x 60 + 3 x rep x mult` etc.; goteras con prob. 0,2 (1000 muestras +-5%); fee 70 con `suelo`; sponsor x0,75 palomas, x1,25 decoración.
10. Rep: tabla +1/+2/-1, tope +8/jornada, cerrado -1 tras 3 días, entregada -3.
11. Semana: alquiler + sueldos, orden de deuda, `money >= 0`, huelga y desalojo a los 3 impagos; mejoras conservadas.
12. Mejoras: requisitos, coste, efecto (cupos, `challengers_add`), no se repiten; cambio de tipo cuesta 1000.
13. Calendario: jornada consume franja, 1/día, no de noche, no con `league_active`.
14. Elegido: solo cday 14/15 (y MC 17) con `gym_open`; 1 vez; Ayuntamiento sin Elegido ni turno con gimnasio abierto; no abrir: `missed` y rep -3.
15. Datos: `data/gym/*.json` validan (campos, sprites, diálogos, `deco_family` cubre 18 tipos, filtros >= 8 especies); ninguna especie/tipo en `src/`; save v4 round-trip y migración v3; mapa `almazara` carga con spots y capas.
16. Simulación (agente balance, no GUT): medir por perfil de retador y ayudante % victoria; retadores que llegan a ti por jornada (objetivo 1-2 con 1 ayudante, <= 3 con 3 y N=6); neto semanal por etapa (base ~350-550; con todas las mejoras 1500-2000); semanas hasta cada mejora; % victoria del jugador "preparado" contra cada perfil (40-60% veterano, >70% novato); rep en equilibrio tras 4 semanas (20-40); si jugar con 3 jornadas/semana no arruina (neto >= -100). Ajustar `fee`, `wage`, `cost`, `delta`, `level_offset`.

## Fuera de alcance
Mudanza y edificios 2-6, Liga y Alto Mando (fase 6; solo `league_active` cierra el local), prestar Pokémon de la PC a ayudantes, texto libre del nombre, tarifas ajustables, ayudantes que suben de nivel/evolucionan, varias jornadas al día, mejoras visuales animadas, música/sfx, alquiler gratis/préstamos.
