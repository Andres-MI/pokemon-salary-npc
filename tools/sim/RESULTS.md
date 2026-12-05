# Resultados de balance Elegidos/MC

Semilla 1, n=200 por celda y nivel (niveles medios 10, 20, 30; win_rate = media de los 3), limite de equipo 3, perfil `prepared`.
Comando: `godot --headless -s tools/sim/mc_winrate.gd -- --n 200 --seed 1 --archetypes all --levels 10,20,30 --medals all --limit 3 --streak 0,1,2 --profile prepared`.

## Causa de los timeouts
Duelos de 60 turnos sin dano: los Pokemon con un solo ataque (el resto, movimientos de estado) agotaban los PP del ataque y quedaban en bucle de estado (el motor no usa Struggle mientras queden PP en otros movimientos). Arreglo: `McTeamBuilder.ensure_attacks` (>=2 ataques; lo usan el MC y el jugador simulado). Timeouts: 25-30% -> 0,7% (419 de 63000).

## Cambios de parametros
| Parametro | Antes | Despues | Motivo |
|---|---|---|---|
| `delta` (balance/elegidos.json) | [2,2,3,3,4,4,5] | [2,2,2,2,2,2,1] | m6-7 eran <10%; curva casi plana |
| `elegido.team.level_mod` | 0 | -2 | el triangulo de tipos con bst<=420 pegaba mas que el jugador |
| `elegido.team.size_plus_from_medals` | 5 | 7 | +1 Pokemon en m5-6 hundia el win rate |
| `speedrunner.size_plus_from_medals` | 5 | 7 | idem |
| `nuzlocker.size_plus_from_medals` | 5 | 7 | idem |
| `nuzlocker.team.level_mod` | 0 | +1 | m1-4 demasiado facil con la nueva delta |
| `monotematico.team.level_mod` | +3 | +2 | 1 solo Pokemon con bst>=480 era el mas duro |
| Sin cambio | | | `speedrunner/coleccionista level_mod` 0 (spec -1/-2 los dejaba en 70-85%), filtros de pool, IA (heal_below/items), `cap`, `comp_*` |

Nota: `speedrunner` y `coleccionista` pasan a `level_mod` 0 (antes -1 y -2): cambio incluido en la tabla para quien actualice la spec.

## win_rate (%) prepared, por arquetipo x medallas
Streak 0 / 1 / 2 derrotas previas (compensacion -1 nivel por derrota).

| arquetipo | m | racha 0 | racha 1 | racha 2 |
|---|---|---|---|---|
| coleccionista | 1 | 52 | 60 | 71 |
| coleccionista | 2 | 51 | 61 | 73 |
| coleccionista | 3 | 51 | 60 | 71 |
| coleccionista | 4 | 49 | 64 | 74 |
| coleccionista | 5 | 52 | 62 | 69 |
| coleccionista | 6 | 51 | 61 | 72 |
| coleccionista | 7 | 61 | 68 | 85 |
| elegido | 1 | 49 | 62 | 73 |
| elegido | 2 | 46 | 63 | 72 |
| elegido | 3 | 47 | 64 | 70 |
| elegido | 4 | 45 | 63 | 73 |
| elegido | 5 | 47 | 65 | 75 |
| elegido | 6 | 45 | 63 | 74 |
| elegido | 7 | 56 | 62 | 82 |
| monotematico | 1 | 47 | 55 | 68 |
| monotematico | 2 | 46 | 55 | 65 |
| monotematico | 3 | 47 | 54 | 67 |
| monotematico | 4 | 48 | 52 | 65 |
| monotematico | 5 | 51 | 56 | 65 |
| monotematico | 6 | 47 | 56 | 65 |
| monotematico | 7 | 54 | 66 | 75 |
| nuzlocker | 1 | 54 | 66 | 72 |
| nuzlocker | 2 | 59 | 69 | 73 |
| nuzlocker | 3 | 56 | 68 | 73 |
| nuzlocker | 4 | 58 | 67 | 75 |
| nuzlocker | 5 | 55 | 68 | 75 |
| nuzlocker | 6 | 55 | 64 | 75 |
| nuzlocker | 7 | 48 | 58 | 66 |
| speedrunner | 1 | 52 | 60 | 68 |
| speedrunner | 2 | 52 | 56 | 66 |
| speedrunner | 3 | 52 | 59 | 72 |
| speedrunner | 4 | 53 | 59 | 66 |
| speedrunner | 5 | 51 | 61 | 67 |
| speedrunner | 6 | 49 | 60 | 69 |
| speedrunner | 7 | 35 | 46 | 62 |

Medias: racha 0 = 50,6%; racha 1 = 60,9%; racha 2 = 70,9%. Ninguna celda de racha 0 fuera de 30-70% (min 35 speedrunner m7, max 61). Turnos medios ~14 (<=25).

## careless (-3 niveles, sin curas), racha 0, n=100, m 1/4/7 (media de los 3 niveles)
Entre 1% y 15% (coleccionista 9/8/14, elegido 15/8/13, monotematico 9/8/9, nuzlocker 12/15/7, speedrunner 6/3/1). Es el perfil que debe perder: aceptable, y motiva a subir de nivel.
