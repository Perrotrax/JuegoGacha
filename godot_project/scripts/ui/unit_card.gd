extends PanelContainer

const UITheme = preload("res://scripts/ui/ui_theme.gd")

signal unit_selected(unit: Unit)

@onready var avatar = $Margin/HBox/AvatarCol/Avatar
@onready var name_label = $Margin/HBox/VBox/Header/NameLabel
@onready var rarity_label = $Margin/HBox/VBox/Header/RarityLabel
@onready var class_label = $Margin/HBox/VBox/ClassLabel
@onready var mini_stats_label = $Margin/HBox/VBox/MiniStatsLabel
@onready var hp_bar = $Margin/HBox/VBox/HPContainer/HPBar
@onready var hp_label = $Margin/HBox/VBox/HPContainer/HPLabel
@onready var ldr_bar = $Margin/HBox/VBox/LDRContainer/LDRBar
@onready var ldr_label = $Margin/HBox/VBox/LDRContainer/LDRLabel
@onready var status_badge = $Margin/HBox/AvatarCol/StatusBadge

var current_unit: Unit = null
var _base_border := Color(0.24, 0.28, 0.36, 1)

func _ready():
	_ignore_mouse_recursive(self)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))

func _ignore_mouse_recursive(node: Node):
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_recursive(child)

func _on_hover(hovered: bool) -> void:
	var border = _base_border.lightened(0.28) if hovered else _base_border
	var bg = Color(0.15, 0.175, 0.23, 0.98) if hovered else Color(0.115, 0.135, 0.18, 0.96)
	if current_unit != null and current_unit.status == "DEAD":
		bg = Color(0.10, 0.09, 0.11, 0.85)
	var style = UITheme.make_style(bg, border, 8, 2 if hovered else 1, 0, 0)
	style.border_width_left = 4
	add_theme_stylebox_override("panel", style)

func setup(unit: Unit):
	current_unit = unit
	avatar.set_unit(unit)
	var r_col = unit.get_rarity_color()
	_base_border = r_col * Color(1, 1, 1, 0.65)
	if unit.status == "DEAD":
		_base_border = Color(0.45, 0.18, 0.18, 0.8)
	_on_hover(false)

	name_label.text = unit.name
	name_label.modulate = Color(0.75, 0.75, 0.78) if unit.status == "DEAD" else Color.WHITE
	rarity_label.text = "[%s]" % unit.rarity
	rarity_label.modulate = r_col
	var tier = unit.get_ldr_tier()
	class_label.text = "%s · %s" % [unit.unit_class.capitalize(), tier["name"]]
	var eval_mark = "Perfil OK" if unit.profile_revealed else "Sin evaluar"
	mini_stats_label.text = "ATK %d · DEF %d · Moral %d%% · %s" % [
		unit.get_effective_atk(), unit.get_effective_def(), int(unit.morale), eval_mark
	]

	hp_bar.max_value = unit.max_hp
	hp_bar.value = unit.current_hp
	hp_label.text = "HP: %d / %d" % [unit.current_hp, unit.max_hp]
	var hp_ratio = float(unit.current_hp) / maxf(1.0, unit.max_hp)
	var hp_col = Color(0.28, 0.78, 0.45) if hp_ratio > 0.5 else (Color(0.92, 0.72, 0.25) if hp_ratio > 0.25 else Color(0.9, 0.3, 0.3))
	hp_bar.add_theme_stylebox_override("fill", UITheme.make_style(hp_col, hp_col, 4, 0, 0, 0))

	ldr_bar.max_value = unit.ldr_cap if unit.profile_revealed else 100
	ldr_bar.value = unit.ldr
	ldr_label.text = "LDR: %d / %s" % [unit.ldr, unit.get_ldr_cap_text()]
	ldr_bar.add_theme_stylebox_override("fill", UITheme.make_style(tier["color"], tier["color"], 4, 0, 0, 0))

	match unit.status:
		"ACTIVE":
			if unit.injury_severity == "MILD":
				status_badge.text = "HERIDA LEVE (%s)" % unit.get_recovery_text()
				status_badge.modulate = Color(1.0, 0.85, 0.3)
			else:
				status_badge.text = "ACTIVO" if unit.assignment == "NONE" else Unit.ASSIGNMENTS[unit.assignment].to_upper()
				status_badge.modulate = Color(0.35, 0.9, 0.5)
		"HOSPITALIZED":
			var label = "TRAUMA" if unit.injury_severity == "TRAUMA" else "HOSPITAL"
			status_badge.text = "%s (%s)" % [label, unit.get_recovery_text()]
			status_badge.modulate = Color(1.0, 0.6, 0.25)
		"DEAD":
			status_badge.text = "CAÍDO EN COMBATE"
			status_badge.modulate = Color(0.9, 0.28, 0.28)

func _on_gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if current_unit != null:
			unit_selected.emit(current_unit)
