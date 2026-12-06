extends Control

@onready var aether_label = $MainContainer/TopBar/Margin/HBox/AetherCounter/AetherLabel
@onready var units_count_label = $MainContainer/TopBar/Margin/HBox/InfoContainer/UnitsLabel
@onready var hospital_label = $MainContainer/TopBar/Margin/HBox/InfoContainer/HospitalLabel
@onready var resources_label = $MainContainer/TopBar/Margin/HBox/InfoContainer/ResourcesLabel
@onready var mode_toggle = $MainContainer/TopBar/Margin/HBox/ModeToggle
@onready var tab_container = $MainContainer/TabContainer

# Vistas
@onready var sanctuary_grid = $MainContainer/TabContainer/Santuario/ScrollContainer/UnitsGrid
@onready var hospital_grid = $MainContainer/TabContainer/Hospital/ScrollContainer/BedsGrid
@onready var log_text_edit = $MainContainer/TabContainer/Bitacora/LogTextEdit

# Gacha UI
@onready var gacha_result_panel = $MainContainer/TabContainer/Reclutar/VBox/ResultCard
@onready var gacha_name = $MainContainer/TabContainer/Reclutar/VBox/ResultCard/Margin/VBox/NameLabel
@onready var gacha_details = $MainContainer/TabContainer/Reclutar/VBox/ResultCard/Margin/VBox/DetailsLabel
@onready var gacha_stats = $MainContainer/TabContainer/Reclutar/VBox/ResultCard/Margin/VBox/StatsLabel


# Cámara de Evaluación UI
@onready var eval_unit_option = $MainContainer/TabContainer/Evaluacion/VBox/TopSelect/UnitOptionButton
@onready var btn_analyze = $MainContainer/TabContainer/Evaluacion/VBox/TopSelect/BtnAnalyze
@onready var eval_name_label = $MainContainer/TabContainer/Evaluacion/VBox/Details/Info/NameLabel
@onready var eval_class_label = $MainContainer/TabContainer/Evaluacion/VBox/Details/Info/ClassLabel
@onready var eval_stats_label = $MainContainer/TabContainer/Evaluacion/VBox/Details/Info/StatsLabel
@onready var eval_traits_label = $MainContainer/TabContainer/Evaluacion/VBox/Details/Info/TraitsLabel
@onready var eval_ldr_label = $MainContainer/TabContainer/Evaluacion/VBox/Details/Info/LDRLabel

var unit_card_scene = preload("res://scenes/components/unit_card.tscn")
var eval_unit: Unit = null

func _ready():
	GameManager.aether_changed.connect(_on_aether_changed)
	GameManager.roster_updated.connect(_on_roster_updated)
	GameManager.hospital_updated.connect(_on_hospital_updated)
	GameManager.log_added.connect(_on_log_added)
	GameManager.mode_changed.connect(_on_mode_changed)
	GameManager.resources_changed.connect(_on_resources_changed)
	GameManager.siege_alert.connect(_on_siege_alert)
	tab_container.set_tab_title(tab_container.get_node("Evaluacion").get_index(), "Evaluación")
	tab_container.set_tab_title(tab_container.get_node("Bitacora").get_index(), "Bitácora")
	
	_on_aether_changed(GameManager.aether_energy)
	_on_roster_updated()
	_on_hospital_updated()
	_on_mode_changed(GameManager.online_mode)
	_refresh_logs()
	_on_resources_changed()
	_show_offline_summary.call_deferred()

func _on_aether_changed(new_amount: int):
	aether_label.text = "Éter: %d" % new_amount

func _on_roster_updated():
	var fallen = GameManager.roster.filter(func(u): return u.status == "DEAD").size()
	var alive = GameManager.roster.size() - fallen
	var active = GameManager.get_active_combat_units().size()
	units_count_label.text = "Tropas: %d (%d listas)" % [alive, active]
	if fallen > 0:
		units_count_label.text += " | Caídos: %d" % fallen
	
	# Repoblar Santuario
	for child in sanctuary_grid.get_children():
		child.queue_free()
	
	for unit in GameManager.roster:
		var card = unit_card_scene.instantiate()
		sanctuary_grid.add_child(card)
		card.setup(unit)
		card.unit_selected.connect(_on_unit_selected_for_eval)
	
	_update_eval_options()

