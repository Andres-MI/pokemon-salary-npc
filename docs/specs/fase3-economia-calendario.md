# Spec Fase 3: calendario, noche/día, funcionario y almazara

PREGUNTA (valor por defecto propuesto, no bloquea):
1. Dormir NO cura al equipo (el Centro cobra por eso). Por defecto: no cura.
2. Aprobar a quien no debía: solo multa de dinero, sin bajar reputación (GDD no fija baja por "error administrativo"). Por defecto: sin reputación.
3. Firmar el alquiler sin requisito de reputación (GDD dice que la reputación desbloquea edificios; en el prototipo máx. 25). Por defecto: sin requisito.
4. El trabajo de funcionario sigue disponible tras alquilar la almazara (en GDD solo desaparece al **abrir** el gimnasio, fase 5). Por defecto: sigue.
5. Estaciones solo etiqueta (sin tinte ni tablas por estación en esta fase). Por defecto: etiqueta.
6. Nombres de tipos en español: no existen en `types.json`; se añade `data/dialogue/types_es.json`.

## Objetivo
El tiempo pasa por lo que haces (no por reloj): cada día combinas explorar, cazar y fichar como funcionario examinador para reunir el dinero de la almazara en ~10-15 días, con un pueblo y una ruta que cambian de cara de noche.

## Calendario (`Calendar` autoload, lógica pura en `CalendarModel`)
- Estado: `day_index` (0 = Lunes, Primavera 1), `slot` (0 mañana, 1 tarde, 2 noche), `points` (0..11). Inicio: day 0, mañana, 0.
- Franja = 12 puntos de acción. Puntos: combate terminado (salvaje o entrenador, gane/pierda) +2; warp de puerta/borde +1; cura en el Centro +1; compra confirmada en Tienda +1. Pasos, menús y diálogos: 0. Warps de scripts (turno de trabajo, dormir) no cuentan.
- Al terminar la acción (nunca a mitad de combate/diálogo), si `points >= 12`: `slot += 1`, `points -= 12` (el sobrante pasa a la siguiente). Aviso breve "Es de tarde/noche."
- Trabajo de funcionario: consume la franja actual entera (`slot += 1`, `points = 0`).
- Noche llena (`slot == 2` y `points >= 12`): **sueño forzado** (sí hay "tras X acciones"): fundido, despiertas en la cama de casa al día siguiente, sin multa ni cura; gag de la madre (`dlg_sueno_forzado`). Si hay trabajo/diálogo en curso espera a volver al mapa.
- Dormir: interactuar con la cama de casa (confirmación que muestra fecha de mañana). `day_index += 1`, `slot = 0`, `points = 0`. Se puede dormir a cualquier hora.
- Fecha: `weekday = day_index % 7` (Lunes..Domingo); `day_of_month = day_index % 28 + 1`; `season = (day_index / 28) % 4` (Primavera, Verano, Otoño, Invierno; 28 días = 4 semanas; año = 112 días). Texto: "Lunes 3 de Primavera - Tarde".
- Se muestra en el menú de pausa (cabecera) y en la pantalla de dormir ("Lunes 3 -> Martes 4").
- Al cambiar de día: se ejecutan hooks (`day_changed` señal): alquiler (abajo), reseteo de turno de trabajo.

## Noche/día visual
- `CanvasModulate` por mapa según franja. Color multiplicativo (`data/balance/calendar.json`): mañana (1,1,1); tarde (1.0,0.86,0.72); noche (0.42,0.48,0.82). Mapas `outdoor:true` fuerza 100%; interiores `lerp(blanco, color, 0.25)`. UI y combate sin tinte. Cambio de franja en el mapa: tween 1,0 s; al cargar mapa: instantáneo.
- Encuentros: `entries_for(zone, slot_id)` -> si la tabla tiene `slots[slot_id]` usa esa; si no, `entries`. Tarde = base. Noche en `ruta3_prueba` (mode `replace`).

