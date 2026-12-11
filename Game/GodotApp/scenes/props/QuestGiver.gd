extends StaticBody3D

## Квестодатель (Log Horizon: люди Акибы на улицах).
## Даёт короткие побочные задания — «принеси», «зачисти», «построй».
## Награда и текст зависят от персонажа, поэтому одна сцена работает
## для нескольких NPC разных профессий.

const WB := preload("res://core/WorldBuilder.gd")
const ScultaModels := preload("res://core/ScultaModels.gd")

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
var _accepted: bool = false
var _done: bool = false
var _claimed: bool = false
var _label: Label3D
var _marker: MeshInstance3D
var _visual_root: Node3D
var _arm_left: Node3D
var _arm_right: Node3D
var _player: Node3D = null
var _face_retry: float = 0.0
var _idle_time: float = 0.0

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("quest_giver")
	WB.mark_build_blocker(self)
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_data = NPCS.get(npc_id, NPCS["innkeeper"])
	var state := QuestManager._npc_quest_state(npc_id)
	_accepted = bool(state.get("accepted", false))
	_claimed = bool(state.get("claimed", false))
	_done = _accepted and not _claimed and _progress() >= int(_data["amount"])
	_build_visual()
	if _done:
		_set_ready_visual()
	elif _claimed and _label:
		_label.modulate = Color(0.7, 0.75, 0.7)
	if _marker:
		_marker.visible = not _claimed and (not _accepted or _done)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)

func _build_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "Visual"
	add_child(_visual_root)
	var robe := Color(0.42, 0.36, 0.28)
	if npc_id == "blacksmith":
		robe = Color(0.36, 0.30, 0.24)
	elif npc_id == "guard":
		robe = Color(0.30, 0.34, 0.42)
	elif npc_id == "architect":
		robe = Color(0.34, 0.38, 0.30)
	var model := ScultaModels.make_model("quest_npc")
	if model:
		_visual_root.add_child(model)
		var torso := model.find_child("npc_torso", true, false) as MeshInstance3D
		var legs := model.find_child("npc_legs", true, false) as MeshInstance3D
		var hood := model.find_child("npc_hood", true, false) as MeshInstance3D
		if torso:
			torso.material_override = WB.mat(robe)
		if legs:
			legs.material_override = WB.mat(robe.darkened(0.38))
		if hood:
			hood.material_override = WB.mat(robe.darkened(0.35))
	else:
		WB.mesh_node(_visual_root, WB.box_mesh(Vector3(0.42, 0.95, 0.3)), Vector3(0, 0.95, 0),
			WB.mat(robe))
		WB.mesh_node(_visual_root, WB.box_mesh(Vector3(0.28, 0.28, 0.28)), Vector3(0, 1.58, 0),
			WB.mat(Color(0.86, 0.68, 0.53)))
		WB.mesh_node(_visual_root, WB.box_mesh(Vector3(0.34, 0.16, 0.34)), Vector3(0, 1.76, 0),
			WB.mat(robe.darkened(0.35)))
	_arm_left = Node3D.new()
	_arm_left.position = Vector3(-0.29, 1.36, 0)
	_visual_root.add_child(_arm_left)
	WB.mesh_node(_arm_left, WB.box_mesh(Vector3(0.13, 0.54, 0.15)), Vector3(0, -0.24, 0),
		WB.mat(robe.darkened(0.16)))
	_arm_right = Node3D.new()
	_arm_right.position = Vector3(0.29, 1.36, 0)
	_visual_root.add_child(_arm_right)
	WB.mesh_node(_arm_right, WB.box_mesh(Vector3(0.13, 0.54, 0.15)), Vector3(0, -0.24, 0),
		WB.mat(robe.darkened(0.16)))
	_build_role_prop()
	_label = WB.label3d(_visual_root, String(_data["name"]), Vector3(0, 2.1, 0),
		Color(1.0, 0.92, 0.6), 28)
	_label.pixel_size = 0.009
	_marker = WB.mesh_node(_visual_root, WB.sphere_mesh(0.13, 6, 4), Vector3(0, 2.45, 0),
		WB.mat(Color(1.0, 0.85, 0.25), 0.0, 0.3, Color(1.0, 0.8, 0.2), 3.0))
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 2.0, 0.7)
	cs.shape = shape
	cs.position = Vector3(0, 1.0, 0)
	add_child(cs)

func _build_role_prop() -> void:
	var hand := _arm_right if _arm_right else _visual_root
	match npc_id:
		"innkeeper":
			WB.mesh_node(hand, WB.cyl_mesh(0.075, 0.18, 8), Vector3(0.07, -0.34, -0.16),
				WB.mat(Color(0.64, 0.42, 0.22)))
		"blacksmith":
			WB.mesh_node(hand, WB.cyl_mesh(0.04, 0.68, 6), Vector3(0.07, -0.44, -0.08),
				WB.mat(Color(0.32, 0.2, 0.12)))
			WB.mesh_node(hand, WB.box_mesh(Vector3(0.28, 0.14, 0.16)),
				Vector3(0.07, -0.06, -0.08), WB.mat(Color(0.48, 0.5, 0.52), 0.75, 0.3))
		"guard":
			WB.mesh_node(hand, WB.cyl_mesh(0.035, 1.55, 6), Vector3(0.09, -0.11, -0.04),
				WB.mat(Color(0.28, 0.2, 0.12)))
			WB.mesh_node(hand, WB.box_mesh(Vector3(0.14, 0.26, 0.08)),
				Vector3(0.09, 0.74, -0.04), WB.mat(Color(0.72, 0.75, 0.78), 0.8, 0.2))
		"architect":
			WB.mesh_node(hand, WB.box_mesh(Vector3(0.3, 0.42, 0.1)),
				Vector3(0.07, -0.31, 0.05), WB.mat(Color(0.72, 0.62, 0.4)))
			WB.mesh_node(hand, WB.box_mesh(Vector3(0.32, 0.06, 0.12)),
				Vector3(0.07, -0.31, -0.02), WB.mat(Color(0.4, 0.28, 0.16)))

