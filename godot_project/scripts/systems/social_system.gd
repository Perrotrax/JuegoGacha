class_name SocialSystem
extends RefCounted

# Relaciones dinámicas entre los pobladores del Santuario (sección 5.3 del PDF)

const FRIEND_THRESHOLD: int = 40
const ROMANCE_THRESHOLD: int = 75
const RIVAL_THRESHOLD: int = -40

var relations: Dictionary = {} # "idA|idB" -> {"affinity": int, "type": String}

func _key(a: Unit, b: Unit) -> String:
	return "%s|%s" % [a.id, b.id] if a.id < b.id else "%s|%s" % [b.id, a.id]

func get_relation(a: Unit, b: Unit) -> Dictionary:
	return relations.get(_key(a, b), {"affinity": 0, "type": "NEUTRAL"})

func get_type(a: Unit, b: Unit) -> String:
	return get_relation(a, b)["type"]

# Devuelve texto si el encuentro genera un evento para la Bitácora
func interact(a: Unit, b: Unit, workshop_supervised: bool = false) -> String:
	var key = _key(a, b)
	var rel: Dictionary = relations.get(key, {"affinity": 0, "type": "NEUTRAL"}).duplicate()
	var old_type: String = rel["type"]
	var event_text = ""
	var roll = randf()
	var workshop_clash = 0.10 if workshop_supervised else 0.35
	if a.assignment == b.assignment and a.assignment == "WORKSHOP" and roll < workshop_clash:
		rel["affinity"] -= randi_range(8, 15)
		event_text = "%s y %s discutieron en el taller por las herramientas." % [a.name, b.name]
	elif roll < 0.25:
		rel["affinity"] -= randi_range(5, 12)
		event_text = "%s y %s tuvieron una discusión en la taberna." % [a.name, b.name]
	else:
		rel["affinity"] += randi_range(5, 12)
		if randf() < 0.3:
			event_text = "%s y %s compartieron una comida en la taberna." % [a.name, b.name]
	rel["affinity"] = clampi(rel["affinity"], -100, 100)
	
	if rel["affinity"] >= ROMANCE_THRESHOLD and old_type != "ROMANCE" and randf() < 0.3:
		rel["type"] = "ROMANCE"
	elif rel["affinity"] >= FRIEND_THRESHOLD and old_type in ["NEUTRAL", "RIVAL"]:
		rel["type"] = "FRIEND"
	elif rel["affinity"] <= RIVAL_THRESHOLD and old_type != "RIVAL":
		rel["type"] = "RIVAL"
	elif rel["affinity"] > RIVAL_THRESHOLD and rel["affinity"] < FRIEND_THRESHOLD and old_type in ["FRIEND", "RIVAL"]:
		rel["type"] = "NEUTRAL"
	relations[key] = rel
	
	if rel["type"] != old_type:
		match rel["type"]:
			"ROMANCE":
				event_text = "¡%s y %s iniciaron un romance!" % [a.name, b.name]
			"FRIEND":
				event_text = "%s y %s se hicieron amigos." % [a.name, b.name]
			"RIVAL":
				event_text = "%s y %s ahora son rivales." % [a.name, b.name]
			"NEUTRAL":
				event_text = "La relación entre %s y %s se enfrió." % [a.name, b.name]
	return event_text

# Bonificador de moral en combate según los vínculos dentro de la escuadra
func get_squad_modifier(unit: Unit, squad: Array) -> float:
	var mod = 1.0
	for other in squad:
		if other == unit:
			continue
		match get_type(unit, other):
			"FRIEND":
				mod += 0.05
			"ROMANCE":
				mod += 0.10
			"RIVAL":
				mod -= 0.05
	return mod

func describe(unit: Unit, roster: Array) -> Array:
	var lines = []
	var names = {"FRIEND": "Amistad", "ROMANCE": "Romance", "RIVAL": "Rivalidad"}
	for other in roster:
		if other == unit or not other.is_alive():
			continue
		var t = get_type(unit, other)
		if names.has(t):
			lines.append("%s con %s" % [names[t], other.name])
	return lines

func on_death(unit: Unit, roster: Array) -> Array:
	var affected = []
	for other in roster:
		if other != unit and other.is_alive() and get_type(unit, other) in ["FRIEND", "ROMANCE"]:
			var decay_mult = maxf(0.2, 1.0 - other.get_trait_effect_total("morale_decay_reduction"))
			other.morale = maxf(0.0, other.morale - 25.0 * decay_mult)
			affected.append(other)
	return affected
