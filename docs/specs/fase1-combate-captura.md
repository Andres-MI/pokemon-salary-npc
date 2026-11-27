# Spec Fase 1: prototipo jugable de combate y captura

PREGUNTA (valores por defecto propuestos, no bloquean):
1. Centro Pokémon sin dinero suficiente: cura igualmente y deja el dinero a 0 (gag "Ya lo apuntaremos en su nómina"). Evita bloqueos.
2. Derrota contra salvaje: multa 10% (contra Elegido, 25%).
3. Captura con equipo lleno (6): va a la PC (`GameState.box`, sin UI en esta fase; "Ver equipo" muestra el contador).
4. Movimientos aprendibles sin efecto soportado (p.ej. clima): se pueden aprender; solo se excluyen los de doble (ver Reglas).
5. La evolución se puede cancelar (botón "No").

## Objetivo
Un prototipo descargable (web/APK) sin mapa: eliges clase, sexo e inicial, y desde un menú "Ruta 3" cazas Pokémon, combates contra un Elegido de prueba y te cobran por curarte. Valida combate, captura, XP, evolución y la comedia de ser NPC.

## Flujo
Título -> clase (16, `data/classes.json`) y chico/chica -> 1 de 3 iniciales (nivel 5) -> Hub "Ruta 3": Buscar Pokémon salvaje / Combatir contra entrenador de prueba / Centro Pokémon / Ver equipo.
- Inicio: 1000 de dinero; 8 Poké Balls; 5 Pociones. Hiperpoción solo la lleva el Elegido.
- Centro: cuesta `max(50, 10 * suma de niveles del equipo)`. Restaura PS, PP y estado de todo el equipo. Sin dinero: ver PREGUNTA 1.
- Ver equipo: nombre, nivel, PS, estado, tipos, stats y movimientos (PP); contador de PC.
- Salvaje: especie y nivel de `data/encounters/ruta3_prueba.json`, peso aleatorio. Equipo completo (hasta 6) utilizable.
- Entrenador: límite 2 (`data/gym_rules.json` → `team_size_by_reputation`, reputación 0 -> 2). Pantalla previa: elegir 2 del equipo (orden = salida; deben tener PS>0; si solo hay 1 apto, sale 1). Solo esos 2 pueden combatir/cambiar.

## Reglas de combate (singles 1v1)
Menú: Luchar / Mochila / Pokémon / Huir (Huir gris contra entrenador). Acciones: cambiar y objeto van antes que movimientos; luego prioridad del movimiento (mayor primero); luego velocidad efectiva (mayor primero; empate al azar). Fin de turno: daño de estados. Si un Pokémon cae, el dueño elige sustituto (salvo que no quede ninguno: fin).

Stats (sin IV/EV/naturaleza; IV fijo 15, EV 0; `data/balance/battle.json`):
- PS = floor((2*B + 15) * N / 100) + N + 10. Resto = floor((2*B + 15) * N / 100) + 5. B = base_stats, N = nivel.
- Etapas -6..+6 en atk/def/spa/spd/spe: mult = (2+n)/2 si n>=0, 2/(2-n) si n<0. Precisión/evasión: (3+n)/3 y 3/(3-n), con n = etapa_prec - etapa_eva (clamp -6..+6).
- Se reinician al cambiar de Pokémon y al terminar el combate.

