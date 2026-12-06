class_name Unit
extends RefCounted

signal hp_changed(new_hp: int, max_hp: int)
signal status_changed(new_status: String)

const RARITY_ORDER: Array = ["N", "R", "SR", "SSR", "UR"]

# Duraciones del PDF (segundos de tiempo de juego)
const INJURY_DURATION: Dictionary = {
	"MILD": [300, 900],       # 5-15 minutos
	"SEVERE": [1800, 3600],   # 30-60 minutos
	"TRAUMA": [7200, 14400],  # 2-4 horas
}
const INJURY_NAMES: Dictionary = {
	"MILD": "Herida Leve", "SEVERE": "Herida Grave", "TRAUMA": "Trauma Mutilante",
	"NONE": "Sano", "FATAL": "Fallecido",
}
# Consumible que requiere cada herida
const INJURY_TREATMENT: Dictionary = {"MILD": "food", "SEVERE": "ointment", "TRAUMA": "elixir"}

const ASSIGNMENTS: Dictionary = {
	"NONE": "Descanso",
	"PATROL": "Patrulla",
	"ACADEMY": "Academia Militar",
	"REGENT": "Regente Interino",
	"WORKSHOP": "Taller (artesano)",
	"COOK": "Taberna (cocina)",
	"MEDIC": "Médico (Enfermería)",
	"SURGEON": "Cirujano (Enfermería)",
}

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
@export var status: String = "ACTIVE" # ACTIVE, HOSPITALIZED, DEAD
@export var injury_severity: String = "NONE" # NONE, MILD, SEVERE, TRAUMA, FATAL
@export var recovery_remaining: float = 0.0 # segundos de tratamiento pendientes
@export var injury_treated: bool = false
@export var hospital_admitted_at: float = 0.0
@export var hallway_since: float = 0.0

# Vida en el Santuario
@export var assignment: String = "NONE"
@export var morale: float = 60.0
@export var feats: int = 0
@export var unique: bool = false
@export var necro_cooldown_until: float = 0.0
@export var is_undead: bool = false
@export var shadow_owner_id: String = ""
# Ejército permanente del nigromante (Solo Leveling). No entra en el roster vivo.
var shadows: Array = []

# Cupo de no-muertos que puede conservar e invocar, según rareza.
const SHADOW_CAPACITY: Dictionary = {"N": 1, "R": 2, "SR": 3, "SSR": 5, "UR": 8}

# Rasgos (Traits)
@export var traits: Array = []

func _init(p_name: String = "Soldado", p_class: String = "guardian", p_rarity: String = "N"):
	id = "unit_%d_%d" % [Time.get_ticks_usec(), randi() % 99999]
	name = p_name
	unit_class = p_class
	rarity = p_rarity

func is_alive() -> bool:
	return status != "DEAD"

func is_combat_ready() -> bool:
	return status == "ACTIVE" and current_hp > 0

func rarity_rank() -> int:
	return RARITY_ORDER.find(rarity)

func shadow_capacity() -> int:
	return int(SHADOW_CAPACITY.get(rarity, 1))

func shadow_slots_free() -> int:
	return maxi(0, shadow_capacity() - shadows.size())

func shadow_roster_text() -> String:
	if shadows.is_empty():
		return "ninguno"
	var names: PackedStringArray = []
	for s in shadows:
		names.append("%s [%s]" % [s.name, s.rarity])
	return ", ".join(names)

# El cuerpo queda ligado al nigromante: pelea como sombra y ya no es una tropa viva.
func become_undead(owner_id: String, hp_ratio: float = 0.5) -> void:
	is_undead = true
	shadow_owner_id = owner_id
	status = "ACTIVE"
	injury_severity = "NONE"
	recovery_remaining = 0.0
	injury_treated = false
	hallway_since = 0.0
	assignment = "NONE"
	current_hp = clampi(int(max_hp * hp_ratio), 1, max_hp)
	hp_changed.emit(current_hp, max_hp)
	status_changed.emit(status)

func restore_shadow() -> void:
	status = "ACTIVE"
	injury_severity = "NONE"
	recovery_remaining = 0.0
	injury_treated = false
	current_hp = max_hp
	hp_changed.emit(current_hp, max_hp)

