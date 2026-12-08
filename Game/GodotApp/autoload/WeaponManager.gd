extends Node

## Боевой каталог с обратно совместимыми ID для старых сохранений.
## Моды по точкам крепления (FO76/FO4) влияют на реальные параметры удара.
## Ветка Elder Tale использует те же слоты для рун/улучшений и классовый кравт.

signal weapon_changed(weapon_id: String)

const CATALOG = preload("res://core/WeaponCatalog.gd")
const WEAPONS: Dictionary = CATALOG.WEAPONS
const MODS: Dictionary = CATALOG.MODS
const LEGENDARY: Dictionary = CATALOG.LEGENDARY
const SLOT_NAMES: Dictionary = CATALOG.SLOT_NAMES

var current: String = "fists"
var owned: Array = ["fists"]
## {weapon_id: {slot: mod_id}}; сохраняется отдельно от инвентаря.
var installed_mods: Dictionary = {}
## {weapon_id: legendary_id}; отдельный слот эффекта.
var legendary_effects: Dictionary = {}
var _cached_dmg: float = -1.0
var _cache_key: String = ""

func _ready() -> void:
	var class_weapon := weapon_for_class(GameState.main_class_id)
	if owned.has(class_weapon):
		current = class_weapon

func weapon_for_class(class_id: String) -> String:
	var preferred := {
		"guardian": "longsword", "assassin": "kukri", "samurai": "katana",
		"monk": "monk_gauntlets", "sorcerer": "sorcerer_orb", "summoner": "summoner_staff",
		"enchanter": "enchanter_wand", "cleric": "cleric_mace", "druid": "druid_sickle",
		"bard": "bard_lute", "ranger": "bow", "kannagi": "shrine_bow",
		"alchemist": "alchemist_flask", "scribe": "staff", "soldier": "rifle",
	}
	return String(preferred.get(class_id, "fists"))

func has_weapon(id: String) -> bool:
	return owned.has(id)

func equip(id: String) -> bool:
	if not WEAPONS.has(id) or not owned.has(id):
		GameState.log_msg("Этого оружия у вас нет — изготовьте его.")
		return false
	current = id
	_invalidate()
	GameState.log_msg("Оружие: %s." % String(WEAPONS[id]["name"]))
	AudioDirector.play("ui")
	weapon_changed.emit(id)
	return true

func can_craft(id: String) -> bool:
	if not WEAPONS.has(id) or owned.has(id):
		return false
	var data: Dictionary = WEAPONS[id]
	if not GameState.has_items(data.get("cost", {})):
		return false
	var recipe: Dictionary = data.get("craft", {})
	if not recipe.is_empty():
		if int(GameState.equipment.get("craft_level", 1)) < int(recipe.get("level", 1)):
			return false
		if int(GameState.inventory.get(String(recipe.get("item", "scrap")), 0)) < int(recipe.get("count", 0)):
			return false
	return true

func buy(id: String) -> bool:
	if not WEAPONS.has(id) or owned.has(id):
		return false
	if not can_craft(id):
		GameState.log_msg("Не хватает материалов или уровня кравта на «%s»." % String(WEAPONS[id]["name"]))
		return false
	var data: Dictionary = WEAPONS[id]
	if not GameState.spend_items(data.get("cost", {})):
		return false
	var recipe: Dictionary = data.get("craft", {})
	if not recipe.is_empty():
		GameState.take_item(String(recipe.get("item", "scrap")), int(recipe.get("count", 0)))
	owned.append(id)
	GameState.log_msg("Изготовлено оружие: %s." % String(data["name"]))
	ChronicleManager.log_event("first_weapon", "Изготовлено оружие.")
	return equip(id)

func install_mod(mod_id: String) -> bool:
	if not MODS.has(mod_id):
		return false
	var data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	var mod: Dictionary = MODS[mod_id]
	var slot := String(mod["slot"])
	if not (data.get("slots", []) as Array).has(slot):
		GameState.log_msg("Для этого оружия слот «%s» недоступен." % SLOT_NAMES.get(slot, slot))
		return false
	var loadout: Dictionary = installed_mods.get(current, {})
	if String(loadout.get(slot, "")) == mod_id:
		return false
	if not GameState.has_items(mod.get("cost", {})):
		GameState.log_msg("Не хватает деталей для модификации.")
		return false
	if not GameState.spend_items(mod.get("cost", {})):
		return false
	loadout[slot] = mod_id
	installed_mods[current] = loadout
	_invalidate()
	GameState.log_msg("Установлено: %s." % String(mod["name"]))
	weapon_changed.emit(current)
	return true

