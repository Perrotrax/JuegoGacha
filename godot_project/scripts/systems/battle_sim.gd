class_name BattleSim
extends RefCounted

# Simulación en tiempo real de Defensa del Santuario (Tower Defense) y
# Asedio a Fortaleza (Reverse TD). Sin dependencias de UI: también se usa
# para resolver asedios e incursiones autónomas durante el modo Offline.

const MAP_SIZE := Vector2(1000, 520)
const PATH_POINTS: Array = [
	Vector2(30, 260), Vector2(230, 260), Vector2(230, 100), Vector2(500, 100),
	Vector2(500, 420), Vector2(770, 420), Vector2(770, 260), Vector2(970, 260)
]
const DEFENSE_SLOTS: Array = [
	Vector2(880, 200), Vector2(880, 320), Vector2(690, 340), Vector2(600, 480),
	Vector2(420, 260), Vector2(320, 50), Vector2(160, 180), Vector2(300, 180)
]
const RAID_TOWER_SLOTS: Array = [Vector2(300, 170), Vector2(570, 250), Vector2(700, 490), Vector2(850, 190)]
const MELEE_CLASSES: Array = ["guardian", "vanguard", "assault", "assassin", "scout"]
const TIRANO_SPEED: float = 140.0

var mode: String = "DEFENSE" # DEFENSE o RAID
var online: bool = false
var time: float = 0.0
var finished: bool = false
var result: String = "" # VICTORY, DEFEAT, EVACUATED
var entities: Array = []
var aoe_zones: Array = []
var log_lines: Array = []
var alerts: Array = []
var feats: Dictionary = {}
var falls: Array = [] # {unit, fate}
var loot: Dictionary = {"aether": 0, "herbs": 0, "fluid": 0}
var shadows_raised: int = 0
var shadows_summoned: int = 0
var potions: int = 0
var potions_used: int = 0
var gate_hp: float = 0.0
var gate_max: float = 0.0
var gate_alerted: bool = false
var blood_shield_armed: bool = false
var boss_entity = null
var boss_defeated: bool = false
var tirano = null

# Callable(unit: Unit, squad: Array) -> String (MILD/SEVERE/TRAUMA/PERMADEATH)
var resolve_fall: Callable
var atk_mods: Dictionary = {} # Unit -> multiplicador por moral y relaciones

var _spawn_queue: Array = []
var _spawn_timer: float = 0.0
var _wave_index: int = 0
var _waves: Array = []
var _path_len: float = 0.0
var _squad_size: int = 0

func setup(p_mode: String, squad: Array, hostiles: Array, boss: Unit, p_online: bool, p_potions: int, p_resolve: Callable, p_atk_mods: Dictionary = {}) -> void:
	mode = p_mode
	online = p_online
	potions = p_potions
	resolve_fall = p_resolve
	atk_mods = p_atk_mods
	_path_len = 0.0
	for i in range(PATH_POINTS.size() - 1):
		_path_len += PATH_POINTS[i].distance_to(PATH_POINTS[i + 1])
	_squad_size = squad.size()
	for i in range(squad.size()):
		var u: Unit = squad[i]
		var e = _make_entity(u, "A")
		if mode == "DEFENSE":
			e["slot"] = DEFENSE_SLOTS[i % DEFENSE_SLOTS.size()]
			e["pos"] = e["slot"]
		else:
			e["progress"] = -20.0 * i
			e["pos"] = pos_at(0.0) + Vector2(-10 * i, 12 * (i % 3 - 1))
		entities.append(e)
	if mode == "DEFENSE":
		gate_max = 400.0
		gate_hp = gate_max
		# Oleadas: los hostiles se reparten en 3 oleadas; el jefe llega en la última
		var per_wave = maxi(1, int(ceil(hostiles.size() / 3.0)))
		for i in range(0, hostiles.size(), per_wave):
			_waves.append(hostiles.slice(i, i + per_wave))
		if boss != null:
			if _waves.is_empty():
				_waves.append([])
			_waves[-1].append(boss)
		_log("¡Asedio al Santuario! %d oleadas se aproximan a la puerta." % _waves.size())
	else:
		gate_max = 0.0
		for i in range(hostiles.size()):
			var t = _make_entity(hostiles[i], "B")
			t["is_tower"] = true
			t["range"] = 150.0
			t["pos"] = RAID_TOWER_SLOTS[i % RAID_TOWER_SLOTS.size()]
			entities.append(t)
		if boss != null:
			var b = _make_entity(boss, "B")
			b["is_boss"] = true
			b["range"] = 90.0
			b["pos"] = PATH_POINTS[-1] - Vector2(20, 0)
			entities.append(b)
			boss_entity = b
		_log("Incursión iniciada: la escuadra avanza hacia la fortaleza enemiga.")
	if _squad_has_tier(5):
		_log("Un Mariscal Absoluto dirige la operación: predice los patrones enemigos.")

