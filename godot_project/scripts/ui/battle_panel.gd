extends VBoxContainer

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const BattleView = preload("res://scripts/ui/battle_view.gd")
const UnitAvatar = preload("res://scripts/ui/unit_avatar.gd")

# Pestaña Mapa: preparación de escuadra, combate en tiempo real e intervenciones Online

var _last_sim: BattleSim = null
var mode_select: OptionButton
var squad_box: HFlowContainer
var squad_header_label: Label
var start_btn: Button
var speed_btn: Button
var clear_btn: Button
var view: Control
var inter_panel: PanelContainer
var ap_label: Label
var ap_bar: ProgressBar
var btn_portal: Button
var btn_shield: Button
var btn_evac: Button
var squad_live_label: Label
var alert_label: Label
var log_text: RichTextLabel
var status_label: Label
var _toggles: Dictionary = {}
var squad_modal: PopupPanel
var squad_modal_list: VBoxContainer
var squad_modal_count: Label
var squad_modal_confirm: Button
var _modal_toggles: Dictionary = {}
var _shown_alerts: int = 0
var _shown_logs: int = 0

func _ready():
	add_theme_constant_override("separation", 6)

	# Barra superior de operación
	var top_card = PanelContainer.new()
	top_card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_SURFACE, UITheme.BORDER_SUBTLE, 8, 1, 10, 6))
	add_child(top_card)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top_card.add_child(top)

	mode_select = OptionButton.new()
	mode_select.add_item("Defensa del Santuario (Tower Defense)")
	mode_select.add_item("Asedio a fortaleza (Reverse TD)")
	top.add_child(mode_select)

	start_btn = Button.new()
	start_btn.text = "Iniciar operación"
	UITheme.apply_button_accent(start_btn, Color(0.16, 0.34, 0.22), Color(0.38, 0.85, 0.52))
	start_btn.pressed.connect(_on_start)
	top.add_child(start_btn)

	speed_btn = Button.new()
	speed_btn.text = "Velocidad x1"
	speed_btn.pressed.connect(_on_speed)
	top.add_child(speed_btn)

	status_label = Label.new()
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_color_override("font_color", UITheme.GOLD)
	top.add_child(status_label)

	# Selector de escuadra compacto con scroll acotado
	var squad_card = PanelContainer.new()
	squad_card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_SURFACE, UITheme.BORDER_SUBTLE, 8, 1, 10, 6))
	add_child(squad_card)
	var squad_v = VBoxContainer.new()
	squad_v.add_theme_constant_override("separation", 4)
	squad_card.add_child(squad_v)

	var sq_head = HBoxContainer.new()
	squad_v.add_child(sq_head)
	squad_header_label = Label.new()
	squad_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_header_label.text = "Escuadra (máx. 4). Sin selección: las 4 tropas listas más fuertes."
	squad_header_label.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	sq_head.add_child(squad_header_label)

	clear_btn = Button.new()
	clear_btn.text = "Limpiar selección"
	clear_btn.pressed.connect(_on_clear_squad)
	sq_head.add_child(clear_btn)

	var choose_btn = Button.new()
	choose_btn.text = "Elegir escuadra"
	UITheme.apply_button_accent(choose_btn, Color(0.16, 0.28, 0.38), Color(0.4, 0.75, 0.95))
	choose_btn.pressed.connect(_open_squad_modal)
	sq_head.add_child(choose_btn)

	var squad_scroll = ScrollContainer.new()
	squad_scroll.custom_minimum_size = Vector2(0, 42)
	squad_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	squad_v.add_child(squad_scroll)

	squad_box = HFlowContainer.new()
	squad_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_box.add_theme_constant_override("h_separation", 6)
	squad_box.add_theme_constant_override("v_separation", 4)
	squad_scroll.add_child(squad_box)

	# Disposición principal de 2 columnas: Mapa + Intervenciones a la izquierda, Estado y Registro a la derecha
	var body = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	add_child(body)

	var left_col = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 2.1
	left_col.add_theme_constant_override("separation", 6)
	body.add_child(left_col)

	var view_card = PanelContainer.new()
	view_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view_card.add_theme_stylebox_override("panel", UITheme.make_style(Color(0.06, 0.08, 0.08), UITheme.BORDER_SUBTLE, 8, 1, 4, 4))
	left_col.add_child(view_card)
	view = BattleView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_card.add_child(view)

	inter_panel = PanelContainer.new()
	inter_panel.add_theme_stylebox_override("panel", UITheme.make_style(Color(0.14, 0.11, 0.13), Color(0.65, 0.25, 0.25, 0.7), 8, 1, 10, 6))
	left_col.add_child(inter_panel)
	var inter = HBoxContainer.new()
	inter.add_theme_constant_override("separation", 8)
	inter_panel.add_child(inter)

	var ap_box = VBoxContainer.new()
	ap_box.custom_minimum_size = Vector2(145, 0)
	ap_box.add_theme_constant_override("separation", 2)
	inter.add_child(ap_box)
	ap_label = Label.new()
	ap_label.add_theme_font_size_override("font_size", 12)
	ap_box.add_child(ap_label)
	ap_bar = ProgressBar.new()
	ap_bar.custom_minimum_size = Vector2(0, 8)
	ap_bar.max_value = GameManager.AP_MAX
	ap_bar.show_percentage = false
	ap_bar.add_theme_stylebox_override("fill", UITheme.make_style(Color(0.95, 0.45, 0.3), Color(1, 0.6, 0.4), 4, 0, 0, 0))
	ap_box.add_child(ap_bar)

	btn_portal = _make_button(inter, "Portal (%d AP)" % GameManager.INTERVENTION_COST["portal"], "portal", Color(0.32, 0.24, 0.10), UITheme.GOLD)
	btn_shield = _make_button(inter, "Escudo (%d AP)" % GameManager.INTERVENTION_COST["shield"], "shield", Color(0.38, 0.12, 0.14), Color(0.95, 0.35, 0.35))
	btn_evac = _make_button(inter, "Evacuar (%d AP)" % GameManager.INTERVENTION_COST["evac"], "evac", Color(0.16, 0.22, 0.32), Color(0.45, 0.72, 0.95))

	# Columna derecha: estado vivo de escuadra, alertas y log
	var right_col = VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(335, 0)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.9
	right_col.add_theme_constant_override("separation", 6)
	body.add_child(right_col)

	var live_card = PanelContainer.new()
	live_card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_SURFACE, UITheme.BORDER_SUBTLE, 8, 1, 10, 8))
	right_col.add_child(live_card)
	var live_v = VBoxContainer.new()
	live_v.add_theme_constant_override("separation", 4)
	live_card.add_child(live_v)
	var live_title = Label.new()
	live_title.text = "Estado Táctico"
	live_title.add_theme_color_override("font_color", UITheme.GOLD)
	live_v.add_child(live_title)
	squad_live_label = Label.new()
	squad_live_label.text = "Sin operación activa."
	squad_live_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	squad_live_label.add_theme_font_size_override("font_size", 12)
	live_v.add_child(squad_live_label)

	alert_label = Label.new()
	alert_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alert_label.add_theme_color_override("font_color", Color(1, 0.42, 0.36))
	right_col.add_child(alert_label)

	log_text = RichTextLabel.new()
	log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_text.bbcode_enabled = true
	log_text.scroll_following = true
	right_col.add_child(log_text)

	_create_squad_modal()

	GameManager.roster_updated.connect(_refresh_squad)
	GameManager.mode_changed.connect(func(_o): _refresh_controls())
	GameManager.operation_updated.connect(_on_operation_updated)
	_refresh_squad()
	_on_operation_updated()
	_refresh_controls()

