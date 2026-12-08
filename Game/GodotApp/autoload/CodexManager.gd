extends Node

## Кодекс мутантов (бестиарий) и пассивные бонусы за изучение.
## Убийство N врагов открывает запись, запись даёт бонус.

signal entry_unlocked(id: String)

const ENTRIES := {
	"scorched": {
		"name": "Сожжённый",
		"desc": "Обгоревший до костей. Слаб к урону по голове.",
		"need": 3, "bonus": "dmg_vs_scorched", "bonus_text": "+10% урона по сожжённым",
	},
	"mutant_hound": {
		"name": "Мутант-гончая",
		"desc": "Быстрый, но хрупкий. Атакует стаей.",
		"need": 5, "bonus": "dmg_vs_mutant", "bonus_text": "+10% урона по мутантам",
	},
	"super_mutant": {
		"name": "Супермутант",
		"desc": "Тяжёлый и упорный. Радиация его лечит.",
		"need": 8, "bonus": "armor_bonus", "bonus_text": "+5% сопротивления",
	},
	"behemoth": {
		"name": "Альфа-Бегемот",
		"desc": "Вожак стаи. Ударная волна по площади.",
		"need": 1, "bonus": "boss_loot", "bonus_text": "+1 ядерный блок с босса",
	},
	"golem": {
		"name": "Голем Эльдореса",
		"desc": "Каменный страж древних руин. Магия бьёт его вдвое сильнее.",
		"need": 3, "bonus": "magic_vs_golem", "bonus_text": "+15% урона посохом",
	},
	"griffin": {
		"name": "Грифон",
		"desc": "Хищник с гор. Быстрый, но хрупкий — берите дальний бой.",
		"need": 4, "bonus": "dmg_vs_griffin", "bonus_text": "+15% урона по грифонам",
	},
	"assassin": {
		"name": "Убийца из ПвП-гильдии",
		"desc": "Ночной клинок, охотится за игроками. Слаб против тяжёлого оружия.",
		"need": 5, "bonus": "armor_bonus", "bonus_text": "+5% сопротивления",
	},
}

var kills: Dictionary = {}
var unlocked: Dictionary = {}

func register_kill(enemy_id: String) -> void:
	kills[enemy_id] = int(kills.get(enemy_id, 0)) + 1
	if ENTRIES.has(enemy_id) and not unlocked.has(enemy_id):
		if int(kills[enemy_id]) >= int(ENTRIES[enemy_id]["need"]):
			unlock_entry(enemy_id)

func unlock_entry(id: String) -> void:
	if not ENTRIES.has(id) or unlocked.has(id):
		return
	unlocked[id] = true
	GameState.log_msg("Кодекс: запись «%s» открыта. %s" % [
		ENTRIES[id]["name"], ENTRIES[id]["bonus_text"]])
	emit_signal("entry_unlocked", id)

func has_bonus(bonus: String) -> bool:
	for id in unlocked.keys():
		if ENTRIES[id]["bonus"] == bonus:
			return true
	return false

func discovered_count() -> int:
	return unlocked.size()

func reset() -> void:
	kills.clear()
	unlocked.clear()

func to_dict() -> Dictionary:
	return {"kills": kills.duplicate(), "unlocked": unlocked.duplicate()}

func from_dict(data: Dictionary) -> void:
	var k = data.get("kills", {})
	if typeof(k) == TYPE_DICTIONARY:
		kills = k.duplicate()
	var u = data.get("unlocked", {})
	if typeof(u) == TYPE_DICTIONARY:
		unlocked = u.duplicate()