## Funcionario examinador
**Desbloqueo**: tener `free_movement`; hablar con el Jefe de negociado en el Ayuntamiento y aceptar la "oposición interina" (gag de formularios). Fija flag `civil_applied` y `civil_start_day = day_index + 1`: el trámite tarda un día.
**Turno** (Jefe, opción "Iniciar turno"). Condiciones (si no, diálogo con el motivo): `civil_applied` y `day_index >= civil_start_day`; no domingo (`weekday != 6`); slot mañana o tarde; `work_done_day != day_index`. Al iniciar: fundido a `ayuntamiento_sala`; no se puede cancelar. Al acabar: vuelves frente al Jefe, cobras, `work_done_day = day_index`, el turno consume la franja.
1. N aspirantes: 2 con prob. 0.4, si no 1. Cada aspirante es Elegido con prob. 0.15 (máx. 1 por turno); si no, normal con `skill` uniforme [0.4, 0.9]. Elegido: skill 1.0 (señala, "...").
2. **Examen** (5 preguntas por aspirante): se muestra "¿Multiplicador de {atk} contra {def}?" y la respuesta del aspirante (x0, x0,5, x1, x2). Se sortea el multiplicador objetivo con pesos {0: 0.1, 0.5: 0.3, 1: 0.3, 2: 0.3} y un par (atk, def) de `types.json` `chart` con ese valor. El aspirante acierta con prob. `skill`; si falla, otra respuesta al azar distinta. El jugador marca Correcta/Incorrecta; no hay límite de tiempo.
3. Resultado: `declared_pass = marcadas Correctas >= 3`; `real_pass = aciertos reales >= 3`; `perfect = 5/5 marcas bien`. Aprobar a quien no debía (`declared_pass && !real_pass`): multa. Suspender a quien sí aprobaba: sin multa, sin bonus, gag de reclamación.
4. **Combate** por aspirante, tras su examen, con el equipo de alquiler (3 Pokémon, curado completo antes de cada combate). Nivel de alquiler `L = clamp(round(nivel medio de tu equipo), 5, 100)`. Aspirante normal: 2 Pokémon, nivel `L-1..L`; Elegido: 3 Pokémon, nivel `L+2`. Sin captura, sin objetos de mochila, sin XP/premio/multa/reputación. Perder no tiene castigo (solo pierdes el bonus). IA fase 1.
5. **Paga** = `base 150` + `60` por aspirante con examen perfecto + `80` por victoria (`150` si era Elegido) - `200` por aprobado indebido; mínimo 0. Pantalla de recibo con desglose.
Esperanza ~300 por turno (rango 0-430 con 2 aspirantes).

## Almazara y alquiler
- Almazara cerrada en el pueblo, cartel "Se alquila" y Agente inmobiliario. Datos en `data/buildings.json`: fianza **2400**, alquiler semanal **600**; coste de firma = fianza + 1ª semana = **3000** (la meta).
- Hablar con el agente: info la 1ª vez; si `money >= 3000` ofrece firmar (Sí/No): cobra 3000, `gym_rented = true`, `rent_next_due = day_index + 7`, la puerta se abre. Si falta dinero: dice cuánto.
- Interior `almazara` (10x8): vacío, goteras, palomas (NPC/objetos decorativos con gag). Sin mecánicas (gestión = fase 5).
- **Alquiler semanal**: en `day_changed`, si `gym_rented` y `day_index >= rent_next_due`: cobra 600 si `money >= 600` (`rent_next_due += 7`); si no, no cobra nada, `rent_missed += 1`, `rent_debt += 600`, aviso al despertar (`dlg_alquiler_impago`) y `rent_next_due += 7`. Consecuencias: fase 5.
- Menú de pausa: sin firmar, barra "Almazara: {money} / 3000" (`min(money,3000)/3000`); firmado: "Próximo alquiler: en {n} días (600)" y deuda si hay.

## Economía (cifras; se añaden a `balance/`)
Se mantienen: premio 50*nivel medio rival, multas 15%/25%, cura Centro `max(50, 10*suma niveles)`, Tienda (Ball 200, Poción 100, Hiper 600). Nuevo: ver arriba (funcionario, alquiler).
**Cuenta** (jugando normal): dinero inicial 1000 + 4 entrenadores 825 (175+150+225+275) + Elegido ~400 (niv ~8) = 2225; gastos no laborales: compras ~700 + 4 curas ~400 + 1 multa ~150 + extras ~500 = 1750; neto ~475. Faltan ~2525 para 3000 -> ~8,4 turnos de ~300. Con asistencia ~75% (no todos los días, 1er día de trámite, domingos cerrados) = **~11 días**; rango 10-15. `balance` simula y ajusta `base_pay`.

