# CLAUDE.md — Ruta 3

Juego Godot 4 (GDScript): eres un entrenador NPC que ahorra para abrir un gimnasio y entrar en la Liga.
Comedia meta. Uso personal; el código debe poder cambiar a criaturas propias sin tocar lógica.

## Reglas clave
- **Data-driven**: el código nunca nombra especies, movimientos ni clases. Todo sale de `data/`.
- **Lee solo lo que necesitas**: la spec de tu tarea en `docs/specs/` y la sección del GDD que cite. No leas todo `docs/gdd/`.
- **Datos grandes**: consulta con `jq` o scripts, no abras los 191 JSON de especies.
- Idioma: código e identificadores en inglés; textos de juego, docs y commits en español.
- Resolución base 256×192 (DS), pixel art, filtro `nearest`. Renderer `gl_compatibility` (web + Android).

## Estructura
```
src/core      autoloads (GameState, DataDB, Calendar, SaveSystem)
src/battle    combate por turnos, captura, IA
src/overworld mapas, movimiento, encuentros, NPC
src/economy   dinero, tiendas, reputación, trabajo de funcionario
src/gym       alquiler, mejoras, ayudantes, retadores
src/league    funicular, oposiciones, Alto Mando
src/ui        menús, diálogo, controles táctiles
data/         JSON (species/, moves/, types.json, classes.json, gym_rules.json, dialogue/, balance/)
assets/       sprites, tilesets, audio
tools/        scripts de datos y simulación (Node/Python)
tests/unit    tests GUT
docs/gdd      diseño   docs/specs  specs por feature   docs/arch  decisiones de arquitectura
```

## Convenciones GDScript
- Tipado estático siempre (`var hp: int`, `func f(x: int) -> void`).
- `snake_case` funciones/variables, `PascalCase` clases y escenas, `class_name` en sistemas reutilizables.
- Lógica pura (cálculo de daño, reglas de gimnasio, economía) en clases sin nodos → testeable con GUT.
- Comunicación entre sistemas por señales o autoloads, no por rutas `get_node("../../..")`.

## Comandos
- Tests: `godot --headless --import && godot --headless -s addons/gut/gut_cmdln.gd` (config en `.gutconfig.json`)
- Datos oficiales + sprites (solo si cambia el roster): `python3 tools/fetch_pokeapi.py && cd tools && npm ci && node build_data.mjs`
- Datos: `cd tools && npm ci && node build_data.mjs` (regenera `data/species`, `moves.json`, `types.json` desde `@pkmn/dex`; valida roster, clases y gym_rules)

## Git (gitflow)
- Ramas: `main` (releases por fase), `develop` (integración), `feature/<nombre>`, `fix/<nombre>`.
- Trabaja siempre en `feature/*` o `fix/*` salidas de `develop`; merge `--no-ff` a `develop`.
- `develop` → `main` solo al cerrar una fase (tag `fase-N`).
- CI (ahorro de minutos): los **tests** corren solo en PR; los **builds** solo a mano (Actions → Builds → Run workflow),
  al publicar una Release (tags `proto-*`/`fase-*`) o al mergear a `main`. No lances builds sin que el usuario lo pida.
- Commits pequeños, mensaje en español con prefijo: `feat:`, `fix:`, `docs:`, `chore:`, `test:`, `data:`.
- Autor: Andres-MI. Última línea del mensaje, exactamente: `Co-Authored-By: Claude` (sin modelo ni sesión).

## Agentes (`.claude/agents/`)
| Agente | Modelo | Uso |
|---|---|---|
| architect | opus | Interfaces y decisiones grandes, 1 vez por fase |
| game-designer | sonnet | Spec de 1 página por feature |
| godot-dev | sonnet | Implementa spec + tests |
| balance | sonnet | Simulaciones de economía y dificultad |
| narrativa | sonnet | Diálogos y gags |
| data-pipeline | haiku | Datos, sprites, tareas mecánicas |
| test-runner | haiku | Ejecuta tests y resume fallos |
| tutor-godot | haiku | Explica código y conceptos al usuario |

Flujo: game-designer → godot-dev → test-runner → el usuario prueba el build.
Cambios triviales: hazlos directamente sin lanzar agentes.
