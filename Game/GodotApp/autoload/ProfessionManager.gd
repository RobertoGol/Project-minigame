extends Node

## Профессия -> подпрофессия -> специализация (Log Horizon).
## Специализация даёт пассивный бонус; лагерные баффы — «Отдохнувший».

signal profession_changed(profession: String, spec: String)

const TREE := {
	"blacksmith": {
		"name": "Кузнец", "desc": "Оружие и броня.",
		"specs": {
			"weaponsmith": {"name": "Оружейник", "bonus": "weapon_dmg", "text": "+15% урона оружием"},
			"armorer": {"name": "Бронник", "bonus": "armor", "text": "+15% брони"},
		},
	},
	"alchemist": {
		"name": "Алхимик", "desc": "Зелья и стимуляторы.",
		"specs": {
			"medic": {"name": "Медик", "bonus": "heal_boost", "text": "+25% к лечению"},
			"chemist": {"name": "Химик", "bonus": "rad_resist", "text": "-20% получаемой радиации"},
		},
	},
	"trader": {
		"name": "Торговец", "desc": "Крышки, бартер, репутация.",
		"specs": {
			"merchant": {"name": "Коммерсант", "bonus": "gold_gain", "text": "+20% крышек"},
			"bard": {"name": "Боевой Скальд", "bonus": "fast_overskill", "text": "Сверхнавык заряжается вдвое быстрее"},
		},
	},
	"scout": {
		"name": "Разведчик", "desc": "Выживание, скрытность, лут.",
		"specs": {
			"ranger": {"name": "Следопыт", "bonus": "loot", "text": "+10% хлама"},
			"nightblade": {"name": "Ночной клинок", "bonus": "stealth", "text": "Враги замечают позже"},
		},
	},
}

var profession: String = "blacksmith"
var spec: String = "weaponsmith"
var camp_buff_timer: float = 0.0
var overskill_charge: float = 0.0

func set_profession(prof_id: String, spec_id: String = "") -> void:
	if not TREE.has(prof_id):
		return
	profession = prof_id
	var specs: Dictionary = TREE[prof_id]["specs"]
	spec = spec_id if specs.has(spec_id) else String(specs.keys()[0])
	GameState.profession = get_profession_name()
	emit_signal("profession_changed", profession, spec)
	GameState.log_msg("Профессия: %s / %s." % [TREE[profession]["name"], specs[spec]["name"]])

func get_profession_name() -> String:
	if not TREE.has(profession):
		return "Оружейник"
	return String(TREE[profession]["specs"][spec]["name"])

func get_spec_bonus() -> String:
	if not TREE.has(profession):
		return ""
	return String(TREE[profession]["specs"][spec]["bonus"])

## Числовое значение пассивного бонуса специализации (0.0 — если нет).
## Раньше специализации существовали только текстом в меню.
func spec_value(bonus: String) -> float:
	match bonus:
		"armor":
			return 0.15 if has_spec_bonus("armor") else 0.0
		"heal_boost":
			return 0.25 if has_spec_bonus("heal_boost") else 0.0
		"rad_resist":
			return 0.20 if has_spec_bonus("rad_resist") else 0.0
		"gold_gain":
			return 0.20 if has_spec_bonus("gold_gain") else 0.0
		"loot":
			return 0.10 if has_spec_bonus("loot") else 0.0
		"stealth":
			return 4.0 if has_spec_bonus("stealth") else 0.0
		"weapon_dmg":
			return 0.15 if has_spec_bonus("weapon_dmg") else 0.0
	return 0.0

func has_spec_bonus(bonus: String) -> bool:
	return get_spec_bonus() == bonus

func add_overskill_charge(amount: float) -> void:
	var mult := 2.0 if has_spec_bonus("fast_overskill") else 1.0
	overskill_charge = clampf(overskill_charge + amount * mult, 0.0, 100.0)

func consume_overskill() -> bool:
	if overskill_charge < 100.0:
		return false
	overskill_charge = 0.0
	return true

func apply_camp_rest(seconds: float = 60.0) -> void:
	camp_buff_timer = maxf(camp_buff_timer, seconds)
	GameState.add_xp(10)
	GameState.log_msg("Отдых у костра: +10% к опыту на 60 секунд.")

func reset() -> void:
	profession = "blacksmith"
	spec = "weaponsmith"
	camp_buff_timer = 0.0
	overskill_charge = 0.0

func to_dict() -> Dictionary:
	return {
		"profession": profession, "spec": spec,
		"camp_buff_timer": camp_buff_timer, "overskill": overskill_charge,
	}

func from_dict(data: Dictionary) -> void:
	profession = String(data.get("profession", profession))
	spec = String(data.get("spec", spec))
	camp_buff_timer = float(data.get("camp_buff_timer", 0.0))
	overskill_charge = float(data.get("overskill", 0.0))
	if TREE.has(profession):
		GameState.profession = get_profession_name()
