extends Control

# Renderizador procedural de diseños y modelos de personaje por clase, rareza y semilla única.

var unit: Unit = null
var compact: bool = false

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(64, 64)

func set_unit(u: Unit) -> void:
	unit = u
	queue_redraw()

static func _palette(u: Unit) -> Dictionary:
	var h = abs(u.name.hash())
	var skins = [
		Color(0.95, 0.80, 0.68), Color(0.88, 0.69, 0.54),
		Color(0.76, 0.56, 0.42), Color(0.55, 0.39, 0.30),
		Color(0.86, 0.78, 0.75)
	]
	var hairs = [
		Color(0.16, 0.14, 0.16), Color(0.42, 0.25, 0.16),
		Color(0.82, 0.68, 0.32), Color(0.68, 0.22, 0.20),
		Color(0.78, 0.84, 0.92), Color(0.32, 0.26, 0.55)
	]
	var class_cols = {
		"guardian": Color(0.36, 0.58, 0.84),
		"vanguard": Color(0.82, 0.32, 0.30),
		"arcanist": Color(0.54, 0.36, 0.88),
		"medic": Color(0.30, 0.78, 0.56),
		"necromancer": Color(0.46, 0.26, 0.58),
		"assassin": Color(0.28, 0.32, 0.42),
		"sniper": Color(0.28, 0.66, 0.44),
		"assault": Color(0.76, 0.46, 0.24),
		"artillery": Color(0.68, 0.54, 0.26),
		"scout": Color(0.34, 0.70, 0.74),
		"tactical": Color(0.42, 0.50, 0.82),
		"singularidad": Color(0.95, 0.28, 0.58),
		"tirano": Color(0.96, 0.76, 0.22),
	}
	return {
		"skin": skins[h % skins.size()],
		"hair": hairs[(h / 7) % hairs.size()],
		"armor": class_cols.get(u.unit_class, Color(0.45, 0.52, 0.62)),
		"rarity": u.get_rarity_color(),
		"seed": h,
	}

