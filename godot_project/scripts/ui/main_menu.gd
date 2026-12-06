extends Control

const UITheme = preload("res://scripts/ui/ui_theme.gd")

@onready var aether_label = $MainContainer/TopBar/Margin/VBox/TopRow/AetherLabel
@onready var units_count_label = $MainContainer/TopBar/Margin/VBox/TopRow/UnitsLabel
@onready var hospital_label = $MainContainer/TopBar/Margin/VBox/TopRow/HospitalLabel
@onready var live_op_btn = $MainContainer/TopBar/Margin/VBox/TopRow/LiveOpBtn
@onready var mode_toggle = $MainContainer/TopBar/Margin/VBox/TopRow/ModeToggle
@onready var btn_advance_cycle = $MainContainer/TopBar/Margin/VBox/TopRow/BtnAdvanceCycle
@onready var resource_chips = $MainContainer/TopBar/Margin/VBox/ResourceChips
@onready var crisis_banner = $MainContainer/CrisisBanner
@onready var crisis_label = $MainContainer/CrisisBanner/Margin/HBox/CrisisLabel
@onready var btn_go_map = $MainContainer/CrisisBanner/Margin/HBox/BtnGoMap
@onready var btn_dismiss_crisis = $MainContainer/CrisisBanner/Margin/HBox/BtnDismissCrisis
@onready var tab_container = $MainContainer/TabContainer

# Santuario
@onready var filter_buttons_box = $MainContainer/TabContainer/Santuario/VBox/FilterBar/FilterButtons
@onready var sort_option = $MainContainer/TabContainer/Santuario/VBox/FilterBar/SortOption
@onready var sanctuary_grid = $MainContainer/TabContainer/Santuario/VBox/ScrollContainer/UnitsGrid

# Hospital
@onready var hospital_summary_label = $MainContainer/TabContainer/Hospital/VBox/HospitalSummary/SummaryLabel
@onready var hospital_grid = $MainContainer/TabContainer/Hospital/VBox/ScrollContainer/BedsGrid

# Bitácora
@onready var log_filter_bar = $MainContainer/TabContainer/Bitacora/VBox/LogFilterBar
@onready var log_rich_text = $MainContainer/TabContainer/Bitacora/VBox/LogRichText

# Gacha UI
@onready var rates_label = $MainContainer/TabContainer/Reclutar/VBox/RatesCard/RatesLabel
@onready var btn_recruit = $MainContainer/TabContainer/Reclutar/VBox/Buttons/BtnRecruit
@onready var btn_recruit_5 = $MainContainer/TabContainer/Reclutar/VBox/Buttons/BtnRecruit5
@onready var gacha_result_panel = $MainContainer/TabContainer/Reclutar/VBox/ResultCard
@onready var gacha_avatar = $MainContainer/TabContainer/Reclutar/VBox/ResultCard/Margin/VBox/ResultAvatar
@onready var gacha_name = $MainContainer/TabContainer/Reclutar/VBox/ResultCard/Margin/VBox/NameLabel
@onready var gacha_details = $MainContainer/TabContainer/Reclutar/VBox/ResultCard/Margin/VBox/DetailsLabel
@onready var gacha_stats = $MainContainer/TabContainer/Reclutar/VBox/ResultCard/Margin/VBox/StatsLabel
@onready var gacha_multi_label = $MainContainer/TabContainer/Reclutar/VBox/ResultCard/Margin/VBox/MultiResultLabel

# Cámara de Evaluación UI
@onready var eval_unit_option = $MainContainer/TabContainer/Evaluacion/VBox/TopSelect/UnitOptionButton
@onready var btn_analyze = $MainContainer/TabContainer/Evaluacion/VBox/TopSelect/BtnAnalyze
@onready var btn_revive = $MainContainer/TabContainer/Evaluacion/VBox/TopSelect/BtnRevive
@onready var eval_profile_card = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/ProfileCard
@onready var eval_avatar = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/ProfileCard/Info/HeaderRow/EvalAvatar
@onready var eval_name_label = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/ProfileCard/Info/HeaderRow/TitleCol/NameLabel
@onready var eval_class_label = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/ProfileCard/Info/HeaderRow/TitleCol/ClassLabel
@onready var eval_stats_label = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/ProfileCard/Info/StatsLabel
@onready var eval_meta_label = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/ProfileCard/Info/MetaLabel
@onready var eval_ldr_label = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/TacticalCard/Info/LDRLabel
@onready var eval_ldr_bar = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/TacticalCard/Info/LDRBar
@onready var eval_tier_desc_label = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/TacticalCard/Info/TierDescLabel
@onready var eval_traits_label = $MainContainer/TabContainer/Evaluacion/VBox/DetailsGrid/TacticalCard/Info/TraitsLabel

