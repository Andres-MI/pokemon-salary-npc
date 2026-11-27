# Gimnasio

## Composición del equipo (tuyo y de ayudantes)
- Eliges un **tipo** al abrir el gimnasio (independiente de tu clase).
- Un Pokémon **cuenta** si tiene el tipo como primario o secundario.
- **Comodín**: Pokémon de otro tipo que conoce un **movimiento característico** del tipo del gimnasio
  (p. ej. Charizard con Furia Dragón en un gimnasio Dragón). Máximo **1** comodín (ampliable más adelante).
- Más del **50%** del equipo debe contar (los comodines cuentan).
- Lista de movimientos característicos por tipo: `data/gym_rules.json`.

## Ayudantes
- Entrenadores que contratas. Siguen las mismas reglas de tipo, con **menos Pokémon y nivel más bajo**.
- Su número máximo depende del edificio y sus mejoras.

## Funcionamiento
- **Retadores NPC rotativos** generados (nivel, equipo y nº de medallas variables): ingresos y reputación.
- **Elegidos** = minibosses ocasionales (ver [07-elegidos](07-elegidos.md)).
- Si no estás (por ejemplo, en la Liga), el gimnasio está **cerrado**: sin ingresos.

## Edificios (progresión)
| # | Edificio | Lugar |
|---|---|---|
| 1 | Almazara en ruinas (goteras, palomas) | Pueblo |
| 2 | Bar cerrado / local del pueblo | Pueblo |
| 3 | Bajo comercial en barrio humilde | Ciudad |
| 4 | Polideportivo municipal | Ciudad |
| 5 | Nave del puerto / antigua estación | Ciudad |
| 6 | Rascacielos | Centro |

Puedes **mudarte** de edificio y **mejorarlo** (más ayudantes, más retadores, más ingresos).
Algunos edificios encajan estéticamente con un tipo (nave del puerto → Agua), sin efecto en reglas.
