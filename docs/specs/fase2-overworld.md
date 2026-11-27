# Spec Fase 2: overworld jugable

PREGUNTA (valores por defecto propuestos, no bloquean):
1. Derrota contra entrenador NPC: multa 15% del dinero; despiertas en la entrada del Centro con el equipo curado sin cobrar (ya te multaron). Contra el Elegido: multa 25% (fase 1), mismo regreso.
2. Reputación: entrenador NPC +4 (una vez), Elegido miniboss +8 (una vez), perder contra el Elegido +1 (una vez; "aguantar", GDD 07). Máximo del prototipo = 4*4+8+1 = 25 -> equipo 3 (umbral 20). Cifras de `data/balance/overworld.json`, provisionales hasta simulación.
3. Entrenadores NPC: nivel fijo (3-6) por entrenador, no escalan al jugador. Premio = `prize_per_level` (50) * nivel medio rival; XP x1.5 como fase 1.
4. Casilla del tutorial (opcional): SÍ se incluye, es corta (ver Pueblo).
5. Objetos del suelo: recogidos una sola vez (flag). Contenido en `data/maps/`.
6. Nombre del pueblo: "Villanueva del Cupo" (cupo = límite de equipo; gag de sindicato). Ruta: "Ruta 3".
7. Los sprites chico/chica de las clases son provisionales (arte verifica visualmente; editable en `classes.json`).

## Objetivo
Dejar de elegir en un menú y **pasear**: sales de casa, compras, te curas (cobrando), cazas en la hierba, esquivas miradas de entrenadores NPC y te mides con el Elegido. Valida el bucle de exploración, el guardado y la comedia NPC.

## Pantalla y controles
- Base 512x384, `stretch canvas_items`, fuente Pixelify Sans. Tiles 16 px, cámara zoom x2 (~16x12 tiles visibles). Se rehace toda la UI de fase 1 a 512x384 (sprites de combate 96 px x2). Botones táctiles >= 48 px.
- Teclado: flechas/WASD mover; Z/Enter = A (interactuar/aceptar); X/Esc = B (atrás; mantenido = correr); Enter/Esc en mapa = menú. Mando equivalente. Cruceta virtual + A/B/Menú solo si `DisplayServer.is_touchscreen_available()`.

## Movimiento
- Por casillas, 4 direcciones. Andar: 4 casillas/s (0,25 s por casilla); correr (B mantenido): 8 casillas/s. Animación de andar de 4 fotogramas por dirección (Ninja Adventure).
- Pulsar una dirección distinta a la actual primero gira (sin avanzar) si la pulsación dura < 0,1 s; si se mantiene, avanza. Entrada mantenida encadena casillas sin pausa.
- Colisión: casillas sólidas del mapa y NPC/objetos. Sin diagonales. Sin movimiento durante diálogo, combate, menú o transición.
- Warps: puerta/borde -> mapa destino + casilla + orientación; fundido 0,2 s. Entrar a un interior por puerta: sin correr dentro (solo andar).
- Interactuar (A): actúa sobre la casilla frente al jugador: NPC (se gira hacia ti y habla), cartel, objeto, mostrador. Si hay NPC en medio de un mostrador (Enfermera/Dependiente) a 2 casillas, también cuenta.
- Hierba alta: al entrar en una casilla de hierba, prob. 10% (andando) / 10% (corriendo) de encuentro, sin encuentro en la 1ª casilla tras un combate o warp. Tabla `ruta3_prueba`. Combate = fase 1; al terminar vuelves a la misma casilla. Equipo sin aptos: no hay encuentros (aviso una vez por mapa).

