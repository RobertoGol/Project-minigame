extends Node

## Цепочка контрактов гильдии «Акиба» (Log Horizon).
##
## Каждое задание считает события одного типа:
##   kills, builds, crafts, waves, artifacts, boss, interaction:<npc>, event:<id>.
## Обучающая цепочка Vault 76 запускается отдельно при первом входе в зону;
## События присылают сами системы (Enemy, CampBuilder, Workbench,
## WorldDirector, RadiationAnomaly) — QuestManager ничего не опрашивает.
##
## Награды: опыт/крышки/предметы, а также репутация фракции. Задание
## открывает следующее по цепочке (поле "next").

signal quest_updated
signal quest_completed(id: String)
signal quest_started(id: String)

const EXPLORATION_QUEST_IDS := ["survey_gate", "survey_overlook", "survey_park", "survey_road"]

const ZONE_TITLES := {
	"vault_start": "Убежище 76",
	"camp": "Лагерь",
	"ruins": "Руины",
	"gate": "Врата Акибы",
	"overlook": "Смотровая арка",
	"park": "Старый парк",
	"road": "Развилка 76",
}

const QUESTS := {
	"vault_meet_guard": {
		"title": "Сигнал Responders",
		"desc": "Поговорите со стражем у выхода из Убежища 76.",
		"counter": "interaction:guard", "goal": 1,
		"zone": "vault_start", "target": "npc:guard", "waypoint": [3.0, -3.0],
		"reward": {"xp": 25, "gold": 10},
		"rep": ["vault76", 10],
		"next": "vault_find_supplies",
	},
	"vault_find_supplies": {
		"title": "Полевые припасы",
		"desc": "Обыщите контейнер снабжения в поселении Responders.",
		"counter": "event:supply_cache", "goal": 1,
		"zone": "vault_start", "target": "event:supply_cache", "waypoint": [14.0, 38.0],
		"reward": {"xp": 35, "scrap": 5},
		"rep": ["vault76", 10],
		"next": "vault_craft_ammo",
	},
	"vault_craft_ammo": {
		"title": "Подготовка к дороге",
		"desc": "Изготовьте любой предмет на верстаке поселения.",
		"counter": "crafts", "goal": 1,
		"zone": "vault_start", "target": "workbench", "waypoint": [0.0, 40.0],
		"reward": {"xp": 45, "ammo": 12},
		"rep": ["vault76", 15],
		"next": "",
	},
	"first_blood": {
		"title": "Первые шаги",
		"desc": "Уничтожьте 3 мутантов в окрестностях лагеря.",
		"counter": "kills", "goal": 3,
		"zone": "camp", "target": "nearest_enemy", "waypoint": [0.0, 0.0],
		"reward": {"xp": 60, "gold": 30},
		"rep": ["vault76", 20],
		"next": "build_camp",
	},
	"build_camp": {
		"title": "Обустройство",
		"desc": "Постройте 2 объекта C.A.M.P. (баррикада, турель, очиститель или прожектор).",
		"counter": "builds", "goal": 2,
		"zone": "camp", "target": "camp_builder", "waypoint": [0.0, 0.0],
		"reward": {"xp": 80, "gold": 40, "scrap": 10},
		"rep": ["vault76", 25],
		"next": "craft_gear",
	},
	"craft_gear": {
		"title": "Снаряжение",
		"desc": "Создайте 2 предмета на верстаке.",
		"counter": "crafts", "goal": 2,
		"zone": "camp", "target": "workbench", "waypoint": [4.2, 3.2],
		"reward": {"xp": 90, "gold": 35, "stimpak": 2},
		"rep": ["round_table", 20],
		"next": "hold_the_line",
	},
	"hold_the_line": {
		"title": "Держать строй",
		"desc": "Отбейте 3 волны обороны ядра C.A.M.P.",
		"counter": "waves", "goal": 3,
		"zone": "camp", "target": "camp_core", "waypoint": [-6.5, -5.5],
		"reward": {"xp": 150, "gold": 90, "fusion_core": 1},
		"rep": ["vault76", 45],
		"next": "ghost_signal",
	},
	"ghost_signal": {
		"title": "Призрачный сигнал",
		"desc": "Добудьте артефакт из радиационной аномалии в руинах.",
		"counter": "artifacts", "goal": 1,
		"zone": "ruins", "target": "anomaly", "waypoint": [-16.0, -6.0],
		"reward": {"xp": 120, "gold": 60, "radaway": 2},
		"rep": ["free_stalkers", 40],
		"next": "alpha_hunt",
	},
	"alpha_hunt": {
		"title": "Охота на Альфу",
		"desc": "Победите Альфа-Бегемота в руинах.",
		"counter": "boss", "goal": 1,
		"zone": "ruins", "target": "boss", "waypoint": [0.0, -22.0],
		"reward": {"xp": 400, "gold": 250, "fusion_core": 1, "stimpak": 3},
		"rep": ["round_table", 80],
		"next": "survey_gate",
	},
	"survey_gate": {
		"title": "Врата между мирами",
		"desc": "Исследуйте Врата Акибы и проверьте, что осталось от старой механики.",
		"counter": "location:gate", "goal": 1,
		"zone": "gate", "target": "region:gate", "waypoint": [0.0, -2.0],
		"reward": {"xp": 90, "gold": 50, "circuits": 1},
		"rep": ["round_table", 15],
		"next": "survey_overlook",
	},
	"survey_overlook": {
		"title": "Граница горизонта",
		"desc": "Поднимитесь на Смотровую арку и осмотрите сшитые миры.",
		"counter": "location:overlook", "goal": 1,
		"zone": "overlook", "target": "region:overlook", "waypoint": [0.0, -6.0],
		"reward": {"xp": 75, "gold": 40, "water": 1},
		"rep": ["vault76", 15],
		"next": "survey_park",
	},
	"survey_park": {
		"title": "Парк после бури",
		"desc": "Осмотрите старый парк: гильдии нужны карта и уцелевшие припасы.",
		"counter": "location:park", "goal": 1,
		"zone": "park", "target": "region:park", "waypoint": [0.0, 6.0],
		"reward": {"xp": 100, "gold": 60, "scrap": 8},
		"rep": ["free_stalkers", 20],
		"next": "survey_road",
	},
	"survey_road": {
		"title": "Дорога караванов",
		"desc": "Разведайте Развилку 76 и откройте безопасный торговый маршрут.",
		"counter": "location:road", "goal": 1,
		"zone": "road", "target": "region:road", "waypoint": [0.0, 0.0],
		"reward": {"xp": 120, "gold": 75, "ammo": 20},
		"rep": ["free_stalkers", 25],
		"next": "",
	},
}

