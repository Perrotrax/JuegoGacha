extends Control

const UnitAvatar = preload("res://scripts/ui/unit_avatar.gd")

# Dibuja el mapa táctico de combate en tiempo real. Clic izquierdo: mover al Tirano.

var sim: BattleSim = null

func _ready():
	# Mantiene una zona de mapa usable incluso cuando la interfaz queda estrecha.
	custom_minimum_size = Vector2(500, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

func _scale() -> float:
	return minf(size.x / BattleSim.MAP_SIZE.x, size.y / BattleSim.MAP_SIZE.y)

func _offset() -> Vector2:
	var s = _scale()
	return (size - BattleSim.MAP_SIZE * s) * 0.5

func _to_screen(p: Vector2) -> Vector2:
	return _offset() + p * _scale()

func _to_world(screen_p: Vector2) -> Vector2:
	var w = (screen_p - _offset()) / maxf(0.01, _scale())
	return w.clamp(Vector2.ZERO, BattleSim.MAP_SIZE)

func _process(_delta):
	queue_redraw()

func _gui_input(event):
	if sim == null or sim.tirano == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# No conviertas el margen de letterboxing en una orden de movimiento.
		var map_rect = Rect2(_offset(), BattleSim.MAP_SIZE * _scale())
		if map_rect.has_point(event.position):
			sim.command_tirano(_to_world(event.position))
			accept_event()

func _draw():
	var s = _scale()
	var origin = _offset()
	var map_rect = Rect2(origin, BattleSim.MAP_SIZE * s)
	draw_rect(map_rect, Color(0.075, 0.10, 0.095))

	# Cuadrícula táctica sutil
	var grid_col = Color(0.14, 0.19, 0.17, 0.45)
	for gx in range(0, int(BattleSim.MAP_SIZE.x) + 1, 100):
		draw_line(_to_screen(Vector2(gx, 0)), _to_screen(Vector2(gx, BattleSim.MAP_SIZE.y)), grid_col, 1.0)
	for gy in range(0, int(BattleSim.MAP_SIZE.y) + 1, 100):
		draw_line(_to_screen(Vector2(0, gy)), _to_screen(Vector2(BattleSim.MAP_SIZE.x, gy)), grid_col, 1.0)

	# Camino con borde y centro
	var pts = PackedVector2Array()
	for p in BattleSim.PATH_POINTS:
		pts.append(_to_screen(p))
	draw_polyline(pts, Color(0.20, 0.17, 0.12), 34.0 * s)
	draw_polyline(pts, Color(0.32, 0.27, 0.19), 24.0 * s)

	# Marcas de slots tácticos
	var slot_list = BattleSim.RAID_TOWER_SLOTS if (sim != null and sim.mode == "RAID") else BattleSim.DEFENSE_SLOTS
	for sp in slot_list:
		draw_arc(_to_screen(sp), 14.0 * s, 0, TAU, 20, Color(0.35, 0.45, 0.40, 0.35), 1.5)

	var font = get_theme_default_font()
	if sim == null:
		draw_string(font, map_rect.get_center() + Vector2(-130, 0), "Mapa táctico listo — inicia una operación", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.55, 0.65, 0.60))
		return

	# Puerta del Santuario o núcleo enemigo
	var start_pos = _to_screen(BattleSim.PATH_POINTS[0])
	var end_pos = _to_screen(BattleSim.PATH_POINTS[-1])
	if sim.mode == "DEFENSE":
		draw_rect(Rect2(end_pos - Vector2(16, 34) * s, Vector2(32, 68) * s), Color(0.45, 0.40, 0.28))
		draw_rect(Rect2(end_pos - Vector2(16, 34) * s, Vector2(32, 68) * s), Color(0.85, 0.72, 0.38), false, 2.0)
		_draw_bar(end_pos + Vector2(-34, -46) * s, 68 * s, sim.gate_hp / maxf(1.0, sim.gate_max), Color(0.92, 0.78, 0.28))
		draw_string(font, end_pos + Vector2(-32, 52) * s, "Santuario", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.85, 0.5))
		draw_circle(start_pos, 16 * s, Color(0.45, 0.15, 0.18, 0.8))
	else:
		draw_circle(start_pos, 18 * s, Color(0.22, 0.45, 0.75, 0.85))
		draw_arc(start_pos, 21 * s, 0, TAU, 24, Color(0.45, 0.80, 1.0), 2.0)
		draw_string(font, start_pos + Vector2(-18, -26) * s, "Portal", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.65, 0.88, 1.0))
		draw_circle(end_pos, 26 * s, Color(0.35, 0.10, 0.12))
		draw_arc(end_pos, 26 * s, 0, TAU, 24, Color(0.9, 0.3, 0.3), 2.0)

	# Zonas AoE
	for z in sim.aoe_zones:
		var zpos = _to_screen(z["pos"])
		var pred = z.get("predicted", false)
		var fill_col = Color(0.2, 0.85, 1.0, 0.22) if pred else Color(1, 0.2, 0.1, 0.25)
		var ring_col = Color(0.3, 0.95, 1.0) if pred else Color(1, 0.3, 0.1)
		draw_circle(zpos, z["radius"] * s, fill_col)
		draw_arc(zpos, z["radius"] * s, 0, TAU, 32, ring_col, 2.0)
		if pred:
			draw_string(font, zpos + Vector2(-26, -z["radius"] * s - 5), "PREDICHO", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ring_col)

	# Ruta objetivo del Tirano
	if sim.tirano != null and sim.tirano["target_pos"] != null:
		var tpos = _to_screen(sim.tirano["target_pos"])
		if tpos.distance_to(_to_screen(sim.tirano["pos"])) > 6.0:
			draw_line(_to_screen(sim.tirano["pos"]), tpos, Color(1, 0.85, 0.1, 0.55), 1.8)
			draw_arc(tpos, 7.0 * s, 0, TAU, 16, Color(1, 0.85, 0.1), 1.8)

	# Entidades con diseños por clase
	for e in sim.entities:
		if e["state"] in ["GONE", "SAFE"]:
			continue
		var u: Unit = e["unit"]
		var p = _to_screen(e["pos"])
		var r = (16.5 if e["is_boss"] or e["is_tirano"] else 11.5) * s * 1.35

		UnitAvatar.draw_tactical_token(self, p, r, u, e["is_boss"], e["is_tirano"], e["is_tower"], e["state"])

		if e.get("revive_fx", 0.0) > 0.0:
			draw_arc(p, r + 7 * s, 0, TAU, 24, Color(0.75, 0.35, 1.0, 0.9), 2.5)
			draw_circle(p, r + 4 * s, Color(0.65, 0.25, 0.95, 0.22))
		if e["is_tirano"]:
			draw_arc(p, r + 5 * s, 0, TAU, 24, Color(1, 0.9, 0.3, 0.85), 2.0)
		elif e["state"] == "PANIC":
			draw_arc(p, r + 4, 0, TAU, 16, Color(1, 0.95, 0.2), 2.0)
			draw_string(font, p + Vector2(-3, -r - 12), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.95, 0.2))
		elif e["state"] == "RETREAT":
			draw_arc(p, r + 4, 0, TAU, 16, Color(0.45, 0.85, 1.0), 2.0)

		if e["state"] != "DOWN":
			_draw_bar(p + Vector2(-r, -r - 9), r * 2, float(u.current_hp) / maxf(1.0, u.max_hp), Color(0.3, 0.9, 0.45) if e["team"] == "A" else Color(0.92, 0.3, 0.3))

		var label = u.name.split(" ")[0]
		if e["is_boss"]:
			label = "JEFE " + label
		draw_rect(Rect2(p + Vector2(-r - 2, r + 3), Vector2(maxi(42.0, label.length() * 6.2), 13)), Color(0.05, 0.06, 0.08, 0.72))
		draw_string(font, p + Vector2(-r, r + 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.94, 0.96, 0.98))

	if sim.blood_shield_armed:
		draw_string(font, origin + Vector2(12, 20), "ESCUDO DE SANGRE LISTO", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.45, 0.45))

func _draw_bar(pos: Vector2, width: float, ratio: float, col: Color):
	draw_rect(Rect2(pos - Vector2(1, 1), Vector2(width + 2, 6)), Color(0.06, 0.07, 0.09, 0.9))
	draw_rect(Rect2(pos, Vector2(width * clampf(ratio, 0.0, 1.0), 4)), col)
