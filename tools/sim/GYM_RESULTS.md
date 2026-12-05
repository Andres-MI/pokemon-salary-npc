# Balance del gimnasio (fase 5)

Simulador: `tools/sim/gym_day.gd`, semilla 7, 100 jornadas por celda (nivel 15, 5 jornadas/semana, alquiler 600). Comandos en `tools/sim/README.md`.
Jugador del lider = duelo real con perfil `prepared`.

## Parametros: antes y despues

| Parametro (`data/gym/`) | Antes | Despues | Motivo |
|---|---|---|---|
| config `cap_per_helper` | 2 | 3 | Un ayudante atiende los 3 retadores base; al lider llegan 1-2 y no 3 |
| config `fee` | 60 | 55 | Compensa el techo tardio; semana inicial sigue en +125 |
| config `sponsor_per_rep` | 3 | 1 | Patrocinio rep 50 era 150/dia: dominaba el neto tardio |
| helpers becario `level_offset` / `size_minus` | -5 / 2 | -1 / 1 | Ganaba 6% a novatos; ahora ~45-58% |
| helpers cunado `level_offset`/`size_minus`/`max_bst`/`wage` | -3/1/430/150 | -1/1/430/220 | ~47-50% |
| helpers jubilado `level_offset`/`size_minus`/`max_bst`/`wage` | -2/1/470/200 | -1/1/520/600 | ~45-58%; el sueldo frena el neto tardio |
| helpers becario `wage` | 100 | 100 | sin cambio |
| upgrades goteras `cost` | 600 | 450 | amortiza en 3,0 sem |
| upgrades palomas `cost` | 300 | 100 | con sponsor/rep 1 el efecto es pequeno |
| upgrades suelo `cost` / `fee_add` | 800 / +10 | 700 / +10 | 3,5 sem |
| upgrades decoracion `cost` / `sponsor_mult` | 1000 / 1.25 | 400 / 1.5 | 3,2 sem (rep 50) |
| upgrades sala_1 / sala_3 `cost` | 500 / 1400 | 600 / 1000 | 2,2 / 3,1 sem |
| upgrades ayudantes_2 `cost` | 1400 | 1000 | no da ingreso: alivia al lider |

Sin cambios: `challengers_base` 3, `delta`/`size` de retadores, `rep.*`, sala_2 (900), ayudantes_1 (700).
Nota: `max_bst` mueve mucho el resultado (el pool de especies cambia); el sim es ruidoso entre perfiles (+-8 pts).

## Antes (config del encargo, 60 dias, rep 0/25/50)

| Configuracion | helper_win_rate | retadores al lider/dia | income_day | net_week |
|---|---|---|---|---|
| becario, goteras+palomas | 6% / 1% / 14% | 2,88 / 2,98 / 2,72 | 180 / 255 / 330 | 200 / 575 / 950 |
| cunado, goteras+palomas | 33% / 37% / 38% | 2,33 / 2,27 / 2,25 | 180 / 255 / 330 | 150 / 525 / 900 |
| 3 ayudantes, todas las mejoras | 37% / 23% / 34% | 3,77 / 4,63 / 3,95 | 420 / 514 / 608 | 1050 / 1520 / 1990 |

## Despues (rep 0 / 25 / 50)

| Configuracion | rep | helper_win_rate | retadores al lider/dia | income_day | net_week |
|---|---|---|---|---|---|
| 1 becario, goteras+palomas | 0 | 45% | 1.65 | 165.0 | 125.0 |
| 1 becario, goteras+palomas | 25 | 57% | 1.28 | 190.0 | 250.0 |
| 1 becario, goteras+palomas | 50 | 42% | 1.75 | 215.0 | 375.0 |
| 1 cunado, goteras+palomas | 0 | 50% | 1.49 | 165.0 | 5.0 |
| 1 cunado, goteras+palomas | 25 | 47% | 1.58 | 190.0 | 130.0 |
| 1 cunado, goteras+palomas | 50 | 48% | 1.57 | 215.0 | 255.0 |
| 1 jubilado, goteras+palomas | 0 | 45% | 1.65 | 165.0 | -375.0 |
| 1 jubilado, goteras+palomas | 25 | 49% | 1.54 | 190.0 | -250.0 |
| 1 jubilado, goteras+palomas | 50 | 58% | 1.26 | 215.0 | -125.0 |
| becario+cunado, +suelo+sala_1+ayudantes_1 | 0 | 48% | 2.1 | 260.0 | 380.0 |
| becario+cunado, +suelo+sala_1+ayudantes_1 | 25 | 50% | 2.01 | 285.0 | 505.0 |
| becario+cunado, +suelo+sala_1+ayudantes_1 | 50 | 45% | 2.2 | 310.0 | 630.0 |
| 3 ayudantes, todas las mejoras | 0 | 50% | 3.0 | 390.0 | 430.0 |
| 3 ayudantes, todas las mejoras | 25 | 42% | 3.46 | 428.0 | 620.0 |
| 3 ayudantes, todas las mejoras | 50 | 50% | 2.98 | 465.0 | 805.0 |

El jubilado solo con 3 retadores y sin mejoras pierde dinero (sueldo 600): se contrata cuando ya hay salas/ayudantes (ver ultima fila).
Techo tardio (3 ayudantes, todas las mejoras, rep 50): 805/semana. Primera semana (becario, goteras+palomas, rep 0): +125.

## Amortizacion (semanas = coste / incremento de net_week, escalera acumulativa, rep 25 / rep 50)

| Mejora | Coste | Delta net_week | Semanas |
|---|---|---|---|
| goteras | 450 | +149 / +148 | 3,0 / 3,0 |
| palomas | 100 | +30 / +60 | 3,3 / 1,7 |
| sala_1 | 600 | +275 / +275 | 2,2 / 2,2 |
| suelo | 700 | +200 / +200 | 3,5 / 3,5 |
| decoracion | 400 | +65 / +125 | 6,2 / 3,2 |
| sala_2 | 900 | +325 / +325 | 2,8 / 2,8 |
| sala_3 | 1000 | +325 / +325 | 3,1 / 3,1 |
| ayudantes_1/2 | 700 / 1000 | sin ingreso directo (restan sueldo) | alivian al lider: 3 ayudantes dejan 3,0-3,5 retadores con N=6 |

## Pendiente
No se midieron: win rate del jugador por perfil de retador, rep de equilibrio tras 4 semanas ni 3 jornadas/semana (`--open-days 3`).