var active: Array[String] = ["first_blood"]
var progress: Dictionary = {}   # id -> int
var completed: Array = []
var npc_quests: Dictionary = {}  # npc_id -> accepted/claimed/baselines

func _ready() -> void:
	for id in active:
		progress[id] = 0

## Добавляет обучающую цепочку перед контрактами гильдии ровно один раз.
## Возвращает true, если её нужно сохранить как новый прогресс.
func begin_vault_intro() -> bool:
	for id in ["vault_meet_guard", "vault_find_supplies", "vault_craft_ammo"]:
		if active.has(id) or completed.has(id):
			return false
	active.push_front("vault_meet_guard")
	progress["vault_meet_guard"] = 0
	GameState.log_msg("Новое задание: «Сигнал Responders» — поговорите со стражем у выхода.")
	quest_started.emit("vault_meet_guard")
	quest_updated.emit()
	return true

# ---------------------------------------------------------------- события

## Вызывается из Enemy._die(); повторные вызовы безвредны.
func register_kill(is_boss: bool = false) -> void:
	_advance_npc_quests("kills")
	_bump("kills")
	if is_boss:
		_bump("boss")

func register_build(_kind: String = "") -> void:
	_advance_npc_quests("builds")
	_bump("builds")

func register_craft(_recipe: String = "") -> void:
	_bump("crafts")

func register_wave() -> void:
	_bump("waves")

func register_artifact() -> void:
	_bump("artifacts")