func _draw():
	var sz = size
	var rect = Rect2(Vector2.ZERO, sz)
	if unit == null:
		draw_rect(rect, Color(0.10, 0.12, 0.16))
		return

	var pal = _palette(unit)
	var r_col: Color = pal["rarity"]
	var armor: Color = pal["armor"]
	var skin: Color = pal["skin"]
	var hair: Color = pal["hair"]
	var dead = unit.status == "DEAD"
	if dead:
		armor = armor.darkened(0.6)
		skin = skin.darkened(0.55)
		hair = hair.darkened(0.55)

	# Fondo del retrato con gradiente simulado y marco de rareza
	draw_rect(rect, Color(0.08, 0.095, 0.13))
	draw_circle(sz * 0.5, minf(sz.x, sz.y) * 0.44, r_col * Color(1, 1, 1, 0.14))
	if unit.rarity_rank() >= 2 and not dead:
		draw_arc(sz * 0.5, minf(sz.x, sz.y) * 0.41, 0, TAU, 28, r_col * Color(1, 1, 1, 0.45), 1.5)
	if unit.rarity == "UR" and not dead:
		var halo = sz * Vector2(0.5, 0.16)
		draw_arc(halo, sz.x * 0.18, 0, TAU, 24, Color(1.0, 0.85, 0.35, 0.85), 2.0)

	var cx = sz.x * 0.5
	var s = minf(sz.x, sz.y) / 64.0

	# Capa trasera para clases con manto
	if unit.unit_class in ["arcanist", "necromancer", "sniper", "tactical", "singularidad", "tirano"]:
		var cape = PackedVector2Array([
			Vector2(cx - 18 * s, 32 * s), Vector2(cx + 18 * s, 32 * s),
			Vector2(cx + 24 * s, 60 * s), Vector2(cx - 24 * s, 60 * s)
		])
		draw_colored_polygon(cape, armor.darkened(0.35))

	# Torso y hombreras
	var body = PackedVector2Array([
		Vector2(cx - 16 * s, 38 * s), Vector2(cx + 16 * s, 38 * s),
		Vector2(cx + 20 * s, 61 * s), Vector2(cx - 20 * s, 61 * s)
	])
	draw_colored_polygon(body, armor)
	draw_circle(Vector2(cx - 14 * s, 41 * s), 6.5 * s, armor.lightened(0.15))
	draw_circle(Vector2(cx + 14 * s, 41 * s), 6.5 * s, armor.lightened(0.15))

	# Detalle pectoral según clase
	if unit.unit_class == "medic":
		draw_rect(Rect2(Vector2(cx - 2 * s, 43 * s), Vector2(4 * s, 11 * s)), Color(0.95, 0.98, 0.95))
		draw_rect(Rect2(Vector2(cx - 5.5 * s, 46.5 * s), Vector2(11 * s, 4 * s)), Color(0.95, 0.98, 0.95))
	elif unit.unit_class in ["guardian", "assault"]:
		draw_line(Vector2(cx, 39 * s), Vector2(cx, 58 * s), r_col.lightened(0.25), 2.0 * s)

	# Cabeza
	var head_c = Vector2(cx, 25 * s)
	draw_circle(head_c, 11.5 * s, skin)

	# Cabello base
	draw_arc(head_c + Vector2(0, -2 * s), 11.5 * s, PI * 0.95, TAU + 0.15, 18, hair, 4.5 * s)

	# Ojos
	if dead:
		draw_line(Vector2(cx - 6 * s, 24 * s), Vector2(cx - 2 * s, 27 * s), Color(0.2, 0.2, 0.2), 1.5 * s)
		draw_line(Vector2(cx - 2 * s, 24 * s), Vector2(cx - 6 * s, 27 * s), Color(0.2, 0.2, 0.2), 1.5 * s)
		draw_line(Vector2(cx + 2 * s, 24 * s), Vector2(cx + 6 * s, 27 * s), Color(0.2, 0.2, 0.2), 1.5 * s)
		draw_line(Vector2(cx + 6 * s, 24 * s), Vector2(cx + 2 * s, 27 * s), Color(0.2, 0.2, 0.2), 1.5 * s)
	else:
		var eye_col = Color(1.0, 0.35, 0.5) if unit.unit_class == "singularidad" else (Color(0.8, 0.5, 1.0) if unit.unit_class == "necromancer" else Color(0.14, 0.16, 0.22))
		draw_circle(Vector2(cx - 4 * s, 25.5 * s), 1.7 * s, eye_col)
		draw_circle(Vector2(cx + 4 * s, 25.5 * s), 1.7 * s, eye_col)

	# Tocados y armas icónicas por clase
	_draw_class_gear(unit.unit_class, cx, s, armor, r_col)

	# Marco exterior
	draw_rect(rect, r_col * Color(1, 1, 1, 0.8), false, 2.0)