func clear_mod(slot: String) -> void:
	var loadout: Dictionary = installed_mods.get(current, {})
	loadout.erase(slot)
	installed_mods[current] = loadout
	_invalidate()
	weapon_changed.emit(current)

func set_legendary(effect_id: String) -> bool:
	if effect_id != "" and not LEGENDARY.has(effect_id):
		return false
	if not bool(WEAPONS.get(current, {}).get("legendary", false)):
		GameState.log_msg("Легендарный эффект доступен только редкому оружию.")
		return false
	if effect_id == "":
		legendary_effects.erase(current)
	else:
		if not GameState.spend_items({"artifact": 1}):
			GameState.log_msg("Для легендарной настройки нужен артефакт.")
			return false
		legendary_effects[current] = effect_id
	_invalidate()
	weapon_changed.emit(current)
	return true

func installed_mod_name(weapon_id: String, slot: String) -> String:
	var id := String(installed_mods.get(weapon_id, {}).get(slot, ""))
	return String(MODS.get(id, {}).get("name", "Нет"))

func current_mods() -> Dictionary:
	return installed_mods.get(current, {}).duplicate()

func _invalidate() -> void:
	_cached_dmg = -1.0
	_cache_key = ""

func _mod_stats(weapon_id: String) -> Dictionary:
	var result := {"dmg": 1.0, "rate": 1.0, "range": 1.0, "spread": 0.0,
		"pierce": 0.0, "crit": 0.0, "capacity": 0, "damage_type": ""}
	var loadout: Dictionary = installed_mods.get(weapon_id, {})
	for slot in loadout:
		var m: Dictionary = MODS.get(String(loadout[slot]), {})
		var mods: Dictionary = m.get("mods", {})
		for key in ["dmg", "rate", "range"]:
			if mods.has(key): result[key] = float(result[key]) * float(mods[key])
		for key in ["spread", "pierce", "crit", "capacity"]:
			if mods.has(key): result[key] = float(result[key]) + float(mods[key])
		if mods.has("damage_type"):
			result["damage_type"] = String(mods["damage_type"])
	var legendary_id := String(legendary_effects.get(weapon_id, ""))
	if LEGENDARY.has(legendary_id):
		var effect: Dictionary = LEGENDARY[legendary_id]
		if effect.has("rate"): result["rate"] = float(result["rate"]) * float(effect["rate"])
		if effect.has("crit"): result["crit"] = float(result["crit"]) + float(effect["crit"])
		if effect.has("pierce"): result["pierce"] = float(result["pierce"]) + float(effect["pierce"])
	return result

func damage() -> float:
	var hp_band := int(GameState.hp / 5.0) if String(legendary_effects.get(current, "")) == "bloodied" else 0
	var key := "%s|%d|%s|%s|%s|%d" % [current, int(GameState.equipment.get("weapon_lvl", 1)),
		GameState.profession, str(installed_mods.get(current, {})), str(legendary_effects.get(current, "")), hp_band]
	if key == _cache_key and _cached_dmg >= 0.0:
		return _cached_dmg
	var data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	var mods := _mod_stats(current)
	var dmg := float(data.get("dmg", 7.0)) * float(mods["dmg"])
	dmg += float(GameState.equipment.get("weapon_lvl", 1) - 1) * 3.5
	if String(data.get("class", "")) == GameState.main_class_id:
		dmg *= 1.2
	var effect_id := String(legendary_effects.get(current, ""))
	if effect_id == "bloodied" and GameState.max_hp > 0:
		dmg *= 1.0 + float(LEGENDARY[effect_id]["low_hp_bonus"]) * (1.0 - float(GameState.hp) / float(GameState.max_hp))
	_cached_dmg = dmg
	_cache_key = key
	return dmg

func attack_rate() -> float:
	var data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	return float(data.get("rate", 0.55)) / maxf(0.05, float(_mod_stats(current)["rate"]))

func range() -> float:
	var data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	return float(data.get("range", 2.2)) * float(_mod_stats(current)["range"])