func _make_entity(u: Unit, team: String) -> Dictionary:
	return {
		"unit": u, "team": team, "pos": Vector2.ZERO, "slot": Vector2.ZERO, "progress": 0.0,
		"state": "FIGHT", "cooldown": randf_range(0.2, 1.0), "panic": 0.0, "panic_check": 1.0,
		"range": 45.0 if MELEE_CLASSES.has(u.unit_class) else 130.0,
		"is_boss": false, "is_tower": false, "aoe_cd": 4.0, "alerted": false,
		"potion_used": false, "target_pos": null, "is_tirano": false, "rebel_timer": 0.0,
		"special_cd": 0.3 if (team == "A" and u.unit_class == "necromancer" and not u.is_undead) else 1.5,
		"revives_left": u.shadow_slots_free() if (team == "A" and u.unit_class == "necromancer" and not u.is_undead) else 0,
		"raise_cap": u.shadow_capacity() if (team == "A" and u.unit_class == "necromancer" and not u.is_undead) else 0,
		"revive_fx": 0.0, "is_undead": u.is_undead, "shadow_claimed": false,
	}

# --- Geometría del camino ---
func pos_at(progress: float) -> Vector2:
	var remaining = clampf(progress, 0.0, _path_len)
	for i in range(PATH_POINTS.size() - 1):
		var a: Vector2 = PATH_POINTS[i]
		var b: Vector2 = PATH_POINTS[i + 1]
		var seg = a.distance_to(b)
		if remaining <= seg:
			return a.lerp(b, remaining / seg)
		remaining -= seg
	return PATH_POINTS[-1]

func path_length() -> float:
	return _path_len

# --- Consultas ---
func active(team: String) -> Array:
	return entities.filter(func(e): return e["team"] == team and e["state"] in ["FIGHT", "PANIC", "RETREAT"] and not e["is_tirano"])

func squad_units() -> Array:
	return entities.filter(func(e): return e["team"] == "A" and not e["is_tirano"]).map(func(e): return e["unit"])

func _squad_has_tier(tier: int) -> bool:
	return active("A").any(func(e): return not _is_undead(e) and e["unit"].get_tier_num() >= tier)

func _is_undead(e: Dictionary) -> bool:
	return e.get("is_undead", false) or e["unit"].is_undead

func _has_superior() -> bool:
	return _squad_has_tier(2)

func _log(text: String) -> void:
	log_lines.append("[%5.1fs] %s" % [time, text])

# --- Intervenciones en vivo (modo Online) ---
func deploy_tirano() -> void:
	if tirano != null or finished:
		return
	var u = Unit.new("El Tirano", "tirano", "UR")
	u.set_base_stats(600, 75, 25)
	u.current_hp = u.max_hp
	var e = _make_entity(u, "A")
	e["is_tirano"] = true
	e["range"] = 70.0
	e["pos"] = PATH_POINTS[-1] - Vector2(60, 0) if mode == "DEFENSE" else pos_at(0.0)
	e["target_pos"] = e["pos"]
	entities.append(e)
	tirano = e
	_log("¡PORTAL DE DESPLIEGUE! El Tirano aparece en el campo de batalla.")

func command_tirano(target: Vector2) -> void:
	if tirano != null and tirano["state"] == "FIGHT":
		tirano["target_pos"] = target

