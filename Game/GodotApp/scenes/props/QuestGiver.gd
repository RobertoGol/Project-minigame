extends StaticBody3D

## Квестодатель (Log Horizon: люди Акибы на улицах).
## Даёт короткие побочные задания — «принеси», «зачисти», «построй».
## Награда и текст зависят от персонажа, поэтому одна сцена работает
## для нескольких NPC разных профессий.

const WB := preload("res://core/WorldBuilder.gd")

const NPCS := {
	"innkeeper": {
		"name": "Хозяйка таверны",
		"look": "Дай-ка мне хлама, милок, крыша протекает.",
		"goal": "Принесите 12 хлама",
		"kind": "bring", "item": "scrap", "amount": 12,
		"reward": {"gold": 90, "xp": 70},
		"thanks": "Вот спасибо! Держи крышки.",
	},
	"blacksmith": {
		"name": "Кузнец Акибы",
		"look": "Мне нужна электроника — плачу хорошо.",
		"goal": "Принесите 4 электроники",
		"kind": "bring", "item": "circuits", "amount": 4,
		"reward": {"gold": 120, "xp": 80},
		"thanks": "Хорошая работа. Приходи ещё.",
	},
	"guard": {
		"name": "Стражник у ворот",
		"look": "Мутанты лезут к воротам. Прореди их.",
		"goal": "Убейте 5 мутантов",
		"kind": "kills", "amount": 5,
		"reward": {"gold": 100, "xp": 110},
		"thanks": "Теперь можно вздохнуть. Спасибо.",
	},
	"architect": {
		"name": "Архитектор гильдии",
		"look": "Поставь пару построек — город должен расти.",
		"goal": "Поставьте 2 постройки C.A.M.P.",
		"kind": "builds", "amount": 2,
		"reward": {"gold": 110, "xp": 90},
		"thanks": "Вижу, руки у тебя на месте.",
	},
}

@export var npc_id: String = "innkeeper"

var _data: Dictionary = {}
var _done: bool = false
var _claimed: bool = false
var _start_kills: int = 0
var _start_builds: int = 0
var _label: Label3D
var _marker: MeshInstance3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("quest_giver")
	_data = NPCS.get(npc_id, NPCS["innkeeper"])
	_build_visual()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)

func _build_visual() -> void:
	var robe := Color(0.42, 0.36, 0.28)
	if npc_id == "blacksmith":
		robe = Color(0.36, 0.30, 0.24)
	elif npc_id == "guard":
		robe = Color(0.30, 0.34, 0.42)
	elif npc_id == "architect":
		robe = Color(0.34, 0.38, 0.30)
	WB.mesh_node(self, WB.box_mesh(Vector3(0.42, 0.95, 0.3)), Vector3(0, 0.95, 0),
		WB.mat(robe))
	WB.mesh_node(self, WB.box_mesh(Vector3(0.28, 0.28, 0.28)), Vector3(0, 1.58, 0),
		WB.mat(Color(0.86, 0.68, 0.53)))
	WB.mesh_node(self, WB.box_mesh(Vector3(0.34, 0.16, 0.34)), Vector3(0, 1.76, 0),
		WB.mat(robe.darkened(0.35)))
	_label = WB.label3d(self, String(_data["name"]), Vector3(0, 2.1, 0),
		Color(1.0, 0.92, 0.6), 28)
	_label.pixel_size = 0.009
	_marker = WB.mesh_node(self, WB.sphere_mesh(0.13, 6, 4), Vector3(0, 2.45, 0),
		WB.mat(Color(1.0, 0.85, 0.25), 0.0, 0.3, Color(1.0, 0.8, 0.2), 3.0))
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 2.0, 0.7)
	cs.shape = shape
	cs.position = Vector3(0, 1.0, 0)
	add_child(cs)

func _tick() -> void:
	# Пометка «!» над головой, пока задание не сдано: 1 Гц, дёшево.
	if _marker:
		_marker.visible = not _claimed
	if _done or _claimed:
		return
	match String(_data["kind"]):
		"kills":
			if GameState.enemies_defeated - _start_kills >= int(_data["amount"]):
				_complete()
		"builds":
			if GameState.camp_objects.size() - _start_builds >= int(_data["amount"]):
				_complete()
		"bring":
			if int(GameState.inventory.get(String(_data["item"]), 0)) >= int(_data["amount"]):
				_complete()

func _complete() -> void:
	_done = true
	if _label:
		_label.text = String(_data["name"]) + " (готово)"
		_label.modulate = Color(0.7, 1.0, 0.7)
	GameState.log_msg("%s: «Похоже, ты справился. Подойди, забери награду»." % String(_data["name"]))

func progress_text() -> String:
	if _claimed:
		return "задание выполнено"
	if not _done:
		match String(_data["kind"]):
			"kills":
				return "%d / %d" % [GameState.enemies_defeated - _start_kills,
					int(_data["amount"])]
			"builds":
				return "%d / %d" % [GameState.camp_objects.size() - _start_builds,
					int(_data["amount"])]
			"bring":
				return "%d / %d" % [int(GameState.inventory.get(String(_data["item"]), 0)),
					int(_data["amount"])]
	return "готово к сдаче"

func interact(_player: Node3D) -> void:
	if _claimed:
		GameState.log_msg("%s: «Спасибо ещё раз»." % String(_data["name"]))
		return
	if not _done:
		if _start_kills == 0 and _start_builds == 0 and String(_data["kind"]) != "bring":
			_start_kills = GameState.enemies_defeated
			_start_builds = GameState.camp_objects.size()
		GameState.log_msg("%s: «%s» — %s (%s)" % [String(_data["name"]),
			String(_data["look"]), String(_data["goal"]), progress_text()])
		ChronicleManager.log_event("quest_giver", "Взято поручение: %s." % String(_data["goal"]))
		return
	# Сдача
	if String(_data["kind"]) == "bring":
		if not GameState.take_item(String(_data["item"]), int(_data["amount"])):
			GameState.log_msg("Нужно %d %s." % [int(_data["amount"]), String(_data["item"])])
			return
	var reward: Dictionary = _data["reward"]
	GameState.add_gold(int(reward.get("gold", 0)))
	GameState.add_xp(int(reward.get("xp", 0)))
	FactionManager.add_rep("free_stalkers", 20)
	_claimed = true
	_done = true
	if _label:
		_label.text = String(_data["name"])
		_label.modulate = Color(0.7, 0.75, 0.7)
	GameState.log_msg("%s: «%s» +%d крышек, +%d XP." % [String(_data["name"]),
		String(_data["thanks"]), int(reward.get("gold", 0)), int(reward.get("xp", 0))])
	ChronicleManager.log_event("quest_giver", "Сдано поручение: %s." % String(_data["goal"]))
	AudioDirector.play("levelup")
