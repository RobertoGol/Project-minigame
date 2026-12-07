extends Node3D

const REG := preload("res://core/Registry.gd")

## Режим строительства C.A.M.P. (Fallout 76).
##
## Сетка 2×2 м. Призрак объекта висит перед игроком и «прилипает» к клетке,
## поэтому не нужна дорогая проверка коллизий: занятость — это словарь клеток.
## Постройки сохраняются в GameState.camp_objects и восстанавливаются при
## загрузке/смене локации (CampBuilder.restore()).

signal placed(kind: String, gx: int, gz: int)
signal build_mode_changed(active: bool)

const BuildableScript := preload("res://scenes/props/Buildable.gd")
const WB := preload("res://core/WorldBuilder.gd")

const GRID := 4.0          # шаг сетки в метрах
const MAX_RADIUS := 22.0   # дальность стройки от ядра лагеря

@export var is_active: bool = false
@export var current_kind: String = "wall"

var player: Node3D = null
var _ghost: Node3D = null
var _occupied: Dictionary = {}
var _ghost_cell := Vector2i(9999, 9999)
var _ghost_valid: bool = false
var _hint: Label3D = null

func _ready() -> void:
	add_to_group("camp_builder")
	set_process(false)

func bind_player(p: Node3D) -> void:
	player = p

# ---------------------------------------------------------------- режим

func enter_build_mode(kind: String = "wall") -> void:
	current_kind = kind if BuildableScript.KINDS.has(kind) else "wall"
	is_active = true
	set_process(true)
	if player == null:
		player = REG.node(get_tree(), "player") as Node3D
	if _ghost == null:
		_ghost = Node3D.new()
		_ghost.name = "BuildGhost"
		add_child(_ghost)
		_rebuild_ghost()
	build_mode_changed.emit(true)
	GameState.log_msg("Режим стройки: %s. Ведите призрак и нажмите ДЕЙСТВИЕ." % _kind_name())

func exit_build_mode() -> void:
	is_active = false
	set_process(false)
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	if _hint:
		_hint.queue_free()
		_hint = null
	build_mode_changed.emit(false)

func _kind_name() -> String:
	return String(BuildableScript.kind_data(current_kind)["name"])

func _rebuild_ghost() -> void:
	if _ghost == null:
		return
	for child in _ghost.get_children():
		child.queue_free()
	var color: Color = BuildableScript.kind_data(current_kind)["color"]
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(GRID * 0.45, 1.2, GRID * 0.45)
	mesh.mesh = box
	mesh.position = Vector3(0, 0.6, 0)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(mesh)
	_apply_ghost_color()
	if _hint == null:
		_hint = WB.label3d(_ghost, "", Vector3(0, 2.0, 0), Color(1.0, 0.9, 0.5), 32)
		_hint.pixel_size = 0.008

func _apply_ghost_color() -> void:
	if _ghost == null:
		return
	var mesh := _ghost.get_child(0) as MeshInstance3D
	if mesh:
		var color: Color = BuildableScript.kind_data(current_kind)["color"]
		mesh.material_override = WB.ghost(color.lightened(0.3) if _ghost_valid
			else Color(1.0, 0.35, 0.3), 0.45)

func set_kind(kind: String) -> void:
	current_kind = kind
	if is_active:
		_rebuild_ghost()

# ---------------------------------------------------------------- призрак

func _process(_delta: float) -> void:
	if not is_active or player == null or not is_instance_valid(player):
		return
	var origin: Node3D = player.get("pivot") if player.get("pivot") else player
	var forward := -origin.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return
	var target := player.global_position + forward.normalized() * 3.6
	var snapped := Vector2i(roundi(target.x / GRID), roundi(target.z / GRID))
	if snapped == _ghost_cell:
		return
	_ghost_cell = snapped
	var world := Vector3(float(snapped.x) * GRID, 0.0, float(snapped.y) * GRID)
	if _ghost:
		_ghost.position = world
	var dist_from_core := world.length()
	_ghost_valid = not _occupied.has(snapped) and dist_from_core <= MAX_RADIUS
	_apply_ghost_color()
	if _hint:
		var data: Dictionary = BuildableScript.kind_data(current_kind)
		var cost_parts: Array[String] = []
		for id in (data["cost"] as Dictionary).keys():
			cost_parts.append("%s x%d" % [_ru_name(String(id)), int(data["cost"][id])])
		_hint.text = "%s\n%s\n%s" % [String(data["name"]), ", ".join(PackedStringArray(cost_parts)),
			"МОЖНО СТРОИТЬ" if _ghost_valid else ("ЗАНЯТО" if _occupied.has(snapped) else "СЛИШКОМ ДАЛЕКО")]
		_hint.modulate = Color(0.6, 1.0, 0.6) if _ghost_valid else Color(1.0, 0.55, 0.45)

func _ru_name(id: String) -> String:
	var names := {"scrap": "хлам", "circuits": "электроника", "stimpak": "стимпак",
		"radaway": "радавейн", "water": "вода", "food": "еда", "ammo": "патроны"}
	return String(names.get(id, id))

# ---------------------------------------------------------------- постройка

func try_place() -> bool:
	if not is_active:
		return false
	if not _ghost_valid:
		GameState.log_msg("Здесь строить нельзя.")
		return false
	var data: Dictionary = BuildableScript.kind_data(current_kind)
	if not GameState.has_items(data["cost"]):
		GameState.log_msg("Не хватает материалов на «%s»." % String(data["name"]))
		return false
	GameState.spend_items(data["cost"])
	var entry := {"x": _ghost_cell.x, "z": _ghost_cell.y, "kind": current_kind}
	GameState.camp_objects.append(entry)
	spawn_from_entry(entry)
	placed.emit(current_kind, _ghost_cell.x, _ghost_cell.y)
	QuestManager.register_build(current_kind)
	StatsManager.register_build()
	FactionManager.register_daily("builds")
	ChronicleManager.log_event("first_build", "Построено: %s." % String(data["name"]))
	GameState.log_msg("Построено: %s." % String(data["name"]))
	AudioDirector.play("ui")
	return true

func spawn_from_entry(entry: Dictionary) -> Node3D:
	var kind := String(entry.get("kind", "wall"))
	var gx := int(entry.get("x", 0))
	var gz := int(entry.get("z", 0))
	var node := BuildableScript.new()
	node.setup(kind, gx, gz)
	node.name = "Build_%d_%d" % [gx, gz]
	node.position = Vector3(float(gx) * GRID, 0.0, float(gz) * GRID)
	add_child(node)
	_occupied[Vector2i(gx, gz)] = node
	return node

## Восстанавливает все сохранённые постройки (после загрузки или перехода).
func restore() -> void:
	for child in get_children():
		if child.has_method("setup"):
			child.queue_free()
	_occupied.clear()
	for entry in GameState.camp_objects:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		spawn_from_entry(entry)
	if GameState.camp_objects.size() > 0:
		GameState.log_msg("C.A.M.P. восстановлен: %d построек." % GameState.camp_objects.size())

func occupied_count() -> int:
	return _occupied.size()

func cell_for_position(pos: Vector3) -> Vector2i:
	return Vector2i(roundi(pos.x / GRID), roundi(pos.z / GRID))