# Herida Leve: reducción temporal de atributos
func get_effective_atk() -> int:
	var mult = get_trait_effect_mult("attack_power_mult")
	var value = int(atk * mult)
	return int(value * 0.8) if injury_severity == "MILD" else value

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

func apply_injury(severity: String, now: float) -> void:
	var range_s: Array = INJURY_DURATION[severity]
	injury_severity = severity
	recovery_remaining = randf_range(range_s[0], range_s[1])
	injury_treated = false
	if severity == "MILD":
		status = "ACTIVE"
		current_hp = maxi(current_hp, int(max_hp * 0.3))
	else:
		status = "HOSPITALIZED"
		current_hp = 0
		hospital_admitted_at = now
		hallway_since = now
	status_changed.emit(status)

func clear_injury() -> void:
	injury_severity = "NONE"
	recovery_remaining = 0.0
	injury_treated = false
	hallway_since = 0.0
	if status == "HOSPITALIZED":
		status = "ACTIVE"
		current_hp = maxi(current_hp, int(max_hp * 0.75))
	status_changed.emit(status)

func mark_dead() -> void:
	status = "DEAD"
	injury_severity = "FATAL"
	current_hp = 0
	assignment = "NONE"
	status_changed.emit(status)

func revive(hp_ratio: float = 0.5) -> void:
	status = "ACTIVE"
	injury_severity = "NONE"
	recovery_remaining = 0.0
	injury_treated = false
	hallway_since = 0.0
	current_hp = clampi(int(max_hp * hp_ratio), 1, max_hp)
	hp_changed.emit(current_hp, max_hp)
	status_changed.emit(status)

func get_recovery_text() -> String:
	var secs = int(ceil(recovery_remaining))
	if secs >= 3600:
		return "%dh %02dm" % [secs / 3600, (secs % 3600) / 60]
	return "%dm %02ds" % [secs / 60, secs % 60]

func get_fast_heal_cost() -> int:
	match injury_severity:
		"TRAUMA":
			return 90
		"SEVERE":
			return 40
	return 15

func get_trait_effect_total(key: String) -> float:
	var total: float = 0.0
	for t in traits:
		total += float(t.get("effects", {}).get(key, 0.0))
	return total

func get_trait_effect_mult(key: String) -> float:
	var mult: float = 1.0
	for t in traits:
		mult *= float(t.get("effects", {}).get(key, 1.0))
	return mult

func has_trait(trait_id: String) -> bool:
	return traits.any(func(t): return t.get("id", "") == trait_id)

func get_ldr_gain_multiplier() -> float:
	return get_trait_effect_mult("ldr_gain_multiplier")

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

func get_tier_num() -> int:
	return get_ldr_tier()["num"]

# Atributo usado por médicos y cirujanos para escalar la velocidad de curación
func get_medical_skill() -> float:
	var skill = 0.5 + float(ldr) / 50.0
	if unit_class == "medic":
		skill += 1.0
	return skill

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

const SAVED_FIELDS: Array = [
	"id", "name", "unit_class", "rarity", "max_hp", "current_hp", "atk", "def_stat", "speed",
	"ldr", "ldr_cap", "ldr_xp", "profile_revealed", "status", "injury_severity",
	"recovery_remaining", "injury_treated", "hospital_admitted_at", "hallway_since",
	"assignment", "morale", "feats", "unique", "traits", "necro_cooldown_until",
	"is_undead", "shadow_owner_id",
]

func to_dict() -> Dictionary:
	var d = {}
	for f in SAVED_FIELDS:
		d[f] = get(f)
	if not shadows.is_empty():
		d["shadows"] = shadows.map(func(s): return s.to_dict())
	return d

static func from_dict(data: Dictionary) -> Unit:
	var u = Unit.new()
	for f in SAVED_FIELDS:
		if data.has(f):
			var value = data[f]
			if typeof(u.get(f)) == TYPE_INT:
				value = int(value)
			u.set(f, value)
	for sd in data.get("shadows", []):
		if sd is Dictionary:
			var shadow = from_dict(sd)
			shadow.is_undead = true
			if shadow.shadow_owner_id == "":
				shadow.shadow_owner_id = u.id
			u.shadows.append(shadow)
	return u