var unit_card_scene = preload("res://scenes/components/unit_card.tscn")
var eval_unit: Unit = null
var _sanctuary_filter: String = "ALL"
var _sanctuary_sort: int = 0
var _log_filter: String = "ALL"
var _filter_btns: Dictionary = {}
var _log_filter_btns: Dictionary = {}

const SANCTUARY_FILTERS := [
	["ALL", "Todas"], ["READY", "Listas"], ["WORKING", "En Base"], ["INJURED", "Heridas"], ["DEAD", "Caídas"]
]
const LOG_FILTERS := [
	["ALL", "Todas"], ["COMBAT", "Combate"], ["FEAT", "Hazañas"], ["SOCIAL", "Social"],
	["SANCTUARY", "Santuario"], ["HOSPITAL", "Hospital"], ["PRISON", "Prisión"]
]

func _ready():
	theme = UITheme.build_theme()
	UITheme.apply_button_accent(btn_go_map, Color(0.75, 0.22, 0.18), Color(1.0, 0.5, 0.4))
	UITheme.apply_button_accent(live_op_btn, Color(0.65, 0.25, 0.12), Color(1.0, 0.65, 0.25))
	UITheme.apply_button_accent(btn_advance_cycle, Color(0.16, 0.24, 0.34), Color(0.4, 0.68, 0.9))
	UITheme.apply_button_accent(btn_recruit, Color(0.24, 0.18, 0.38), Color(0.68, 0.45, 0.95))
	UITheme.apply_button_accent(btn_recruit_5, Color(0.32, 0.22, 0.48), Color(0.85, 0.62, 1.0))
	UITheme.apply_button_accent(btn_analyze, Color(0.16, 0.32, 0.38), Color(0.38, 0.78, 0.92))
	UITheme.apply_button_accent(btn_revive, Color(0.28, 0.14, 0.38), Color(0.75, 0.42, 0.98))
	btn_revive.pressed.connect(_on_btn_revive_pressed)

	_setup_sanctuary_controls()
	_setup_log_filters()

	GameManager.aether_changed.connect(_on_aether_changed)
	GameManager.roster_updated.connect(_on_roster_updated)
	GameManager.hospital_updated.connect(_on_hospital_updated)
	GameManager.log_added.connect(_on_log_added)
	GameManager.mode_changed.connect(_on_mode_changed)
	GameManager.resources_changed.connect(_on_resources_changed)
	GameManager.siege_alert.connect(_on_siege_alert)
	GameManager.crisis_alert.connect(_on_crisis_alert)
	GameManager.operation_updated.connect(_on_operation_updated)

	btn_go_map.pressed.connect(_go_to_map)
	live_op_btn.pressed.connect(_go_to_map)
	btn_dismiss_crisis.pressed.connect(func(): crisis_banner.visible = false)

	tab_container.set_tab_title(tab_container.get_node("Evaluacion").get_index(), "Evaluación")
	tab_container.set_tab_title(tab_container.get_node("Bitacora").get_index(), "Bitácora")

	_on_aether_changed(GameManager.aether_energy)
	_on_roster_updated()
	_on_hospital_updated()
	_on_mode_changed(GameManager.online_mode)
	_refresh_logs()
	_on_resources_changed()
	_on_operation_updated()
	_show_offline_summary.call_deferred()

func _go_to_map():
	tab_container.current_tab = tab_container.get_node("Mapa").get_index()
	crisis_banner.visible = false

func _setup_sanctuary_controls():
	for pair in SANCTUARY_FILTERS:
		var b = Button.new()
		b.text = pair[1]
		b.toggle_mode = true
		b.button_pressed = pair[0] == _sanctuary_filter
		b.pressed.connect(func():
			_sanctuary_filter = pair[0]
			for k in _filter_btns:
				_filter_btns[k].button_pressed = (k == _sanctuary_filter)
			_populate_sanctuary()
		)
		filter_buttons_box.add_child(b)
		_filter_btns[pair[0]] = b
	for label in ["Rareza", "Liderazgo (LDR)", "Ataque (ATK)", "Nombre"]:
		sort_option.add_item(label)
	sort_option.item_selected.connect(func(idx):
		_sanctuary_sort = idx
		_populate_sanctuary()
	)