func register_interaction(target: Node) -> void:
	if not is_instance_valid(target) or not target.is_in_group("quest_giver"):
		return
	_bump("interaction:" + String(target.get("npc_id")))

func register_world_event(event_id: String) -> void:
	_bump("event:" + event_id)

func register_location(location_id: String) -> void:
	var id := location_id.strip_edges()
	if ZONE_TITLES.has(id):
		_bump("location:" + id)

func _accept_npc_quest(npc_id: String, kind: String) -> bool:
	if npc_id not in ["innkeeper", "blacksmith", "guard", "architect"] \
			or kind not in ["kills", "builds", "bring"]:
		return false
	var state: Dictionary = npc_quests.get(npc_id, {})
	if bool(state.get("accepted", false)) or bool(state.get("claimed", false)):
		return false
	npc_quests[npc_id] = {
		"accepted": true,
		"claimed": false,
		"kind": kind,
		"kills": 0,
		"builds": 0,
	}
	quest_updated.emit()
	return true

func _npc_quest_state(npc_id: String) -> Dictionary:
	var state: Dictionary = npc_quests.get(npc_id, {})
	return state.duplicate(true)

func _npc_quest_progress(npc_id: String, kind: String, amount: int, item_id: String = "") -> int:
	var state: Dictionary = npc_quests.get(npc_id, {})
	if not bool(state.get("accepted", false)) or String(state.get("kind", "")) != kind:
		return 0
	var value := 0
	match kind:
		"kills", "builds":
			value = int(state.get(kind, 0))
		"bring":
			value = int(GameState.inventory.get(item_id, 0))
	return clampi(value, 0, maxi(0, amount))

func _claim_npc_quest(npc_id: String, kind: String, amount: int, item_id: String,
		reward: Dictionary) -> bool:
	var state: Dictionary = npc_quests.get(npc_id, {})
	if not bool(state.get("accepted", false)) or bool(state.get("claimed", false)) \
			or String(state.get("kind", "")) != kind:
		return false
	if _npc_quest_progress(npc_id, kind, amount, item_id) < amount:
		return false
	if kind == "bring" and not GameState.take_item(item_id, amount):
		return false
	state["claimed"] = true
	npc_quests[npc_id] = state
	for key in reward.keys():
		if key == "xp":
			GameState.add_xp(int(reward[key]))
		elif key == "gold":
			GameState.add_gold(int(reward[key]))
		else:
			GameState.add_item(String(key), int(reward[key]))
	FactionManager.add_rep("free_stalkers", 20)
	quest_updated.emit()
	return true

func _advance_npc_quests(kind: String) -> void:
	var changed := false
	for npc_id in npc_quests.keys():
		var state: Dictionary = npc_quests[npc_id]
		if not bool(state.get("accepted", false)) or bool(state.get("claimed", false)) \
				or String(state.get("kind", "")) != kind:
			continue
		state[kind] = int(state.get(kind, 0)) + 1
		npc_quests[npc_id] = state
		changed = true
	if changed:
		quest_updated.emit()

func _bump(kind: String) -> void:
	var changed := false
	var snapshot := active.duplicate()
	for id in snapshot:
		var quest: Dictionary = QUESTS.get(id, {})
		if quest.is_empty() or String(quest["counter"]) != kind:
			continue
		progress[id] = int(progress.get(id, 0)) + 1
		changed = true
		if int(progress[id]) >= int(quest["goal"]):
			_complete(id)
	if changed:
		emit_signal("quest_updated")