Daño (power no null, sin fixed_damage): `base = floor(floor(floor(2N/5 + 2) * P * A / D) / 50) + 2`; luego x crítico, x aleatorio (0.85-1.00, uniforme), x STAB 1.5 (tipo del movimiento en types del usuario), x efectividad (producto sobre cada tipo del defensor, `types.json`), x0.5 si brn y categoría physical. Cada multiplicación con floor. Mínimo 1 salvo efectividad 0 (no afecta). A/D = atk/def (physical) o spa/spd (special) con etapas.
- Crítico: prob. por `crit_ratio`: 1 -> 1/24, 2 -> 1/8, 3 -> 1/2, >=4 -> 1; x1.5; ignora etapas atk negativas del atacante y def positivas del defensor.
- Precisión: acierta si `rand(1..100) <= accuracy * mult_prec`; `accuracy` null nunca falla.
- `fixed_damage`: número, o `"level"` = nivel del usuario. Ignora stats/STAB/crítico; respeta inmunidad de tipo.
- `multihit`: n fijo o [min,max]; para [2,5]: 2=35%, 3=35%, 4=15%, 5=15%. Una tirada de precisión; crítico y aleatorio por golpe; se corta si el objetivo cae. Mensaje "¡Golpeó N veces!".
- `drain` [n,d]: usuario recupera max(1, floor(daño*n/d)). `recoil` [n,d]: usuario pierde max(1, floor(daño*n/d)). `heal` [n,d]: recupera floor(PSmax*n/d) (no sobrepasa PSmax; si ya está lleno: "¡Pero no pasó nada!").
- `status` (en move de estado, al objetivo) y `boosts` (al objetivo; si target "self", al usuario) y `self_boosts` (al usuario). `secondary`: tras daño, con prob. `chance`%, aplica su status/volatile_status/boosts/self_boosts. Etapas ya en tope: "¡No puede subir/bajar más!".
- Estados (uno a la vez; no se pisan): par (vel x0.5; 25% no actúa), brn (1/16 PSmax por turno; ataque físico x0.5), psn (1/8), tox (n/16, n=1,2,... se reinicia al cambiar), slp (1-3 turnos sin actuar, aleatorio al aplicar), frz (20% de descongelar al intentar actuar). Inmunes: fire a brn, poison/steel a psn/tox, electric a par, ice a frz.
- Volátiles soportados: `confusion` (2-5 turnos; 1/3 de golpearse: poder 40, físico sin tipo, sin crítico) y `flinch` (retroceso: solo si el objetivo aún no ha actuado este turno; el efecto dura ese turno). Se pierden al cambiar. Cualquier otro `volatile_status` se ignora.
- Sin PP en todos: usa Forcejeo (tipo none, poder 50, recoil 1/4 de PSmax, sin PP) definido en `battle.json`.
- No soportado: solo se aplica el daño (si lo hay: carga/recarga se ignoran, golpea al instante); movimiento de estado sin efecto soportado muestra "¡Pero no pasó nada!". Gastan PP igualmente.
- Excluidos al aprender (solo útiles en dobles): `target` en `["adjacentAlly","adjacentAllyOrSelf","allies","allyTeam"]` o `volatile_status` en `["helpinghand","followme","ragepowder"]` (lista en `battle.json: excluded_targets/excluded_volatiles`). Un `target` `scripted` con power null también se excluye.
- Huir (solo salvaje): F = floor(vel_jugador*128/vel_salvaje) + 30*intentos; si vel_jugador >= vel_salvaje éxito; si no éxito si `rand(0..255) < F`. Fallo: el rival ataca.

IA: Salvaje = movimiento al azar entre los de PP>0. Elegido ("jugador típico") = movimiento con mayor daño esperado (daño medio sin crítico x accuracy/100, con STAB y tipo); si todos son de estado, al azar; no cambia; si PS < 50% al inicio del turno y le queda objeto, usa 1 Hiperpoción (cura 200) y pierde el turno (una vez). Sustituto: siguiente en orden.

## Captura (solo salvajes; Poké Ball x1)
`a = floor((3*PSmax - 2*PS) * catch_rate * bola / (3*PSmax)) * bono` (bono: slp/frz 2, par/brn/psn/tox 1.5, resto 1; PS actual min 1). Si a >= 255 capturado. Si no: `b = floor(1048560 / sqrt(sqrt(16711680 / a)))`; hasta 4 sacudidas, cada una pasa si `rand(0..65535) < b`; 4 pasadas = capturado. Mensajes: "¡Lanzaste una Poké Ball!", "Ha fallado... ¡Casi!" según sacudidas (0: "¡Se escapó enseguida!", 1: "¡Ha salido de la bola!", 2: "¡Qué cerca!", 3: "¡Casi lo atrapas!"), "¡Atrapado! {name_es} se une a tu equipo". Gastar la bola cuenta como turno (el rival ataca si falla). Captura da XP como derrota. Hasta 6 en equipo; si no, PC.

