extends Node

signal roster_updated
signal aether_changed(new_amount: int)
signal resources_changed
signal log_added(category: String, message: String)
signal hospital_updated
signal mode_changed(online: bool)
signal siege_alert(text: String)
signal crisis_alert(text: String)
signal operation_updated

const SAVE_PATH: String = "user://santuario_save.json"
const ROUTINE_STEP: float = 60.0
const MAX_OFFLINE_SECONDS: float = 86400.0
const PROFILE_ANALYSIS_COST: int = 10
const RECRUIT_COST: int = 50
const SKIP_SECONDS: float = 900.0
const AP_MAX: int = 10
const HOSTILE_STAT_MULT: float = 0.6
const AP_REGEN_SECONDS: float = 60.0
const SIEGE_RESPONSE_SECONDS: float = 90.0
const ABANDON_SECONDS: float = 1800.0
const TAMING_SECONDS: float = 3600.0
const NECRO_REVIVE_AETHER: int = 80
const NECRO_REVIVE_FLUID: int = 2
const NECRO_REVIVE_COOLDOWN: float = 1800.0
const INTERVENTION_COST: Dictionary = {"portal": 4, "shield": 2, "evac": 3}

const BUILDINGS: Dictionary = {
	"hospital": {"name": "Hospital de Campaña", "aether": 80, "materials": 20, "desc": "Camillas: 2 + 2 por nivel."},
	"tavern": {"name": "Taberna", "aether": 40, "materials": 10, "desc": "Comida y vida social. Cocineros: +8 comida/h."},
	"workshop": {"name": "Taller", "aether": 40, "materials": 10, "desc": "Artesanos: +6 materiales/h y hallazgos propios."},
	"evaluation": {"name": "Cámara de Evaluación", "aether": 60, "materials": 10, "desc": "Revela el LDR Cap oculto y los rasgos."},
	"lab": {"name": "Laboratorio de Alquimia", "aether": 100, "materials": 30, "desc": "Transforma hierbas y fluidos en pociones."},
	"academy": {"name": "Academia Militar", "aether": 120, "materials": 40, "desc": "Los estudiantes ganan LDR: 3 pts/h."},
	"prison": {"name": "Prisión", "aether": 150, "materials": 50, "desc": "Somete a los Jefes de Zona capturados: 1 celda por nivel."},
}
const RECIPES: Dictionary = {
	"potion": {"name": "Poción de Salud", "cost": {"herbs": 2}, "desc": "Cura heridas leves y +40% HP en batalla."},
	"ointment": {"name": "Ungüento Arcano", "cost": {"herbs": 3, "fluid": 1}, "desc": "Tratamiento de heridas graves."},
	"elixir": {"name": "Elixir de Alquimia", "cost": {"herbs": 2, "fluid": 3, "aether": 20}, "desc": "Tratamiento de traumas mutilantes."},
}
const RESOURCE_NAMES: Dictionary = {
	"aether": "Éter", "food": "Comida", "herbs": "Hierbas", "fluid": "Fluido de monstruo",
	"materials": "Materiales", "potion": "Pociones", "ointment": "Ungüentos", "elixir": "Elixires",
}
const LDR_XP_PER_HOUR: Dictionary = {"PATROL": 2.0, "ACADEMY": 3.0, "REGENT": 4.0}

var roster: Array = []
var resources: Dictionary = {}
var ap: float = 5.0
var buildings: Dictionary = {}
var prisoners: Array = []
var used_boss_names: Array = []
var logs: Array = []
var combat_in_progress: bool = false
var active_sim: BattleSim = null
var battle_speed: float = 1.0
var online_mode: bool = false
var time_offset: float = 0.0
var next_siege_at: float = 0.0
var next_auto_raid_at: float = 0.0
var siege_pending: bool = false
var siege_deadline: float = 0.0
var pending_summary: String = ""
var persistence_enabled: bool = true

var gacha_system: GachaSystem
var social: SocialSystem
var unit_templates: Dictionary = {}
var traits_catalog: Array = []

var _forced_offline: bool = false
var _accum: float = 0.0
var _autosave_timer: float = 0.0
var _ap_accum: float = 0.0
var _shown_alerts: int = 0
var _summary = null
var _tick: int = 0
var _last_signature: String = ""

var aether_energy: int:
	get:
		return int(resources.get("aether", 0))
	set(value):
		resources["aether"] = float(value)

var hospital_beds_max: int:
	get:
		var lvl = int(buildings.get("hospital", 0))
		return (2 + 2 * lvl) if lvl > 0 else 0

var hostile_names: Array = [
	"Sombra Hostil", "Gólem Corrupto", "Acechador del Velo",
	"Bruto de Ceniza", "Lanzahuesos", "Cultista Hueco", "Saqueador Gris", "Bestia del Pantano"
]