func _complete(id: String) -> void:
	if not QUESTS.has(id) or completed.has(id):
		return
	var was_tracked := not active.is_empty() and active[0] == id
	completed.append(id)
	active.erase(id)
	progress[id] = int(QUESTS[id]["goal"])
	var quest: Dictionary = QUESTS[id]
	var reward: Dictionary = quest.get("reward", {})
	if reward.has("xp"):
		GameState.add_xp(int(reward["xp"]))
	if reward.has("gold"):
		GameState.add_gold(int(reward["gold"]))
	for key in reward.keys():
		if key in ["xp", "gold"]:
			continue
		GameState.add_item(String(key), int(reward[key]))
	var rep = quest.get("rep", [])
	if rep is Array and rep.size() == 2:
		FactionManager.add_rep(String(rep[0]), int(rep[1]))
	GameState.log_msg("ЗАДАНИЕ ВЫПОЛНЕНО: «%s»" % String(quest["title"]))
	# Сюжетный триггер: после контракта «Держать строй» гильдия готова
	# к рейду «Оборона Акибы».
	if id == "hold_the_line":
		var guild := get_node_or_null("/root/GuildManager")
		if guild and guild.has_method("unlock_defense"):
			guild.unlock_defense()
	# Контракты — основной источник опыта гильдии (Log Horizon).
	var guild_xp := 60 + int(quest["goal"]) * 10
	var guild := get_node_or_null("/root/GuildManager")
	if guild and guild.has_method("add_xp"):
		guild_xp = int(float(guild_xp) * (1.0 + guild.building_bonus("guild_xp")))
		guild.add_xp(guild_xp)
	AudioDirector.play("levelup")
	emit_signal("quest_completed", id)
	var next_id := String(quest.get("next", ""))
	if next_id != "" and QUESTS.has(next_id) and not completed.has(next_id):
		if not active.has(next_id):
			if next_id.begins_with("vault_") and (was_tracked or active.is_empty()):
				active.push_front(next_id)
			else:
				active.append(next_id)
		progress[next_id] = int(progress.get(next_id, 0))
		GameState.log_msg("Новое задание: «%s» — %s" % [
			String(QUESTS[next_id]["title"]), String(QUESTS[next_id]["desc"])])
		emit_signal("quest_started", next_id)
	emit_signal("quest_updated")

# ---------------------------------------------------------------- опрос

func current_quest() -> Dictionary:
	if active.is_empty():
		return {}
	var id := active[0]
	var quest: Dictionary = QUESTS[id].duplicate()
	quest["id"] = id
	quest["progress"] = int(progress.get(id, 0))
	return quest

## Возвращает цель навигации в координатах X/Z текущей локации.
## Позицию живого объекта предпочитаем сохранённой как fallback, чтобы карта
## и GPS не устаревали, если точку интереса переместили в WorldDirector.
func current_waypoint() -> Dictionary:
	var quest := current_quest()
	if quest.is_empty():
		return {}
	var zone := String(quest.get("zone", ""))
	if zone != "":
		var director := get_tree().get_first_node_in_group("camp_defense")
		if director == null or String(director.get("profile")) != zone:
			return {}
	var target := _resolve_quest_target(String(quest.get("target", "")))
	var position: Vector2
	if target != null:
		position = Vector2(target.global_position.x, target.global_position.z)
	else:
		var fallback: Array = quest.get("waypoint", [])
		if fallback.size() < 2:
			return {}
		position = Vector2(float(fallback[0]), float(fallback[1]))
	return {"position": position, "title": String(quest.get("title", "Задание"))}

func _resolve_quest_target(target_key: String) -> Node3D:
	var resolved: Node3D = null
	if target_key.begins_with("npc:"):
		var npc_id := target_key.trim_prefix("npc:")
		for node in get_tree().get_nodes_in_group("quest_giver"):
			if is_instance_valid(node) and String(node.get("npc_id")) == npc_id:
				resolved = node as Node3D
				break
	elif target_key.begins_with("event:"):
		var event_id := target_key.trim_prefix("event:")
		for node in get_tree().get_nodes_in_group("world_event"):
			if is_instance_valid(node) and String(node.get("event_id")) == event_id:
				resolved = node as Node3D
				break
	elif target_key == "workbench":
		for node in get_tree().get_nodes_in_group("interactable"):
			if is_instance_valid(node) and node.has_method("craft"):
				resolved = node as Node3D
				break
	elif target_key == "camp_builder":
		resolved = _nearest_target_in_group("camp_builder")
	elif target_key == "camp_core":
		resolved = _nearest_target_in_group("camp_core")
	elif target_key == "anomaly":
		resolved = _nearest_target_in_group("anomaly")
	elif target_key == "nearest_enemy":
		resolved = _nearest_target_in_group("enemies")
	elif target_key == "boss":
		resolved = _nearest_target_in_group("enemies", true)
	return resolved