func _draw_class_gear(cls: String, cx: float, s: float, armor: Color, r_col: Color) -> void:
	match cls:
		"guardian":
			# Yelmo con visor y escudo lateral
			draw_arc(Vector2(cx, 23 * s), 12.5 * s, PI, TAU, 16, Color(0.75, 0.8, 0.88), 4.0 * s)
			draw_rect(Rect2(Vector2(cx + 12 * s, 32 * s), Vector2(11 * s, 22 * s)), armor.lightened(0.2))
			draw_rect(Rect2(Vector2(cx + 12 * s, 32 * s), Vector2(11 * s, 22 * s)), r_col, false, 1.5 * s)
		"vanguard":
			# Espadón diagonal detrás del hombro
			draw_line(Vector2(cx - 19 * s, 52 * s), Vector2(cx + 17 * s, 14 * s), Color(0.84, 0.88, 0.94), 3.0 * s)
			draw_line(Vector2(cx - 10 * s, 44 * s), Vector2(cx - 2 * s, 50 * s), Color(0.85, 0.68, 0.25), 2.5 * s)
		"arcanist":
			# Sombrero de mago y orbe flotante
			var hat = PackedVector2Array([Vector2(cx - 15 * s, 18 * s), Vector2(cx + 15 * s, 18 * s), Vector2(cx, 4 * s)])
			draw_colored_polygon(hat, armor.darkened(0.1))
			draw_circle(Vector2(cx + 19 * s, 28 * s), 4.5 * s, Color(0.45, 0.85, 1.0))
		"medic":
			# Capucha blanca médica
			draw_arc(Vector2(cx, 24 * s), 12.5 * s, PI * 0.9, TAU + 0.2, 16, Color(0.92, 0.95, 0.94), 3.0 * s)
			draw_circle(Vector2(cx - 18 * s, 34 * s), 4.0 * s, Color(0.35, 0.95, 0.65))
		"necromancer":
			# Capucha oscura y fuego fatuo
			var cowl = PackedVector2Array([Vector2(cx - 14 * s, 24 * s), Vector2(cx + 14 * s, 24 * s), Vector2(cx, 7 * s)])
			draw_colored_polygon(cowl, Color(0.22, 0.14, 0.28))
			draw_circle(Vector2(cx - 19 * s, 25 * s), 3.5 * s, Color(0.75, 0.35, 1.0))
			draw_circle(Vector2(cx + 19 * s, 25 * s), 3.5 * s, Color(0.75, 0.35, 1.0))
		"assassin":
			# Bufanda/máscara y dagas gemelas
			draw_rect(Rect2(Vector2(cx - 9 * s, 28 * s), Vector2(18 * s, 8 * s)), Color(0.18, 0.20, 0.28))
			draw_line(Vector2(cx - 21 * s, 48 * s), Vector2(cx - 13 * s, 30 * s), Color(0.78, 0.85, 0.92), 2.2 * s)
			draw_line(Vector2(cx + 21 * s, 48 * s), Vector2(cx + 13 * s, 30 * s), Color(0.78, 0.85, 0.92), 2.2 * s)
		"sniper":
			# Boina/visor de francotirador y arco
			draw_arc(Vector2(cx + 15 * s, 36 * s), 16 * s, -PI * 0.45, PI * 0.45, 14, Color(0.68, 0.50, 0.28), 2.5 * s)
			draw_circle(Vector2(cx + 4 * s, 25.5 * s), 3.2 * s, Color(0.35, 0.95, 0.65, 0.7))
		"assault":
			# Casco con cuernos y hacha
			draw_line(Vector2(cx - 10 * s, 16 * s), Vector2(cx - 15 * s, 8 * s), Color(0.88, 0.84, 0.76), 2.5 * s)
			draw_line(Vector2(cx + 10 * s, 16 * s), Vector2(cx + 15 * s, 8 * s), Color(0.88, 0.84, 0.76), 2.5 * s)
		"artillery":
			# Gafas de ingeniero
			draw_rect(Rect2(Vector2(cx - 9 * s, 15 * s), Vector2(18 * s, 5 * s)), Color(0.28, 0.24, 0.18))
			draw_circle(Vector2(cx - 4 * s, 17.5 * s), 2.5 * s, Color(0.95, 0.75, 0.25))
			draw_circle(Vector2(cx + 4 * s, 17.5 * s), 2.5 * s, Color(0.95, 0.75, 0.25))
		"scout":
			# Pluma de explorador
			draw_line(Vector2(cx + 7 * s, 16 * s), Vector2(cx + 17 * s, 6 * s), Color(0.35, 0.92, 0.82), 2.5 * s)
		"tactical":
			# Gorra de oficial táctico
			draw_rect(Rect2(Vector2(cx - 11 * s, 11 * s), Vector2(22 * s, 6 * s)), armor.darkened(0.2))
			draw_line(Vector2(cx - 12 * s, 17 * s), Vector2(cx + 14 * s, 17 * s), Color(0.94, 0.76, 0.32), 2.0 * s)
		"singularidad":
			# Alas cristalinas de Anomalía Única
			var lw = PackedVector2Array([Vector2(cx - 14 * s, 38 * s), Vector2(cx - 28 * s, 18 * s), Vector2(cx - 22 * s, 46 * s)])
			var rw = PackedVector2Array([Vector2(cx + 14 * s, 38 * s), Vector2(cx + 28 * s, 18 * s), Vector2(cx + 22 * s, 46 * s)])
			draw_colored_polygon(lw, Color(1.0, 0.35, 0.65, 0.75))
			draw_colored_polygon(rw, Color(0.4, 0.85, 1.0, 0.75))