func _ready():
	_load_database()
	gacha_system = GachaSystem.new(unit_templates, traits_catalog)
	social = SocialSystem.new()
	persistence_enabled = not OS.get_cmdline_user_args().has("--no-save")
	if not (persistence_enabled and load_game()):
		new_game()

func _load_database():
	unit_templates = _load_json("res://data/unit_templates.json")
	var traits_raw = _load_json("res://data/traits.json")
	traits_catalog = traits_raw if traits_raw is Array else []

func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("No se encontró el archivo: " + path)
		return {}
	var json = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK:
		return json.data
	push_error("Error parseando JSON: " + path)
	return {}

func new_game():
	roster = []
	resources = {"aether": 150.0, "food": 30.0, "herbs": 6.0, "fluid": 2.0, "materials": 20.0, "potion": 2.0, "ointment": 1.0, "elixir": 0.0}
	buildings = {"hospital": 1, "tavern": 1, "workshop": 1, "evaluation": 1, "lab": 0, "academy": 0, "prison": 0}
	ap = 5.0
	prisoners = []
	used_boss_names = []
	logs = []
	social = SocialSystem.new()
	online_mode = false
	time_offset = 0.0
	combat_in_progress = false
	active_sim = null
	_shown_alerts = 0
	siege_pending = false
	next_siege_at = now() + randf_range(1800.0, 3600.0)
	next_auto_raid_at = now() + randf_range(900.0, 1800.0)
	pending_summary = ""
	var u1 = gacha_system.recruit_unit("Aiden Rompefilos")
	var u2 = gacha_system.recruit_unit("Kaelen Luz de Plata")
	var u3 = gacha_system.recruit_unit("Mira Ojo de Halcón")
	for u in [u1, u2, u3]:
		roster.append(u)
		log_event("SANCTUARY", "%s fue acuartelado en el Santuario." % u.name)
	log_event("SYSTEM", "Santuario inicializado. Modo Offline: sin permadeath.")
	_emit_all()
	operation_updated.emit()
	save_game()

# --- Reloj de juego ---
func now() -> float:
	return Time.get_unix_time_from_system() + time_offset

func _process(delta: float):
	if active_sim != null:
		active_sim.update(delta * battle_speed)
		while _shown_alerts < active_sim.alerts.size():
			crisis_alert.emit(active_sim.alerts[_shown_alerts])
			_shown_alerts += 1
		operation_updated.emit()
		if active_sim.finished:
			var done_sim = active_sim
			active_sim = null
			finish_mission(done_sim)
			operation_updated.emit()
	_accum += delta
	if _accum >= 1.0:
		simulate(_accum)
		_accum = 0.0
	_autosave_timer += delta
	if _autosave_timer >= 30.0:
		_autosave_timer = 0.0
		save_game()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()

func skip_time(seconds: float = SKIP_SECONDS) -> bool:
	if combat_in_progress:
		log_event("SANCTUARY", "No puedes adelantar el tiempo durante una operación.")
		return false
	time_offset += seconds
	simulate(seconds)
	log_event("SANCTUARY", "Pasan %d minutos en el Santuario." % int(seconds / 60.0))
	return true

func simulate(seconds: float, offline_catchup: bool = false) -> void:
	_forced_offline = offline_catchup
	var remaining = seconds
	var t = now() - seconds
	while remaining > 0.0:
		var step = minf(ROUTINE_STEP, remaining)
		t += step
		_routine_step(step, t)
		remaining -= step
	_forced_offline = false
	_tick += 1
	var sig = _roster_signature()
	if sig != _last_signature or seconds > ROUTINE_STEP:
		_last_signature = sig
		_emit_all()
	else:
		aether_changed.emit(aether_energy)
		resources_changed.emit()
		if _tick % 5 == 0:
			hospital_updated.emit()

func _roster_signature() -> String:
	var parts = []
	for u in roster:
		parts.append("%s%s%s%s%d%s%d" % [u.id, u.status, u.injury_severity, u.rarity, u.ldr, u.assignment, int(u.injury_treated)])
	return ",".join(parts) + str(prisoners.size())

func is_permadeath_active() -> bool:
	return online_mode and not _forced_offline

# --- Simulación de rutina del Santuario ---
func _workers(job: String) -> Array:
	return roster.filter(func(u): return u.status == "ACTIVE" and u.assignment == job)

func _regent() -> Unit:
	var regents = _workers("REGENT")
	return regents[0] if not regents.is_empty() else null

func has_workshop_foreman() -> bool:
	return _workers("WORKSHOP").any(func(u): return u.get_tier_num() >= 2)

