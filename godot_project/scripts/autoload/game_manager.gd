extends Node

signal roster_updated
signal aether_changed(new_amount: int)
signal log_added(category: String, message: String)
signal hospital_updated
signal mode_changed(online: bool)

const PROFILE_ANALYSIS_COST: int = 10

var roster: Array = []
var aether_energy: int = 150
var hospital_beds_max: int = 4
var logs: Array = []
var combat_in_progress: bool = false
var online_mode: bool = false

var gacha_system: GachaSystem
var combat_system: CombatSystem

var unit_templates: Dictionary = {}
var traits_catalog: Array = []

var hostile_names: Array = [
	"Sombra Hostil Alfa", "Gólem Corrupto", "Acechador del Velo",
	"Bruto de Ceniza", "Lanzaósea", "Cultista Hueco"
]

func _ready():
	_load_database()
	gacha_system = GachaSystem.new(unit_templates, traits_catalog)
	combat_system = CombatSystem.new()
	_initialize_starter_squad()
	log_event("SYSTEM", "Santuario inicializado en Godot Engine. Modo Offline: sin permadeath.")

func _load_database():
	unit_templates = _load_json("res://data/unit_templates.json")
	var traits_raw = _load_json("res://data/traits.json")
	if traits_raw is Array:
		traits_catalog = traits_raw
	else:
		traits_catalog = []

func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("No se encontró el archivo: " + path)
		return {}
	var file = FileAccess.open(path, FileAccess.READ)
	var text = file.get_as_text()
	var json = JSON.new()
	var error = json.parse(text)
	if error == OK:
		return json.data
	push_error("Error parseando JSON: " + path)
	return {}

func _initialize_starter_squad():
	var u1 = gacha_system.recruit_unit("Aiden Rompefilos")
	var u2 = gacha_system.recruit_unit("Kaelen Luz de Plata")
	roster.append(u1)
	roster.append(u2)
	log_event("SANCTUARY", "%s fue acuartelado en el Santuario." % u1.name)
	log_event("SANCTUARY", "%s fue acuartelado en el Santuario." % u2.name)
	roster_updated.emit()

func set_online_mode(enabled: bool) -> bool:
	if combat_in_progress:
		log_event("SYSTEM", "No puedes cambiar de modo durante una escaramuza.")
		return false
	online_mode = enabled
	combat_system.permadeath_enabled = enabled
	if enabled:
		log_event("SYSTEM", "MODO ONLINE activado: permadeath 100%. Las tropas caídas se pierden para siempre.")
	else:
		log_event("SYSTEM", "Modo Offline activado: sin permadeath. Las tropas caídas vuelven heridas.")
	mode_changed.emit(online_mode)
	return true

func recruit() -> Unit:
	if aether_energy < 50:
		log_event("GACHA", "Éter insuficiente para invocar (requiere 50).")
		return null
		
	aether_energy -= 50
	aether_changed.emit(aether_energy)
	
	var unit = gacha_system.recruit_unit("")
	roster.append(unit)
	log_event("GACHA", "¡Nueva invocación: %s [%s %s] con LDR %d/??!" % [
		unit.name, unit.rarity, unit.unit_class.capitalize(), unit.ldr
	])
	roster_updated.emit()
	return unit

func reveal_profile(unit: Unit) -> bool:
	if unit.profile_revealed:
		return false
	if aether_energy < PROFILE_ANALYSIS_COST:
		log_event("EVALUATION", "Éter insuficiente para analizar el perfil (requiere %d)." % PROFILE_ANALYSIS_COST)
		return false
	aether_energy -= PROFILE_ANALYSIS_COST
	aether_changed.emit(aether_energy)
	unit.profile_revealed = true
	var trait_names = unit.traits.map(func(t): return t.get("name", "Rasgo"))
	log_event("EVALUATION", "Perfil de %s analizado: LDR Cap %d. Rasgos: %s." % [
		unit.name, unit.ldr_cap, ", ".join(trait_names) if not trait_names.is_empty() else "ninguno"
	])
	roster_updated.emit()
	return true

func advance_cycle():
	if combat_in_progress:
		log_event("SANCTUARY", "No puedes avanzar el ciclo durante una escaramuza.")
		return
	# Generar Éter
	var gained_aether = randi_range(15, 30)
	aether_energy += gained_aether
	aether_changed.emit(aether_energy)
	log_event("SANCTUARY", "Ciclo avanzado (+%d Éter). Éter total: %d." % [gained_aether, aether_energy])
	
	for u in roster:
		if u.status != "ACTIVE":
			continue
		# Descanso y comida: recuperan HP
		if u.current_hp < u.max_hp:
			u.heal(int(u.max_hp * 0.25))
		# Herida Leve: la reducción de atributos se disipa con el tiempo
		if u.injury_severity == "MILD":
			u.recovery_cycles -= 1
			if u.recovery_cycles <= 0:
				u.injury_severity = "NONE"
				log_event("SANCTUARY", "%s se recuperó de su herida leve." % u.name)
		# Entrenamiento de mando (patrullas / academia)
		var gained = u.gain_ldr_xp(randf_range(0.4, 0.9))
		if gained > 0:
			log_event("SANCTUARY", "%s mejoró su LDR (+%d) -> %d/%s." % [u.name, gained, u.ldr, u.get_ldr_cap_text()])
	
	# Procesar hospital: solo los pacientes con camilla avanzan su recuperación
	var patients = get_hospitalized_units()
	for i in range(mini(patients.size(), hospital_beds_max)):
		var u: Unit = patients[i]
		u.recovery_cycles -= 1
		if u.recovery_cycles <= 0:
			u.status = "ACTIVE"
			u.current_hp = int(u.max_hp * 0.75)
			u.injury_severity = "NONE"
			log_event("HOSPITAL", "%s ha recibido el alta médica y vuelve al servicio activo." % u.name)
	if patients.size() > hospital_beds_max:
		log_event("HOSPITAL", "%d herido(s) esperan en el pasillo sin camilla." % (patients.size() - hospital_beds_max))
				
	hospital_updated.emit()
	roster_updated.emit()

