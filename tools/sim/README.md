# Simulador de balance de Elegidos/MC

Usa el motor real (`BattleEngine`, `BattleFactory.mc_enemy_side`, `BattleAIFactory`): lo medido es lo jugado. Sin autoloads ni nodos.
Necesita `godot --headless --import` hecho una vez.

```
godot --headless -s tools/sim/mc_winrate.gd -- --n 500 --seed 1 --archetypes all --levels 10,20,30 --limit 3 --streak 0
```

La ultima linea de stdout es un JSON (Godot imprime antes su banner: usa `| tail -n1`).

| Opcion | Por defecto | Significado |
|---|---|---|
| `--n` | 100 | duelos por celda |
| `--seed` | 1 | semilla (mismo seed y opciones = mismo JSON) |
| `--archetypes` | all | `all` o ids separados por comas (de `data/mc/`) |
| `--levels` | 10,20,30 | nivel medio esperado del jugador (de ahi sale la dificultad del MC) |
| `--medals` | all | 1..7 (banda `m`), lista o `all` |
| `--limit` | 3 | limite de equipo (reputacion) del jugador |
| `--streak` | 0 | derrotas seguidas previas (lista: `0,1,2`) para medir la compensacion |
| `--profile` | prepared | perfiles de `data/balance/elegidos.json -> sim_profiles` (`prepared,careless`) |
| `--max-turns` | 60 | tope de turnos; al llegar cuenta como `timeout` |

Salida: `{"opts": {...}, "rows": [{archetype, medals, level, streak, profile, n, wins, losses, timeouts, win_rate, avg_turns, avg_enemy_level, enemy_size}]}`.

Ejemplos:
```
# tabla win_rate por arquetipo y medallas (preparado, nivel 15)
godot --headless -s tools/sim/mc_winrate.gd -- --n 200 --levels 15 | tail -n1 | jq -r '.rows[]|[.archetype,.medals,.win_rate,.avg_turns]|@tsv'
# tras 1 y 2 derrotas
godot --headless -s tools/sim/mc_winrate.gd -- --n 200 --levels 15 --streak 0,1,2 | tail -n1 | jq -c '.rows[]|{archetype,medals,streak,win_rate}'
```

Parametros a ajustar (en `data/`): `delta`, `comp_per_loss`, `comp_max`, `cap`, `band_max` (`balance/elegidos.json`), `level_mod`, `size_plus_from_medals`,
`ai.heal_below`, `prize_mult`, filtros de `pool` (`data/mc/*.json`). Coste: unos 6 s por 1000 duelos.
Desde GUT: `McDuelSim.run(GameData.from_disk(), {n, seed, archetypes, levels, limit, streaks, medals, profiles, max_turns})`.


# Simulador de balance del gimnasio (fase 5)

`tools/sim/gym_day.gd` simula jornadas del gimnasio con el motor real: la misma cola (`ChallengerGenerator`), reparto, duelos
ayudante-vs-retador (`GymDaySim` + `BattleSim.duel`) e informe (`GymDay.report`) que el juego. Tu combate manual se resuelve por
probabilidad (`--leader-win-rate`) o con un duelo real de un equipo sintetico (`--profile`, de `balance/elegidos.json -> sim_profiles`).
Sin autoloads ni nodos; necesita `godot --headless --import` hecho una vez.

```
godot --headless -s tools/sim/gym_day.gd -- --days 30 --seed 1 --rep 0,25,50 --helpers becario,cunado --upgrades goteras,palomas,ayudantes_1 --level 15
```

| Opcion | Por defecto | Significado |
|---|---|---|
| `--days` | 30 | jornadas simuladas por reputacion |
| `--seed` | 1 | semilla (mismo seed y opciones = mismo JSON) |
| `--rep` | 0,25,50 | reputaciones (una fila por valor; fija el limite de equipo, los perfiles de retador y el patrocinio) |
| `--type` | el 1o de `gym_rules.signature_moves` | tipo del gimnasio (genera el equipo de los ayudantes) |
| `--helpers` | (ninguno) | ids de `data/gym/helpers.json` contratados, en orden |
| `--upgrades` | (ninguna) | ids de `data/gym/upgrades.json` ya compradas (no se validan los `requires`) |
| `--level` | 15 | nivel medio de tu equipo de gimnasio |
| `--leader-win-rate` | (no) | si se da, tu resultado manual = esa probabilidad; si no, duelo real con `--profile` |
| `--profile` | prepared | perfil de jugador sintetico (`prepared`, `careless`) |
| `--open-days` | 5 | jornadas por semana para `net_week` |

Salida (ultima linea, JSON; usa `| tail -n1`): `{"opts", "rows": [{rep, limit, challengers_day, arrived_day, fled_day, helper_fights_day,
helper_win_rate, reach_leader_rate, leader_fights_day, leader_win_rate, income_day, sponsor_day, rep_day, wages_week, rent_week, net_week}],
"by_pair": {"rep|ayudante|perfil_retador": {n, helper_wins}, "rep|leader|perfil_retador": {n, helper_wins = victorias tuyas}}}`.

```
godot --headless -s tools/sim/gym_day.gd -- --days 60 --rep 0,25,50 --helpers becario --leader-win-rate 0.7 | tail -n1 | jq -c '.rows[]'
godot --headless -s tools/sim/gym_day.gd -- --days 100 --rep 40 --helpers cunado,jubilado --upgrades goteras,ayudantes_1 | tail -n1 | jq -c '.by_pair'
```

Parametros a ajustar (en `data/gym/`): `config.json` (`fee`, `sponsor_per_rep`, `rep.*`, `cap_per_helper`, `challengers_base`),
`challengers.json` (`delta`, `size`, `min_rep`, `pool`), `helpers.json` (`wage`, `level_offset`, `size_minus`, `max_bst`), `upgrades.json` (`cost`).
Desde GUT: `GymDaySim.run_many(GameData.from_disk(), {days, seed, type, reputations, helpers, upgrades, level, leader_win_rate, open_days})`.
Coste: ~1 s por 10 jornadas x 3 reputaciones con tu resultado por probabilidad.