func _routine_step(dt: float, t: float) -> void:
	var h = dt / 3600.0
	var living = roster.filter(func(u): return u.is_alive())
	var regent = _regent()
	var prod_mult = 1.0 + (float(regent.ldr) / 100.0 if regent else 0.0)
	var workshop_workers = _workers("WORKSHOP")
	var workshop_foreman = workshop_workers.any(func(u): return u.get_tier_num() >= 2)
	var workshop_mult = 1.5 if workshop_foreman else 1.0
	
	resources["aether"] += 60.0 * h * prod_mult
	resources["food"] += (4.0 + 8.0 * _workers("COOK").size() * int(buildings["tavern"] > 0)) * h * prod_mult
	resources["materials"] += 6.0 * workshop_workers.size() * int(buildings["workshop"] > 0) * h * prod_mult * workshop_mult
	var patrols = _workers("PATROL").size()
	resources["herbs"] += 3.0 * patrols * h
	resources["fluid"] += 0.5 * patrols * h
	resources["food"] -= living.size() * h
	var hungry = resources["food"] < 0.0
	if hungry:
		resources["food"] = 0.0
	
	for u in living:
		if hungry:
			var decay_mult = maxf(0.2, 1.0 - u.get_trait_effect_total("morale_decay_reduction"))
			u.morale = maxf(0.0, u.morale - 5.0 * decay_mult * h)
		elif u.morale < 80.0:
			u.morale = minf(80.0, u.morale + (3.0 if buildings["tavern"] > 0 else 1.0) * h)
		if u.status != "ACTIVE":
			continue
		if u.current_hp < u.max_hp and u.injury_severity == "NONE":
			u.heal(int(ceil(u.max_hp * 0.5 * h)))
		var xp_rate = float(LDR_XP_PER_HOUR.get(u.assignment, 0.0))
		if u.assignment == "ACADEMY" and buildings["academy"] <= 0:
			xp_rate = 0.0
		if u.assignment == "REGENT" and u != regent:
			xp_rate = 0.0
		if xp_rate > 0.0:
			var gained = u.gain_ldr_xp(xp_rate * h)
			if gained > 0:
				_log_routine("SANCTUARY", "%s mejoró su LDR (+%d) -> %d/%s (%s)." % [u.name, gained, u.ldr, u.get_ldr_cap_text(), Unit.ASSIGNMENTS[u.assignment]])
		if u.injury_severity == "MILD":
			_progress_mild(u, dt)
	
	_progress_hospital(dt, t)
	_progress_prison(dt)
	
	if online_mode and not _forced_offline:
		_ap_accum += dt
		while _ap_accum >= AP_REGEN_SECONDS:
			_ap_accum -= AP_REGEN_SECONDS
			ap = minf(AP_MAX, ap + 1.0)
	
	# Vida social autónoma
	var at_base = living.filter(func(u): return u.status == "ACTIVE")
	if at_base.size() >= 2 and randf() < minf(1.0, at_base.size() * 0.4 * h):
		at_base.shuffle()
		var text = social.interact(at_base[0], at_base[1], workshop_foreman)
		if text != "":
			_log_routine("SOCIAL", text)
	# Iniciativa propia de los artesanos
	for w in _workers("WORKSHOP"):
		if randf() < 0.15 * h:
			resources["materials"] += 5.0
			resources["fluid"] += 1.0
			resources["herbs"] += 2.0
			_log_routine("ARTISAN", "%s exploró los alrededores por su cuenta y trajo materiales raros (+5 materiales, +2 hierbas, +1 fluido)." % w.name)
	# Evento: un héroe errante SSR se une al Santuario
	if randf() < 0.01 * h and _count_rarity("SSR") < ssr_limit():
		var hero = gacha_system.recruit_unit()
		gacha_system._change_rarity(hero, "SSR")
		hero.current_hp = hero.max_hp
		roster.append(hero)
		_log_routine("EVENT", "Un héroe errante, %s (SSR), pidió refugio en el Santuario." % hero.name)
	# Asedios e incursiones
	if t >= next_siege_at and not combat_in_progress:
		next_siege_at = t + randf_range(1800.0, 3600.0)
		if _forced_offline or not online_mode:
			_auto_battle("DEFENSE")
		elif not siege_pending:
			siege_pending = true
			siege_deadline = t + SIEGE_RESPONSE_SECONDS
			var alert_txt = "¡Asedio entrante! Tienes %d segundos para defender el Santuario desde el Mapa." % int(SIEGE_RESPONSE_SECONDS)
			log_event("COMBAT", alert_txt)
			siege_alert.emit(alert_txt)
			crisis_alert.emit(alert_txt)
	if siege_pending and t >= siege_deadline and not combat_in_progress:
		siege_pending = false
		if online_mode and not _forced_offline:
			log_event("COMBAT", "Las tropas defienden el Santuario automáticamente en tiempo real.")
			_start_auto_live_mission("DEFENSE")
		else:
			log_event("COMBAT", "Nadie respondió a la alerta: las tropas defienden el Santuario por su cuenta.")
			_auto_battle("DEFENSE")
	if online_mode and not _forced_offline and not combat_in_progress and not siege_pending and t >= next_auto_raid_at:
		next_auto_raid_at = t + randf_range(900.0, 1800.0)
		var ready = get_active_combat_units()
		var has_captain = ready.any(func(u): return u.get_tier_num() >= 3)
		if ready.size() >= 2 and has_captain:
			_start_auto_live_mission("RAID")
	if _forced_offline and randf() < 0.25 * h and get_active_combat_units().size() >= 2:
		_auto_battle("RAID")