func _setup_log_filters():
	for pair in LOG_FILTERS:
		var b = Button.new()
		b.text = pair[1]
		b.toggle_mode = true
		b.button_pressed = pair[0] == _log_filter
		b.pressed.connect(func():
			_log_filter = pair[0]
			for k in _log_filter_btns:
				_log_filter_btns[k].button_pressed = (k == _log_filter)
			_refresh_logs()
		)
		log_filter_bar.add_child(b)
		_log_filter_btns[pair[0]] = b

func _on_aether_changed(new_amount: int):
	aether_label.text = "Éter: %d" % new_amount
	btn_recruit.disabled = new_amount < GameManager.RECRUIT_COST
	btn_recruit_5.disabled = new_amount < GameManager.RECRUIT_COST * 5

func _on_operation_updated():
	var running = GameManager.active_sim != null
	live_op_btn.visible = running
	if running:
		var mode_txt = "Defensa" if GameManager.active_sim.mode == "DEFENSE" else "Asedio"
		live_op_btn.text = "Operación (%s) · %ds" % [mode_txt, int(GameManager.active_sim.time)]

func _on_roster_updated():
	var fallen = GameManager.roster.filter(func(u): return u.status == "DEAD").size()
	var alive = GameManager.roster.size() - fallen
	var active = GameManager.get_active_combat_units().size()
	units_count_label.text = "Tropas: %d (%d listas)" % [alive, active]
	if fallen > 0:
		units_count_label.text += " · Caídos: %d" % fallen

	rates_label.text = "Tasas: N (63%%) · R (28%%) · SR (9%%)   |   Población SR: %d/%d · SSR: %d/%d · UR: Únicas" % [
		GameManager._count_rarity("SR"), GameManager.sr_limit(),
		GameManager._count_rarity("SSR"), GameManager.ssr_limit()
	]
	_populate_sanctuary()
	_update_eval_options()

func _populate_sanctuary():
	for child in sanctuary_grid.get_children():
		child.queue_free()

	var list = GameManager.roster.filter(func(u: Unit):
		match _sanctuary_filter:
			"READY":
				return u.is_combat_ready() and u.assignment == "NONE"
			"WORKING":
				return u.is_alive() and u.assignment != "NONE"
			"INJURED":
				return u.is_alive() and u.injury_severity != "NONE"
			"DEAD":
				return u.status == "DEAD"
		return true
	)
	list.sort_custom(func(a: Unit, b: Unit):
		match _sanctuary_sort:
			0:
				return a.rarity_rank() > b.rarity_rank() if a.rarity_rank() != b.rarity_rank() else a.ldr > b.ldr
			1:
				return a.ldr > b.ldr
			2:
				return a.get_effective_atk() > b.get_effective_atk()
		return a.name < b.name
	)
	for unit in list:
		var card = unit_card_scene.instantiate()
		sanctuary_grid.add_child(card)
		card.setup(unit)
		card.unit_selected.connect(_on_unit_selected_for_eval)