func _process(delta: float) -> void:
	_idle_time += delta
	if _visual_root:
		_visual_root.position.y = sin(_idle_time * 2.0) * 0.025
	if not is_instance_valid(_player):
		_face_retry -= delta
		if _face_retry <= 0.0:
			_face_retry = 1.0
			_player = get_tree().get_first_node_in_group("player") as Node3D
		if not is_instance_valid(_player):
			return
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var idle_sway := sin(_idle_time * 1.6) * 0.035
	var greeting := -0.18 if to_player.length_squared() < 16.0 else 0.0
	if _arm_left:
		_arm_left.rotation.x = lerp_angle(_arm_left.rotation.x,
			idle_sway + greeting * 0.35, minf(1.0, delta * 3.0))
	if _arm_right:
		_arm_right.rotation.x = lerp_angle(_arm_right.rotation.x,
			-idle_sway + greeting, minf(1.0, delta * 3.0))
	if to_player.length_squared() > 144.0:
		return
	var target_yaw := atan2(to_player.x, to_player.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 4.0))

func _progress() -> int:
	return QuestManager._npc_quest_progress(npc_id, String(_data["kind"]),
		int(_data["amount"]), String(_data.get("item", "")))

func _tick() -> void:
	var was_done := _done
	var was_claimed := _claimed
	var state := QuestManager._npc_quest_state(npc_id)
	_accepted = bool(state.get("accepted", false))
	_claimed = bool(state.get("claimed", false))
	_done = _accepted and not _claimed and _progress() >= int(_data["amount"])
	if _done and not was_done:
		_complete()
	elif _claimed and _label:
		_label.text = String(_data["name"])
		_label.modulate = Color(0.7, 0.75, 0.7)
	elif (was_done or was_claimed) and _label:
		_label.text = String(_data["name"])
		_label.modulate = Color(1.0, 0.92, 0.6)
	# Восклицание видно у нового поручения и у готового к сдаче.
	if _marker:
		_marker.visible = not _claimed and (not _accepted or _done)
	if _done or _claimed or not _accepted:
		return

func _set_ready_visual() -> void:
	if _label:
		_label.text = String(_data["name"]) + " (готово)"
		_label.modulate = Color(0.7, 1.0, 0.7)

func _complete() -> void:
	_done = true
	_set_ready_visual()
	GameState.log_msg("%s: «Похоже, ты справился. Подойди, забери награду»." % String(_data["name"]))

func progress_text() -> String:
	if _claimed:
		return "задание выполнено"
	if not _accepted:
		return "не принято"
	if _done:
		return "готово к сдаче"
	return "%d / %d" % [_progress(), int(_data["amount"])]

func interact(_player: Node3D) -> void:
	QuestManager.register_interaction(self)
	var state := QuestManager._npc_quest_state(npc_id)
	_accepted = bool(state.get("accepted", false))
	_claimed = bool(state.get("claimed", false))
	_done = _accepted and not _claimed and _progress() >= int(_data["amount"])
	if _claimed:
		GameState.log_msg("%s: «Спасибо ещё раз»." % String(_data["name"]))
		return
	if not _accepted:
		if not QuestManager._accept_npc_quest(npc_id, String(_data["kind"])):
			GameState.log_msg("Сейчас это поручение недоступно.")
			return
		_accepted = true
		GameState.log_msg("%s: «%s» — %s (%s)" % [String(_data["name"]),
			String(_data["look"]), String(_data["goal"]), progress_text()])
		ChronicleManager.log_event("quest_giver", "Взято поручение: %s." % String(_data["goal"]))
		return
	if not _done:
		GameState.log_msg("%s: «Не забудь: %s» (%s)." % [String(_data["name"]),
			String(_data["goal"]), progress_text()])
		return
	var reward: Dictionary = _data["reward"]
	if not QuestManager._claim_npc_quest(npc_id, String(_data["kind"]),
			int(_data["amount"]), String(_data.get("item", "")), reward):
		GameState.log_msg("Не удалось выдать награду — проверьте требования поручения.")
		return
	_claimed = true
	_done = true
	if _label:
		_label.text = String(_data["name"])
		_label.modulate = Color(0.7, 0.75, 0.7)
	GameState.log_msg("%s: «%s» +%d крышек, +%d XP." % [String(_data["name"]),
		String(_data["thanks"]), int(reward.get("gold", 0)), int(reward.get("xp", 0))])
	ChronicleManager.log_event("quest_giver", "Сдано поручение: %s." % String(_data["goal"]))
	AudioDirector.play("levelup")