func _make_button(parent: Node, text: String, kind: String, bg: Color, border: Color) -> Button:
	var b = Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_button_accent(b, bg, border)
	b.pressed.connect(func(): GameManager.use_intervention(GameManager.active_sim, kind); _refresh_controls())
	parent.add_child(b)
	return b

# Puntuación enfocada en supervivencia y rendimiento real, no solo en ATK.
func _combat_score(u: Unit) -> int:
	var hp_percent = int(100.0 * float(u.current_hp) / maxf(1.0, u.max_hp))
	return u.rarity_rank() * 1000000 + u.get_tier_num() * 100000 + u.get_effective_atk() * 1000 + u.get_effective_def() * 300 + u.speed * 150 + int(u.morale) * 50 + hp_percent * 50

func _ranked_combat_units() -> Array:
	var units = GameManager.get_active_combat_units()
	units.sort_custom(func(a, b):
		var score_a = _combat_score(a)
		var score_b = _combat_score(b)
		return score_a > score_b if score_a != score_b else a.name < b.name
	)
	return units

func _create_squad_modal() -> void:
	squad_modal = PopupPanel.new()
	squad_modal.exclusive = true
	squad_modal.custom_minimum_size = Vector2(760, 560)
	squad_modal.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_SURFACE, Color(0.42, 0.65, 0.82), 10, 2, 0, 0))
	add_child(squad_modal)

	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	squad_modal.add_child(margin)
	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)

	var header = HBoxContainer.new()
	content.add_child(header)
	var title = Label.new()
	title.text = "Elegir escuadra de combate"
	title.add_theme_color_override("font_color", UITheme.GOLD)
	title.add_theme_font_size_override("font_size", 18)
	header.add_child(title)
	squad_modal_count = Label.new()
	squad_modal_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_modal_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(squad_modal_count)

	var hint = Label.new()
	hint.text = "Las tropas se ordenan por rareza, liderazgo, ataque, defensa, velocidad, moral y vida actual."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	content.add_child(hint)

	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	squad_modal_list = VBoxContainer.new()
	squad_modal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_modal_list.add_theme_constant_override("separation", 6)
	scroll.add_child(squad_modal_list)

	var actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	var recommended = Button.new()
	recommended.text = "Usar los 4 mejores"
	recommended.pressed.connect(_select_recommended_squad)
	actions.add_child(recommended)
	var clear = Button.new()
	clear.text = "Limpiar"
	clear.pressed.connect(_on_clear_squad)
	actions.add_child(clear)
	squad_modal_confirm = Button.new()
	squad_modal_confirm.text = "Confirmar escuadra"
	UITheme.apply_button_accent(squad_modal_confirm, Color(0.16, 0.34, 0.22), Color(0.38, 0.85, 0.52))
	squad_modal_confirm.pressed.connect(func(): squad_modal.hide())
	actions.add_child(squad_modal_confirm)