func _on_hospital_updated():
	var hospitalized = GameManager.get_hospitalized_units()
	var beds_max = GameManager.hospital_beds_max
	hospital_label.text = "Hospital: %d/%d" % [mini(hospitalized.size(), beds_max), beds_max]
	if hospitalized.size() > beds_max:
		hospital_label.text += " (+%d pasillo)" % (hospitalized.size() - beds_max)

	var medics = GameManager._workers("MEDIC").size()
	var surgeons = GameManager._workers("SURGEON").size()
	var summary_txt = "Camillas ocupadas: %d/%d   ·   Médicos: %d   ·   Cirujanos: %d   ·   Stock: %d Pociones, %d Ungüentos, %d Elixires" % [
		mini(hospitalized.size(), beds_max), beds_max, medics, surgeons,
		int(GameManager.resources.get("potion", 0)),
		int(GameManager.resources.get("ointment", 0)),
		int(GameManager.resources.get("elixir", 0)),
	]
	if GameManager.buildings.get("hospital", 0) <= 0:
		summary_txt += "\nADVERTENCIA: No hay Hospital construido. En Modo Online los heridos graves morirán tras abandono en campo."
	elif hospitalized.any(func(p): return p.injury_severity == "TRAUMA") and surgeons == 0:
		summary_txt += "\nADVERTENCIA: Hay pacientes con Trauma Mutilante en pausa. Asigna un Cirujano en la pestaña Base."
	hospital_summary_label.text = summary_txt

	for child in hospital_grid.get_children():
		child.queue_free()

	for i in range(maxi(beds_max, hospitalized.size())):
		var panel = PanelContainer.new()
		panel.custom_minimum_size = Vector2(275, 195)
		var vbox = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		panel.add_child(vbox)

		var occupied = i < hospitalized.size()
		var in_hallway = i >= beds_max
		var border = Color(0.85, 0.3, 0.25) if (occupied and in_hallway) else (Color(0.9, 0.62, 0.25) if occupied else Color(0.25, 0.48, 0.32))
		var bg = Color(0.16, 0.10, 0.11) if (occupied and in_hallway) else (Color(0.14, 0.13, 0.16) if occupied else Color(0.10, 0.14, 0.12))
		panel.add_theme_stylebox_override("panel", UITheme.make_style(bg, border, 8, 1, 12, 10))

		var title = Label.new()
		title.text = "Camilla #%d" % (i + 1) if i < beds_max else "Pasillo (sin camilla)"
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", border.lightened(0.2))
		vbox.add_child(title)

		if occupied:
			var p: Unit = hospitalized[i]
			var item = Unit.INJURY_TREATMENT[p.injury_severity]
			var note = ""
			if in_hallway:
				note = "\nEn pausa: sin camilla" + (" (riesgo Permadeath)" if GameManager.online_mode else "")
			elif p.injury_severity == "TRAUMA" and surgeons == 0:
				note = "\nEn pausa: requiere Cirujano asignado"

			var desc = Label.new()
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc.text = "%s [%s] — %s\nRestante: %s\n%s: %s%s" % [
				p.name, p.rarity, Unit.INJURY_NAMES[p.injury_severity], p.get_recovery_text(),
				GameManager.RESOURCE_NAMES[item], "aplicado" if p.injury_treated else "sin stock (25% vel.)", note
			]
			desc.add_theme_color_override("font_color", Color(0.95, 0.85, 0.72))
			vbox.add_child(desc)

			var max_dur = float(Unit.INJURY_DURATION[p.injury_severity][1])
			var bar = ProgressBar.new()
			bar.custom_minimum_size = Vector2(0, 8)
			bar.show_percentage = false
			bar.max_value = max_dur
			bar.value = clampf(max_dur - p.recovery_remaining, 0.0, max_dur)
			vbox.add_child(bar)

			var btn_row = HBoxContainer.new()
			btn_row.add_theme_constant_override("separation", 6)
			vbox.add_child(btn_row)

			var btn_potion = Button.new()
			var potions_stock = int(GameManager.resources.get("potion", 0))
			btn_potion.text = "Poción -15m (%d)" % potions_stock
			btn_potion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn_potion.disabled = potions_stock < 1 or in_hallway
			btn_potion.pressed.connect(func(): GameManager.use_potion_on_patient(p))
			btn_row.add_child(btn_potion)

			var btn_heal = Button.new()
			btn_heal.text = "Éter (%d)" % p.get_fast_heal_cost()
			btn_heal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UITheme.apply_button_accent(btn_heal, Color(0.15, 0.30, 0.42), Color(0.4, 0.8, 1.0))
			btn_heal.pressed.connect(func(): GameManager.fast_heal_hospital(p))
			btn_row.add_child(btn_heal)
		else:
			var empty_lbl = Label.new()
			empty_lbl.text = "Disponible para heridos"
			empty_lbl.add_theme_color_override("font_color", Color(0.55, 0.78, 0.6))
			vbox.add_child(empty_lbl)

		hospital_grid.add_child(panel)

func _on_log_added(_category: String, _message: String):
	_refresh_logs()

func _refresh_logs():
	var bbcode = ""
	for entry in GameManager.logs:
		if _log_filter != "ALL" and entry["category"] != _log_filter:
			continue
		var hex = UITheme.category_hex(entry["category"])
		bbcode += "[color=#7b8794][%s][/color] [color=%s][b][%s][/b][/color] %s\n" % [
			entry["time"], hex, entry["category"], entry["message"]
		]
	log_rich_text.text = bbcode

# --- MODO OFFLINE / ONLINE ---
func _on_mode_toggle_toggled(pressed: bool):
	if not GameManager.set_online_mode(pressed):
		mode_toggle.set_pressed_no_signal(GameManager.online_mode)