func _on_hospital_updated():
	var hospitalized = GameManager.get_hospitalized_units()
	var beds_max = GameManager.hospital_beds_max
	hospital_label.text = "Hospital: %d/%d" % [mini(hospitalized.size(), beds_max), beds_max]
	if hospitalized.size() > beds_max:
		hospital_label.text += " (+%d en pasillo)" % (hospitalized.size() - beds_max)
	
	for child in hospital_grid.get_children():
		child.queue_free()
	
	for i in range(maxi(beds_max, hospitalized.size())):
		var panel = PanelContainer.new()
		panel.custom_minimum_size = Vector2(240, 140)
		var vbox = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		panel.add_child(vbox)
		
		var title = Label.new()
		title.text = "Camilla #%d" % (i + 1) if i < beds_max else "Pasillo (sin camilla)"
		title.add_theme_font_size_override("font_size", 14)
		vbox.add_child(title)
		
		if i < hospitalized.size():
			var p: Unit = hospitalized[i]
			var desc = Label.new()
			var item = Unit.INJURY_TREATMENT[p.injury_severity]
			var note = ""
			if i >= beds_max:
				note = "\nEn pausa: sin camilla" + (" (riesgo de muerte en Online)" if GameManager.online_mode else "")
			elif p.injury_severity == "TRAUMA" and GameManager._workers("SURGEON").is_empty():
				note = "\nEn pausa: requiere un Cirujano asignado"
			desc.text = "%s (%s)\n%s — restante: %s\nTratamiento (%s): %s%s" % [
				p.name, p.rarity, Unit.INJURY_NAMES[p.injury_severity], p.get_recovery_text(),
				GameManager.RESOURCE_NAMES[item], "aplicado" if p.injury_treated else "sin stock (25% velocidad)", note
			]
			desc.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))
			vbox.add_child(desc)
			
			var btn_heal = Button.new()
			btn_heal.text = "Tratamiento Éter (%d)" % p.get_fast_heal_cost()
			btn_heal.pressed.connect(func(): GameManager.fast_heal_hospital(p))
			vbox.add_child(btn_heal)
		else:
			var empty_lbl = Label.new()
			empty_lbl.text = "[Desocupada / Disponible]"
			empty_lbl.add_theme_color_override("font_color", Color(0.5, 0.7, 0.5))
			vbox.add_child(empty_lbl)
			
		hospital_grid.add_child(panel)

func _on_log_added(_category: String, _message: String):
	_refresh_logs()

func _refresh_logs():
	var full_text = ""
	for entry in GameManager.logs:
		full_text += "[%s][%s] %s\n" % [entry["time"], entry["category"], entry["message"]]
	log_text_edit.text = full_text
	log_text_edit.scroll_vertical = 99999

# --- MODO OFFLINE / ONLINE ---
func _on_mode_toggle_toggled(pressed: bool):
	if not GameManager.set_online_mode(pressed):
		mode_toggle.set_pressed_no_signal(GameManager.online_mode)

func _on_mode_changed(online: bool):
	mode_toggle.set_pressed_no_signal(online)
	mode_toggle.text = "MODO ONLINE (Permadeath)" if online else "Modo Offline (Seguro)"
	mode_toggle.modulate = Color(1.0, 0.4, 0.4) if online else Color(0.6, 0.9, 0.6)

# --- ACCIONES DE GACHA ---
func _on_btn_recruit_pressed():
	var unit = GameManager.recruit()
	if unit != null:
		_show_gacha_result(unit)

func _show_gacha_result(unit: Unit):
	gacha_result_panel.visible = true
	gacha_name.text = "¡%s!" % unit.name
	gacha_name.modulate = unit.get_rarity_color()
	gacha_details.text = "Rareza: %s | Clase: %s | Rol: %s" % [
		unit.rarity, unit.unit_class.capitalize(), unit.get_ldr_tier()["name"]
	]
	gacha_stats.text = "HP: %d | ATK: %d | DEF: %d | LDR: %d/%s" % [
		unit.max_hp, unit.atk, unit.def_stat, unit.ldr, unit.get_ldr_cap_text()
	]

