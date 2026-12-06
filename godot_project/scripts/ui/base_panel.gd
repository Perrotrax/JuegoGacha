extends ScrollContainer

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const UnitAvatar = preload("res://scripts/ui/unit_avatar.gd")

# Pestaña Base: infraestructura, asignaciones, alquimia, prisión y partida

var content: VBoxContainer
var _dirty: bool = true
var _building_buttons: Dictionary = {}
var _recipe_buttons: Dictionary = {}
var _recipe_labels: Dictionary = {}
var _revive_buttons: Array = []
var _prison_bars: Array = []

func _ready():
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	add_child(content)
	GameManager.roster_updated.connect(func(): _dirty = true)
	GameManager.mode_changed.connect(func(_o): _dirty = true)
	GameManager.resources_changed.connect(_refresh_affordability)

func _process(_delta):
	if _dirty and is_visible_in_tree():
		_dirty = false
		_rebuild()

func _section_card(title: String, accent: Color = UITheme.GOLD) -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_SURFACE, accent * Color(1, 1, 1, 0.45), 8, 1, 14, 12))
	content.add_child(panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var lbl = Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", accent)
	box.add_child(lbl)
	return box

func _line(parent: Node, text: String, col: Color = UITheme.TEXT_MAIN) -> Label:
	var l = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _rebuild():
	_building_buttons.clear()
	_recipe_buttons.clear()
	_recipe_labels.clear()
	_revive_buttons.clear()
	_prison_bars.clear()
	for c in content.get_children():
		c.queue_free()
	var gm = GameManager

	# Mando administrativo
	var cmd_box = _section_card("Mando y Supervisión del Santuario", UITheme.GOLD)
	var cmd_row = HBoxContainer.new()
	cmd_row.add_theme_constant_override("separation", 12)
	cmd_box.add_child(cmd_row)

	var regent = gm._regent()
	var reg_card = PanelContainer.new()
	reg_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reg_card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_ELEVATED, UITheme.BORDER_SUBTLE, 6, 1, 10, 8))
	cmd_row.add_child(reg_card)
	_line(reg_card, "Regente Interino: %s" % (("%s (LDR %d, +%d%% producción global)" % [regent.name, regent.ldr, regent.ldr]) if regent else "Sin asignar (asigna abajo para potenciar la base)"))

	var foreman = gm.has_workshop_foreman()
	var for_card = PanelContainer.new()
	for_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for_card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_ELEVATED, Color(0.35, 0.8, 0.45, 0.6) if foreman else UITheme.BORDER_SUBTLE, 6, 1, 10, 8))
	cmd_row.add_child(for_card)
	_line(for_card, "Capataz de Taller (Sargento LDR 11+): %s" % ("ACTIVO (+50%% materiales, menos discusiones)" if foreman else "Inactivo (asigna un Sargento LDR 11+ al Taller)"))

	# Infraestructura
	var inf_box = _section_card("Infraestructura del Santuario", Color(0.45, 0.8, 0.98))
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	inf_box.add_child(grid)
	for id in gm.BUILDINGS:
		var lvl = int(gm.buildings.get(id, 0))
		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b_border = Color(0.35, 0.72, 0.88, 0.55) if lvl > 0 else UITheme.BORDER_SUBTLE
		card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_ELEVATED, b_border, 6, 1, 12, 10))
		grid.add_child(card)

		var vbox = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		card.add_child(vbox)

		var head = HBoxContainer.new()
		vbox.add_child(head)
		var name_l = Label.new()
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.add_theme_font_size_override("font_size", 14)
		name_l.text = gm.BUILDINGS[id]["name"]
		head.add_child(name_l)
		var lvl_l = Label.new()
		lvl_l.text = "Nv. %d" % lvl if lvl > 0 else "Sin construir"
		lvl_l.add_theme_color_override("font_color", Color(0.4, 0.88, 0.55) if lvl > 0 else UITheme.TEXT_MUTED)
		head.add_child(lvl_l)

		_line(vbox, gm.BUILDINGS[id]["desc"], UITheme.TEXT_MUTED)

		var cost = gm.building_cost(id)
		var b = Button.new()
		b.text = "%s (%d Éter · %d Mat.)" % ["Mejorar a Nv.%d" % (lvl + 1) if lvl > 0 else "Construir", cost["aether"], cost["materials"]]
		b.pressed.connect(func(): gm.build_or_upgrade(id))
		vbox.add_child(b)
		_building_buttons[id] = b

	# Laboratorio de Alquimia
	var lab_box = _section_card("Laboratorio de Alquimia", Color(0.5, 0.88, 0.55))
	if gm.buildings.get("lab", 0) <= 0:
		_line(lab_box, "Construye el Laboratorio de Alquimia arriba para sintetizar pociones, ungüentos y elixires.", Color(0.95, 0.7, 0.35))
	var lab_row = HBoxContainer.new()
	lab_row.add_theme_constant_override("separation", 10)
	lab_box.add_child(lab_row)
	for rid in gm.RECIPES:
		var r = gm.RECIPES[rid]
		var r_card = PanelContainer.new()
		r_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_ELEVATED, UITheme.BORDER_SUBTLE, 6, 1, 10, 8))
		lab_row.add_child(r_card)

		var r_v = VBoxContainer.new()
		r_v.add_theme_constant_override("separation", 5)
		r_card.add_child(r_v)
		var stock_lbl = _line(r_v, "%s (Stock: %d)" % [r["name"], int(gm.resources.get(rid, 0))])
		_recipe_labels[rid] = stock_lbl
		_line(r_v, r["desc"], UITheme.TEXT_MUTED)

		var cost_txt = []
		for res in r["cost"]:
			cost_txt.append("%d %s" % [r["cost"][res], gm.RESOURCE_NAMES[res]])
		var b = Button.new()
		b.text = "Sintetizar (%s)" % ", ".join(cost_txt)
		b.pressed.connect(func(): gm.craft(rid))
		r_v.add_child(b)
		_recipe_buttons[rid] = b

	# Asignaciones
	var assign_box = _section_card("Asignaciones de la Rutina Diaria", Color(0.75, 0.65, 0.98))
	var jobs = Unit.ASSIGNMENTS.keys()
	for u in gm.roster:
		if not u.is_alive():
			continue
		var row_card = PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_ELEVATED, u.get_rarity_color() * Color(1, 1, 1, 0.35), 6, 1, 10, 6))
		assign_box.add_child(row_card)

		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row_card.add_child(row)

		var avatar = UnitAvatar.new()
		avatar.custom_minimum_size = Vector2(36, 36)
		avatar.set_unit(u)
		row.add_child(avatar)

		var l = Label.new()
		l.custom_minimum_size = Vector2(230, 0)
		l.text = "%s [%s] · LDR %d/%s" % [u.name, u.rarity, u.ldr, u.get_ldr_cap_text()]
		l.modulate = u.get_rarity_color().lerp(Color.WHITE, 0.45)
		row.add_child(l)

		var opt = OptionButton.new()
		opt.custom_minimum_size = Vector2(200, 0)
		for j in jobs:
			opt.add_item(Unit.ASSIGNMENTS[j])
		opt.select(jobs.find(u.assignment))
		opt.item_selected.connect(func(idx): gm.assign(u, jobs[idx]))
		row.add_child(opt)

		var rel = gm.social.describe(u, gm.roster)
		var info = Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.text = "Moral %d%%%s" % [int(u.morale), ("  ·  " + ", ".join(rel)) if not rel.is_empty() else ""]
		info.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		row.add_child(info)

	# Ritual de Nigromancia (Necromancer)
	var dead_units = gm.get_dead_units()
	var any_necro = gm.get_any_necromancer()
	if any_necro != null or not dead_units.is_empty():
		var necro_box = _section_card("Habilidad Especial: Ritual del Necromancer", Color(0.75, 0.42, 0.98))
		var ready_necro = gm.get_ready_necromancer()
		if ready_necro != null:
			_line(necro_box, "%s listo para revivir un NPC caído (%d Éter · %d Fluido)." % [ready_necro.name, GameManager.NECRO_REVIVE_AETHER, GameManager.NECRO_REVIVE_FLUID])
		elif any_necro != null:
			var mins = int(ceil(maxf(0.0, any_necro.necro_cooldown_until - gm.now()) / 60.0))
			_line(necro_box, "%s recargando su ritual (%d min restantes)." % [any_necro.name, maxi(1, mins)], UITheme.TEXT_MUTED)
		else:
			_line(necro_box, "No tienes ningún Necromancer activo para realizar el ritual.", Color(0.95, 0.65, 0.35))
		if dead_units.is_empty():
			_line(necro_box, "No hay NPCs caídos en combate pendientes de resurrección.", UITheme.TEXT_MUTED)
		for du in dead_units:
			var d_row = HBoxContainer.new()
			d_row.add_theme_constant_override("separation", 10)
			necro_box.add_child(d_row)
			var av = UnitAvatar.new()
			av.custom_minimum_size = Vector2(32, 32)
			av.set_unit(du)
			d_row.add_child(av)
			var dl = Label.new()
			dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dl.text = "%s [%s · %s] — Caído" % [du.name, du.rarity, du.unit_class.capitalize()]
			d_row.add_child(dl)
			var rb = Button.new()
			rb.text = "Revivir (%d Éter · %d Fluido)" % [GameManager.NECRO_REVIVE_AETHER, GameManager.NECRO_REVIVE_FLUID]
			rb.pressed.connect(func(): gm.necromancer_revive_npc(du))
			d_row.add_child(rb)
			_revive_buttons.append(rb)

	# Prisión
	var prison_box = _section_card("Prisión y Sometimiento de Jefes", Color(0.92, 0.42, 0.45))
	if gm.buildings.get("prison", 0) <= 0:
		_line(prison_box, "Construye la Prisión para capturar y someter Jefes de Zona derrotados en asedios (Reverse TD).", UITheme.TEXT_MUTED)
	elif gm.prisoners.is_empty():
		_line(prison_box, "Celdas libres: %d. Derrota a un Jefe de Zona en un asedio para capturarlo y convertirlo en UR." % gm.buildings["prison"], UITheme.TEXT_MUTED)
	for p in gm.prisoners:
		var plbl = _line(prison_box, "%s — sometimiento: %d min restantes" % [p["name"], int(ceil(p["remaining"] / 60.0))])
		var pbar = ProgressBar.new()
		pbar.custom_minimum_size = Vector2(0, 8)
		pbar.show_percentage = false
		pbar.max_value = GameManager.TAMING_SECONDS
		pbar.value = clampf(GameManager.TAMING_SECONDS - float(p["remaining"]), 0.0, GameManager.TAMING_SECONDS)
		prison_box.add_child(pbar)
		_prison_bars.append({"prisoner": p, "label": plbl, "bar": pbar})

	# Partida
	var save_box = _section_card("Gestión de Partida", UITheme.TEXT_MUTED)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	save_box.add_child(row)
	var save_b = Button.new()
	save_b.text = "Guardar partida ahora"
	UITheme.apply_button_accent(save_b, Color(0.16, 0.26, 0.20), Color(0.4, 0.82, 0.55))
	save_b.pressed.connect(func(): gm.save_game(); gm.log_event("SYSTEM", "Partida guardada."))
	row.add_child(save_b)
	var new_b = Button.new()
	new_b.text = "Reiniciar nueva partida"
	UITheme.apply_button_accent(new_b, Color(0.30, 0.14, 0.14), Color(0.85, 0.35, 0.35))
	new_b.pressed.connect(func(): if not gm.combat_in_progress: gm.new_game())
	row.add_child(new_b)

	_refresh_affordability()

