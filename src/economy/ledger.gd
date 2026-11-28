class_name Ledger
extends RefCounted
## Libro de cuentas del dia abierto (puro, serializable). Un movimiento = {amount, reason, detail}.
## reason: &"prize" &"fine" &"shop" &"center" &"exam" &"rent" &"script" &"other"...

var day: int = 0
var entries: Array[Dictionary] = []


func record(amount: int, reason: StringName, detail: String = "") -> void:
	if amount == 0:
		return
	entries.append({"amount": amount, "reason": String(reason), "detail": detail})


## reason -> suma.
func totals() -> Dictionary:
	var t: Dictionary = {}
	for e: Dictionary in entries:
		t[e["reason"]] = int(t.get(e["reason"], 0)) + int(e["amount"])
	return t


func net() -> int:
	var n: int = 0
	for e: Dictionary in entries:
		n += int(e["amount"])
	return n


## Cierra el dia abierto: devuelve {day, entries, totals, net} y deja el libro vacio en new_day.
func close_day(new_day: int) -> Dictionary:
	var summary: Dictionary = {"day": day, "entries": entries.duplicate(true), "totals": totals(), "net": net()}
	entries.clear()
	day = new_day
	return summary


func to_dict() -> Dictionary:
	return {"day": day, "entries": entries.duplicate(true)}


static func from_dict(d: Dictionary) -> Ledger:
	var l := Ledger.new()
	l.day = int(d.get("day", 0))
	for e: Variant in d.get("entries", []):
		if e is Dictionary:
			l.entries.append({"amount": int(e.get("amount", 0)), "reason": String(e.get("reason", "other")), "detail": String(e.get("detail", ""))})
	return l