## Experiencia y evolución
- Al caer el rival: `exp = floor(base_exp * N_rival / 7)`, x1.5 si es de entrenador; se reparte a partes iguales (floor, mín. 1) entre los Pokémon del jugador que participaron y siguen vivos.
- Curvas (`exp_total(n)`, n=nivel, total mínimo 0; nivel 100 tope): medium n^3; fast floor(4n^3/5); slow floor(5n^3/4); medium_slow floor(6n^3/5 - 15n^2 + 100n - 140); erratic (slow_then_very_fast) y fluctuating (fast_then_very_slow) por tramos Gen 3 en `data/balance/exp_curves.json`. Las 6 aparecen en `data/species`.
- Subir de nivel: recalcula stats; PS actual += diferencia de PSmax. Mensaje "¡{name_es} subió al nivel N!".
- Movimientos iniciales: los 4 últimos del `learnset_level` con nivel <= actual (sin repetir, sin excluidos). Al subir, por cada entrada con nivel en (anterior, nuevo] no excluida: si hay <4 se aprende; si hay 4, menú "¿Olvidar cuál?" (4 movimientos + "No aprender").
- Evolución: tras terminar el combate, si `evolutions` tiene `method=="level"`, `condition` null y nivel actual >= `level`: pantalla "¡{name_es} evoluciona!" con opción No. Cambia especie, recalcula stats (PS actual += diferencia), conserva movimientos. Otros métodos se ignoran.

## Entrenador de prueba
`data/trainers/elegido_prueba.json`. Equipo: 2 especies al azar sin repetir del pool; nivel = floor(media de niveles de TODO el equipo del jugador) + 2 (mín. 2, máx. 100). Victoria: dinero `50 * nivel medio del rival` + XP x1.5. Derrota (todos los elegidos caídos): multa floor(25% del dinero) y vuelta al hub. Tras ganar o perder, vuelta al hub.

## Casos borde
- Equipo sin Pokémon aptos: "Buscar"/"Combatir" bloqueados con aviso.
- Cambiar con el activo caído no gasta turno. Último vivo no puede "cambiar".
- Captura exitosa o huida exitosa terminan el combate sin que el rival actúe; si fallan, el rival ataca.
- Poción en Pokémon lleno o caído: no permitida (no gasta objeto). No hay revivir.
- Misma especie en pool del Elegido en distinto orden: aleatorio con semilla inyectable (RNG pasado por parámetro para tests).
- Pokémon que caen por daño de estado: el rival no recibe XP extra (sí el que participó).
- Ambos caen en el mismo turno (retroceso/estado): cuenta como derrota del rival para la XP y el jugador sustituye primero; si el jugador no tiene más, pierde.

## Criterios de aceptación (tests GUT, lógica sin nodos, RNG inyectable)
1. PS/stats: pidgey N5 = 19 PS y atk 10 (fórmula, IV 15).
2. Etapas: +2 -> x2, -2 -> x0.5; clamp en +-6; precisión usa (3+n)/3.
3. Daño de referencia (N50, P80, A100, D100, sin modificadores, roll 1.0) = 37; roll 0.85 = 31.
4. STAB x1.5; efectividad 2x, 0.25x y 0 (daño 0, "No afecta") con `types.json`.
5. Crítico: x1.5, ignora etapas desfavorables; ratio 1 = 1/24 en 24000 tiradas (+-10%).
6. brn reduce físico a la mitad y no el especial.
7. `fixed_damage` 40 y "level" correctos; inmunidad de tipo respetada.
8. multihit [2,5] da distribución 35/35/15/15 (+-3%); fijo 2 golpea 2.
9. drain y recoil con mínimo 1; heal no pasa de PSmax.
10. Orden: prioridad > velocidad; par x0.5 vel; empate usa RNG.
11. Par 25% sin actuar; slp 1-3 turnos; frz 20% descongela; tox sube n; inmunidades de tipo a estados.
12. Confusión 2-5 turnos y autogolpe 1/3; flinch solo si el objetivo no actuó; volátiles se limpian al cambiar.
13. `secondary` aplica con probabilidad `chance` (+-3% en 10000 tiradas).
14. Movimiento de estado sin efecto soportado emite "¡Pero no pasó nada!"; volatile_status no soportado se ignora.
15. Filtro doble: ningún movimiento aprendible tiene target en `excluded_targets` (verificado sobre todo el roster).
16. Sin PP usa Forcejeo con recoil 1/4.
17. Huir: fórmula (éxito si vel>=rival; F con intentos); imposible contra entrenador.
18. Captura: a, b y sacudidas correctos para catch_rate 255 / 45 / 3, PS plenos y 1 PS, con slp y sin estado; a>=255 captura segura.
19. Captura con equipo lleno envía a `box`.
20. XP: floor(base_exp*N/7), x1.5 entrenador, reparto entre participantes.
21. Curvas: `exp_total` de las 6 para n=2, 50, 100 coincide con tabla de referencia en `exp_curves.json`.
22. Subir varios niveles de golpe aprende todos los movimientos intermedios; con 4 movimientos pide olvidar/descartar; excluidos nunca se ofrecen.
23. Evolución por nivel a >= `level` y condition null; ignora otros métodos; recalcula stats.
24. Elegido: equipo 2, nivel = floor(media)+2, elige movimiento de mayor daño esperado, usa Hiperpoción una vez a <50% y nunca cambia.
25. Salvaje: solo elige movimientos con PP>0.
26. Selección de 2 en entrenador: no se pueden sacar más; solo esos participan.
27. Premio 50*nivel; multa 25% (y 10% salvaje) con floor; centro: coste `max(50,10*suma niveles)`, restaura PS/PP/estado, dinero nunca <0.
28. Encuentros: la tabla suma pesos 100, niveles 2-6, especies existentes; muestreo respeta pesos (+-3%).
29. Todos los textos de combate usan `name_es`; ninguna especie/movimiento/clase aparece en `src/`.

