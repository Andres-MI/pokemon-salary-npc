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