## Mapas
- `pueblo`: Ayuntamiento (edificio ~8x5) ocupando la parcela decorativa NE (x≈17-24, y≈5-9), puerta ≈ (20,9) [`tools/gen_maps.py` ajusta]. Almazara (~5x3) en el hueco libre del este (x≈23-27, y≈10-12), puerta ≈ (25,12), cartel (23,12), Agente inmobiliario ≈ (25,13). Todo alcanzable y sin pisar warps/NPC actuales.
- `ayuntamiento` (14x10): salida sur; Jefe de negociado tras escritorio; mostrador con Funcionaria de ventanilla (gag); 2 ciudadanos en cola; puerta a sala (bloqueada fuera de turno, `dlg_sala_ocupada`).
- `ayuntamiento_sala` (8x6): mesa de examen, silla del aspirante, pizarra. Solo accesible en turno.
- `almazara` (10x8): interior ruinoso. `casa`: cama (objeto interactivo `bed`) junto a pared norte.
- `ruta3` y mapas exteriores: `outdoor:true` ya presente; interiores `outdoor:false`.

## Datos nuevos
- `data/balance/calendar.json`:
`{"start":{"day_index":0,"slot":0},"slots":["manana","tarde","noche"],"points_per_slot":12,"points":{"combat":2,"warp":1,"heal":1,"shop":1},"week_len":7,"season_len_days":28,"closed_weekdays":{"ayuntamiento":[6]},"tint":{"manana":[1,1,1],"tarde":[1,0.86,0.72],"noche":[0.42,0.48,0.82]},"indoor_tint_strength":0.25,"tint_tween_s":1.0,"forced_sleep":true,"weekday_names_es":["Lunes","Martes","Miércoles","Jueves","Viernes","Sábado","Domingo"],"season_names_es":["Primavera","Verano","Otoño","Invierno"],"slot_names_es":["Mañana","Tarde","Noche"]}`
- `data/encounters/ruta3_prueba.json`: añadir `"slots":{"noche":{"mode":"replace","entries":[...]}}`. Noche: rattata 2-5 w10, poochyena 2-5 w16, zubat 3-6 w14, venonat 3-6 w12, meowth 2-5 w12, ekans 3-5 w8, houndour 3-5 w6, murkrow 3-6 w4, gastly 3-5 w4.
- `data/exam/exam.json`: `{"questions_per_aspirant":5,"pass_threshold":3,"aspirants_two_chance":0.4,"elegido_chance":0.15,"skill_range":[0.4,0.9],"multiplier_weights":{"0":0.1,"0.5":0.3,"1":0.3,"2":0.3},"pay":{"base":150,"perfect_bonus":60,"win_bonus":80,"elegido_win_bonus":150,"wrong_pass_penalty":200},"aspirant":{"team_size":2,"level_delta":[-1,0],"pool":["pidgey","rattata","caterpie","meowth","machop","geodude","oddish","zubat","psyduck","growlithe"],"sprites":["camper","hiker","little_boy","channeler"]},"elegido":{"team_size":3,"level_delta":2}}`
- `data/rental/ayuntamiento.json`: `{"id":"ayuntamiento","min_level":5,"max_level":100,"team":["growlithe","poliwag","oddish"],"moves":"last_learned"}`
- `data/buildings.json`: `{"almazara":{"name_es":"Almazara en ruinas","map":"pueblo","interior":"almazara","deposit":2400,"weekly_rent":600,"rent_period_days":7}}`
- `data/dialogue/types_es.json`: nombre es de los 18 tipos. `data/dialogue/exam_es.json` (narrativa) con `aspirant_names` (12 nombres).
- Guardado: `version` 2; campos `calendar{day_index,slot,points}`, flags `civil_applied`, `civil_start_day`, `work_done_day`, `gym_rented`, `rent_next_due`, `rent_missed`, `rent_debt`. Un save v1 se migra a calendario inicial. Turno de trabajo no se guarda (solo desde menú).
- Diálogos (IDs e intención): `dlg_cama_confirmar`, `dlg_dormir` (amanece, fecha), `dlg_sueno_forzado` (madre te arrastra), `dlg_franja_{tarde,noche}`; `dlg_jefe_{saludo,solicitud,tramite_manana,iniciar,domingo,noche,ya_hoy}` (burocracia); `dlg_ventanilla`, `dlg_ciudadano_{1,2}`, `dlg_sala_ocupada`; `dlg_examen_{intro,correcta,incorrecta,resultado}`, `dlg_aprobado_indebido`, `dlg_reclamacion`, `dlg_recibo`; `dlg_inmo_{info,firmar,sin_dinero,firmado}`, `dlg_cartel_almazara`, `dlg_almazara_{cerrada,palomas,goteras}`, `dlg_alquiler_{cobrado,impago}`; UI: `ui_meta_almazara`, `ui_proximo_alquiler`.

