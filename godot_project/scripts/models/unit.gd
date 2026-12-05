class_name Unit
extends RefCounted

signal hp_changed(new_hp: int, max_hp: int)
signal status_changed(new_status: String)

enum Status {
	ACTIVE,
	HOSPITALIZED,
	DEAD
}

const RARITY_ORDER: Array = ["N", "R", "SR", "SSR", "UR"]

@export var id: String = ""
@export var name: String = ""
@export var unit_class: String = "guardian"
@export var rarity: String = "N"

# Estadísticas de Combate
@export var max_hp: int = 100
@export var current_hp: int = 100
@export var atk: int = 15
@export var def_stat: int = 10
@export var speed: int = 10

# Liderazgo (LDR): todas las tropas inician en 0 (Tabula Rasa)
@export var ldr: int = 0
@export var ldr_cap: int = 10
@export var ldr_xp: float = 0.0
# El LDR Cap y los rasgos permanecen ocultos hasta pasar por la Cámara de Evaluación
@export var profile_revealed: bool = false

# Estado vital y médico
@export var status: String = "ACTIVE"
@export var injury_severity: String = "NONE" # NONE, MILD, SEVERE, TRAUMA, FATAL
@export var recovery_cycles: int = 0
@export var hospital_admitted_at: int = 0

# Rasgos (Traits)
@export var traits: Array = []

func _init(p_name: String = "Soldado", p_class: String = "guardian", p_rarity: String = "N"):
	id = "unit_%d_%d" % [Time.get_ticks_msec(), randi() % 9999]
	name = p_name
	unit_class = p_class
	rarity = p_rarity

func is_combat_ready() -> bool:
	return status == "ACTIVE" and current_hp > 0

func rarity_rank() -> int:
	return RARITY_ORDER.find(rarity)

# Herida Leve: reducción temporal de atributos
func get_effective_atk() -> int:
	return int(atk * 0.8) if injury_severity == "MILD" else atk

func get_effective_def() -> int:
	return int(def_stat * 0.8) if injury_severity == "MILD" else def_stat

func take_damage(raw_damage: int) -> int:
	var effective_damage = maxi(1, raw_damage - get_effective_def())
	current_hp = maxi(0, current_hp - effective_damage)
	hp_changed.emit(current_hp, max_hp)
	return effective_damage

func heal(amount: int) -> void:
	current_hp = mini(max_hp, current_hp + amount)
	hp_changed.emit(current_hp, max_hp)

func apply_mild_injury() -> void:
	status = "ACTIVE"
	injury_severity = "MILD"
	recovery_cycles = 3
	status_changed.emit(status)

func mark_incapacitated(severity: String = "SEVERE") -> void:
	status = "HOSPITALIZED"
	injury_severity = severity
	hospital_admitted_at = Time.get_ticks_usec()
	recovery_cycles = randi_range(8, 12) if severity == "TRAUMA" else randi_range(3, 5)
	status_changed.emit(status)

func mark_dead() -> void:
	status = "DEAD"
	injury_severity = "FATAL"
	current_hp = 0
	status_changed.emit(status)

func get_fast_heal_cost() -> int:
	return 60 if injury_severity == "TRAUMA" else 30

func modify_ldr(amount: int) -> void:
	ldr = clamp(ldr + amount, 0, ldr_cap)

func get_trait_effect_total(key: String) -> float:
	var total: float = 0.0
	for t in traits:
		total += float(t.get("effects", {}).get(key, 0.0))
	return total

func get_ldr_gain_multiplier() -> float:
	var mult: float = 1.0
	for t in traits:
		mult *= float(t.get("effects", {}).get("ldr_gain_multiplier", 1.0))
	return mult

# Devuelve los puntos de LDR ganados
func gain_ldr_xp(amount: float) -> int:
	if ldr >= ldr_cap:
		ldr_xp = 0.0
		return 0
	ldr_xp += amount * get_ldr_gain_multiplier()
	var gained = 0
	while ldr_xp >= 1.0 and ldr < ldr_cap:
		ldr += 1
		ldr_xp -= 1.0
		gained += 1
	if ldr >= ldr_cap:
		ldr_xp = 0.0
	return gained

func set_base_stats(new_max_hp: int, new_atk: int, new_def: int) -> void:
	var hp_ratio = float(current_hp) / float(maxi(1, max_hp))
	max_hp = new_max_hp
	current_hp = int(max_hp * hp_ratio)
	atk = new_atk
	def_stat = new_def

func get_ldr_cap_text() -> String:
	return str(ldr_cap) if profile_revealed else "??"

func get_ldr_tier() -> Dictionary:
	if ldr <= 10:
		return {"num": 1, "name": "Tropa Ciega", "color": Color(0.7, 0.7, 0.7)}
	elif ldr <= 49:
		return {"num": 2, "name": "Sargento de Guardia", "color": Color(0.3, 0.8, 0.4)}
	elif ldr <= 74:
		return {"num": 3, "name": "Oficial Táctico", "color": Color(0.3, 0.6, 1.0)}
	elif ldr <= 89:
		return {"num": 4, "name": "General de Campo", "color": Color(0.8, 0.4, 1.0)}
	return {"num": 5, "name": "Mariscal Absoluto", "color": Color(1.0, 0.8, 0.2)}

func get_rarity_color() -> Color:
	match rarity:
		"N":
			return Color(0.75, 0.75, 0.75)
		"R":
			return Color(0.2, 0.6, 1.0)
		"SR":
			return Color(0.7, 0.3, 0.95)
		"SSR":
			return Color(1.0, 0.75, 0.2)
		"UR":
			return Color(1.0, 0.25, 0.35)
		_:
			return Color.WHITE

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"unit_class": unit_class,
		"rarity": rarity,
		"max_hp": max_hp,
		"current_hp": current_hp,
		"atk": atk,
		"def": def_stat,
		"speed": speed,
		"ldr": ldr,
		"ldr_cap": ldr_cap,
		"ldr_xp": ldr_xp,
		"profile_revealed": profile_revealed,
		"status": status,
		"injury_severity": injury_severity,
		"recovery_cycles": recovery_cycles,
		"hospital_admitted_at": hospital_admitted_at,
		"traits": traits
	}

static func from_dict(data: Dictionary) -> Unit:
	var u = Unit.new(data.get("name", "Soldado"), data.get("unit_class", "guardian"), data.get("rarity", "N"))
	u.id = data.get("id", u.id)
	u.max_hp = data.get("max_hp", 100)
	u.current_hp = data.get("current_hp", u.max_hp)
	u.atk = data.get("atk", 15)
	u.def_stat = data.get("def", 10)
	u.speed = data.get("speed", 10)
	u.ldr = data.get("ldr", 0)
	u.ldr_cap = data.get("ldr_cap", 10)
	u.ldr_xp = data.get("ldr_xp", 0.0)
	u.profile_revealed = data.get("profile_revealed", false)
	u.status = data.get("status", "ACTIVE")
	u.injury_severity = data.get("injury_severity", "NONE")
	u.recovery_cycles = data.get("recovery_cycles", 0)
	u.hospital_admitted_at = data.get("hospital_admitted_at", 0)
	u.traits = data.get("traits", [])
	return u