## Mapas (tamaños aproximados en tiles)
1. **Casa del jugador** (10x8): empiezas aquí (tras elegir clase/sexo/inicial, igual que fase 1). Madre junto a la mesa, TV, estantería (cartel), puerta abajo al pueblo. Gag de la madre sobre el Elegido (`dlg_madre_*`). No se puede salir sin hablar con la madre (te da 1000 de dinero y la mochila inicial de fase 1: 8 Poké Balls, 5 Pociones).
2. **Villanueva del Cupo** (30x24): casa del jugador (SO), Centro Pokémon (centro), Tienda (E), valla/pasto decorativo. Salida norte a Ruta 3 (cerrada por la **casilla del tutorial**: NPC "Agente de Movimiento" bloquea hasta que hablas con el NPC del sindicato y con él; te da la "licencia de movimiento libre" = flag `free_movement`; sin ella el agente te empuja de vuelta con gag). NPC: Sindicalista (gag de sindicato de NPC, cerca del Centro), Anciano de la valla (gag "siempre digo lo mismo"), Niño que bloquea una puerta inútil. 1 objeto en el suelo (Poción).
3. **Centro Pokémon** (12x10, interior): mostrador con Enfermera (cura de pago, regla de fase 1: `max(50, 10*suma niveles)`, sin dinero cura y deja 0), PC en la esquina (`pc_terminal`, solo aquí, abre la UI de PC), 1 NPC de sala de espera.
4. **Tienda** (10x8, interior): Dependiente en el mostrador. Compra (cantidad 1-99, aviso si falta dinero): Poké Ball 200, Poción 100, Hiperpoción 600 (fase 1 no vende; `data/shops/`). Sin venta en esta fase.
5. **Ruta 3** (22x40, vertical de sur a norte): entrada sur (al pueblo). Camino con 3 tramos de hierba alta (~25% del área). 4 entrenadores NPC en el camino con línea de visión; cartel junto a la entrada ("Ruta 3: Prohibido ser protagonista"); 2 objetos en el suelo (Poké Ball, Poción); el **Elegido miniboss** en el extremo norte bloqueando un puente/paso (te reta al llegar a 3 casillas); tras vencerle (o perder) el paso queda libre y no hay más mapa: cartel "Fin del prototipo" (`dlg_fin_prototipo`) y vuelves caminando.
   - Entrenadores (id, sprite, nivel/equipo, línea de visión): `t_ruta3_1` Hunter, 2 Pokémon niv 3-4, 4 casillas; `t_ruta3_2` Child, 1 niv 3, 3; `t_ruta3_3` Monk, 2 niv 4-5, 5; `t_ruta3_4` CamouflageGreen, 2 niv 5-6, 5. Especies del pool de `ruta3_prueba`.

## Entrenadores NPC
- Estado `idle`/`watching`. Línea de visión recta en la orientación del NPC hasta `sight` casillas, bloqueada por sólidos. Si el jugador entra: signo "!" 0,5 s, el NPC camina hasta quedar adyacente, diálogo previo, combate (fase 1). Entrenador nuevo tras ganar: diálogo de derrota, premio, reputación. Derrotado: flag `defeated:<id>`, no repite y no te ve; hablarle da línea postcombate.
- Límite de equipo: `team_size_by_reputation` (reputación actual; selección previa como fase 1). Rival usa su equipo completo.
- Un entrenador que te ve mientras otro combate/diálogo está activo espera. Dos que te ven a la vez: combate el más cercano primero.

## Menú de pausa
Pokémon (lista; detalle fase 1: stats, tipos, movimientos/PP; reordenar: elegir A, elegir B, intercambia), Mochila (lista de objetos con cantidad; usar Poción sobre un Pokémon herido, mismas reglas que fase 1; Poké Ball no usable fuera), Guardar (confirmación; "Guardado." sobre un slot), Opciones de prueba (las de fase 1), Salir al título (confirma; no guarda solo). No abre durante diálogo/combate/transición. PC solo desde el Centro.

## Guardado
- Un slot, `user://save.json` (`SaveSystem`), campo `version`. Título: **Continuar** (deshabilitado sin save) y **Nueva partida** (si hay save pide confirmar y lo sobrescribe al guardar, no antes).
- Guarda: mapa, casilla, orientación, equipo (especie, nivel, exp, PS, PP, estado, movimientos), PC (`box`), mochila, dinero, reputación, clase/sexo, `defeated` (ids de entrenadores), `flags` (`free_movement`, objetos recogidos, `elegido_beaten`...). Se carga exacto.
- Solo se guarda desde el menú (no en combate). Save corrupto o de versión desconocida: aviso y Continuar deshabilitado, no se borra.

## Casos borde
- Guardar y cargar con el equipo parcialmente herido/envenenado: se restaura igual.
- Hierba justo al salir de un warp o de un combate: sin encuentro.
- Entrenador te ve estando tú sobre una puerta o hierba: el combate de entrenador tiene prioridad sobre el encuentro.
- Dos entrenadores con visión cruzada: ver arriba.
- Derrota en la ruta: warp al Centro, flags de entrenadores derrotados se conservan; entrenador que te derrotó NO se marca derrotado.
- Mochila sin objeto o Pokémon lleno: no se gasta (fase 1).
- Pulsar menú durante la animación de una casilla: se abre al terminar la casilla.
- Tienda: cantidad*precio > dinero -> no compra. Dinero nunca < 0.
- Coger objeto con mochila "llena": no hay límite en el prototipo.
- Cerrar la aplicación a mitad de un combate: se pierde el combate (se vuelve al último guardado).

