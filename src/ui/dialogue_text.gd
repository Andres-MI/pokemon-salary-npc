class_name DialogueText
extends RefCounted
## Textos de dialogo (puro): busca ids en una tabla (data/dialogue/*.json), parte en paginas,
## detecta las preguntas Si/No (pagina que empieza por "?") y rellena las variables.
## Variables: {player_title} {player} {price} {money} {item} {pokemon}.


## Paginas crudas de un id (string o lista). Id desconocido: el propio id como unica pagina.
static func pages(table: Dictionary, id: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if not table.has(id) or id.begins_with("_"):
		out.append(id)
		return out
	var v: Variant = table[id]
	if v is Array:
		for p: Variant in v:
			out.append(String(p))
	else:
		out.append(String(v))
	return out


static func is_question(page: String) -> bool:
	return page.begins_with("?")


## Pagina sin el "?" inicial.
static func clean(page: String) -> String:
	return page.substr(1) if is_question(page) else page


static func fill(text: String, vars: Dictionary) -> String:
	var out: String = text
	for k: Variant in vars:
		out = out.replace("{%s}" % String(k), str(vars[k]))
	return out


## Paginas listas para mostrar: variables sustituidas y "?" conservado (lo interpreta la caja).
static func resolve(table: Dictionary, id: String, vars: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for p: String in pages(table, id):
		out.append(fill(p, vars))
	return out


## Todos los ids de dialogo de una tabla (sin claves "_notas", "_doc"...).
static func ids(table: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in table:
		if not String(k).begins_with("_"):
			out.append(String(k))
	return out


## Variables siempre disponibles: titulo de clase, dinero.
static func base_vars(player: PlayerState, db: GameData) -> Dictionary:
	var title: String = ""
	for c: Dictionary in db.classes():
		if StringName(c["id"]) == player.class_id:
			title = String(c.get("name", {}).get(String(player.gender), ""))
	return {"player_title": title, "player": title, "money": player.money}
