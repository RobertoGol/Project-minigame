extends Node

## Цепочка контрактов гильдии «Акиба» (Log Horizon).
##
## Каждое задание считает события одного типа:
##   kills, builds, crafts, waves, artifacts, boss.
## События присылают сами системы (Enemy, CampBuilder, Workbench,
## WorldDirector, RadiationAnomaly) — QuestManager ничего не опрашивает.
##
## Награды: опыт/крышки/предметы, а также репутация фракции. Задание
## открывает следующее по цепочке (поле "next").

signal quest_updated
signal quest_completed(id: String)
signal quest_started(id: String)

const QUESTS := {
	"first_blood": {
		"title": "Первые шаги",
		"desc": "Уничтожьте 3 мутантов в окрестностях лагеря.",
		"counter": "kills", "goal": 3,
		"reward": {"xp": 60, "gold": 30},
		"rep": ["vault76", 20],
		"next": "build_camp",
	},
	"build_camp": {
		"title": "Обустройство",
		"desc": "Постройте 2 объекта C.A.M.P. (баррикада, турель, очиститель или прожектор).",
		"counter": "builds", "goal": 2,
		"reward": {"xp": 80, "gold": 40, "scrap": 10},
		"rep": ["vault76", 25],
		"next": "craft_gear",
	},
	"craft_gear": {
		"title": "Снаряжение",
		"desc": "Создайте 2 предмета на верстаке.",
		"counter": "crafts", "goal": 2,
		"reward": {"xp": 90, "gold": 35, "stimpak": 2},
		"rep": ["round_table", 20],
		"next": "hold_the_line",
	},
	"hold_the_line": {
		"title": "Держать строй",
		"desc": "Отбейте 3 волны обороны ядра C.A.M.P.",
		"counter": "waves", "goal": 3,
		"reward": {"xp": 150, "gold": 90, "fusion_core": 1},
		"rep": ["vault76", 45],
		"next": "ghost_signal",
	},
	"ghost_signal": {
		"title": "Призрачный сигнал",
		"desc": "Добудьте артефакт из радиационной аномалии в руинах.",
		"counter": "artifacts", "goal": 1,
		"reward": {"xp": 120, "gold": 60, "radaway": 2},
		"rep": ["free_stalkers", 40],
		"next": "alpha_hunt",
	},
	"alpha_hunt": {
		"title": "Охота на Альфу",
		"desc": "Победите Альфа-Бегемота в руинах.",
		"counter": "boss", "goal": 1,
		"reward": {"xp": 400, "gold": 250, "fusion_core": 1, "stimpak": 3},
		"rep": ["round_table", 80],
		"next": "",
	},
}

var active: Array[String] = ["first_blood"]
var progress: Dictionary = {}   # id -> int
var completed: Array = []

func _ready() -> void:
	for id in active:
		progress[id] = 0

# ---------------------------------------------------------------- события

## Вызывается из Enemy._die(); повторные вызовы безвредны.
func register_kill(is_boss: bool = false) -> void:
	_bump("kills")
	if is_boss:
		_bump("boss")

func register_build(_kind: String = "") -> void:
	_bump("builds")

func register_craft(_recipe: String = "") -> void:
	_bump("crafts")

func register_wave() -> void:
	_bump("waves")

func register_artifact() -> void:
	_bump("artifacts")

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
	if next_id != "" and QUESTS.has(next_id):
		active.append(next_id)
		progress[next_id] = 0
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

func quest_progress(id: String) -> int:
	return int(progress.get(id, 0))

func is_completed(id: String) -> bool:
	return completed.has(id)

func all_ids() -> Array:
	return QUESTS.keys()

func tracker_text() -> String:
	var quest := current_quest()
	if quest.is_empty():
		return "Все контракты гильдии выполнены!\nЖдите новых событий в руинах."
	return "%s\n%s\n[%d/%d]" % [String(quest["title"]), String(quest["desc"]),
		int(quest["progress"]), int(quest["goal"])]

# ---------------------------------------------------------------- сохранение

func to_dict() -> Dictionary:
	return {"active": active.duplicate(), "progress": progress.duplicate(),
		"completed": completed.duplicate()}

func from_dict(data: Dictionary) -> void:
	var new_active = data.get("active", [])
	var new_progress = data.get("progress", {})
	var new_completed = data.get("completed", [])
	if not (new_active is Array) or not (new_progress is Dictionary) or not (new_completed is Array):
		return
	active.clear()
	for id in new_active:
		if QUESTS.has(String(id)):
			active.append(String(id))
	progress.clear()
	for id in new_progress.keys():
		if QUESTS.has(String(id)):
			progress[String(id)] = int(float(new_progress[id]))
	for id in new_completed:
		if QUESTS.has(String(id)):
			completed.append(String(id))
	emit_signal("quest_updated")

func reset() -> void:
	active = ["first_blood"]
	progress = {"first_blood": 0}
	completed = []
	emit_signal("quest_updated")