func _log_routine(category: String, text: String) -> void:
	log_event(category, text)
	if _summary != null:
		_summary[category] = _summary.get(category, []) + [text]

func _progress_mild(u: Unit, dt: float) -> void:
	if not u.injury_treated:
		for item in ["food", "potion"]:
			if resources[item] >= 1.0:
				resources[item] -= 1.0
				u.injury_treated = true
				break
	u.recovery_remaining -= dt * (1.0 if u.injury_treated else 0.25)
	if u.recovery_remaining <= 0.0:
		u.clear_injury()
		_log_routine("HOSPITAL", "%s se recuperó de su herida leve." % u.name)

func _staff_skill(job: String) -> float:
	var total = 0.0
	for s in _workers(job):
		total += s.get_medical_skill()
	return total

func _progress_hospital(dt: float, t: float) -> void:
	var patients = get_hospitalized_units()
	var medics = _staff_skill("MEDIC")
	var surgeons = _staff_skill("SURGEON")
	for i in range(patients.size()):
		var u: Unit = patients[i]
		if i >= hospital_beds_max:
			if is_permadeath_active() and t - u.hallway_since > ABANDON_SECONDS:
				u.mark_dead()
				social.on_death(u, roster)
				_log_routine("HOSPITAL", "%s murió abandonado en el pasillo sin camilla (permadeath)." % u.name)
			continue
		u.hallway_since = t
		var item = Unit.INJURY_TREATMENT[u.injury_severity]
		if not u.injury_treated and resources[item] >= 1.0:
			resources[item] -= 1.0
			u.injury_treated = true
		var rate = 1.0 if u.injury_treated else 0.25
		if u.injury_severity == "TRAUMA":
			if surgeons <= 0.0:
				continue # Requiere cirujano asignado
			rate *= maxf(0.5, surgeons)
		else:
			rate *= 1.0 + 0.5 * medics
		u.recovery_remaining -= dt * rate
		if u.recovery_remaining <= 0.0:
			u.clear_injury()
			_log_routine("HOSPITAL", "%s recibió el alta médica y vuelve al servicio activo." % u.name)

func _progress_prison(dt: float) -> void:
	if buildings["prison"] <= 0:
		return
	for p in prisoners.duplicate():
		p["remaining"] -= dt
		if p["remaining"] <= 0.0:
			prisoners.erase(p)
			var ur = gacha_system.tame_boss(p["name"], p["class"])
			roster.append(ur)
			_log_routine("PRISON", "¡%s fue sometido en la Prisión y jura lealtad como unidad UR irrepetible!" % ur.name)

# --- Límites de existencia por rareza ---
func _count_rarity(r: String) -> int:
	return roster.filter(func(u): return u.is_alive() and u.rarity == r).size()

func sr_limit() -> int:
	return maxi(1, int(roster.filter(func(u): return u.is_alive()).size() / 4))

func ssr_limit() -> int:
	return 2

func can_promote_to(r: String) -> bool:
	match r:
		"SR":
			return _count_rarity("SR") < sr_limit()
		"SSR":
			return _count_rarity("SSR") < ssr_limit()
	return true

# --- Modo Offline / Online ---
func set_online_mode(enabled: bool) -> bool:
	if combat_in_progress:
		log_event("SYSTEM", "No puedes cambiar de modo durante una operación.")
		return false
	online_mode = enabled
	if enabled:
		if next_auto_raid_at <= now():
			next_auto_raid_at = now() + randf_range(900.0, 1800.0)
		log_event("SYSTEM", "MODO ONLINE activado: permadeath 100%. Intervenciones en vivo disponibles.")
	else:
		siege_pending = false
		log_event("SYSTEM", "Modo Offline activado: sin permadeath. Las tropas caídas vuelven heridas.")
	mode_changed.emit(online_mode)
	return true

# --- Gacha y Evaluación ---
func recruit() -> Unit:
	if aether_energy < RECRUIT_COST:
		log_event("GACHA", "Éter insuficiente para invocar (requiere %d)." % RECRUIT_COST)
		return null
	resources["aether"] -= RECRUIT_COST
	var unit = gacha_system.recruit_unit("", _count_rarity("SR") < sr_limit())
	roster.append(unit)
	log_event("GACHA", "¡Nueva invocación: %s [%s %s] con LDR %d/??!" % [unit.name, unit.rarity, unit.unit_class.capitalize(), unit.ldr])
	_emit_all()
	return unit