func pending_shadow_count() -> int:
	var pending = 0
	for e in entities:
		if e["team"] != "A" or e["unit"].unit_class != "necromancer" or _is_undead(e):
			continue
		if e["state"] not in ["FIGHT", "PANIC", "RETREAT"]:
			continue
		for shadow in e["unit"].shadows:
			if _find_entity(shadow) == null:
				pending += 1
	return pending

# El jugador llama a su ejército guardado. No gasta cupos de alzamiento.
func summon_shadows() -> int:
	if finished:
		return 0
	var count = 0
	for e in entities.duplicate():
		if e["team"] != "A" or e["unit"].unit_class != "necromancer" or _is_undead(e):
			continue
		if e["state"] not in ["FIGHT", "PANIC", "RETREAT"]:
			continue
		var necro: Unit = e["unit"]
		var i = 0
		for shadow in necro.shadows:
			if _find_entity(shadow) != null:
				continue
			shadow.restore_shadow()
			var se = _make_entity(shadow, "A")
			se["is_undead"] = true
			se["revives_left"] = 0
			se["raise_cap"] = 0
			var ang = i * 0.85
			se["pos"] = e["pos"] + Vector2(cos(ang), sin(ang)) * 42.0
			se["slot"] = se["pos"]
			se["progress"] = e.get("progress", 0.0)
			entities.append(se)
			count += 1
			i += 1
			shadows_summoned += 1
			_log("¡ARISE! %s invoca a su no-muerto %s [%s]." % [necro.name, shadow.name, shadow.rarity])
			if online:
				alerts.append("¡%s invoca a %s!" % [necro.name, shadow.name])
	return count

func _find_entity(u: Unit):
	for e in entities:
		if e["unit"] == u and e["state"] not in ["GONE"]:
			return e
	return null

func arm_blood_shield() -> void:
	blood_shield_armed = true
	_log("Orden de Sacrificio emitida: una tropa común interceptará el próximo golpe fatal a una unidad de alta rareza.")

func evacuate(reason: String = "¡Evacuación de emergencia! Bombas de humo: la escuadra se retira con el botín.") -> void:
	if finished:
		return
	_log(reason)
	for e in active("A"):
		e["state"] = "SAFE"
	_finish("EVACUATED")

# --- Bucle principal ---
func run_to_end(max_time: float = 600.0) -> void:
	while not finished and time < max_time:
		update(0.1)
	if not finished:
		_finish("DEFEAT")

func update(dt: float) -> void:
	if finished:
		return
	time += dt
	if mode == "DEFENSE":
		_update_waves(dt)
	_update_aoe(dt)
	for e in entities.duplicate():
		if e.get("revive_fx", 0.0) > 0.0:
			e["revive_fx"] = maxf(0.0, e["revive_fx"] - dt)
		if e["state"] in ["DOWN", "SAFE", "GONE"]:
			continue
		if e["team"] == "A":
			_update_ally(e, dt)
		else:
			_update_hostile(e, dt)
	_check_end()

func _update_waves(dt: float) -> void:
	if _spawn_queue.is_empty() and _wave_index < _waves.size() and active("B").is_empty():
		if _wave_index > 0:
			_check_lone_survivor()
		_spawn_queue = _waves[_wave_index].duplicate()
		_wave_index += 1
		_log("Oleada %d/%d en camino." % [_wave_index, _waves.size()])
	_spawn_timer -= dt
	if not _spawn_queue.is_empty() and _spawn_timer <= 0.0:
		var u: Unit = _spawn_queue.pop_front()
		var e = _make_entity(u, "B")
		e["pos"] = pos_at(0.0)
		if u.has_meta("boss"):
			e["is_boss"] = true
			e["range"] = 80.0
			boss_entity = e
			_log("¡%s, Jefe de Zona, se une al asedio!" % u.name)
		entities.append(e)
		_spawn_timer = 1.4

func _check_lone_survivor() -> void:
	var standing = active("A")
	if _squad_size >= 2 and standing.size() == 1:
		_add_feat(standing[0]["unit"], "sobrevivió solo contra una oleada")

