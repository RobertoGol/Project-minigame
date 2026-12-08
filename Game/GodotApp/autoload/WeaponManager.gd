extends Node

## Боевой каталог с обратной совместимостью старых ID.
## Модификации, перезарядка, боеприпасы и статусы участвуют в бою.

signal weapon_changed(weapon_id: String)

const CATALOG = preload("res://core/WeaponCatalog.gd")
const WEAPONS: Dictionary = CATALOG.WEAPONS
const MODS: Dictionary = CATALOG.MODS
const LEGENDARY: Dictionary = CATALOG.LEGENDARY
const SLOT_NAMES: Dictionary = CATALOG.SLOT_NAMES

var current: String = "fists"
var owned: Array = ["fists"]
var installed_mods: Dictionary = {}
var legendary_effects: Dictionary = {}
var loaded_rounds: Dictionary = {}
var reload_remaining: float = 0.0
var _reloading_weapon: String = ""
var _cached_dmg: float = -1.0
var _cache_key: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var class_weapon := weapon_for_class(GameState.main_class_id)
	if owned.has(class_weapon): current = class_weapon

func _process(delta: float) -> void:
	if reload_remaining <= 0.0: return
	reload_remaining = maxf(0.0, reload_remaining - delta)
	if reload_remaining <= 0.0:
		var weapon_id := _reloading_weapon
		_reloading_weapon = ""
		if WEAPONS.has(weapon_id):
			loaded_rounds[weapon_id] = mini(magazine_capacity(weapon_id),
				int(GameState.inventory.get(String(WEAPONS[weapon_id].get("ammo", "ammo")), 0)))
			GameState.log_msg("Перезарядка завершена: %s (%d)." % [
				String(WEAPONS[weapon_id]["name"]), int(loaded_rounds.get(weapon_id, 0))])
			GameState.emit_signal("stats_updated")

func weapon_for_class(class_id: String) -> String:
	var preferred := {
		"guardian": "longsword", "assassin": "kukri", "samurai": "katana",
		"monk": "monk_gauntlets", "sorcerer": "sorcerer_orb", "summoner": "summoner_staff",
		"enchanter": "enchanter_wand", "cleric": "cleric_mace", "druid": "druid_sickle",
		"bard": "bard_lute", "ranger": "bow", "kannagi": "shrine_bow",
		"swashbuckler": "swashbuckler_rapier", "alchemist": "alchemist_flask",
		"scribe": "staff", "soldier": "rifle",
	}
	return String(preferred.get(class_id, "fists"))

func has_weapon(id: String) -> bool:
	return owned.has(id)

func equip(id: String) -> bool:
	if not WEAPONS.has(id) or not owned.has(id):
		GameState.log_msg("Этого оружия у вас нет — изготовьте его.")
		return false
	current = id
	if magazine_capacity(id) > 0 and not loaded_rounds.has(id):
		loaded_rounds[id] = mini(magazine_capacity(id), int(GameState.inventory.get(String(WEAPONS[id].get("ammo", "ammo")), 0)))
	_invalidate()
	GameState.log_msg("Оружие: %s." % String(WEAPONS[id]["name"]))
	AudioDirector.play("ui")
	weapon_changed.emit(id)
	return true

func can_craft(id: String) -> bool:
	if not WEAPONS.has(id) or owned.has(id): return false
	var data: Dictionary = WEAPONS[id]
	if not GameState.has_items(data.get("cost", {})): return false
	var recipe: Dictionary = data.get("craft", {})
	if not recipe.is_empty():
		if int(GameState.equipment.get("craft_level", 1)) < int(recipe.get("level", 1)): return false
		if int(GameState.inventory.get(String(recipe.get("item", "scrap")), 0)) < int(recipe.get("count", 0)): return false
	return true

func buy(id: String) -> bool:
	if not WEAPONS.has(id) or owned.has(id): return false
	if not can_craft(id):
		GameState.log_msg("Не хватает материалов или уровня кравта на «%s»." % String(WEAPONS[id]["name"]))
		return false
	var data: Dictionary = WEAPONS[id]
	if not GameState.spend_items(data.get("cost", {})): return false
	var recipe: Dictionary = data.get("craft", {})
	if not recipe.is_empty():
		GameState.take_item(String(recipe.get("item", "scrap")), int(recipe.get("count", 0)))
	owned.append(id)
	GameState.log_msg("Изготовлено оружие: %s." % String(data["name"]))
	ChronicleManager.log_event("first_weapon", "Изготовлено оружие.")
	return equip(id)

func install_mod(mod_id: String) -> bool:
	if not MODS.has(mod_id): return false
	var data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	var mod: Dictionary = MODS[mod_id]
	var slot := String(mod["slot"])
	if not (data.get("slots", []) as Array).has(slot):
		GameState.log_msg("Для этого оружия слот «%s» недоступен." % SLOT_NAMES.get(slot, slot))
		return false
	var loadout: Dictionary = installed_mods.get(current, {})
	if String(loadout.get(slot, "")) == mod_id: return false
	if not GameState.has_items(mod.get("cost", {})):
		GameState.log_msg("Не хватает деталей для модификации.")
		return false
	if not GameState.spend_items(mod.get("cost", {})): return false
	loadout[slot] = mod_id
	installed_mods[current] = loadout
	if magazine_capacity(current) > 0:
		loaded_rounds[current] = mini(ammo_in_magazine(current), magazine_capacity(current))
	_invalidate()
	GameState.log_msg("Установлено: %s." % String(mod["name"]))
	weapon_changed.emit(current)
	return true