func reveal_profile(unit: Unit) -> bool:
	if unit.profile_revealed:
		return false
	if buildings["evaluation"] <= 0:
		log_event("EVALUATION", "Necesitas construir la Cámara de Evaluación.")
		return false
	if aether_energy < PROFILE_ANALYSIS_COST:
		log_event("EVALUATION", "Éter insuficiente para analizar el perfil (requiere %d)." % PROFILE_ANALYSIS_COST)
		return false
	resources["aether"] -= PROFILE_ANALYSIS_COST
	unit.profile_revealed = true
	var trait_names = unit.traits.map(func(t): return t.get("name", "Rasgo"))
	log_event("EVALUATION", "Perfil de %s analizado: LDR Cap %d. Rasgos: %s." % [
		unit.name, unit.ldr_cap, ", ".join(trait_names) if not trait_names.is_empty() else "ninguno"])
	_emit_all()
	return true

# --- Base: construcción, asignaciones y alquimia ---
func building_cost(id: String) -> Dictionary:
	if not BUILDINGS.has(id):
		return {}
	var lvl = int(buildings.get(id, 0))
	return {"aether": BUILDINGS[id]["aether"] * (lvl + 1), "materials": BUILDINGS[id]["materials"] * (lvl + 1)}

func build_or_upgrade(id: String) -> bool:
	if not BUILDINGS.has(id):
		log_event("BASE", "Módulo de construcción desconocido: %s." % id)
		return false
	var cost = building_cost(id)
	if resources["aether"] < cost["aether"] or resources["materials"] < cost["materials"]:
		log_event("BASE", "Recursos insuficientes para %s (%d Éter, %d materiales)." % [BUILDINGS[id]["name"], cost["aether"], cost["materials"]])
		return false
	resources["aether"] -= cost["aether"]
	resources["materials"] -= cost["materials"]
	buildings[id] = int(buildings.get(id, 0)) + 1
	log_event("BASE", "%s ahora es nivel %d." % [BUILDINGS[id]["name"], buildings[id]])
	_emit_all()
	return true

func assign(unit: Unit, job: String) -> bool:
	if unit == null or unit.status != "ACTIVE" or not Unit.ASSIGNMENTS.has(job):
		if unit != null and unit.status != "ACTIVE":
			log_event("BASE", "%s no puede recibir una asignación mientras está %s." % [unit.name, Unit.INJURY_NAMES.get(unit.injury_severity, unit.status).to_lower()])
		return false
	if job == "ACADEMY" and buildings["academy"] <= 0:
		log_event("BASE", "Construye la Academia Militar antes de enviar estudiantes.")
		return false
	if job == "REGENT":
		for other in roster:
			if other != unit and other.assignment == "REGENT":
				other.assignment = "NONE"
	unit.assignment = job
	log_event("BASE", "%s asignado a: %s." % [unit.name, Unit.ASSIGNMENTS[job]])
	_emit_all()
	return true

func craft(recipe_id: String) -> bool:
	if not RECIPES.has(recipe_id):
		log_event("ALCHEMY", "Receta desconocida: %s." % recipe_id)
		return false
	if buildings["lab"] <= 0:
		log_event("ALCHEMY", "Construye el Laboratorio de Alquimia primero.")
		return false
	var recipe = RECIPES[recipe_id]
	for res in recipe["cost"]:
		if resources[res] < recipe["cost"][res]:
			log_event("ALCHEMY", "Ingredientes insuficientes para %s." % recipe["name"])
			return false
	for res in recipe["cost"]:
		resources[res] -= recipe["cost"][res]
	resources[recipe_id] += 1.0
	log_event("ALCHEMY", "Se produjo 1 %s en el laboratorio." % recipe["name"])
	_emit_all()
	return true

func use_potion_on_patient(unit: Unit) -> bool:
	if combat_in_progress:
		log_event("HOSPITAL", "No se pueden aplicar tratamientos durante una operación.")
		return false
	if resources.get("potion", 0.0) < 1.0 or unit.injury_severity in ["NONE", "FATAL"]:
		return false
	resources["potion"] -= 1.0
	unit.recovery_remaining = maxf(0.0, unit.recovery_remaining - 900.0)
	if unit.recovery_remaining <= 0.0:
		unit.clear_injury()
		log_event("HOSPITAL", "Poción de Salud aplicada en camilla a %s: ¡alta médica inmediata!" % unit.name)
	else:
		log_event("HOSPITAL", "Poción de Salud aplicada en camilla a %s (-15 min de recuperación)." % unit.name)
	_emit_all()
	return true

func fast_heal_hospital(unit: Unit) -> bool:
	if combat_in_progress:
		log_event("HOSPITAL", "No se pueden aplicar tratamientos durante una operación.")
		return false
	var cost = unit.get_fast_heal_cost()
	if aether_energy < cost or unit.injury_severity in ["NONE", "FATAL"]:
		return false
	resources["aether"] -= cost
	unit.clear_injury()
	unit.current_hp = unit.max_hp
	log_event("HOSPITAL", "Tratamiento de Éter aplicado a %s. ¡Recuperación inmediata!" % unit.name)
	_emit_all()
	return true

