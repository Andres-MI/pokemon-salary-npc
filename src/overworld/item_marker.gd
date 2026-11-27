class_name ItemMarker
extends Node2D
## Objeto en el suelo (16x16): bola roja/blanca, frasco o bolsa segun el `type` del objeto en data/items.json.

var item_type: String = ""


func _draw() -> void:
	var c := Vector2(8, 9)
	draw_circle(c + Vector2(0, 4), 5.0, Color(0, 0, 0, 0.25))  # sombra
	match item_type:
		"ball":
			draw_circle(c, 5.0, Color(0.1, 0.1, 0.12))
			draw_circle(c, 4.0, Color(0.9, 0.2, 0.2))
			draw_rect(Rect2(c + Vector2(-4, 0), Vector2(8, 4)), Color(0.96, 0.96, 0.98))
			draw_rect(Rect2(c + Vector2(-4, -0.5), Vector2(8, 1)), Color(0.1, 0.1, 0.12))
			draw_circle(c, 1.6, Color(0.96, 0.96, 0.98))
		"heal":
			draw_rect(Rect2(c + Vector2(-3, -5), Vector2(6, 3)), Color(0.1, 0.1, 0.12))
			draw_rect(Rect2(c + Vector2(-4, -2), Vector2(8, 8)), Color(0.1, 0.1, 0.12))
			draw_rect(Rect2(c + Vector2(-3, -1), Vector2(6, 6)), Color(0.75, 0.4, 0.9))
			draw_rect(Rect2(c + Vector2(-3, -1), Vector2(6, 2)), Color(0.9, 0.7, 1.0))
		_:
			draw_circle(c, 5.0, Color(0.1, 0.1, 0.12))
			draw_circle(c, 4.0, Color(0.85, 0.7, 0.4))