func _open_squad_modal() -> void:
	if GameManager.active_sim != null:
		return
	_populate_squad_modal()
	squad_modal.popup_centered(Vector2i(760, 560))

func _populate_squad_modal() -> void:
	if squad_modal_list == null:
		return
	for child in squad_modal_list.get_children():
		child.queue_free()
	_modal_toggles = {}
	var units = _ranked_combat_units()
	for index in range(units.size()):
		var u: Unit = units[index]
		var selected = _toggles.has(u) and is_instance_valid(_toggles[u]) and _toggles[u].button_pressed
		var panel = PanelContainer.new()
		var border = u.get_rarity_color() if selected else UITheme.BORDER_SUBTLE
		var background = Color(0.14, 0.19, 0.24) if selected else UITheme.BG_ELEVATED
		panel.add_theme_stylebox_override("panel", UITheme.make_style(background, border, 7, 2 if selected else 1, 8, 6))
		squad_modal_list.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		panel.add_child(row)
		var avatar = UnitAvatar.new()
		avatar.custom_minimum_size = Vector2(46, 46)
		avatar.set_unit(u)
		row.add_child(avatar)
		var info = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)
		var name_label = Label.new()
		name_label.text = "#%d  %s  [%s · %s]" % [index + 1, u.name, u.rarity, u.get_ldr_tier()["name"]]
		name_label.add_theme_color_override("font_color", u.get_rarity_color())
		info.add_child(name_label)
		var stats = Label.new()
		stats.text = "ATK %d · DEF %d · VEL %d · HP %d/%d · Moral %d%% · Puntuación %d" % [u.get_effective_atk(), u.get_effective_def(), u.speed, u.current_hp, u.max_hp, int(u.morale), _combat_score(u)]
		stats.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		stats.add_theme_font_size_override("font_size", 12)
		info.add_child(stats)
		var select = Button.new()
		select.toggle_mode = true
		select.button_pressed = selected
		select.text = "Seleccionada" if selected else "Seleccionar"
		select.custom_minimum_size = Vector2(105, 0)
		select.toggled.connect(func(pressed): _toggle_unit(u, select, pressed))
		row.add_child(select)
		_modal_toggles[u] = select
	_update_modal_count()