func _update_aoe(dt: float) -> void:
	for z in aoe_zones.duplicate():
		z["timer"] -= dt
		if z["timer"] <= 0.0:
			for e in active("A"):
				if e["pos"].distance_to(z["pos"]) <= z["radius"]:
					_apply_damage(z["source"], e, int(z["damage"]))
			aoe_zones.erase(z)

func _nearest(e: Dictionary, team: String) -> Variant:
	var best = null
	var best_d = INF
	for o in active(team):
		var d = e["pos"].distance_to(o["pos"])
		if d < best_d:
			best_d = d
			best = o
	if team == "A" and tirano != null and tirano["state"] == "FIGHT":
		if e["pos"].distance_to(tirano["pos"]) < best_d:
			best = tirano
	return best

func _move_towards(e: Dictionary, target: Vector2, dt: float, speed_mult: float = 1.0) -> void:
	var spd = (40.0 + e["unit"].speed * 4.0) * speed_mult
	e["pos"] = e["pos"].move_toward(target, spd * dt)

func _update_ally(e: Dictionary, dt: float) -> void:
	var u: Unit = e["unit"]
	if e["is_tirano"]:
		e["pos"] = e["pos"].move_toward(e["target_pos"], TIRANO_SPEED * dt)
		_try_attack(e, _nearest(e, "B"), dt)
		return
	var tier = u.get_tier_num()
	
	# Retirada táctica (General de Campo presente)
	if e["state"] == "RETREAT":
		var safe_point = PATH_POINTS[-1] if mode == "DEFENSE" else PATH_POINTS[0]
		_move_towards(e, safe_point, dt, 1.2)
		if e["pos"].distance_to(safe_point) < 10.0:
			e["state"] = "SAFE"
			_log("%s se retiró a salvo del combate." % u.name)
		return
	
	# Pánico: Tropa Ciega sin un superior presente
	if e["state"] == "PANIC":
		e["panic"] -= dt
		_move_towards(e, PATH_POINTS[0] if mode == "RAID" else e["slot"] + Vector2(0, -60), dt, 0.8)
		if e["panic"] <= 0.0:
			e["state"] = "FIGHT"
		return
	e["panic_check"] -= dt
	if e["rebel_timer"] > 0.0:
		e["rebel_timer"] = maxf(0.0, e["rebel_timer"] - dt)
	if e["panic_check"] <= 0.0:
		e["panic_check"] = 1.0
		if tier == 1 and not _has_superior() and randf() < 0.10 * (1.2 - u.morale / 100.0):
			e["state"] = "PANIC"
			e["panic"] = 2.5
			_log("%s entra en pánico sin un superior presente." % u.name)
			return
		var rebel_chance = u.get_trait_effect_total("autonomy_rebellion_chance")
		if rebel_chance > 0.0 and e["rebel_timer"] <= 0.0 and randf() < rebel_chance * 0.25:
			e["rebel_timer"] = 4.0
			_log("%s ignora las órdenes tácticas y carga sin control." % u.name)
	
	_manage_potions(e)
	var retreat_threshold = 0.30 if u.rarity_rank() >= 3 else 0.25
	if _squad_has_tier(4) and e["rebel_timer"] <= 0.0 and float(u.current_hp) / u.max_hp < retreat_threshold and active("A").size() > 1:
		e["state"] = "RETREAT"
		_log("General de Campo ordena la retirada de %s." % u.name)
		return
	
	# Esquivar ataques de área (la Tropa Ciega los ignora salvo con Mariscal o Mente Prodigiosa)
	var can_dodge = tier >= 2 or _squad_has_tier(5) or u.get_trait_effect_total("tactical_iq_bonus") >= 20.0
	if can_dodge and e["rebel_timer"] <= 0.0:
		for z in aoe_zones:
			if e["pos"].distance_to(z["pos"]) <= z["radius"] + 5.0:
				var away = (e["pos"] - z["pos"]).normalized()
				if away == Vector2.ZERO:
					away = Vector2.UP
				_move_towards(e, e["pos"] + away * 100.0, dt, 1.5)
				return
	if _is_undead(e):
		_update_undead(e, dt)
		return
	if u.unit_class == "necromancer" and e["rebel_timer"] <= 0.0:
		if _try_necromancer_revive(e, dt):
			return
	
	var target = _nearest(e, "B")
	if target == null:
		if mode == "DEFENSE":
			_move_towards(e, e["slot"], dt)
		else:
			e["progress"] += (40.0 + u.speed * 4.0) * dt
			_move_towards(e, pos_at(e["progress"]), dt)
		return
	var dist = e["pos"].distance_to(target["pos"])
	if dist <= e["range"]:
		_try_attack(e, target, dt)
	elif tier == 1 or e["rebel_timer"] > 0.0:
		# Camina en línea recta hacia el enemigo
		_move_towards(e, target["pos"], dt)
	elif mode == "DEFENSE":
		# Mantiene su posición defensiva, intercepta enemigos que pasen cerca
		var engage_dist = maxf(135.0, e["range"] * 2.2)
		if e["pos"].distance_to(e["slot"]) > 5.0 and dist > engage_dist:
			_move_towards(e, e["slot"], dt)
		elif dist <= engage_dist:
			_move_towards(e, target["pos"], dt)
	else:
		var raid_engage = maxf(175.0, e["range"] * 1.4)
		if dist <= raid_engage or e["progress"] >= _path_len:
			_move_towards(e, target["pos"], dt)
		else:
			e["progress"] = maxf(e["progress"], _closest_progress(e["pos"])) + (40.0 + u.speed * 4.0) * dt
			_move_towards(e, pos_at(e["progress"]), dt)
	if e["cooldown"] > 0.0:
		e["cooldown"] -= dt