func clear_mod(slot: String) -> void:
	var loadout: Dictionary = installed_mods.get(current, {})
	loadout.erase(slot)
	installed_mods[current] = loadout
	if magazine_capacity(current) > 0:
		loaded_rounds[current] = mini(ammo_in_magazine(current), magazine_capacity(current))
	_invalidate()
	weapon_changed.emit(current)

func set_legendary(effect_id: String) -> bool:
	if effect_id != "" and not LEGENDARY.has(effect_id): return false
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
	var result := {"dmg": 1.0, "rate": 1.0, "range": 1.0, "spread": 0.0, "recoil": 0.0,
		"pierce": 0.0, "crit": 0.0, "capacity": 0.0, "reload": 0.0,
		"damage_type": "", "slow": 0.0, "burn": 0.0, "aoe": 0.0, "chain": 0.0}
	var loadout: Dictionary = installed_mods.get(weapon_id, {})
	for slot in loadout:
		var mod: Dictionary = MODS.get(String(loadout[slot]), {})
		var mods: Dictionary = mod.get("mods", {})
		for key in ["dmg", "rate", "range"]:
			if mods.has(key): result[key] = float(result[key]) * float(mods[key])
		for key in ["spread", "recoil", "pierce", "crit", "capacity", "reload",
				"slow", "burn", "aoe", "chain"]:
			if mods.has(key): result[key] = float(result[key]) + float(mods[key])
		if mods.has("damage_type"): result["damage_type"] = String(mods["damage_type"])
	var weapon_data: Dictionary = WEAPONS.get(weapon_id, {})
	for key in ["burn", "slow", "aoe", "chain"]:
		if weapon_data.has(key): result[key] = float(result[key]) + float(weapon_data[key])
	var effect_id := String(legendary_effects.get(weapon_id, ""))
	if LEGENDARY.has(effect_id):
		var effect: Dictionary = LEGENDARY[effect_id]
		if effect.has("rate"): result["rate"] = float(result["rate"]) * float(effect["rate"])
		if effect.has("crit"): result["crit"] = float(result["crit"]) + float(effect["crit"])
		if effect.has("pierce"): result["pierce"] = float(result["pierce"]) + float(effect["pierce"])
		if effect.has("aoe_bonus"): result["aoe"] = float(result["aoe"]) + float(effect["aoe_bonus"])
	return result

func damage() -> float:
	var hp_band := int(GameState.hp / 5.0) if String(legendary_effects.get(current, "")) == "bloodied" else 0
	var key := "%s|%d|%s|%s|%s|%d" % [current, int(GameState.equipment.get("weapon_lvl", 1)),
		GameState.profession, str(installed_mods.get(current, {})), str(legendary_effects.get(current, "")), hp_band]
	if key == _cache_key and _cached_dmg >= 0.0: return _cached_dmg
	var data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	var mods := _mod_stats(current)
	var dmg := float(data.get("dmg", 7.0)) * float(mods["dmg"])
	dmg += float(GameState.equipment.get("weapon_lvl", 1) - 1) * 3.5
	if String(data.get("class", "")) == GameState.main_class_id: dmg *= 1.2
	var effect_id := String(legendary_effects.get(current, ""))
	if effect_id == "bloodied" and GameState.max_hp > 0.0:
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

## Spread and recoil tune long-range hit quality; they gently alter damage falloff
## rather than making a target roll an opaque random miss.
func accuracy_mult(distance: float) -> float:
	if self.range() <= 6.0:
		return 1.0
	var mods := _mod_stats(current)
	var weapon_data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	var effective_spread := clampf(0.10 + float(weapon_data.get("spread", 0.0))
		+ float(mods["spread"]) + float(mods["recoil"]) * 0.1, 0.01, 0.5)
	var distance_factor := clampf(distance / maxf(1.0, self.range()), 0.0, 1.0)
	return clampf(1.0 - effective_spread * distance_factor, 0.55, 1.0)

func ammo_kind() -> String:
	return String(WEAPONS.get(current, WEAPONS["fists"]).get("ammo", ""))

func magazine_capacity(weapon_id: String = "") -> int:
	var wid := current if weapon_id == "" else weapon_id
	var data: Dictionary = WEAPONS.get(wid, WEAPONS["fists"])
	var capacity := int(data.get("mag", 0)) + int(round(float(_mod_stats(wid)["capacity"])))
	var effect_id := String(legendary_effects.get(wid, ""))
	if LEGENDARY.has(effect_id): capacity = int(round(float(capacity) * float(LEGENDARY[effect_id].get("capacity_mul", 1))))
	return maxi(0, capacity)