func ammo_kind() -> String:
	return String(WEAPONS.get(current, WEAPONS["fists"]).get("ammo", ""))

func can_fire() -> bool:
	match ammo_kind():
		"ammo", "arrow":
			return int(GameState.inventory.get(ammo_kind(), 0)) > 0
		"mp":
			return GameState.mp >= 4.0
	return true

func spend_shot() -> void:
	match ammo_kind():
		"ammo", "arrow":
			GameState.inventory[ammo_kind()] = maxi(0, int(GameState.inventory.get(ammo_kind(), 0)) - 1)
			GameState.emit_signal("stats_updated")
		"mp":
			GameState.mp = maxf(0.0, GameState.mp - 4.0)

func damage_type() -> String:
	var override_type := String(_mod_stats(current)["damage_type"])
	if override_type != "": return override_type
	return String(WEAPONS.get(current, WEAPONS["fists"]).get("damage_type", "physical"))

func target_damage_mult(target: Node) -> float:
	var effect_id := String(legendary_effects.get(current, ""))
	var multiplier := 1.0
	match effect_id:
		"two_shot": multiplier *= 1.5
		"explosive": multiplier *= 1.18
		"anti_armor": multiplier *= 1.25
		"instigating":
			var hp_value := float(target.get("hp")) if target.get("hp") != null else 0.0
			var max_value := float(target.get("max_hp")) if target.get("max_hp") != null else 0.0
			if max_value > 0.0 and hp_value >= max_value: multiplier *= 1.0 + float(LEGENDARY[effect_id]["full_hp_bonus"])
	var crit_chance := float(_mod_stats(current)["crit"])
	if LEGENDARY.has(effect_id):
		crit_chance += float(LEGENDARY[effect_id].get("crit", 0.0))
	if crit_chance > 0.0 and randf() < clampf(crit_chance, 0.0, 0.75):
		multiplier *= 1.5
	return multiplier

func on_hit(damage_amount: float) -> void:
	var effect_id := String(legendary_effects.get(current, ""))
	if effect_id == "vampire":
		GameState.hp = minf(GameState.max_hp, GameState.hp + damage_amount * float(LEGENDARY[effect_id]["lifesteal"]))
		GameState.emit_signal("stats_updated")

func current_name() -> String:
	return String(WEAPONS.get(current, WEAPONS["fists"]).get("name", "Кулаки"))

func current_archetype() -> String:
	return String(WEAPONS.get(current, WEAPONS["fists"]).get("archetype", "melee"))

func to_dict() -> Dictionary:
	return {"current": current, "owned": owned.duplicate(true),
		"installed_mods": installed_mods.duplicate(true), "legendary_effects": legendary_effects.duplicate(true)}

func from_dict(data: Dictionary) -> void:
	current = String(data.get("current", "fists"))
	owned = ["fists"]
	var list = data.get("owned", ["fists"])
	if list is Array:
		for raw_id in list:
			var id := String(raw_id)
			if WEAPONS.has(id) and not owned.has(id): owned.append(id)
	if not owned.has(current): current = "fists"
	installed_mods = {}
	var saved_mods = data.get("installed_mods", {})
	if saved_mods is Dictionary:
		for weapon_id in saved_mods:
			if WEAPONS.has(String(weapon_id)) and saved_mods[weapon_id] is Dictionary:
				var valid: Dictionary = {}
				for slot in saved_mods[weapon_id]:
					var mod_id := String(saved_mods[weapon_id][slot])
					if MODS.has(mod_id) and String(MODS[mod_id]["slot"]) == String(slot): valid[String(slot)] = mod_id
				installed_mods[String(weapon_id)] = valid
		legendary_effects = {}
		var saved_effects = data.get("legendary_effects", {})
		if saved_effects is Dictionary:
			for weapon_id in saved_effects:
				var effect_id := String(saved_effects[weapon_id])
				if WEAPONS.has(String(weapon_id)) and WEAPONS[String(weapon_id)].get("legendary", false) and LEGENDARY.has(effect_id):
					legendary_effects[String(weapon_id)] = effect_id
	_invalidate()
	weapon_changed.emit(current)

func reset() -> void:
	current = "fists"
	owned = ["fists"]
	installed_mods.clear()
	legendary_effects.clear()
	_invalidate()
	weapon_changed.emit(current)
