extends StaticBody3D

## «Осколок Древнего Знания» — интерактивный лор-объект (Log Horizon).
##
## Игрок подходит и нажимает ДЕЙСТВИЕ: осколок читает одну страницу лора,
## платит опытом и открывает запись в журнале. Каждый осколок читается
## один раз — это дешёвая замена кат-сцен и повод исследовать мир.
##
## Оптимизация: одна сфера с эмиссией + Label3D, один таймер на 5 Гц для
## подсветки, никакого _process и тяжёлых частиц.

const WB := preload("res://core/WorldBuilder.gd")

@export var stone_id: String = "eldeores_1"

const LORE := {
	"eldeores_1": {
		"title": "Запись 1: Первый день",
		"text": "«Полдень 3 октября. Небо стало чужим, а город — декорацией. "
			+ "Мы больше не игроки. Но пока дышим — будем жить».",
		"xp": 60,
	},
	"eldeores_2": {
		"title": "Запись 2: Древнее Знание",
		"text": "«Древнее Знание — это не магия и не скрипт. Это способ "
			+ "разговаривать с миром на его языке. Кто понял — тот меняет правила».",
		"xp": 70,
	},
	"eldeores_3": {
		"title": "Запись 3: Круглый стол",
		"text": "«Гильдия сильна не мечами. Она сильна тем, что договаривается "
			+ "о цене хлеба и о том, кто стоит в дозоре».",
		"xp": 80,
	},
	"eldeores_4": {
		"title": "Запись 4: Рейд",
		"text": "«Рейд начинается не с крика, а с тишины, в которой все "
			+ "смотрят на одного и ждут, что он скажет первым».",
		"xp": 90,
	},
}

var read_already: bool = false
var _label: Label3D
var _core: MeshInstance3D
var _light: OmniLight3D
var _t: float = 0.0

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("knowledge_stone")
	WB.mark_build_blocker(self)
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.9, 1.6, 0.9)
		cs.shape = shape
		cs.position = Vector3(0, 0.8, 0)
		add_child(cs)
	_build()
	var timer := Timer.new()
	timer.wait_time = 0.2
	timer.autostart = true
	timer.timeout.connect(_pulse)
	add_child(timer)

func _build() -> void:
	# Постамент и парящий осколок — читаются издалека по свечению.
	WB.mesh_node(self, WB.cyl_mesh(0.5, 0.7, 6), Vector3(0, 0.35, 0),
		WB.mat(Color(0.32, 0.32, 0.36), 0.6, 0.3))
	_core = WB.mesh_node(self, WB.sphere_mesh(0.26, 8, 6), Vector3(0, 1.25, 0),
		WB.mat(Color(0.55, 0.85, 1.0), 0.0, 0.35, Color(0.45, 0.8, 1.0), 3.0))
	_light = OmniLight3D.new()
	_light.light_color = Color(0.5, 0.8, 1.0)
	_light.light_energy = 1.2
	_light.omni_range = 6.0
	_light.position = Vector3(0, 1.3, 0)
	add_child(_light)
	_label = WB.label3d(self, _title(), Vector3(0, 2.0, 0), Color(0.7, 0.92, 1.0), 26)
	_label.pixel_size = 0.009

func _title() -> String:
	var data: Dictionary = LORE.get(stone_id, LORE["eldeores_1"])
	return "ОСКОЛОК ЗНАНИЯ" if read_already else "ОСКОЛОК ЗНАНИЯ ✦"

## Мягкая пульсация: 5 Гц по таймеру, без _process в 60 кадров/с.
func _pulse() -> void:
	_t += 0.2
	if _core:
		_core.position.y = 1.25 + sin(_t * 1.6) * 0.06
		_core.rotation.y = _t * 0.6
	if _light:
		_light.light_energy = 1.05 + sin(_t * 2.4) * 0.25

func interact(_player_node: Node3D) -> void:
	if read_already:
		GameState.log_msg("Осколок уже прочитан. Знание осталось в журнале.")
		return
	var data: Dictionary = LORE.get(stone_id, LORE["eldeores_1"])
	read_already = true
	GameState.add_xp(int(data["xp"]))
	GameState.log_msg("ОСКОЛОК ЗНАНИЯ: %s" % String(data["title"]))
	GameState.log_msg("«%s»" % String(data["text"]))
	ChronicleManager.log_event("lore", "Прочитан осколок: %s." % String(data["title"]))
	FactionManager.add_rep("round_table", 8)
	FactionManager.register_daily("artifacts")
	StatsManager.register_artifact()
	if _label:
		_label.text = "ОСКОЛОК ЗНАНИЯ"
		_label.modulate = Color(0.6, 0.75, 0.9)
	AudioDirector.play("levelup")

## Для тестов и подсказок HUD: сколько всего записей лора в проекте.
static func lore_count() -> int:
	return LORE.size()