## Criterios de aceptación (tests GUT, lógica sin nodos)
1. Movimiento: andar avanza 1 casilla por 0,25 s, correr por 0,125 s; casilla sólida/NPC bloquea; giro corto no avanza.
2. Warps: cada puerta de cada mapa tiene destino válido y regreso simétrico (casilla destino es transitable).
3. Mapas: todos los `data/maps/*.json` cargan, sin casillas de spawn en sólido; sprites y diálogos referenciados existen.
4. Línea de visión: ve hasta `sight` casillas, bloqueada por sólido, no ve a su espalda; derrotado no ve.
5. Entrenador derrotado no repite tras guardar y cargar.
6. Reputación: +4 por NPC una sola vez, +8 Elegido una vez; tras 4 NPC y Elegido (24) `team_size` = 3; con rep 19 -> 2.
7. Premio/multa: floor(50*nivel medio); multa 15%/25%; dinero nunca < 0.
8. Encuentro: prob. 10% por casilla de hierba (10000 tiradas +-1%), sin encuentro tras warp/combate.
9. Tienda: compra descuenta precio*cantidad y suma objeto; sin dinero no compra.
10. Centro: cura de pago como fase 1 y PC accesible solo en mapa de Centro.
11. Save/load: round-trip idéntico de todos los campos listados; save corrupto no rompe; `version` desconocida rechazada.
12. Casilla del tutorial: sin `free_movement` el paso norte no se puede cruzar; con él sí.
13. Reordenar equipo: intercambia posiciones; no deja huecos ni duplicados.
14. Mochila: Poción sobre Pokémon lleno/caído no se gasta.
15. Clases: las 16 tienen `sprite.m` y `sprite.f` que existen en `characters/`; ninguna especie/clase/mapa aparece en `src/`.
16. Táctil: cruceta solo visible con pantalla táctil (prueba manual); resto de UI a 512x384.

## Datos nuevos
- `data/classes.json`: añadir `"sprite": {"m":"X","f":"Y"}` por clase. Propuesta (m/f): bug_catcher Boy/EggGirl; black_belt FighterRed/Villager6; medium Shaman/SorcererOrange; fisher Villager/Villager2; biker GladiatorBlue/Cavegirl2; bird_keeper Tengu/Tengu2; hiker Caveman/Cavegirl; scientist OldMan3/Villager3; gambler Noble/Villager4; burglar NinjaDark/Woman; gardener ManGreen/Villager5; skier Eskimo/NinjaEskimo; dragon_tamer Samurai/SamuraiBlue; worker Knight/OldWoman; punk NinjaGray/NinjaRed2; dancer NinjaYellow/Village6.
- `data/npcs.json`: sprites de rol: madre Woman; enfermera Princess; dependiente OldMan2; sindicalista Inspector; agente de movimiento Master; anciano OldMan; niño Child; elegido NinjaBlue; entrenadores arriba.
- `data/maps/`: casa, pueblo, centro, tienda, ruta3 (formato: arquitecto).
- `data/trainers/t_ruta3_1..4.json` (equipo, nivel, sight, premio, rep) y `elegido_prueba.json` reutilizado como miniboss (sin escalar: mismo nivel+2).
- `data/shops/tienda_pueblo.json`: `{"poke_ball":200,"potion":100,"hyper_potion":600}`.
- `data/balance/overworld.json`: velocidades, 10% encuentro, reputación (+4/+8/+1), multas 15/25%.
- `data/dialogue/overworld_es.json` (los escribe narrativa). IDs e intención:
  `dlg_madre_inicio` madre da dinero y avisa del Elegido; `dlg_madre_vuelta` madre repite gag; `dlg_cartel_casa` estantería/TV; `dlg_sindicalista` sindicato NPC, pide la "licencia"; `dlg_agente_sin_licencia` te frena con papeleo; `dlg_agente_licencia` entrega licencia; `dlg_anciano`; `dlg_nino`; `dlg_enfermera_*` (saludo, cobro, sin dinero, adiós; reutiliza `battle_es`); `dlg_dependiente_*` (bienvenida, comprar, falta dinero); `dlg_centro_espera`; `dlg_cartel_ruta3`; `dlg_t_ruta3_{1..4}_{pre,derrota,post}`; `dlg_elegido_{pre,derrota,victoria,post}`; `dlg_objeto_*` ("Encontraste {item}"); `dlg_fin_prototipo`; `dlg_guardado`, `dlg_confirmar_*` (UI).

## Fuera de alcance
Gran ciudad, gimnasio, calendario/estaciones, funcionario examinador, funicular/Liga, vender objetos, bicicleta/surf/ciclos día-noche, música/sfx finales, minimapa, varios slots, autoguardado, intercambio PC desde menú, huir de entrenadores NPC, NPC con rutas patrulla, mapas más allá de los 5 descritos.