UI (prueba manual): botones táctiles >= 24 px de alto en 256x192; ratón/táctil por toque, teclado con flechas + Enter/Z (aceptar) y Esc/X (atrás). Mensajes con "avanzar" por toque/tecla.

## Datos nuevos
- `data/encounters/ruta3_prueba.json`: `{"id":"ruta3_prueba","name_es":"Ruta 3 (prueba)","entries":[{"species":"rattata","min":2,"max":5,"weight":24},{"species":"pidgey","min":2,"max":5,"weight":18},{"species":"caterpie","min":2,"max":4,"weight":14},{"species":"zubat","min":3,"max":6,"weight":10},{"species":"geodude","min":3,"max":6,"weight":8},{"species":"oddish","min":3,"max":6,"weight":8},{"species":"machop","min":3,"max":6,"weight":6},{"species":"magikarp","min":2,"max":5,"weight":5},{"species":"sandshrew","min":3,"max":6,"weight":4},{"species":"pikachu","min":3,"max":5,"weight":3}]}` (pesos suman 100; nivel uniforme en [min,max]).
- `data/trainers/elegido_prueba.json`: `{"id":"elegido_prueba","name_es":"Elegido de prueba","ai":"typical_player","team_size":2,"level_offset":2,"pool":["rattata","pidgey","geodude","machop","oddish","zubat"],"items":{"hyper_potion":1},"prize_per_level":50,"fine_pct":25}`.
- `data/items.json`: `{"poke_ball":{"name_es":"Poké Ball","type":"ball","catch_mult":1},"potion":{"name_es":"Poción","type":"heal","amount":20},"hyper_potion":{"name_es":"Hiperpoción","type":"heal","amount":200}}`.
- `data/balance/battle.json`: `{"iv":15,"crit_stage_probs":[0.0416667,0.125,0.5,1],"crit_mult":1.5,"stab":1.5,"roll_min":0.85,"excluded_targets":["adjacentAlly","adjacentAllyOrSelf","allies","allyTeam"],"excluded_volatiles":["helpinghand","followme","ragepowder"],"struggle":{"power":50,"recoil":[1,4]},"center":{"per_level":10,"min":50},"wild_fine_pct":10,"start":{"money":1000,"items":{"poke_ball":8,"potion":5}}}`.
- `data/balance/exp_curves.json`: fórmulas/tablas de referencia de las 6 curvas (valores de prueba n=2, 50, 100).
- `data/dialogue/battle_es.json`: plantillas de mensajes (`{name}`, `{move}`, `{n}`) para combate, captura, centro (gag de cobro) y derrota.

## Fuera de alcance
Overworld, reputación real y su subida, tienda, PC con UI, reviver, bolas distintas, objetos de combate (X Attack...), clima/terreno/trampas/pantallas, habilidades, objetos equipados, naturalezas/IV/EV, dobles, cambios por estado `partiallytrapped`, evoluciones por piedra/amistad/intercambio, guardado (`SaveSystem`), gimnasio, Liga, audio final y sprites de entrenador definitivos.