func _on_mode_changed(online: bool):
	mode_toggle.set_pressed_no_signal(online)
	mode_toggle.text = "MODO ONLINE (Permadeath)" if online else "Modo Offline (Seguro)"
	if online:
		UITheme.apply_button_accent(mode_toggle, Color(0.38, 0.11, 0.12), Color(0.95, 0.35, 0.3))
	else:
		UITheme.apply_button_accent(mode_toggle, Color(0.11, 0.24, 0.18), Color(0.35, 0.82, 0.55))

# --- ACCIONES DE GACHA ---
func _on_btn_recruit_pressed():
	var unit = GameManager.recruit()
	if unit != null:
		gacha_multi_label.visible = false
		_show_gacha_result(unit)

func _on_btn_recruit_5_pressed():
	var pulled: Array = []
	for _i in range(5):
		var u = GameManager.recruit()
		if u == null:
			break
		pulled.append(u)
	if pulled.is_empty():
		return
	pulled.sort_custom(func(a: Unit, b: Unit): return a.rarity_rank() > b.rarity_rank())
	_show_gacha_result(pulled[0])
	if pulled.size() > 1:
		var names = pulled.map(func(u: Unit): return "%s [%s]" % [u.name, u.rarity])
		gacha_multi_label.text = "Invocación múltiple (%d): %s" % [pulled.size(), " · ".join(names)]
		gacha_multi_label.visible = true
	else:
		gacha_multi_label.visible = false

func _show_gacha_result(unit: Unit):
	gacha_result_panel.visible = true
	gacha_avatar.set_unit(unit)
	var r_col = unit.get_rarity_color()
	gacha_result_panel.add_theme_stylebox_override("panel", UITheme.make_style(Color(0.12, 0.14, 0.19), r_col, 10, 2, 16, 14))
	gacha_name.text = "¡%s!" % unit.name
	gacha_name.modulate = r_col
	gacha_details.text = "Rareza: %s   ·   Clase: %s   ·   Tier: %s" % [
		unit.rarity, unit.unit_class.capitalize(), unit.get_ldr_tier()["name"]
	]
	gacha_stats.text = "HP: %d  |  ATK: %d  |  DEF: %d  |  VEL: %d  |  LDR: %d/%s" % [
		unit.max_hp, unit.atk, unit.def_stat, unit.speed, unit.ldr, unit.get_ldr_cap_text()
	]

# --- AVANCE DEL CICLO (SANTUARIO) ---
func _on_btn_advance_cycle_pressed():
	GameManager.skip_time()

func _on_resources_changed():
	for c in resource_chips.get_children():
		c.queue_free()
	var chip_specs = [
		["Comida", int(GameManager.resources.get("food", 0)), Color(0.85, 0.72, 0.38)],
		["Hierbas", int(GameManager.resources.get("herbs", 0)), Color(0.45, 0.85, 0.55)],
		["Fluido", int(GameManager.resources.get("fluid", 0)), Color(0.68, 0.52, 0.95)],
		["Materiales", int(GameManager.resources.get("materials", 0)), Color(0.75, 0.80, 0.88)],
		["Pociones", int(GameManager.resources.get("potion", 0)), Color(0.95, 0.48, 0.48)],
		["Ungüentos", int(GameManager.resources.get("ointment", 0)), Color(0.45, 0.82, 0.88)],
		["Elixires", int(GameManager.resources.get("elixir", 0)), Color(0.98, 0.78, 0.35)],
	]
	if GameManager.online_mode:
		chip_specs.append(["AP", "%d/%d" % [int(GameManager.ap), GameManager.AP_MAX], Color(1.0, 0.45, 0.35)])
	for spec in chip_specs:
		var chip = PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UITheme.make_style(Color(0.11, 0.13, 0.17), spec[2] * Color(1, 1, 1, 0.45), 12, 1, 10, 3))
		var lbl = Label.new()
		lbl.text = "%s: %s" % [spec[0], str(spec[1])]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", spec[2])
		chip.add_child(lbl)
		resource_chips.add_child(chip)
	mode_toggle.disabled = GameManager.combat_in_progress

func _on_siege_alert(text: String):
	_on_crisis_alert(text)
	var dlg = AcceptDialog.new()
	dlg.title = "Alerta de crisis"
	dlg.dialog_text = text
	add_child(dlg)
	dlg.popup_centered()

func _on_crisis_alert(text: String):
	crisis_label.text = text
	crisis_banner.visible = true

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

func _on_btn_revive_pressed():
	if eval_unit != null:
		GameManager.necromancer_revive_npc(eval_unit)