func _refresh_affordability():
	if _dirty or not is_visible_in_tree():
		return
	var gm = GameManager
	for id in _building_buttons:
		var b: Button = _building_buttons[id]
		if not is_instance_valid(b):
			continue
		var cost = gm.building_cost(id)
		var affordable = gm.resources.get("aether", 0.0) >= cost["aether"] and gm.resources.get("materials", 0.0) >= cost["materials"]
		b.disabled = not affordable
		if affordable:
			UITheme.apply_button_accent(b, Color(0.16, 0.28, 0.38), Color(0.4, 0.75, 0.95))
		else:
			UITheme.apply_button_accent(b, Color(0.11, 0.12, 0.15, 0.75), Color(0.2, 0.22, 0.27, 0.5))

	for rid in _recipe_buttons:
		var b: Button = _recipe_buttons[rid]
		var lbl: Label = _recipe_labels.get(rid, null)
		var r = gm.RECIPES[rid]
		if is_instance_valid(lbl):
			lbl.text = "%s (Stock: %d)" % [r["name"], int(gm.resources.get(rid, 0))]
		if not is_instance_valid(b):
			continue
		var can_craft = gm.buildings.get("lab", 0) > 0
		for res in r["cost"]:
			if gm.resources.get(res, 0.0) < r["cost"][res]:
				can_craft = false
		b.disabled = not can_craft
		if can_craft:
			UITheme.apply_button_accent(b, Color(0.14, 0.28, 0.18), Color(0.4, 0.85, 0.5))
		else:
			UITheme.apply_button_accent(b, Color(0.11, 0.12, 0.15, 0.75), Color(0.2, 0.22, 0.27, 0.5))

	for entry in _prison_bars:
		var p = entry["prisoner"]
		if is_instance_valid(entry["label"]):
			entry["label"].text = "%s — sometimiento: %d min restantes" % [p["name"], int(ceil(p["remaining"] / 60.0))]
		if is_instance_valid(entry["bar"]):
			entry["bar"].value = clampf(GameManager.TAMING_SECONDS - float(p["remaining"]), 0.0, GameManager.TAMING_SECONDS)

	var can_revive = gm.get_ready_necromancer() != null and not gm.combat_in_progress and gm.resources.get("aether", 0.0) >= GameManager.NECRO_REVIVE_AETHER and gm.resources.get("fluid", 0.0) >= GameManager.NECRO_REVIVE_FLUID
	for rb in _revive_buttons:
		if not is_instance_valid(rb):
			continue
		rb.disabled = not can_revive
		if can_revive:
			UITheme.apply_button_accent(rb, Color(0.28, 0.14, 0.38), Color(0.75, 0.42, 0.98))
		else:
			UITheme.apply_button_accent(rb, Color(0.11, 0.12, 0.15, 0.75), Color(0.2, 0.22, 0.27, 0.5))
