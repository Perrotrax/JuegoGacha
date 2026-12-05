extends VBoxContainer

# Pestaña Mapa: preparación de escuadra, combate en tiempo real e intervenciones Online

const BattleView = preload("res://scripts/ui/battle_view.gd")

var sim: BattleSim = null
var mode_select: OptionButton
var squad_box: HFlowContainer
var start_btn: Button
var speed_btn: Button
var view: Control
var ap_label: Label
var btn_portal: Button
var btn_shield: Button
var btn_evac: Button
var alert_label: Label
var log_text: RichTextLabel
var status_label: Label
var _speed: float = 1.0
var _checks: Dictionary = {}
var _shown_alerts: int = 0
var _shown_logs: int = 0

func _ready():
	add_theme_constant_override("separation", 6)
	var top = HBoxContainer.new()
	add_child(top)
	mode_select = OptionButton.new()
	mode_select.add_item("Defensa del Santuario (Tower Defense)")
	mode_select.add_item("Asedio a fortaleza (Reverse TD)")
	top.add_child(mode_select)
	start_btn = Button.new()
	start_btn.text = "Iniciar operación"
	start_btn.pressed.connect(_on_start)
	top.add_child(start_btn)
	speed_btn = Button.new()
	speed_btn.text = "Velocidad x1"
	speed_btn.pressed.connect(_on_speed)
	top.add_child(speed_btn)
	status_label = Label.new()
	top.add_child(status_label)
	
	var squad_label = Label.new()
	squad_label.text = "Escuadra (máx. 4). Sin selección: las 4 tropas listas más fuertes."
	add_child(squad_label)
	squad_box = HFlowContainer.new()
	add_child(squad_box)
	
	view = BattleView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(view)
	
	var inter = HBoxContainer.new()
	add_child(inter)
	ap_label = Label.new()
	inter.add_child(ap_label)
	btn_portal = _make_button(inter, "Portal de Despliegue (%d AP)" % GameManager.INTERVENTION_COST["portal"], "portal")
	btn_shield = _make_button(inter, "Escudo de Sangre (%d AP)" % GameManager.INTERVENTION_COST["shield"], "shield")
	btn_evac = _make_button(inter, "Evacuación (%d AP)" % GameManager.INTERVENTION_COST["evac"], "evac")
	alert_label = Label.new()
	alert_label.add_theme_color_override("font_color", Color(1, 0.35, 0.3))
	add_child(alert_label)
	log_text = RichTextLabel.new()
	log_text.custom_minimum_size = Vector2(0, 110)
	log_text.scroll_following = true
	add_child(log_text)
	
	GameManager.roster_updated.connect(_refresh_squad)
	GameManager.mode_changed.connect(func(_o): _refresh_controls())
	_refresh_squad()
	_refresh_controls()

func _make_button(parent: Node, text: String, kind: String) -> Button:
	var b = Button.new()
	b.text = text
	b.pressed.connect(func(): GameManager.use_intervention(sim, kind); _refresh_controls())
	parent.add_child(b)
	return b

func _refresh_squad():
	if sim != null:
		return
	for c in squad_box.get_children():
		c.queue_free()
	var old = _checks
	_checks = {}
	for u in GameManager.get_active_combat_units():
		var cb = CheckBox.new()
		cb.text = "%s [%s] LDR %d" % [u.name, u.rarity, u.ldr]
		cb.button_pressed = old.has(u) and old[u].button_pressed
		squad_box.add_child(cb)
		_checks[u] = cb

func _selected_squad() -> Array:
	var squad = []
	for u in _checks:
		if is_instance_valid(_checks[u]) and _checks[u].button_pressed and u.is_combat_ready():
			squad.append(u)
	if squad.is_empty():
		squad = GameManager.get_active_combat_units()
		squad.sort_custom(func(a, b): return a.atk > b.atk)
	return squad.slice(0, 4)

func _on_start():
	if sim != null:
		return
	var squad = _selected_squad()
	if squad.is_empty():
		GameManager.log_event("COMBAT", "No hay tropas listas para combatir.")
		return
	sim = GameManager.start_mission("DEFENSE" if mode_select.selected == 0 else "RAID", squad)
	if sim == null:
		return
	view.sim = sim
	_shown_alerts = 0
	_shown_logs = 0
	log_text.clear()
	alert_label.text = ""
	_refresh_controls()

func _on_speed():
	_speed = 2.0 if _speed == 1.0 else (4.0 if _speed == 2.0 else 1.0)
	speed_btn.text = "Velocidad x%d" % int(_speed)

func _process(delta):
	ap_label.text = "Puntos de Mando: %d/%d" % [int(GameManager.ap), GameManager.AP_MAX]
	if GameManager.siege_pending and sim == null:
		status_label.text = "¡ASEDIO ENTRANTE! Elige Defensa e inicia."
		mode_select.selected = 0
	if sim == null:
		return
	sim.update(delta * _speed)
	while _shown_logs < sim.log_lines.size():
		log_text.append_text(sim.log_lines[_shown_logs] + "\n")
		_shown_logs += 1
	if _shown_alerts < sim.alerts.size():
		alert_label.text = sim.alerts[-1]
		_shown_alerts = sim.alerts.size()
	status_label.text = "Tiempo %ds | Pociones: %d | Botín: %d Éter" % [int(sim.time), sim.potions, sim.loot["aether"]]
	if sim.finished:
		GameManager.finish_mission(sim)
		status_label.text = {"VICTORY": "VICTORIA", "DEFEAT": "DERROTA", "EVACUATED": "EVACUADOS"}[sim.result]
		sim = null
		_refresh_squad()
	_refresh_controls()

func _refresh_controls():
	var in_battle = sim != null
	start_btn.disabled = in_battle
	mode_select.disabled = in_battle
	var online = GameManager.online_mode
	for b in [btn_portal, btn_shield, btn_evac]:
		b.visible = online
		b.disabled = not in_battle
	ap_label.visible = online
	if in_battle:
		btn_portal.disabled = sim.tirano != null or GameManager.ap < GameManager.INTERVENTION_COST["portal"]
		btn_shield.disabled = sim.blood_shield_armed or GameManager.ap < GameManager.INTERVENTION_COST["shield"]
		btn_evac.disabled = GameManager.ap < GameManager.INTERVENTION_COST["evac"]