func ammo_in_magazine(weapon_id: String = "") -> int:
	var wid := current if weapon_id == "" else weapon_id
	if not loaded_rounds.has(wid):
		loaded_rounds[wid] = mini(magazine_capacity(wid), int(GameState.inventory.get(String(WEAPONS.get(wid, {}).get("ammo", "ammo")), 0)))
	return int(loaded_rounds[wid])

func reload() -> bool:
	var kind := ammo_kind()
	if kind not in ["ammo", "arrow"] or reload_remaining > 0.0: return false
	var capacity := magazine_capacity()
	if capacity <= 0 or ammo_in_magazine() >= capacity: return false
	if int(GameState.inventory.get(kind, 0)) <= 0:
		GameState.log_msg("Нет боеприпасов для перезарядки.")
		return false
	var data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	var base_time := maxf(0.1, float(data.get("reload", 1.0)) + float(_mod_stats(current)["reload"]))
	if String(legendary_effects.get(current, "")) == "quad": base_time *= 1.35
	reload_remaining = base_time
	_reloading_weapon = current
	GameState.log_msg("Перезарядка: %.1f сек." % base_time)
	return true

func can_fire() -> bool:
	match ammo_kind():
		"ammo", "arrow":
			if int(GameState.inventory.get(ammo_kind(), 0)) <= 0:
				GameState.log_msg("Нет боеприпасов.")
				return false
			if reload_remaining > 0.0 and _reloading_weapon == current: return false
			if magazine_capacity() > 0 and ammo_in_magazine() <= 0:
				reload()
				return false
			return true
		"mp": return GameState.mp >= 4.0
	return true

func spend_shot() -> void:
	match ammo_kind():
		"ammo", "arrow":
			GameState.inventory[ammo_kind()] = maxi(0, int(GameState.inventory.get(ammo_kind(), 0)) - 1)
			if magazine_capacity() > 0: loaded_rounds[current] = maxi(0, ammo_in_magazine() - 1)
			GameState.emit_signal("stats_updated")
		"mp": GameState.mp = maxf(0.0, GameState.mp - 4.0)

func damage_type() -> String:
	var override_type := String(_mod_stats(current)["damage_type"])
	if override_type != "": return override_type
	return String(WEAPONS.get(current, WEAPONS["fists"]).get("damage_type", "physical"))

func current_aoe_radius() -> float:
	return maxf(0.0, float(_mod_stats(current)["aoe"]))

func current_chain_count() -> int:
	return maxi(0, int(round(float(_mod_stats(current)["chain"]))))

func apply_hit_status(target: Node) -> void:
	if not is_instance_valid(target): return
	var mods := _mod_stats(current)
	if float(mods["burn"]) > 0.0 and target.has_method("apply_burn"):
		target.apply_burn(maxf(1.0, damage() * float(mods["burn"])), 3.0)
	if float(mods["slow"]) > 0.0 and target.has_method("apply_slow"):
		target.apply_slow(1.0 - clampf(float(mods["slow"]), 0.0, 0.75), 3.0)

func target_damage_mult(target: Node) -> float:
	var effect_id := String(legendary_effects.get(current, ""))
	var multiplier := 1.0
	match effect_id:
		"two_shot": multiplier *= 1.5 # Аппроксимация второго попадания одной цели.
		"explosive": multiplier *= 1.18
		"anti_armor": multiplier *= 1.25
		"instigating":
			var hp_value := float(target.get("hp")) if target.get("hp") != null else 0.0
			var max_value := float(target.get("max_hp")) if target.get("max_hp") != null else 0.0
			if max_value > 0.0 and hp_value >= max_value: multiplier *= 1.0 + float(LEGENDARY[effect_id]["full_hp_bonus"])
	var mod_stats := _mod_stats(current)
	multiplier *= 1.0 + clampf(float(mod_stats["pierce"]), 0.0, 0.75) * 0.35
	var crit_chance := float(mod_stats["crit"])
	if crit_chance > 0.0 and randf() < clampf(crit_chance, 0.0, 0.75): multiplier *= 1.5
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
	return {"current": current, "owned": owned.duplicate(true), "installed_mods": installed_mods.duplicate(true),
		"legendary_effects": legendary_effects.duplicate(true), "loaded_rounds": loaded_rounds.duplicate(true)}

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
	loaded_rounds = {}
	var saved_rounds = data.get("loaded_rounds", {})
	if saved_rounds is Dictionary:
		for weapon_id in saved_rounds:
			var wid := String(weapon_id)
			if WEAPONS.has(wid) and magazine_capacity(wid) > 0:
				loaded_rounds[wid] = clampi(int(saved_rounds[weapon_id]), 0, magazine_capacity(wid))
	reload_remaining = 0.0
	_reloading_weapon = ""
	_invalidate()
	weapon_changed.emit(current)

func reset() -> void:
	current = "fists"
	owned = ["fists"]
	installed_mods.clear()
	legendary_effects.clear()
	loaded_rounds.clear()
	reload_remaining = 0.0
	_reloading_weapon = ""
	_invalidate()
	weapon_changed.emit(current)
