class_name CombatSystem
extends RefCounted

signal attack_occurred(action_info: Dictionary)
signal unit_fallen(unit: Unit, fate: String)
signal combat_finished(winner: String, details: Dictionary)

# false = Modo Offline (0% permadeath), true = Modo Online (100% permadeath)
var permadeath_enabled: bool = false

func simulate_round(squad_a: Array, squad_b: Array) -> Dictionary:
	var active_a = squad_a.filter(func(u): return u.is_combat_ready())
	var active_b = squad_b.filter(func(u): return u.is_combat_ready())
	
	if active_a.is_empty() or active_b.is_empty():
		return {"finished": true, "winner": "Ninguno", "log": []}
	
	# Ordenar por velocidad
	var all_units = []
	for u in active_a:
		all_units.append({"unit": u, "team": "A"})
	for u in active_b:
		all_units.append({"unit": u, "team": "B"})
	
	all_units.sort_custom(func(x, y): return x["unit"].speed > y["unit"].speed)
	
	var round_logs: Array = []
	
	for participant in all_units:
		var attacker: Unit = participant["unit"]
		var team: String = participant["team"]
		
		if not attacker.is_combat_ready():
			continue
			
		var opponents = active_b if team == "A" else active_a
		var valid_opponents = opponents.filter(func(u): return u.is_combat_ready())
		
		if valid_opponents.is_empty():
			break
			
		var defender: Unit = valid_opponents[randi() % valid_opponents.size()]
		var raw_dmg = int(attacker.get_effective_atk() * randf_range(0.85, 1.15))
		var dealt = defender.take_damage(raw_dmg)
		
		var log_entry = {
			"attacker": attacker.name,
			"attacker_ref": attacker,
			"team": team,
			"defender": defender.name,
			"defender_ref": defender,
			"damage": dealt,
			"defender_hp": defender.current_hp,
			"fatal": false,
			"fate": ""
		}
		
		if defender.current_hp == 0:
			log_entry["fatal"] = true
			var defender_squad = squad_b if team == "A" else squad_a
			var fate = _resolve_fatality(defender, team == "B", defender_squad)
			log_entry["fate"] = fate
			unit_fallen.emit(defender, fate)
			
		round_logs.append(log_entry)
		attack_occurred.emit(log_entry)
	
	var remaining_a = squad_a.filter(func(u): return u.is_combat_ready()).size()
	var remaining_b = squad_b.filter(func(u): return u.is_combat_ready()).size()
	
	var finished = (remaining_a == 0 or remaining_b == 0)
	var winner = "En curso"
	if finished:
		if remaining_a > 0 and remaining_b == 0:
			winner = "Tu Escuadra"
		elif remaining_b > 0 and remaining_a == 0:
			winner = "Hostiles"
		else:
			winner = "Empate"
	
	var result = {
		"finished": finished,
		"winner": winner,
		"remaining_a": remaining_a,
		"remaining_b": remaining_b,
		"log": round_logs
	}
	
	if finished:
		combat_finished.emit(winner, result)
		
	return result

# Devuelve: MILD, SEVERE, TRAUMA, PERMADEATH o DEFEATED (hostiles)
func _resolve_fatality(unit: Unit, is_ally: bool, own_squad: Array) -> String:
	if not is_ally:
		unit.mark_dead()
		return "DEFEATED"
	
	if permadeath_enabled:
		# Un Mariscal Absoluto (LDR 90+) en la escuadra elimina el riesgo de permadeath
		var has_marshal = own_squad.any(func(u): return u.status != "DEAD" and u.ldr >= 90)
		if not has_marshal:
			unit.mark_dead()
			return "PERMADEATH"
	
	var roll = randf()
	if roll < 0.40:
		unit.apply_mild_injury()
		return "MILD"
	elif roll < 0.85:
		unit.mark_incapacitated("SEVERE")
		return "SEVERE"
	unit.mark_incapacitated("TRAUMA")
	return "TRAUMA"
