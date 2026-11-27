extends Node
## Autoload DataDB: acceso global a data/. Delega en GameData (inyectable en logica pura).

var data: GameData = GameData.from_disk()


func species(id: StringName) -> Dictionary:
	return data.species(id)


func move(id: StringName) -> Dictionary:
	return data.move(id)


func item(id: StringName) -> Dictionary:
	return data.item(id)


func classes() -> Array:
	return data.classes()


func encounters(zone: StringName) -> Dictionary:
	return data.encounters(zone)


func trainer(id: StringName) -> Dictionary:
	return data.trainer(id)


func balance(file: StringName) -> Dictionary:
	return data.balance(file)