func _try_necromancer_revive(e: Dictionary, dt: float) -> bool:
	if e.get("revives_left", 0) <= 0:
		return false
	if e["special_cd"] > 0.0:
		e["special_cd"] = maxf(0.0, e["special_cd"] - dt)
		return false
	var fallen = entities.filter(func(o): return o["team"] == "A" and not o["is_tirano"] and o["state"] == "DOWN" and o != e)
	if fallen.is_empty():
		return false
	fallen.sort_custom(func(a, b):
		var ra = a["unit"].rarity_rank()
		var rb = b["unit"].rarity_rank()
		return ra > rb if ra != rb else a["unit"].atk > b["unit"].atk
	)
	var target_down: Dictionary = fallen[0]
	var dist = e["pos"].distance_to(target_down["pos"])
	if dist > 180.0:
		_move_towards(e, target_down["pos"], dt, 1.1)
		return true
	var caster: Unit = e["unit"]
	var revived: Unit = target_down["unit"]
	e["special_cd"] = 10.0
	e["revives_left"] -= 1
	e["revive_fx"] = 1.6
	target_down["state"] = "FIGHT"
	target_down["panic"] = 0.0
	target_down["revive_fx"] = 2.0
	revived.revive(0.5)
	falls = falls.filter(func(f): return f["unit"] != revived)
	_log("¡HABILIDAD ESPECIAL! %s (Necromancer) revivió a %s con 50%% HP." % [caster.name, revived.name])
	if online:
		alerts.append("¡%s revivió a %s en combate!" % [caster.name, revived.name])
	return true

func _closest_progress(p: Vector2) -> float:
	var best = 0.0
	var best_d = INF
	var step = 10.0
	var prog = 0.0
	while prog <= _path_len:
		var d = pos_at(prog).distance_to(p)
		if d < best_d:
			best_d = d
			best = prog
		prog += step
	return best

func _manage_potions(e: Dictionary) -> void:
	var u: Unit = e["unit"]
	var ratio = float(u.current_hp) / u.max_hp
	if potions <= 0 or ratio <= 0.0:
		return
	var tier = u.get_tier_num()
	var use = false
	if _squad_has_tier(3):
		use = ratio < 0.35 # El Oficial Táctico gestiona las pociones del escuadrón
	elif tier >= 2 or u.get_trait_effect_total("tactical_iq_bonus") >= 20.0:
		use = ratio < 0.20
	elif ratio < 0.10 and not e["potion_used"]:
		e["potion_used"] = true
		use = randf() < 0.4 # La Tropa Ciega no usa pociones a tiempo
	if use:
		potions -= 1
		potions_used += 1
		u.heal(int(u.max_hp * 0.4))
		_log("%s bebe una poción de salud (+40%% HP)." % u.name)