# --- Operaciones militares (Mapa) ---
func get_active_combat_units() -> Array:
	return roster.filter(func(u): return u.is_combat_ready())

func get_hospitalized_units() -> Array:
	var patients = roster.filter(func(u): return u.status == "HOSPITALIZED")
	patients.sort_custom(func(a, b): return a.hospital_admitted_at < b.hospital_admitted_at)
	return patients

func get_dead_units() -> Array:
	return roster.filter(func(u): return u.status == "DEAD")

func get_any_necromancer() -> Unit:
	var necros = roster.filter(func(u): return u.status == "ACTIVE" and u.unit_class == "necromancer")
	if necros.is_empty():
		return null
	necros.sort_custom(func(a, b): return a.necro_cooldown_until < b.necro_cooldown_until)
	return necros[0]

func get_ready_necromancer() -> Unit:
	var t = now()
	var necros = roster.filter(func(u): return u.status == "ACTIVE" and u.unit_class == "necromancer" and t >= u.necro_cooldown_until)
	return necros[0] if not necros.is_empty() else null

func necromancer_revive_npc(target: Unit) -> bool:
	if combat_in_progress:
		log_event("SANCTUARY", "No puedes realizar un ritual de resurrección durante una operación.")
		return false
	if target == null or target.status != "DEAD":
		return false
	var necro = get_ready_necromancer()
	if necro == null:
		log_event("SANCTUARY", "Necesitas un Necromancer activo y con su ritual disponible.")
		return false
	if resources.get("aether", 0.0) < NECRO_REVIVE_AETHER or resources.get("fluid", 0.0) < NECRO_REVIVE_FLUID:
		log_event("SANCTUARY", "Recursos insuficientes para el ritual (%d Éter, %d Fluido de monstruo)." % [NECRO_REVIVE_AETHER, NECRO_REVIVE_FLUID])
		return false
	resources["aether"] -= NECRO_REVIVE_AETHER
	resources["fluid"] -= NECRO_REVIVE_FLUID
	necro.necro_cooldown_until = now() + NECRO_REVIVE_COOLDOWN
	necro.gain_ldr_xp(1.0)
	target.revive(0.5)
	log_event("HOSPITAL", "¡Ritual de Nigromancia! %s revivió a %s con 50%% HP." % [necro.name, target.name])
	_emit_all()
	return true

func create_hostiles(count: int) -> Array:
	var hostiles = []
	for i in range(count):
		var h: Unit = gacha_system.recruit_unit(hostile_names[randi() % hostile_names.size()])
		h.set_base_stats(int(h.max_hp * HOSTILE_STAT_MULT), int(h.atk * HOSTILE_STAT_MULT), int(h.def_stat * HOSTILE_STAT_MULT))
		h.current_hp = h.max_hp
		hostiles.append(h)
	return hostiles

func _next_boss_name() -> String:
	var taken = used_boss_names.duplicate()
	for p in prisoners:
		taken.append(p.get("name", ""))
	for u in roster:
		if u.rarity == "UR":
			taken.append(u.name)
	var free = GachaSystem.BOSS_NAMES.filter(func(n): return not taken.has(n))
	if not free.is_empty():
		return free[randi() % free.size()]
	var idx = 1
	while true:
		var candidate = "Soberano del Abismo %s" % _roman_numeral(idx)
		if not taken.has(candidate):
			return candidate
		idx += 1
	return "Soberano del Abismo"

func _roman_numeral(n: int) -> String:
	var vals = [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]
	var out = ""
	var rem = maxi(1, n)
	for pair in vals:
		while rem >= pair[0]:
			out += pair[1]
			rem -= pair[0]
	return out

func start_mission(mission_mode: String, squad: Array, register_active: bool = true) -> BattleSim:
	if combat_in_progress or squad.is_empty():
		return null
	combat_in_progress = true
	if mission_mode == "DEFENSE":
		siege_pending = false
	var sim = BattleSim.new()
	var boss: Unit = null
	var hostiles: Array
	if mission_mode == "DEFENSE":
		hostiles = create_hostiles(squad.size() * 2)
		if randf() < 0.5:
			boss = gacha_system.create_boss(_next_boss_name())
	else:
		hostiles = create_hostiles(mini(3, squad.size()))
		boss = gacha_system.create_boss(_next_boss_name())
	var potions = mini(3, int(resources["potion"]))
	resources["potion"] -= potions
	var mods = {}
	for u in squad:
		mods[u] = social.get_squad_modifier(u, squad) * (0.85 + u.morale / 400.0)
	sim.setup(mission_mode, squad, hostiles, boss, is_permadeath_active(), potions, resolve_fall, mods)
	if register_active:
		active_sim = sim
		_shown_alerts = 0
		operation_updated.emit()
	return sim

