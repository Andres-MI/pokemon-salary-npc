# Técnico

| Pieza | Elección |
|---|---|
| Motor | Godot 4.7 (GDScript) |
| Render | gl_compatibility (web + Android) |
| Resolución | 256×192 (DS) escalada ×4, pixel art |
| Datos | JSON generados con `@pkmn/dex` + extracto oficial de PokeAPI (nombres ES, captura, exp) |
| Sprites Pokémon | Gen 5 (Negro/Blanco) 96×96 |
| Tests | GUT headless |
| CI | GitHub Actions: tests + export web + APK Android |
| Plataformas | PC, web, Android (APK por sideload; no Google Play) |
| Git | gitflow: main / develop / feature/* / fix/* |

## Fases
| # | Fase |
|---|---|
| 0 | Setup: estructura, agentes, GDD, datos, CI |
| 1 | Combate + captura |
| 2 | Overworld, controles táctiles, diálogo |
| 3 | Economía, calendario, guardado, funcionario |
| 4 | Elegidos y MC |
| 5a | Gimnasio |
| 5b | Liga |
| 6 | Contenido de Hesperia |
| 7 | Pulido y arte |

MVP: 1 pueblo, 2 rutas, 1 ciudad, ~20 especies jugables, 1 Elegido, 1 edificio, 3 clases.