func _update_hostile(e: Dictionary, dt: float) -> void:
	var u: Unit = e["unit"]
	if e["is_boss"]:
		e["aoe_cd"] -= dt
		if e["aoe_cd"] <= 0.0:
			var target = _nearest(e, "A")
			if target != null:
				e["aoe_cd"] = 5.0
				var predicted = _squad_has_tier(5)
				aoe_zones.append({
					"pos": target["pos"], "radius": 70.0,
					"timer": 2.0 if predicted else 1.2,
					"damage": u.atk * 1.6, "source": e, "predicted": predicted,
				})
				if predicted:
					_log("Mariscal Absoluto predice el ataque de área de %s." % u.name)
				else:
					_log("%s prepara un ataque de área." % u.name)
				if online and _squad_has_tier(3):
					alerts.append("¡ALERTA DE CRISIS! %s lanza ataque de área." % u.name)
	var target = _nearest(e, "A")
	if target != null and e["pos"].distance_to(target["pos"]) <= e["range"]:
		_try_attack(e, target, dt)
		return
	if e["cooldown"] > 0.0:
		e["cooldown"] -= dt
	if mode == "DEFENSE":
		e["progress"] += (25.0 + u.speed * 2.5) * dt
		e["pos"] = pos_at(e["progress"])
		if e["progress"] >= _path_len:
			var dmg = u.atk * (4.0 if e["is_boss"] else 2.0)
			gate_hp = maxf(0.0, gate_hp - dmg)
			e["state"] = "GONE"
			_log("%s golpea la puerta del Santuario (-%d). Puerta: %d/%d." % [u.name, dmg, gate_hp, gate_max])
			if online and not gate_alerted and gate_hp > 0.0 and gate_hp <= gate_max * 0.5 and _squad_has_tier(3):
				gate_alerted = true
				alerts.append("¡ALERTA DE CRISIS! La puerta del Santuario está al %d%%." % int(100.0 * gate_hp / gate_max))

func _try_attack(attacker: Dictionary, target, dt: float) -> void:
	if target == null:
		return
	attacker["cooldown"] -= dt
	if attacker["cooldown"] > 0.0:
		return
	var u: Unit = attacker["unit"]
	var react_mult = u.get_trait_effect_mult("reaction_time_mult")
	attacker["cooldown"] = maxf(0.4, (1.6 - u.speed * 0.04) * react_mult)
	var dmg = u.get_effective_atk() * randf_range(0.85, 1.15) * float(atk_mods.get(u, 1.0))
	if attacker["team"] == "A" and target["is_boss"] and _squad_has_tier(5):
		dmg *= 1.2
	_apply_damage(attacker, target, int(dmg))

func _apply_damage(attacker: Dictionary, target: Dictionary, raw: int) -> void:
	var tu: Unit = target["unit"]
	var au: Unit = attacker["unit"]
	if target["team"] == "A" and attacker["is_boss"] and _squad_has_tier(5):
		raw = maxi(1, int(raw * 0.65))
	if target["team"] == "A" and not target["is_tirano"]:
		var effective = maxi(1, raw - tu.get_effective_def())
		if effective >= tu.current_hp:
			var shield = _find_blood_shield(target)
			if shield != null:
				_log("¡ESCUDO DE SANGRE! %s intercepta el golpe fatal dirigido a %s." % [shield["unit"].name, tu.name])
				shield["unit"].current_hp = 0
				_on_ally_down(shield, au)
				return
	tu.take_damage(raw)
	if target["team"] == "A" and online and not target["is_tirano"] and not target["alerted"]:
		var threshold = 0.5 if _squad_has_tier(3) else 0.15
		if tu.current_hp > 0 and float(tu.current_hp) / tu.max_hp < threshold:
			target["alerted"] = true
			alerts.append("¡ALERTA DE CRISIS! %s está al %d%% de vida." % [tu.name, int(100.0 * tu.current_hp / tu.max_hp)])
	if tu.current_hp > 0:
		return
	if target["team"] == "A":
		if target["is_tirano"]:
			target["state"] = "GONE"
			tirano = null
			_log("El Tirano es expulsado del campo y regresa por el portal.")
		else:
			_on_ally_down(target, au)
	else:
		_on_hostile_down(target, attacker)

