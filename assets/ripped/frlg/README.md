# Gráficos de mapa de Pokémon Rojo Fuego / Verde Hoja

© Nintendo / Creatures / Game Freak. Uso personal sin ánimo de lucro.
Extraídos de la descompilación [pret/pokefirered](https://github.com/pret/pokefirered) con `tools/fetch_frlg.sh`.

## tilesets/<primario>+<secundario>.png
Hojas de **metatiles 16×16**, 16 por fila. El metatile N está en la columna `N % 16`, fila `N // 16`.
Metatiles 0-639 = tileset primario (`general` exterior, `building` interior); 640+ = secundario.
Capas inferior y superior ya compuestas. Transparente = sin dibujo.

## people/<nombre>.png
Personajes de 16×32 en tira horizontal (paleta incluida). Orden de fotogramas (9-10 frames):
`0` abajo quieto, `1` arriba quieto, `2` izquierda quieto, `3-4` abajo andando, `5-6` arriba andando,
`7-8` izquierda andando, `9` (si existe) pose especial. **Derecha = izquierda en espejo.**
Algunos sprites tienen menos frames (p. ej. `nurse.png`: 4).