func _show_unit_eval(unit: Unit):
	eval_unit = unit
	eval_avatar.set_unit(unit)
	var r_col = unit.get_rarity_color()
	eval_profile_card.add_theme_stylebox_override("panel", UITheme.make_style(UITheme.BG_SURFACE, r_col * Color(1, 1, 1, 0.55), 8, 1, 16, 14))
	eval_name_label.text = unit.name
	eval_name_label.modulate = r_col
	eval_class_label.text = "Clase: %s  ·  Rareza: %s  ·  Estado: %s" % [
		unit.unit_class.capitalize(), unit.rarity, Unit.INJURY_NAMES.get(unit.injury_severity, unit.status) if unit.injury_severity != "NONE" else unit.status
	]
	eval_stats_label.text = "HP Máx: %d   |   Ataque: %d   |   Defensa: %d   |   Velocidad: %d" % [
		unit.max_hp, unit.get_effective_atk(), unit.get_effective_def(), unit.speed
	]
	var rels = GameManager.social.describe(unit, GameManager.roster)
	var extra_ability = ""
	if unit.unit_class == "necromancer":
		var rem = maxf(0.0, unit.necro_cooldown_until - GameManager.now())
		var cd_txt = "Listo" if rem <= 0.0 else "Recargando (%d min)" % int(ceil(rem / 60.0))
		extra_ability = "\nHabilidad Especial (Nigromancia): Revive NPCs caídos en combate (2 usos) y en el Santuario [%s]." % cd_txt
	eval_meta_label.text = "Asignación: %s\nMoral: %d%%   ·   Hazañas: %d   ·   Única: %s\nVínculos: %s%s" % [
		Unit.ASSIGNMENTS.get(unit.assignment, "Descanso"), int(unit.morale), unit.feats,
		"Sí" if unit.unique else "No", ", ".join(rels) if not rels.is_empty() else "ninguno", extra_ability
	]

	btn_analyze.disabled = unit.profile_revealed
	btn_analyze.text = "Perfil analizado" if unit.profile_revealed else "Analizar perfil genético (%d Éter)" % GameManager.PROFILE_ANALYSIS_COST

	btn_revive.visible = unit.status == "DEAD"
	if btn_revive.visible:
		var ready_necro = GameManager.get_ready_necromancer()
		var any_necro = GameManager.get_any_necromancer()
		var has_res = GameManager.resources.get("aether", 0.0) >= GameManager.NECRO_REVIVE_AETHER and GameManager.resources.get("fluid", 0.0) >= GameManager.NECRO_REVIVE_FLUID
		if ready_necro != null:
			btn_revive.text = "Revivir NPC (%s · %d Éter, %d Fluido)" % [ready_necro.name.split(" ")[0], GameManager.NECRO_REVIVE_AETHER, GameManager.NECRO_REVIVE_FLUID]
			btn_revive.disabled = not has_res or GameManager.combat_in_progress
		elif any_necro != null:
			var mins = int(ceil(maxf(0.0, any_necro.necro_cooldown_until - GameManager.now()) / 60.0))
			btn_revive.text = "Ritual recargando (%d min)" % maxi(1, mins)
			btn_revive.disabled = true
		else:
			btn_revive.text = "Revivir NPC (requiere Necromancer activo)"
			btn_revive.disabled = true

	var tier_info = unit.get_ldr_tier()
	eval_ldr_label.text = "Liderazgo (LDR): %d / %s — %s (Tier %d) · Obediencia: %d%%" % [
		unit.ldr, unit.get_ldr_cap_text(), tier_info["name"], tier_info["num"],
		int((0.25 + (float(unit.ldr) / 100.0) * 0.75) * 100)
	]
	eval_ldr_bar.max_value = unit.ldr_cap if unit.profile_revealed else 100
	eval_ldr_bar.value = unit.ldr
	eval_ldr_bar.add_theme_stylebox_override("fill", UITheme.make_style(tier_info["color"], tier_info["color"], 4, 0, 0, 0))
	eval_tier_desc_label.text = UITheme.ldr_tier_description(tier_info["num"])

	var traits_str = "Rasgos Pasivos de Nacimiento:\n"
	if not unit.profile_revealed:
		traits_str += " • Ocultos. Analiza el perfil genético para descubrir el LDR Cap y sus rasgos."
	elif unit.traits.is_empty():
		traits_str += " • Sin rasgos especiales reconocidos."
	else:
		for t in unit.traits:
			traits_str += " • %s: %s\n" % [t.get("name", "Rasgo"), t.get("description", "")]
	eval_traits_label.text = traits_str