func resolve_fall(unit: Unit, squad: Array) -> String:
	if is_permadeath_active():
		var marshal = squad.any(func(u): return u != unit and u.is_combat_ready() and u.get_tier_num() >= 5)
		var resisted = randf() < unit.get_trait_effect_total("permadeath_resist")
		if not marshal and not resisted:
			unit.mark_dead()
			return "PERMADEATH"
		var sev = "SEVERE" if (marshal and randf() < 0.75) else "TRAUMA"
		unit.apply_injury(sev, now())
		if resisted and not marshal:
			log_event("COMBAT", "%s resistió el golpe mortal gracias a su experiencia (%s)." % [unit.name, Unit.INJURY_NAMES[sev]])
		return sev
	var roll = randf()
	var severity = "MILD" if roll < 0.40 else ("SEVERE" if roll < 0.85 else "TRAUMA")
	unit.apply_injury(severity, now())
	return severity

func use_intervention(sim: BattleSim, kind: String) -> bool:
	if not online_mode or sim == null or sim.finished:
		return false
	if not INTERVENTION_COST.has(kind):
		log_event("COMBAT", "Intervención desconocida: %s." % kind)
		return false
	var cost = INTERVENTION_COST[kind]
	if ap < cost:
		log_event("COMBAT", "Puntos de Mando insuficientes (requiere %d AP)." % cost)
		return false
	ap -= cost
	match kind:
		"portal":
			sim.deploy_tirano()
		"shield":
			sim.arm_blood_shield()
		"evac":
			sim.evacuate()
	return true

func finish_mission(sim: BattleSim) -> void:
	combat_in_progress = false
	var names = {"DEFENSE": "Defensa del Santuario", "RAID": "Asedio a fortaleza"}
	var results = {"VICTORY": "VICTORIA", "DEFEAT": "DERROTA", "EVACUATED": "EVACUACIÓN"}
	var summary_line = "%s: %s." % [names[sim.mode], results[sim.result]]
	resources["potion"] += sim.potions
	for res in sim.loot:
		resources[res] += sim.loot[res]
	if sim.result != "DEFEAT" or sim.mode == "RAID":
		summary_line += " Botín: +%d Éter, +%d hierbas, +%d fluido." % [sim.loot["aether"], sim.loot["herbs"], sim.loot["fluid"]]
	if sim.mode == "DEFENSE" and sim.result == "DEFEAT":
		var lost = int(resources["aether"] * 0.2)
		resources["aether"] -= lost
		summary_line += " Saquearon %d Éter del Santuario." % lost
		if sim.gate_hp <= 0.0 and is_permadeath_active() and buildings.get("hospital", 0) <= 0:
			for p in get_hospitalized_units():
				p.mark_dead()
				social.on_death(p, roster)
				_log_routine("HOSPITAL", "Caída total del Santuario sin enfermería: %s falleció abandonado en campo." % p.name)
	for f in sim.falls:
		if f["unit"].status == "DEAD":
			social.on_death(f["unit"], roster)
		summary_line += " %s: %s." % [f["unit"].name, Unit.INJURY_NAMES.get(f["unit"].injury_severity, f["fate"])]
	var squad = sim.squad_units()
	for u in squad:
		if u.is_combat_ready() and u.injury_severity == "NONE":
			if sim.result == "DEFEAT":
				u.apply_injury("MILD", now())
			u.gain_ldr_xp(1.0)
	_log_routine("COMBAT", summary_line)
	
	for unit in sim.feats.keys():
		if not unit.is_alive():
			continue
		unit.feats += 1
		_log_routine("FEAT", "¡Hazaña! %s %s." % [unit.name, sim.feats[unit]])
		if gacha_system.try_anomaly(unit):
			_log_routine("FEAT", "¡ANOMALÍA DEL SISTEMA! %s rompió la matriz y se metamorfoseó en un ser UR." % unit.name)
			unit.unique = true
			continue
		var next_r = GachaSystem.PROMOTION_PATH.get(unit.rarity, "")
		if next_r != "" and can_promote_to(next_r):
			gacha_system.promote(unit)
			_log_routine("FEAT", "%s fue promovido a rango %s." % [unit.name, next_r])
	
	if sim.boss_defeated and sim.boss_entity != null:
		var boss: Unit = sim.boss_entity["unit"]
		used_boss_names.append(boss.name)
		if sim.mode == "RAID" and buildings["prison"] > prisoners.size():
			prisoners.append({"name": boss.name, "class": boss.unit_class, "remaining": TAMING_SECONDS})
			_log_routine("PRISON", "%s fue capturado y encerrado en la Prisión para su sometimiento." % boss.name)
		else:
			_log_routine("COMBAT", "%s fue abatido (sin celda libre en la Prisión para capturarlo)." % boss.name)
	_emit_all()