## Casos borde
- Combate que cruza franja: la franja cambia al volver al mapa; noche llena mid-combate: sueño forzado después. Varias franjas de golpe imposibles (máx. +2 puntos por acción).
- Trabajar a la tarde: pasa a noche; con noche ya llena el sueño forzado salta antes de poder trabajar.
- Dormir con turno hecho/no hecho: `work_done_day` solo compara con el día actual.
- Dinero < coste de firma: no cobra; dinero nunca < 0 (alquiler/multa de examen).
- Alquiler vence en domingo/fin de semana: igual, sin excepciones. Dormir varios días no existe (1 día por vez).
- Elegido aspirante y equipo del jugador sin Pokémon aptos: el turno funciona (usa alquiler). Equipo vacío: `L = 5`.
- Aspirante con tipo ausente de chart: no ocurre; pares sin valor del multiplicador pedido se resortean.
- Cargar save en medio de día: calendario exacto; tinte instantáneo.

## Criterios de aceptación (GUT, sin nodos)
1. `CalendarModel`: +2/+1 puntos según acción; 12 puntos -> siguiente franja con sobrante; noche llena -> `forced_sleep`.
2. Dormir: `day_index+1`, slot 0, points 0; fecha/estación para índices 0, 6, 27, 28, 111, 112.
3. Trabajo consume franja (slot+1, points 0); bloqueado domingo, noche, mismo día, antes de `civil_start_day`, sin `free_movement`.
4. Tinte: mapa outdoor 100%, interior 25%; noche más oscuro que tarde (canal azul > rojo).
5. `entries_for("ruta3_prueba", noche)` solo devuelve especies de la lista nocturna; mañana/tarde la base; todas existen en `data/species`.
6. Generador de preguntas: 5 por aspirante; respuesta verdadera = `chart`; 1000 muestras: pesos de multiplicador +-5%; respuesta falsa nunca igual a la verdadera.
7. Resultado de examen: tabla (marcas, aciertos reales) -> `declared_pass/real_pass/perfect/multa` correcta (incluido 3/5 en el borde).
8. Paga: fórmula `150+60p+80w(+150 Elegido)-200m`, mínimo 0; ejemplos 0 y 430.
9. Nivel alquiler `clamp(round(media),5,100)`; aspirante `L-1..L`, Elegido `L+2`; equipo vacío -> 5.
10. Alquiler: firma cobra 3000 solo si `money>=3000`; `gym_rented`; cobro a +7 días; impago no cobra y suma `rent_missed/rent_debt`; dinero >= 0.
11. Barra de meta `min(money,3000)/3000`; tras firmar pasa a próximo alquiler.
12. Save v2 round-trip del calendario y flags; v1 migra; mapas nuevos cargan, warps simétricos, sin sólidos en spawn; diálogos/sprites referenciados existen; ninguna especie/tipo en `src/`.
13. Simulación (balance, no GUT): meta alcanzable en 10-15 días con asistencia 75%.

## Fuera de alcance
Gestión del gimnasio (ayudantes, retadores, mejoras, mudanza, devolución de fianza, consecuencias del impago), Liga y Alto Mando, efectos por estación (tinte/encuentros), venta de capturas y objetos, encargos, Elegidos en segundo plano, calendario de eventos, música/sfx, mensajes de reputación por gimnasio cerrado, equipo de alquiler escalonado por tiers.
