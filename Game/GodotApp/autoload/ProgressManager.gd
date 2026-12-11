extends Node

## Древо развития рейдера: за каждый уровень — 1 очко, которое вкладывается
## в постоянные улучшения. До этого уровень давал только статы, а теперь
## есть осмысленный выбор: HP, урон, AP, радиация, лут, скорость.
##
## Всё считается как множители и кэшируется: пересчёт только при вложении очка.

signal progress_changed

const NODES := {
	"vitality": {
		"name": "Живучесть", "max": 5, "per": 8.0,
		"desc": "+8 максимального HP за очко",
	},
	"toughness": {
		"name": "Стойкость", "max": 5, "per": 0.03,
		"desc": "-3% входящего урона за очко",
	},
	"precision": {
		"name": "Точность", "max": 5, "per": 0.04,
		"desc": "+4% урона оружием за очко",
	},
	"stamina": {
		"name": "Выносливость", "max": 5, "per": 6.0,
		"desc": "+6 максимального AP за очко",
	},
	"resistance": {
		"name": "Радиостойкость", "max": 5, "per": 0.05,
		"desc": "-5% получаемой радиации за очко",
	},
	"scavenger": {
		"name": "Собиратель", "max": 5, "per": 0.06,
		"desc": "+6% хлама и патронов из лута за очко",
	},
	"swiftness": {
		"name": "Быстрота", "max": 3, "per": 0.05,
		"desc": "+5% скорости передвижения за очко",
	},
	"harvester": {
		"name": "Добытчик", "max": 3, "per": 0.08,
		"desc": "+8% опыта за очко",
	},
}

var spent: Dictionary = {}   # node_id -> вложено очков

func points_total() -> int:
	return maxi(0, GameState.level - 1)

func points_spent() -> int:
	var total := 0
	for key in spent.keys():
		total += int(spent[key])
	return total

func points_left() -> int:
	return maxi(0, points_total() - points_spent())

func level_of(node_id: String) -> int:
	return int(spent.get(node_id, 0))

func can_upgrade(node_id: String) -> bool:
	if not NODES.has(node_id):
		return false
	return points_left() > 0 and level_of(node_id) < int(NODES[node_id]["max"])

func upgrade(node_id: String) -> bool:
	if not can_upgrade(node_id):
		return false
	spent[node_id] = level_of(node_id) + 1
	GameState.recalculate_stats()
	GameState.log_msg("Развитие: «%s» до уровня %d." % [
		String(NODES[node_id]["name"]), level_of(node_id)])
	progress_changed.emit()
	return true

## Общий множитель по узлу: level * per.
func value(node_id: String) -> float:
	return float(level_of(node_id)) * float(NODES.get(node_id, {}).get("per", 0.0))

func damage_mult() -> float:
	return 1.0 + value("precision")

func armor_mult() -> float:
	return clampf(1.0 - value("toughness"), 0.4, 1.0)

func rad_mult() -> float:
	return clampf(1.0 - value("resistance"), 0.2, 1.0)

func loot_mult() -> float:
	return 1.0 + value("scavenger")

func xp_mult() -> float:
	return 1.0 + value("harvester")

func speed_mult() -> float:
	return 1.0 + value("swiftness")

func bonus_hp() -> float:
	return value("vitality")

func bonus_ap() -> float:
	return value("stamina")

func to_dict() -> Dictionary:
	return {"spent": spent.duplicate()}

func from_dict(data: Dictionary) -> void:
	var s = data.get("spent", {})
	spent.clear()
	if s is Dictionary:
		for key in s.keys():
			if NODES.has(String(key)):
				spent[String(key)] = clampi(int(float(s[key])), 0, int(NODES[String(key)]["max"]))
	GameState.recalculate_stats()
	progress_changed.emit()

func reset() -> void:
	spent.clear()
	GameState.recalculate_stats()
	progress_changed.emit()