func _find_blood_shield(target: Dictionary):
	var tu: Unit = target["unit"]
	if tu.rarity_rank() < 2:
		return null
	var auto_general = _squad_has_tier(4) and tu.rarity_rank() >= 3
	if not blood_shield_armed and not auto_general:
		return null
	var candidates = active("A").filter(func(e): return e != target and e["unit"].rarity == "N")
	if candidates.is_empty():
		return null
	# Prioriza sacrificar la tropa N con menor LDR/valor táctico
	candidates.sort_custom(func(a, b): return a["unit"].ldr < b["unit"].ldr)
	if blood_shield_armed:
		blood_shield_armed = false
	else:
		_log("El General de Campo aplica un sacrificio calculado.")
	return candidates[0]

func _on_ally_down(e: Dictionary, killer: Unit) -> void:
	var u: Unit = e["unit"]
	e["state"] = "DOWN"
	var fate = resolve_fall.call(u, squad_units()) if resolve_fall.is_valid() else "SEVERE"
	falls.append({"unit": u, "fate": fate})
	var names = {"MILD": "herida leve", "SEVERE": "herida grave", "TRAUMA": "trauma mutilante", "PERMADEATH": "MUERTE PERMANENTE"}
	_log("%s cae ante %s: %s." % [u.name, killer.name if killer else "el enemigo", names.get(fate, fate)])

func _on_hostile_down(e: Dictionary, attacker: Dictionary) -> void:
	var u: Unit = e["unit"]
	var au: Unit = attacker["unit"]
	e["state"] = "DOWN"
	if e["is_tower"]:
		loot["aether"] += 15
		loot["herbs"] += 2
		_log("%s derribó %s." % [au.name, u.name])
	else:
		loot["aether"] += randi_range(5, 10)
		if randf() < 0.6:
			loot["fluid"] += 1
		_log("%s abatió a %s." % [au.name, u.name])
	if attacker["is_tirano"]:
		return
	if e["is_boss"]:
		boss_defeated = true
		_add_feat(au, "asestó el golpe final al Jefe de Zona %s" % u.name)
	elif u.rarity_rank() - au.rarity_rank() >= 2:
		_add_feat(au, "derribó a %s (%s)" % [u.name, u.rarity])

func _add_feat(u: Unit, text: String) -> void:
	if not feats.has(u):
		feats[u] = text

func _check_end() -> void:
	var allies = active("A")
	if mode == "DEFENSE":
		if gate_hp <= 0.0:
			_log("¡La puerta del Santuario ha caído!")
			_finish("DEFEAT")
			return
		if _wave_index >= _waves.size() and _spawn_queue.is_empty() and active("B").is_empty():
			_check_lone_survivor()
			for e in allies:
				if float(e["unit"].current_hp) / e["unit"].max_hp <= 0.15:
					_add_feat(e["unit"], "defendió la puerta del Santuario sin salud")
			loot["aether"] += 30
			_finish("VICTORY")
			return
	else:
		if boss_defeated or active("B").is_empty():
			if _squad_size >= 2 and allies.size() == 1:
				_add_feat(allies[0]["unit"], "sobrevivió solo contra la guarnición enemiga")
			loot["aether"] += 40
			loot["herbs"] += 3
			_finish("VICTORY")
			return
	if allies.is_empty() and (tirano == null):
		_finish("DEFEAT")
		return
	# Mariscal Absoluto: evacúa con el botín si la operación se vuelve insostenible
	if _squad_has_tier(5) and allies.size() <= maxi(1, int(_squad_size * 0.4)) and _squad_size > 1:
		evacuate("El Mariscal Absoluto ordena la evacuación con el botín asegurado.")

func _finish(p_result: String) -> void:
	finished = true
	result = p_result
	var names = {"VICTORY": "VICTORIA", "DEFEAT": "DERROTA", "EVACUATED": "EVACUACIÓN"}
	_log("Fin de la operación: %s." % names.get(p_result, p_result))
