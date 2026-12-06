extends Control

# Dibuja el mapa de combate en tiempo real. Clic izquierdo: mover al Tirano.

var sim: BattleSim = null

func _ready():
	custom_minimum_size = Vector2(500, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _scale() -> float:
	return minf(size.x / BattleSim.MAP_SIZE.x, size.y / BattleSim.MAP_SIZE.y)

func _to_screen(p: Vector2) -> Vector2:
	return p * _scale()

func _process(_delta):
	queue_redraw()

func _gui_input(event):
	if sim != null and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		sim.command_tirano(event.position / _scale())

func _draw():
	var s = _scale()
	draw_rect(Rect2(Vector2.ZERO, BattleSim.MAP_SIZE * s), Color(0.1, 0.13, 0.1))
	var pts = PackedVector2Array()
	for p in BattleSim.PATH_POINTS:
		pts.append(_to_screen(p))
	draw_polyline(pts, Color(0.35, 0.3, 0.2), 28.0 * s)
	if sim == null:
		return
	var font = get_theme_default_font()
	# Puerta del Santuario o núcleo enemigo
	var end_pos = _to_screen(BattleSim.PATH_POINTS[-1])
	if sim.mode == "DEFENSE":
		draw_rect(Rect2(end_pos - Vector2(14, 30) * s, Vector2(28, 60) * s), Color(0.5, 0.45, 0.3))
		_draw_bar(end_pos + Vector2(-30, -45) * s, 60 * s, sim.gate_hp / maxf(1.0, sim.gate_max), Color(0.9, 0.8, 0.3))
		draw_string(font, end_pos + Vector2(-40, 50) * s, "Puerta", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	else:
		draw_circle(end_pos, 22 * s, Color(0.35, 0.1, 0.1))
		draw_string(font, _to_screen(BattleSim.PATH_POINTS[0]) + Vector2(0, -24) * s, "Portal", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	for z in sim.aoe_zones:
		draw_circle(_to_screen(z["pos"]), z["radius"] * s, Color(1, 0.2, 0.1, 0.25))
		draw_arc(_to_screen(z["pos"]), z["radius"] * s, 0, TAU, 32, Color(1, 0.3, 0.1), 2.0)
	for e in sim.entities:
		if e["state"] in ["GONE", "SAFE"]:
			continue
		var u: Unit = e["unit"]
		var p = _to_screen(e["pos"])
		var r = (16.0 if e["is_boss"] or e["is_tirano"] else 10.0) * s * 1.4
		var col = u.get_rarity_color() if e["team"] == "A" else Color(0.85, 0.25, 0.25)
		if e["is_tirano"]:
			col = Color(1, 0.85, 0.1)
		if e["state"] == "DOWN":
			col = col.darkened(0.7)
		if e["is_tower"]:
			draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2), col)
		else:
			draw_circle(p, r, col)
		if e["state"] == "PANIC":
			draw_arc(p, r + 4, 0, TAU, 16, Color(1, 1, 0), 2.0)
		if e["state"] != "DOWN":
			_draw_bar(p + Vector2(-r, -r - 7), r * 2, float(u.current_hp) / maxf(1.0, u.max_hp), Color(0.3, 0.9, 0.4) if e["team"] == "A" else Color(0.9, 0.3, 0.3))
		var label = u.name.split(" ")[0]
		if e["is_boss"]:
			label = "JEFE " + label
		draw_string(font, p + Vector2(-r, r + 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.9, 0.9, 0.9))

func _draw_bar(pos: Vector2, width: float, ratio: float, col: Color):
	draw_rect(Rect2(pos, Vector2(width, 4)), Color(0.15, 0.15, 0.15))
	draw_rect(Rect2(pos, Vector2(width * clampf(ratio, 0.0, 1.0), 4)), col)
