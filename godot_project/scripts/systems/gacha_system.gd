class_name GachaSystem
extends RefCounted

# Anomalía del Sistema: 0.001% al realizar una hazaña siendo tropa N
const ANOMALY_CHANCE: float = 0.00001
const TRAIT_CHANCE: float = 0.05
const PROMOTION_PATH: Dictionary = {"N": "R", "R": "SR", "SR": "SSR"}

var unit_templates: Dictionary = {}
var traits_catalog: Array = []

var first_names: Array = [
	"Aiden", "Kaelen", "Lyra", "Vaelen", "Seraphina", "Darius", "Morrigan",
	"Ignis", "Sylas", "Rowan", "Elira", "Thorne", "Valeria", "Gideon", "Cassian"
]

var epithets: Array = [
	"Rompefilos", "Luz de Plata", "Alba Radiante", "Guardián de Ceniza",
	"Hijo del Trueno", "Manto Sombrío", "Ojo de Halcón", "Inquebrantable",
	"Hoja Carmesí", "del Velo Eterno", "Furia de Acero", "Susurro Fugaz"
]

func _init(templates: Dictionary, traits: Array):
	unit_templates = templates
	traits_catalog = traits

func recruit_unit(custom_name: String = "", sr_allowed: bool = true) -> Unit:
	var rarity_multipliers: Dictionary = unit_templates.get("rarity_multipliers", {})
	var classes: Dictionary = unit_templates.get("classes", {})
	
	# Las UR no se invocan: solo por tameo de jefes o Anomalía del Sistema
	var chosen_rarity: String = _roll_weighted_rarity(rarity_multipliers)
	# Las SR están limitadas por la población del Santuario
	if chosen_rarity == "SR" and not sr_allowed:
		chosen_rarity = "R"
	
	# Seleccionar clase al azar (excluyendo la clase exclusiva de Anomalía UR)
	var class_keys = classes.keys().filter(func(c): return c != "singularidad")
	var chosen_class = class_keys[randi() % class_keys.size()]
	var class_data: Dictionary = classes[chosen_class]
	var rarity_data: Dictionary = rarity_multipliers.get(chosen_rarity, {"stat_mult": 1.0, "max_traits": 1})
	
	# Generar nombre
	var final_name = custom_name
	if final_name == "":
		final_name = "%s %s" % [first_names[randi() % first_names.size()], epithets[randi() % epithets.size()]]
	
	var unit = Unit.new(final_name, chosen_class, chosen_rarity)
	
	# Escalar estadísticas con multiplicador de rareza
	var mult: float = float(rarity_data.get("stat_mult", 1.0))
	unit.max_hp = int(class_data.get("base_hp", 100) * mult)
	unit.current_hp = unit.max_hp
	unit.atk = int(class_data.get("base_atk", 15) * mult)
	unit.def_stat = int(class_data.get("base_def", 10) * mult)
	unit.speed = int(class_data.get("speed", 10))
	
	# Rasgos de nacimiento: excepciones raras, cada espacio tiene una probabilidad baja
	var max_traits: int = mini(int(rarity_data.get("max_traits", 1)), traits_catalog.size())
	if max_traits > 0:
		var shuffled_traits = traits_catalog.duplicate()
		shuffled_traits.shuffle()
		for i in range(max_traits):
			if randf() < TRAIT_CHANCE:
				unit.traits.append(shuffled_traits[i])
	
	# Liderazgo: el cap es independiente de la rareza; todos inician en LDR 0
	unit.ldr_cap = clampi(roll_ldr_cap() + int(unit.get_trait_effect_total("ldr_cap_bonus")), 0, 100)
	unit.ldr = clampi(int(unit.get_trait_effect_total("ldr_bonus")), 0, 100)
	unit.ldr_cap = maxi(unit.ldr_cap, unit.ldr)
	
	return unit

# Curva punitiva de liderazgo innato
func roll_ldr_cap() -> int:
	var roll = randf() * 100.0
	if roll < 98.49:
		return randi_range(0, 10)
	elif roll < 99.49:
		return randi_range(11, 49)
	elif roll < 99.99:
		return randi_range(50, 74)
	elif roll < 99.999:
		return randi_range(75, 89)
	return randi_range(90, 100)

# Hazaña: una tropa N puede romper la matriz y volverse UR (devuelve true si ocurrió)
func try_anomaly(unit: Unit) -> bool:
	if unit.rarity != "N" or randf() >= ANOMALY_CHANCE:
		return false
	unit.unit_class = "singularidad"
	_change_rarity(unit, "UR")
	unit.unique = true
	return true

# Promoción basada en hazañas. Devuelve la nueva rareza o "" si no aplica
func promote(unit: Unit) -> String:
	if not PROMOTION_PATH.has(unit.rarity):
		return ""
	var new_rarity: String = PROMOTION_PATH[unit.rarity]
	_change_rarity(unit, new_rarity)
	return new_rarity

const BOSS_NAMES: Array = [
	"Vorgath el Devorador", "Reina Ceniza Ylthra", "Morrigan del Velo", "Kharzul Rompemuros",
	"El Coloso Hueco", "Sylvane la Plaga", "Draknor Sin Ojos", "Azrael de Hierro"
]

# Jefe de Zona: entidad única con estadísticas muy superiores
func create_boss(boss_name: String) -> Unit:
	var boss = recruit_unit(boss_name)
	_change_rarity(boss, "UR")
	boss.set_base_stats(int(boss.max_hp * 1.5), int(boss.atk * 0.7), int(boss.def_stat * 0.8))
	boss.current_hp = boss.max_hp
	boss.set_meta("boss", true)
	return boss

# Tameo completado en la Prisión: el jefe se convierte en una unidad UR irrepetible
func tame_boss(boss_name: String, boss_class: String) -> Unit:
	var unit = recruit_unit(boss_name)
	var classes: Dictionary = unit_templates.get("classes", {})
	if classes.has(boss_class):
		unit.unit_class = boss_class
		unit.speed = int(classes[boss_class].get("speed", unit.speed))
	_change_rarity(unit, "UR")
	unit.current_hp = unit.max_hp
	unit.unique = true
	return unit

func _change_rarity(unit: Unit, new_rarity: String) -> void:
	var rarities: Dictionary = unit_templates.get("rarity_multipliers", {})
	var class_data: Dictionary = unit_templates.get("classes", {}).get(unit.unit_class, {})
	var mult = float(rarities.get(new_rarity, {}).get("stat_mult", 1.0))
	unit.set_base_stats(
		int(class_data.get("base_hp", 100) * mult),
		int(class_data.get("base_atk", 15) * mult),
		int(class_data.get("base_def", 10) * mult)
	)
	if class_data.has("speed"):
		unit.speed = int(class_data["speed"])
	unit.rarity = new_rarity

func _roll_weighted_rarity(rarities: Dictionary) -> String:
	var roll = randf()
	var cumulative: float = 0.0
	for r in ["SSR", "SR", "R", "N"]:
		if rarities.has(r):
			var rate = float(rarities[r].get("pull_rate", 0.0))
			cumulative += rate
			if roll <= cumulative:
				return r
	return "N"