func _toggle_unit(u: Unit, source: Button, pressed: bool) -> void:
	var compact = _toggles.get(u, null)
	# El botón compacto ya cuenta la pulsación; el de la ventana todavía no.
	var selection_limit_reached = _selected_count() > 4 if source == compact else _selected_count() >= 4
	if pressed and selection_limit_reached:
		source.set_pressed_no_signal(false)
		source.text = "Máximo: 4"
		_update_modal_count("Máximo de cuatro tropas.")
		return
	if is_instance_valid(compact) and compact != source:
		compact.set_pressed_no_signal(pressed)
		_style_squad_button(compact, u, pressed)
	var modal = _modal_toggles.get(u, null)
	if is_instance_valid(modal) and modal != source:
		modal.set_pressed_no_signal(pressed)
		modal.text = "Seleccionada" if pressed else "Seleccionar"
	if source == modal:
		source.text = "Seleccionada" if pressed else "Seleccionar"
	_update_squad_header()
	_update_modal_count()

func _update_modal_count(message: String = "") -> void:
	if squad_modal_count == null:
		return
	var suffix = " · " + message if message != "" else ""
	squad_modal_count.text = "%d / 4 seleccionadas%s" % [_selected_count(), suffix]
	squad_modal_confirm.disabled = _selected_count() == 0

func _select_recommended_squad() -> void:
	var recommended = _ranked_combat_units().slice(0, 4)
	for u in _toggles:
		var pressed = recommended.has(u)
		_toggles[u].set_pressed_no_signal(pressed)
		_style_squad_button(_toggles[u], u, pressed)
	_update_squad_header()
	_populate_squad_modal()

func _refresh_squad():
	if GameManager.active_sim != null:
		return
	for c in squad_box.get_children():
		c.queue_free()
	var old_pressed: Dictionary = {}
	for u in _toggles:
		if is_instance_valid(_toggles[u]) and _toggles[u].button_pressed:
			old_pressed[u] = true
	_toggles = {}
	for u in _ranked_combat_units():
		var btn = Button.new()
		btn.toggle_mode = true
		btn.button_pressed = old_pressed.has(u)
		btn.text = "%s [%s] · Poder %d" % [u.name, u.rarity, _combat_score(u)]
		_style_squad_button(btn, u, btn.button_pressed)
		btn.toggled.connect(func(pressed): _toggle_unit(u, btn, pressed))
		squad_box.add_child(btn)
		_toggles[u] = btn
	_update_squad_header()
	if squad_modal != null and squad_modal.visible:
		_populate_squad_modal()

func _style_squad_button(btn: Button, u: Unit, pressed: bool) -> void:
	var r_col = u.get_rarity_color()
	if pressed:
		UITheme.apply_button_accent(btn, r_col * Color(0.28, 0.28, 0.28, 1.0), r_col)
	else:
		UITheme.apply_button_accent(btn, UITheme.BG_ELEVATED, r_col * Color(1, 1, 1, 0.35))

func _selected_count() -> int:
	var n = 0
	for u in _toggles:
		if is_instance_valid(_toggles[u]) and _toggles[u].button_pressed:
			n += 1
	return n

func _update_squad_header():
	var n = _selected_count()
	squad_header_label.text = "Escuadra seleccionada: %d/4 · lista ordenada por poder total" % n if n > 0 else "Escuadra (máx. 4). Abre el selector para elegir las tropas recomendadas."

func _on_clear_squad():
	for u in _toggles:
		if is_instance_valid(_toggles[u]):
			_toggles[u].set_pressed_no_signal(false)
			_style_squad_button(_toggles[u], u, false)
	_update_squad_header()
	if squad_modal != null and squad_modal.visible:
		_populate_squad_modal()

func _selected_squad() -> Array:
	var squad = []
	for u in _toggles:
		if is_instance_valid(_toggles[u]) and _toggles[u].button_pressed and u.is_combat_ready():
			squad.append(u)
	if squad.is_empty():
		squad = _ranked_combat_units()
	squad.sort_custom(func(a, b): return _combat_score(a) > _combat_score(b))
	return squad.slice(0, 4)

func _on_start():
	if GameManager.active_sim != null:
		return
	var squad = _selected_squad()
	if squad.is_empty():
		GameManager.log_event("COMBAT", "No hay tropas listas para combatir.")
		return
	GameManager.start_mission("DEFENSE" if mode_select.selected == 0 else "RAID", squad, true)
	_on_operation_updated()

func _on_speed():
	GameManager.battle_speed = 2.0 if GameManager.battle_speed == 1.0 else (4.0 if GameManager.battle_speed == 2.0 else 1.0)
	speed_btn.text = "Velocidad x%d" % int(GameManager.battle_speed)