func _start_auto_live_mission(mission_mode: String) -> void:
	var squad = get_active_combat_units()
	squad.sort_custom(func(a, b): return a.ldr > b.ldr if a.ldr != b.ldr else a.atk > b.atk)
	squad = squad.slice(0, 4)
	if squad.is_empty():
		_auto_battle(mission_mode)
		return
	var sim = start_mission(mission_mode, squad, true)
	if sim != null:
		var msg = "Operación autónoma en vivo (%s): comandada por %s. Supervisa desde el Mapa." % [
			"Defensa" if mission_mode == "DEFENSE" else "Incursión", squad[0].name
		]
		log_event("COMBAT", msg)
		crisis_alert.emit(msg)

func _auto_battle(mission_mode: String) -> void:
	var squad = get_active_combat_units()
	squad.sort_custom(func(a, b): return a.atk > b.atk)
	squad = squad.slice(0, 4)
	if squad.is_empty():
		if mission_mode == "DEFENSE":
			var lost = int(resources["aether"] * 0.2)
			resources["aether"] -= lost
			_log_routine("COMBAT", "Asedio sin defensores: el enemigo saqueó %d Éter." % lost)
		return
	var sim = start_mission(mission_mode, squad, false)
	sim.run_to_end()
	finish_mission(sim)

# --- Guardado y simulación Offline ---
func save_game() -> void:
	if not persistence_enabled:
		return
	var data = {
		"version": 2, "saved_at": now(), "time_offset": time_offset,
		"resources": resources, "ap": ap, "buildings": buildings, "prisoners": prisoners,
		"used_boss_names": used_boss_names, "online_mode": online_mode, "next_siege_at": next_siege_at,
		"next_auto_raid_at": next_auto_raid_at,
		"roster": roster.map(func(u): return u.to_dict()), "relations": social.relations, "logs": logs,
	}
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (data is Dictionary) or int(data.get("version", 0)) != 2:
		return false
	time_offset = data["time_offset"]
	resources = data["resources"]
	ap = data["ap"]
	buildings = data["buildings"]
	for k in buildings:
		buildings[k] = int(buildings[k])
	prisoners = data["prisoners"]
	used_boss_names = data["used_boss_names"]
	online_mode = data["online_mode"]
	next_siege_at = data["next_siege_at"]
	next_auto_raid_at = float(data.get("next_auto_raid_at", now() + randf_range(900.0, 1800.0)))
	active_sim = null
	combat_in_progress = false
	roster = data["roster"].map(func(d): return Unit.from_dict(d))
	social.relations = data["relations"]
	logs = data["logs"]
	var elapsed = minf(now() - float(data["saved_at"]), MAX_OFFLINE_SECONDS)
	if elapsed > 60.0:
		_summary = {}
		var before = resources.duplicate()
		simulate(elapsed, true)
		pending_summary = _build_summary(elapsed, before)
		_summary = null
		log_event("SYSTEM", "Regresaste tras %s de ausencia." % _format_duration(elapsed))
	return true

func _format_duration(seconds: float) -> String:
	var s = int(seconds)
	return "%dh %02dm" % [s / 3600, (s % 3600) / 60] if s >= 3600 else "%d min" % (s / 60)

func _build_summary(elapsed: float, before: Dictionary) -> String:
	var text = "Mientras estabas fuera (%s), el Santuario siguió su vida en Modo Offline:\n\n" % _format_duration(elapsed)
	text += "ECONOMÍA\n"
	for res in RESOURCE_NAMES:
		var diff = int(resources[res]) - int(before.get(res, 0))
		if diff != 0:
			text += " • %s: %+d\n" % [RESOURCE_NAMES[res], diff]
	var sections = {
		"COMBAT": "MILITAR", "FEAT": "HAZAÑAS", "HOSPITAL": "ENFERMERÍA", "SOCIAL": "VIDA SOCIAL",
		"ARTISAN": "INICIATIVA PROPIA", "SANCTUARY": "LIDERAZGO", "PRISON": "PRISIÓN", "EVENT": "EVENTOS",
	}
	for cat in sections:
		var lines: Array = _summary.get(cat, [])
		if lines.is_empty():
			continue
		text += "\n%s (%d)\n" % [sections[cat], lines.size()]
		for line in lines.slice(maxi(0, lines.size() - 6)):
			text += " • %s\n" % line
	return text

func _emit_all() -> void:
	aether_changed.emit(aether_energy)
	resources_changed.emit()
	hospital_updated.emit()
	roster_updated.emit()

func log_event(category: String, message: String):
	var entry = {"time": Time.get_time_string_from_system(), "category": category, "message": message}
	logs.append(entry)
	if logs.size() > 150:
		logs.pop_front()
	log_added.emit(category, message)
	print("[%s][%s] %s" % [entry["time"], category, message])