func fast_heal_hospital(unit: Unit) -> bool:
	if combat_in_progress:
		log_event("HOSPITAL", "No se pueden aplicar tratamientos durante una escaramuza.")
		return false
	var cost = unit.get_fast_heal_cost()
	if aether_energy >= cost and unit.status == "HOSPITALIZED":
		aether_energy -= cost
		aether_changed.emit(aether_energy)
		unit.status = "ACTIVE"
		unit.current_hp = unit.max_hp
		unit.recovery_cycles = 0
		unit.injury_severity = "NONE"
		log_event("HOSPITAL", "Tratamiento de Éter aplicado a %s. ¡Recuperación inmediata!" % unit.name)
		hospital_updated.emit()
		roster_updated.emit()
		return true
	return false

func finish_skirmish(allies: Array, combat_log: Array, winner: String):
	combat_in_progress = false
	log_event("COMBAT", "Fin de escaramuza. Ganador: %s." % winner)
	if winner == "Tu Escuadra":
		var reward = randi_range(30, 50)
		aether_energy += reward
		aether_changed.emit(aether_energy)
		log_event("COMBAT", "¡Victoria! Botín obtenido: +%d Éter." % reward)
	_process_feats(allies, combat_log, winner == "Tu Escuadra")
	
	for u in allies:
		if u.status == "DEAD":
			log_event("COMBAT", "%s ha muerto definitivamente (permadeath)." % u.name)
		elif u.is_combat_ready():
			var gained = u.gain_ldr_xp(1.0)
			if gained > 0:
				log_event("COMBAT", "%s ganó experiencia de mando en combate (+%d LDR)." % [u.name, gained])
	
	hospital_updated.emit()
	roster_updated.emit()

# Hazañas: derribar a un enemigo de 2+ rangos superiores (gane o pierda la escuadra)
# o, en una victoria, ser el último en pie
func _process_feats(allies: Array, combat_log: Array, victory: bool):
	var feats: Dictionary = {}
	var standing = allies.filter(func(u): return u.is_combat_ready())
	if victory and allies.size() >= 2 and standing.size() == 1:
		feats[standing[0]] = "sobrevivió solo contra la oleada"
	for entry in combat_log:
		if entry["team"] != "A" or not entry["fatal"]:
			continue
		var attacker: Unit = entry["attacker_ref"]
		var defender: Unit = entry["defender_ref"]
		if attacker.status != "DEAD" and defender.rarity_rank() - attacker.rarity_rank() >= 2:
			feats[attacker] = "derribó a %s (%s)" % [defender.name, defender.rarity]
	
	for unit in feats.keys():
		log_event("FEAT", "¡Hazaña! %s %s." % [unit.name, feats[unit]])
		if gacha_system.try_anomaly(unit):
			log_event("FEAT", "¡ANOMALÍA DEL SISTEMA! %s rompió la matriz y se transformó en un ser UR." % unit.name)
			continue
		var new_rarity = gacha_system.promote(unit)
		if new_rarity != "":
			log_event("FEAT", "%s fue promovido a rango %s." % [unit.name, new_rarity])

func get_active_combat_units() -> Array:
	return roster.filter(func(u): return u.is_combat_ready())

# Ordenados por llegada: los primeros ingresados conservan su camilla
func get_hospitalized_units() -> Array:
	var patients = roster.filter(func(u): return u.status == "HOSPITALIZED")
	patients.sort_custom(func(a, b): return a.hospital_admitted_at < b.hospital_admitted_at)
	return patients

func create_hostiles(count: int) -> Array:
	var hostiles = []
	for i in range(count):
		var h_name = hostile_names[i % hostile_names.size()]
		var unit = gacha_system.recruit_unit(h_name)
		hostiles.append(unit)
	return hostiles

func log_event(category: String, message: String):
	var entry = {
		"time": Time.get_time_string_from_system(),
		"category": category,
		"message": message
	}
	logs.append(entry)
	if logs.size() > 100:
		logs.pop_front()
	log_added.emit(category, message)
	print("[%s][%s] %s" % [entry["time"], category, message])