func _format_battle_line(line: String) -> String:
	if line.contains("HABILIDAD ESPECIAL") or line.contains("revivió"):
		return "[color=#ce93d8][b]%s[/b][/color]\n" % line
	if line.contains("ESCUDO") or line.contains("PORTAL") or line.contains("MUERTE"):
		return "[color=#ff7675][b]%s[/b][/color]\n" % line
	if line.contains("Mariscal") or line.contains("General") or line.contains("Jefe"):
		return "[color=#ffd166]%s[/color]\n" % line
	if line.contains("poción") or line.contains("retiró"):
		return "[color=#81c784]%s[/color]\n" % line
	if line.contains("pánico") or line.contains("ignora"):
		return "[color=#ffb74d]%s[/color]\n" % line
	return "[color=#cfd8dc]%s[/color]\n" % line

func _on_operation_updated():
	var sim = GameManager.active_sim
	if sim != null and sim != _last_sim:
		_last_sim = sim
		view.sim = sim
		_shown_alerts = 0
		_shown_logs = 0
		log_text.clear()
		alert_label.text = ""
		mode_select.selected = 0 if sim.mode == "DEFENSE" else 1
	if sim != null:
		while _shown_logs < sim.log_lines.size():
			log_text.append_text(_format_battle_line(sim.log_lines[_shown_logs]))
			_shown_logs += 1
		if _shown_alerts < sim.alerts.size():
			alert_label.text = sim.alerts[-1]
			_shown_alerts = sim.alerts.size()
		var tirano_hint = " · Clic para mover Tirano" if sim.tirano != null else ""
		status_label.text = "Tiempo %ds · Pociones: %d · Botín: %d Éter%s" % [int(sim.time), sim.potions, sim.loot["aether"], tirano_hint]
		var lines = []
		if sim.mode == "DEFENSE":
			lines.append("Puerta del Santuario: %d / %d HP" % [int(sim.gate_hp), int(sim.gate_max)])
		for e in sim.entities:
			if e["team"] == "A":
				var u: Unit = e["unit"]
				var extra = " · Revivir %d/2" % e.get("revives_left", 0) if u.unit_class == "necromancer" else ""
				lines.append("• %s [%s]: %d/%d HP (%s%s)" % [u.name.split(" ")[0], u.unit_class.capitalize(), u.current_hp, u.max_hp, e["state"], extra])
		squad_live_label.text = "\n".join(lines)
	elif _last_sim != null:
		while _shown_logs < _last_sim.log_lines.size():
			log_text.append_text(_format_battle_line(_last_sim.log_lines[_shown_logs]))
			_shown_logs += 1
		if _last_sim.finished:
			var res_txt = {"VICTORY": "VICTORIA", "DEFEAT": "DERROTA", "EVACUATED": "EVACUADOS"}.get(_last_sim.result, _last_sim.result)
			status_label.text = res_txt
			squad_live_label.text = "Operación finalizada: %s" % res_txt
		view.sim = null
		_last_sim = null
		_refresh_squad()
	else:
		squad_live_label.text = "Selecciona hasta 4 tropas arriba e inicia una operación."
	_refresh_controls()

func _process(_delta):
	ap_label.text = "AP: %d / %d" % [int(GameManager.ap), GameManager.AP_MAX]
	ap_bar.value = GameManager.ap
	if GameManager.siege_pending and GameManager.active_sim == null:
		status_label.text = "¡ASEDIO ENTRANTE! Elige Defensa e inicia."
		mode_select.selected = 0

func _refresh_controls():
	var sim = GameManager.active_sim
	var in_battle = sim != null
	start_btn.disabled = in_battle
	mode_select.disabled = in_battle
	clear_btn.disabled = in_battle
	var online = GameManager.online_mode
	inter_panel.visible = online
	for b in [btn_portal, btn_shield, btn_evac]:
		b.disabled = not in_battle
	if in_battle:
		btn_portal.disabled = sim.tirano != null or GameManager.ap < GameManager.INTERVENTION_COST["portal"]
		btn_shield.disabled = sim.blood_shield_armed or GameManager.ap < GameManager.INTERVENTION_COST["shield"]
		btn_evac.disabled = GameManager.ap < GameManager.INTERVENTION_COST["evac"]
