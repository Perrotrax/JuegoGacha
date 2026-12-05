extends PanelContainer

signal unit_selected(unit: Unit)

@onready var name_label = $Margin/VBox/Header/NameLabel
@onready var rarity_label = $Margin/VBox/Header/RarityLabel
@onready var class_label = $Margin/VBox/ClassLabel
@onready var hp_bar = $Margin/VBox/HPContainer/HPBar
@onready var hp_label = $Margin/VBox/HPContainer/HPLabel
@onready var ldr_bar = $Margin/VBox/LDRContainer/LDRBar
@onready var ldr_label = $Margin/VBox/LDRContainer/LDRLabel
@onready var status_badge = $Margin/VBox/StatusBadge

var current_unit: Unit = null

func _ready():
	_ignore_mouse_recursive(self)

func _ignore_mouse_recursive(node: Node):
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_recursive(child)

func setup(unit: Unit):
	current_unit = unit
	name_label.text = unit.name
	rarity_label.text = unit.rarity
	rarity_label.modulate = unit.get_rarity_color()
	class_label.text = "%s - %s" % [unit.unit_class.capitalize(), unit.get_ldr_tier()["name"]]
	
	hp_bar.max_value = unit.max_hp
	hp_bar.value = unit.current_hp
	hp_label.text = "HP: %d/%d" % [unit.current_hp, unit.max_hp]
	
	ldr_bar.max_value = unit.ldr_cap if unit.profile_revealed else 100
	ldr_bar.value = unit.ldr
	ldr_label.text = "LDR: %d/%s" % [unit.ldr, unit.get_ldr_cap_text()]
	
	match unit.status:
		"ACTIVE":
			if unit.injury_severity == "MILD":
				status_badge.text = "[HERIDA LEVE: %s]" % unit.get_recovery_text()
				status_badge.modulate = Color(1.0, 0.85, 0.3)
			else:
				status_badge.text = "[%s]" % ("ACTIVO" if unit.assignment == "NONE" else Unit.ASSIGNMENTS[unit.assignment].to_upper())
				status_badge.modulate = Color(0.3, 0.9, 0.4)
		"HOSPITALIZED":
			var label = "TRAUMA" if unit.injury_severity == "TRAUMA" else "HOSPITAL"
			status_badge.text = "[%s: %s]" % [label, unit.get_recovery_text()]
			status_badge.modulate = Color(1.0, 0.6, 0.2)
		"DEAD":
			status_badge.text = "[CAÍDO]"
			status_badge.modulate = Color(0.9, 0.2, 0.2)

func _on_gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if current_unit != null:
			unit_selected.emit(current_unit)