static func draw_tactical_token(canvas: CanvasItem, p: Vector2, r: float, u: Unit, is_boss: bool, is_tirano: bool, is_tower: bool, state: String) -> void:
	var pal = _palette(u)
	var base_col: Color = pal["rarity"] if not is_boss and not is_tower else Color(0.88, 0.24, 0.24)
	var armor_col: Color = pal["armor"]
	if is_tirano:
		base_col = Color(1.0, 0.84, 0.18)
		armor_col = Color(0.95, 0.72, 0.15)
	if state == "DOWN":
		base_col = base_col.darkened(0.68)
		armor_col = armor_col.darkened(0.68)

	# Sombra
	canvas.draw_circle(p + Vector2(2, 3), r, Color(0, 0, 0, 0.38))

	if is_tower:
		var rect = Rect2(p - Vector2(r, r), Vector2(r, r) * 2)
		canvas.draw_rect(rect, base_col)
		canvas.draw_rect(rect.grow(-r * 0.28), Color(0.25, 0.10, 0.12))
		canvas.draw_rect(rect, Color(1, 0.68, 0.68), false, 1.8)
		return

	if is_boss:
		var diam = PackedVector2Array([p + Vector2(0, -r * 1.25), p + Vector2(r * 1.25, 0), p + Vector2(0, r * 1.25), p + Vector2(-r * 1.25, 0)])
		canvas.draw_colored_polygon(diam, Color(0.28, 0.08, 0.12))
		canvas.draw_polyline(diam + PackedVector2Array([diam[0]]), Color(1.0, 0.55, 0.25), 2.2)
		# Cuernos de jefe
		canvas.draw_line(p + Vector2(-r * 0.4, -r * 0.6), p + Vector2(-r * 0.9, -r * 1.25), Color(0.95, 0.75, 0.45), 2.2)
		canvas.draw_line(p + Vector2(r * 0.4, -r * 0.6), p + Vector2(r * 0.9, -r * 1.25), Color(0.95, 0.75, 0.45), 2.2)
		canvas.draw_circle(p + Vector2(-r * 0.3, -r * 0.1), r * 0.16, Color(1.0, 0.9, 0.3))
		canvas.draw_circle(p + Vector2(r * 0.3, -r * 0.1), r * 0.16, Color(1.0, 0.9, 0.3))
		return

	# Base y armadura del token
	canvas.draw_circle(p, r, armor_col)
	canvas.draw_arc(p, r, 0, TAU, 24, base_col, 2.4)
	# Cabeza chibi
	canvas.draw_circle(p + Vector2(0, -r * 0.15), r * 0.48, pal["skin"] if state != "DOWN" else pal["skin"].darkened(0.6))

	# Silueta de clase en el token
	match u.unit_class:
		"guardian":
			canvas.draw_rect(Rect2(p + Vector2(r * 0.45, -r * 0.5), Vector2(r * 0.45, r * 1.0)), Color(0.8, 0.88, 0.96))
		"vanguard", "assault":
			canvas.draw_line(p + Vector2(-r * 0.6, r * 0.5), p + Vector2(r * 0.85, -r * 0.85), Color(0.9, 0.93, 0.98), 2.2)
		"arcanist", "necromancer":
			var hat = PackedVector2Array([p + Vector2(-r * 0.55, -r * 0.4), p + Vector2(r * 0.55, -r * 0.4), p + Vector2(0, -r * 1.15)])
			canvas.draw_colored_polygon(hat, armor_col.lightened(0.2))
		"sniper", "artillery":
			canvas.draw_arc(p + Vector2(r * 0.35, 0), r * 0.65, -PI * 0.45, PI * 0.45, 10, Color(0.75, 0.58, 0.32), 2.0)
		"medic":
			canvas.draw_rect(Rect2(p + Vector2(-1.5, -r * 0.35), Vector2(3, r * 0.7)), Color(0.95, 1, 0.95))
			canvas.draw_rect(Rect2(p + Vector2(-r * 0.35, -1.5), Vector2(r * 0.7, 3)), Color(0.95, 1, 0.95))
		"singularidad":
			canvas.draw_arc(p, r * 1.25, 0, TAU, 20, Color(1.0, 0.4, 0.75, 0.8), 1.8)
		"tirano":
			var crown = PackedVector2Array([
				p + Vector2(-r * 0.5, -r * 0.5), p + Vector2(-r * 0.3, -r * 1.05),
				p + Vector2(0, -r * 0.65), p + Vector2(r * 0.3, -r * 1.05), p + Vector2(r * 0.5, -r * 0.5)
			])
			canvas.draw_colored_polygon(crown, Color(1.0, 0.88, 0.25))
