class_name TouchControls
extends CanvasLayer
## Controles tactiles: cruceta + A/B/Menu (>= 48 px). Generan las acciones move_*, a, b y menu
## (TouchScreenButton con soporte multitoque). Visibles solo con pantalla tactil o si la opcion
## de prueba `force_visible` esta activa. B mantenido = correr.

const BTN := 56
const GAP := 4
const ALPHA := 0.5

## Opcion de Opciones de prueba: mostrar los controles aunque no haya pantalla tactil.
static var force_visible: bool = false


static func should_show() -> bool:
	return force_visible or DisplayServer.is_touchscreen_available()


## Visibles solo si el jugador controla el movimiento: sin dialogo, menu, overlay ni cutscene
## (esas pantallas ya son tactiles: tocar la caja avanza, botones propios).
static func visible_for(busy: bool, dialogue_active: bool) -> bool:
	return should_show() and not busy and not dialogue_active


class Glyph extends Node2D:
	var kind: String = ""
	var size: Vector2 = Vector2(TouchControls.BTN, TouchControls.BTN)

	func _draw() -> void:
		var c: Vector2 = size / 2.0
		var col := Color(1, 1, 1, 0.95)
		match kind:
			"up":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(-11, 8), c + Vector2(11, 8)]), col)
			"down":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, 12), c + Vector2(-11, -8), c + Vector2(11, -8)]), col)
			"left":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 0), c + Vector2(8, -11), c + Vector2(8, 11)]), col)
			"right":
				draw_colored_polygon(PackedVector2Array([c + Vector2(12, 0), c + Vector2(-8, -11), c + Vector2(-8, 11)]), col)
			"menu":
				for i: int in 3:
					draw_rect(Rect2(c + Vector2(-12, -10 + i * 9), Vector2(24, 4)), col)
			_:
				var font: Font = ThemeDB.fallback_font
				var pt: Theme = ThemeDB.get_project_theme()
				if pt != null and pt.default_font != null:
					font = pt.default_font
				var fs: int = 28
				var w: Vector2 = font.get_string_size(kind, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				draw_string(font, Vector2(c.x - w.x / 2.0, c.y + fs * 0.35), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


var buttons: Dictionary = {}  # action -> TouchScreenButton


func _ready() -> void:
	layer = 10
	var h: float = float(ProjectSettings.get_setting("display/window/size/viewport_height", 384))
	var w: float = float(ProjectSettings.get_setting("display/window/size/viewport_width", 512))
	var cx: float = 10.0 + BTN + GAP
	var cy: float = h - 10.0 - 2 * BTN - GAP
	_make(&"move_up", "up", Vector2(cx, cy - BTN - GAP), Vector2(BTN, BTN))
	_make(&"move_left", "left", Vector2(cx - BTN - GAP, cy), Vector2(BTN, BTN))
	_make(&"move_right", "right", Vector2(cx + BTN + GAP, cy), Vector2(BTN, BTN))
	_make(&"move_down", "down", Vector2(cx, cy + BTN + GAP), Vector2(BTN, BTN))
	_make(&"a", "A", Vector2(w - 10.0 - 64, h - 10.0 - 64 - 44), Vector2(64, 64))
	_make(&"b", "B", Vector2(w - 10.0 - 64 - 72, h - 10.0 - 64), Vector2(64, 64))
	_make(&"menu", "menu", Vector2(w - 10.0 - BTN, 10), Vector2(BTN, 48))
	refresh()


func refresh() -> void:
	visible = should_show()


func _make(action: StringName, glyph: String, pos: Vector2, sz: Vector2) -> void:
	var b := TouchScreenButton.new()
	b.action = String(action)
	b.position = pos
	b.texture_normal = _texture(sz, false)
	b.texture_pressed = _texture(sz, true)
	var g := Glyph.new()
	g.kind = glyph
	g.size = sz
	b.add_child(g)
	add_child(b)
	buttons[action] = b


static func _texture(sz: Vector2, pressed: bool) -> ImageTexture:
	var img: Image = Image.create(int(sz.x), int(sz.y), false, Image.FORMAT_RGBA8)
	var base: Color = Color(0.55, 0.65, 0.85, ALPHA) if pressed else Color(0.14, 0.17, 0.27, ALPHA + 0.15)
	var edge: Color = Color(1.0, 0.86, 0.2, 0.9) if pressed else Color(0.55, 0.65, 0.85, 0.9)
	var r: int = 8
	for y: int in img.get_height():
		for x: int in img.get_width():
			var dx: int = maxi(0, maxi(r - x, x - (img.get_width() - 1 - r)))
			var dy: int = maxi(0, maxi(r - y, y - (img.get_height() - 1 - r)))
			if dx * dx + dy * dy > r * r:
				continue
			var border: bool = x < 2 or y < 2 or x >= img.get_width() - 2 or y >= img.get_height() - 2
			img.set_pixel(x, y, edge if border else base)
	return ImageTexture.create_from_image(img)