func _nearest_target_in_group(group_name: String, boss_only: bool = false) -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var origin := player.global_position if player else Vector3.ZERO
	var best: Node3D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(group_name):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
			continue
		if group_name == "enemies":
			if float(node.get("hp")) <= 0.0:
				continue
			if boss_only and not bool(node.get("is_boss")):
				continue
		if group_name == "anomaly" and not bool(node.get("has_artifact")):
			continue
		var candidate := node as Node3D
		var distance := origin.distance_squared_to(candidate.global_position)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return best

## Переносит выбранный активный контракт в начало списка: HUD и карта
## используют первый контракт как текущую цель, порядок сохраняется в сейве.
func track(id: String) -> bool:
	if not active.has(id):
		return false
	if active[0] == id:
		return true
	active.erase(id)
	active.push_front(id)
	quest_updated.emit()
	return true

func quest_progress(id: String) -> int:
	return int(progress.get(id, 0))

func zone_title(zone_id: String) -> String:
	return String(ZONE_TITLES.get(zone_id, zone_id.replace("_", " ").to_upper()))

func is_completed(id: String) -> bool:
	return completed.has(id)

func all_ids() -> Array:
	return QUESTS.keys()

func tracker_text() -> String:
	var quest := current_quest()
	if quest.is_empty():
		return "Все контракты гильдии выполнены!\nНовые сигналы появятся на карте."
	return "%s\n%s\n[%d/%d]" % [String(quest["title"]), String(quest["desc"]),
		int(quest["progress"]), int(quest["goal"])]

# ---------------------------------------------------------------- сохранение

func to_dict() -> Dictionary:
	return {"active": active.duplicate(), "progress": progress.duplicate(),
		"completed": completed.duplicate(), "npc_quests": npc_quests.duplicate(true)}

func from_dict(data: Dictionary) -> void:
	var new_active = data.get("active", [])
	var new_progress = data.get("progress", {})
	var new_completed = data.get("completed", [])
	if not (new_active is Array) or not (new_progress is Dictionary) or not (new_completed is Array):
		return
	completed.clear()
	for raw_id in new_completed:
		var id := String(raw_id)
		if QUESTS.has(id) and not completed.has(id):
			completed.append(id)
	active.clear()
	for raw_id in new_active:
		var id := String(raw_id)
		if QUESTS.has(id) and not completed.has(id) and not active.has(id):
			active.append(id)
	progress.clear()
	for raw_id in new_progress.keys():
		var id := String(raw_id)
		if QUESTS.has(id):
			progress[id] = clampi(int(float(new_progress[raw_id])), 0, int(QUESTS[id]["goal"]))
	for id in active:
		if not progress.has(id):
			progress[id] = 0
	npc_quests.clear()
	var saved_npc_quests = data.get("npc_quests", {})
	if saved_npc_quests is Dictionary:
		for raw_id in saved_npc_quests.keys():
			var npc_id := String(raw_id)
			var state = saved_npc_quests[raw_id]
			if npc_id not in ["innkeeper", "blacksmith", "guard", "architect"] \
					or not (state is Dictionary) or not bool(state.get("accepted", false)):
				continue
			var kind := String(state.get("kind", ""))
			if kind not in ["kills", "builds", "bring"]:
				continue
			npc_quests[npc_id] = {
				"accepted": true,
				"claimed": bool(state.get("claimed", false)),
				"kind": kind,
				"kills": maxi(0, int(state.get("kills", 0))),
				"builds": maxi(0, int(state.get("builds", 0))),
			}
	var has_exploration_progress := false
	for id in EXPLORATION_QUEST_IDS:
		if completed.has(id) or active.has(id):
			has_exploration_progress = true
			break
	if completed.has("alpha_hunt") and not has_exploration_progress:
		active.push_front("survey_gate")
		progress["survey_gate"] = 0
	emit_signal("quest_updated")

func reset() -> void:
	active = ["first_blood"]
	progress = {"first_blood": 0}
	completed = []
	npc_quests.clear()
	emit_signal("quest_updated")
