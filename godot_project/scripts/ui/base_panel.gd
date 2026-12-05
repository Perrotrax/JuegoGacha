extends ScrollContainer

# Pestaña Base: recursos, infraestructura, asignaciones, alquimia, prisión y relaciones

var content: VBoxContainer
var _dirty: bool = true

func _ready():
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	add_child(content)
	GameManager.roster_updated.connect(func(): _dirty = true)
	GameManager.resources_changed.connect(func(): _dirty = true)

func _process(_delta):
	if _dirty and is_visible_in_tree():
		_dirty = false
		_rebuild()

func _header(text: String) -> void:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
	content.add_child(l)

func _line(text: String) -> Label:
	var l = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(l)
	return l

func _rebuild():
	for c in content.get_children():
		c.queue_free()
	var gm = GameManager
	_header("Recursos")
	var parts = []
	for res in gm.RESOURCE_NAMES:
		parts.append("%s: %d" % [gm.RESOURCE_NAMES[res], int(gm.resources[res])])
	_line(" | ".join(parts))
	var regent = gm._regent()
	_line("Regente Interino: %s" % (("%s (LDR %d, +%d%% producción)" % [regent.name, regent.ldr, regent.ldr]) if regent else "ninguno"))
	
	_header("Infraestructura")
	var grid = GridContainer.new()
	grid.columns = 3
	content.add_child(grid)
	for id in gm.BUILDINGS:
		var lvl = int(gm.buildings.get(id, 0))
		var name_l = Label.new()
		name_l.text = "%s — %s" % [gm.BUILDINGS[id]["name"], ("Nv. %d" % lvl) if lvl > 0 else "sin construir"]
		grid.add_child(name_l)
		var desc = Label.new()
		desc.text = gm.BUILDINGS[id]["desc"]
		grid.add_child(desc)
		var cost = gm.building_cost(id)
		var b = Button.new()
		b.text = "%s (%d Éter, %d mat.)" % ["Mejorar" if lvl > 0 else "Construir", cost["aether"], cost["materials"]]
		b.pressed.connect(func(): gm.build_or_upgrade(id))
		grid.add_child(b)
	
	_header("Laboratorio de Alquimia")
	var lab = HBoxContainer.new()
	content.add_child(lab)
	for rid in gm.RECIPES:
		var r = gm.RECIPES[rid]
		var cost_txt = []
		for res in r["cost"]:
			cost_txt.append("%d %s" % [r["cost"][res], gm.RESOURCE_NAMES[res]])
		var b = Button.new()
		b.text = "%s (%s)" % [r["name"], ", ".join(cost_txt)]
		b.tooltip_text = r["desc"]
		b.disabled = gm.buildings["lab"] <= 0
		b.pressed.connect(func(): gm.craft(rid))
		lab.add_child(b)
	
	_header("Asignaciones de la rutina diaria")
	var jobs = Unit.ASSIGNMENTS.keys()
	var agrid = GridContainer.new()
	agrid.columns = 3
	content.add_child(agrid)
	for u in gm.roster:
		if not u.is_alive():
			continue
		var l = Label.new()
		l.text = "%s [%s] LDR %d/%s" % [u.name, u.rarity, u.ldr, u.get_ldr_cap_text()]
		agrid.add_child(l)
		var opt = OptionButton.new()
		for j in jobs:
			opt.add_item(Unit.ASSIGNMENTS[j])
		opt.select(jobs.find(u.assignment))
		opt.item_selected.connect(func(idx): gm.assign(u, jobs[idx]))
		agrid.add_child(opt)
		var rel = gm.social.describe(u, gm.roster)
		var info = Label.new()
		info.text = "Moral %d%s" % [int(u.morale), (" | " + ", ".join(rel)) if not rel.is_empty() else ""]
		agrid.add_child(info)
	
	_header("Prisión")
	if gm.buildings["prison"] <= 0:
		_line("Construye la Prisión para capturar y someter Jefes de Zona derrotados en asedios (Reverse TD).")
	elif gm.prisoners.is_empty():
		_line("Celdas libres: %d. Derrota a un Jefe de Zona en un asedio para capturarlo." % gm.buildings["prison"])
	for p in gm.prisoners:
		_line("%s — sometimiento: %d min restantes" % [p["name"], int(ceil(p["remaining"] / 60.0))])
	
	_header("Partida")
	var row = HBoxContainer.new()
	content.add_child(row)
	var save_b = Button.new()
	save_b.text = "Guardar ahora"
	save_b.pressed.connect(func(): gm.save_game(); gm.log_event("SYSTEM", "Partida guardada."))
	row.add_child(save_b)
	var new_b = Button.new()
	new_b.text = "Nueva partida"
	new_b.pressed.connect(func(): if not gm.combat_in_progress: gm.new_game())
	row.add_child(new_b)
