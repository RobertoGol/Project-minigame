extends Node

## Журнал приключений (Log Horizon: «Свиток Древнего Знания»).
## Каждое значимое событие записывается как запись с датой, главой и типом.
## Записи открывают «главы» — за них даётся опыт и репутация гильдии.

signal chronicle_updated
signal chapter_unlocked(chapter_id: String)

const MAX_ENTRIES := 60

## Главы: сюжетные вехи. Открываются, когда все условия-записи есть.
const CHAPTERS := {
	"ch1_awakening": {
		"title": "Глава I. Пробуждение в Акибе",
		"desc": "Вы очнулись в мире, который стал реальностью. Научитесь держаться в бою.",
		"needs": ["first_kill"],
		"reward": {"xp": 120, "gold": 60},
	},
	"ch2_round_table": {
		"title": "Глава II. Круглый стол",
		"desc": "Контракты гильдии, стройка и первый собственный угол.",
		"needs": ["first_build", "first_craft"],
		"reward": {"xp": 220, "gold": 100},
	},
	"ch3_eldeores": {
		"title": "Глава III. Эльдорес",
		"desc": "Артефакт из разлома и первая крупная зачистка.",
		"needs": ["first_artifact", "first_event"],
		"reward": {"xp": 320, "gold": 160},
	},
	"ch4_raid": {
		"title": "Глава IV. Оборона Акибы",
		"desc": "Город доверил вам свою защиту.",
		"needs": ["first_raid"],
		"reward": {"xp": 500, "gold": 280},
	},
	"ch5_king": {
		"title": "Глава V. Проклятый король",
		"desc": "Победа над рейдовым боссом.",
		"needs": ["first_boss"],
		"reward": {"xp": 700, "gold": 400},
	},
}

var entries: Array = []          # [{text, kind, day}]
var seen: Array = []             # id-ы сюжетных событий
var chapters: Array = []         # открытые главы

func _ready() -> void:
	pass

## Записать событие в журнал. Повторные однотипные события не дублируются.
func log_event(kind: String, text: String) -> void:
	var day := Time.get_date_string_from_system()
	if entries.size() > 0:
		var last: Dictionary = entries[entries.size() - 1]
		if String(last.get("text", "")) == text:
			return
	entries.append({"kind": kind, "text": text, "day": day})
	if entries.size() > MAX_ENTRIES:
		entries = entries.slice(entries.size() - MAX_ENTRIES)
	if not seen.has(kind):
		seen.append(kind)
		_check_chapters()
	chronicle_updated.emit()

func _check_chapters() -> void:
	for id in CHAPTERS.keys():
		if chapters.has(String(id)):
			continue
		var chapter: Dictionary = CHAPTERS[id]
		var complete := true
		for need in chapter["needs"]:
			if not seen.has(String(need)):
				complete = false
				break
		if complete:
			_unlock(String(id))

func _unlock(id: String) -> void:
	chapters.append(id)
	var chapter: Dictionary = CHAPTERS[id]
	var reward: Dictionary = chapter["reward"]
	GameState.add_xp(int(reward.get("xp", 0)))
	GameState.log_msg("ГЛАВА ОТКРЫТА: %s" % String(chapter["title"]))
	GameState.add_gold(int(reward.get("gold", 0)))
	var guild := get_node_or_null("/root/GuildManager")
	if guild and guild.has_method("add_xp"):
		guild.add_xp(120)
	chapter_unlocked.emit(id)

func chapter_progress() -> String:
	return "Глав открыто: %d из %d" % [chapters.size(), CHAPTERS.size()]

func recent(count: int = 12) -> Array:
	var out: Array = []
	var start := maxi(0, entries.size() - count)
	for i in range(entries.size() - 1, start - 1, -1):
		out.append(entries[i])
	return out

# ---------------------------------------------------------------- сохранение

func to_dict() -> Dictionary:
	return {"entries": entries.duplicate(true), "seen": seen.duplicate(),
		"chapters": chapters.duplicate()}

func from_dict(data: Dictionary) -> void:
	var e = data.get("entries", [])
	entries = e.duplicate(true) if e is Array else []
	var s = data.get("seen", [])
	seen = s.duplicate() if s is Array else []
	var c = data.get("chapters", [])
	chapters = c.duplicate() if c is Array else []
	chronicle_updated.emit()

func reset() -> void:
	entries.clear()
	seen.clear()
	chapters.clear()
	chronicle_updated.emit()