# --- AVANCE DEL CICLO (SANTUARIO) ---
func _on_btn_advance_cycle_pressed():
	GameManager.skip_time()

func _on_resources_changed():
	resources_label.text = "Comida %d | Hierbas %d | Fluido %d | Mat. %d | Pociones %d" % [
		GameManager.resources["food"], GameManager.resources["herbs"], GameManager.resources["fluid"],
		GameManager.resources["materials"], GameManager.resources["potion"]]
	if GameManager.online_mode:
		resources_label.text += " | AP %d" % int(GameManager.ap)
	mode_toggle.disabled = GameManager.combat_in_progress

func _on_siege_alert(text: String):
	var dlg = AcceptDialog.new()
	dlg.title = "Alerta de crisis"
	dlg.dialog_text = text
	add_child(dlg)
	dlg.popup_centered()

func _show_offline_summary():
	if GameManager.pending_summary == "":
		return
	var dlg = AcceptDialog.new()
	dlg.title = "Bitácora: resumen de tu ausencia"
	dlg.dialog_text = GameManager.pending_summary
	dlg.size = Vector2i(640, 480)
	add_child(dlg)
	dlg.popup_centered()
	GameManager.pending_summary = ""

# --- CÁMARA DE EVALUACIÓN ---
func _update_eval_options():
	eval_unit_option.clear()
	for i in range(GameManager.roster.size()):
		var u: Unit = GameManager.roster[i]
		eval_unit_option.add_item("%s (%s)" % [u.name, u.rarity], i)
	if GameManager.roster.is_empty():
		return
	var index = GameManager.roster.find(eval_unit)
	if index < 0:
		index = 0
	eval_unit_option.select(index)
	_show_unit_eval(GameManager.roster[index])

func _on_unit_option_selected(index: int):
	if index >= 0 and index < GameManager.roster.size():
		_show_unit_eval(GameManager.roster[index])

func _on_unit_selected_for_eval(unit: Unit):
	tab_container.current_tab = tab_container.get_node("Evaluacion").get_index()
	var index = GameManager.roster.find(unit)
	if index >= 0:
		eval_unit_option.select(index)
	_show_unit_eval(unit)

func _on_btn_analyze_pressed():
	if eval_unit != null:
		GameManager.reveal_profile(eval_unit)

func _show_unit_eval(unit: Unit):
	eval_unit = unit
	eval_name_label.text = unit.name
	eval_name_label.modulate = unit.get_rarity_color()
	eval_class_label.text = "Clase: %s | Rareza: %s | Estado: %s" % [
		unit.unit_class.capitalize(), unit.rarity, unit.status
	]
	eval_stats_label.text = "HP Máx: %d | Ataque: %d | Defensa: %d | Velocidad: %d" % [
		unit.max_hp, unit.atk, unit.def_stat, unit.speed
	]
	
	btn_analyze.disabled = unit.profile_revealed
	btn_analyze.text = "Perfil analizado" if unit.profile_revealed else "Analizar perfil genético (%d Éter)" % GameManager.PROFILE_ANALYSIS_COST
	
	var tier_info = unit.get_ldr_tier()
	eval_ldr_label.text = "Liderazgo (LDR): %d / %s\nTier: %s (Tier %d)\nObediencia táctica: %d%%" % [
		unit.ldr, unit.get_ldr_cap_text(), tier_info["name"], tier_info["num"],
		int((0.25 + (float(unit.ldr)/100.0) * 0.75) * 100)
	]
	
	var traits_str = "Rasgos de Nacimiento:\n"
	if not unit.profile_revealed:
		traits_str += " - Ocultos. Analiza el perfil genético para descubrirlos."
	elif unit.traits.is_empty():
		traits_str += " - Sin rasgos especiales reconocidos."
	else:
		for t in unit.traits:
			traits_str += " • %s: %s\n" % [t.get("name", "Rasgo"), t.get("description", "")]
	eval_traits_label.text = traits_str
