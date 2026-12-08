extends Node3D

const REG := preload("res://core/Registry.gd")

## Режим строительства C.A.M.P. (Fallout 76).
##
## Сетка с шагом 4 м. Призрак объекта висит перед игроком и «прилипает» к клетке;
## занятость клеток отслеживается словарём, форма — физическим запросом в physics tick.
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
var _placement_checked_cell := Vector2i(9999, 9999)
var _ghost_valid: bool = false
var _ghost_blocked: bool = false
var _placement_shape: BoxShape3D = null
var _placement_query: PhysicsShapeQueryParameters3D = null
var _hint: Label3D = null

func _ready() -> void:
	add_to_group("camp_builder")
	set_physics_process(false)

func bind_player(p: Node3D) -> void:
	player = p

# ---------------------------------------------------------------- режим

func enter_build_mode(kind: String = "wall") -> void:
	current_kind = kind if BuildableScript.KINDS.has(kind) else "wall"
	is_active = true
	set_physics_process(true)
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
	set_physics_process(false)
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
		_ghost.remove_child(child)
		child.queue_free()
	_hint = null
	var data: Dictionary = BuildableScript.kind_data(current_kind)
	var footprint: Vector3 = data["footprint"]
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = footprint
	mesh.mesh = box
	mesh.position = Vector3(0, footprint.y * 0.5, 0)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(mesh)
	if _hint == null:
		_hint = WB.label3d(_ghost, "", Vector3(0, footprint.y + 0.8, 0), Color(1.0, 0.9, 0.5), 32)
		_hint.pixel_size = 0.008
	_placement_checked_cell = Vector2i(9999, 9999)
	_ghost_valid = false
	_ghost_blocked = false
	_apply_ghost_color()
	_update_hint()

func _apply_ghost_color() -> void:
	if _ghost == null:
		return
	var mesh := _ghost.get_child(0) as MeshInstance3D
	if mesh:
		var color: Color = BuildableScript.kind_data(current_kind)["color"]
		mesh.material_override = WB.ghost(color.lightened(0.3) if _ghost_valid
			else Color(1.0, 0.35, 0.3), 0.45)

func set_kind(kind: String) -> void:
	current_kind = kind if BuildableScript.KINDS.has(kind) else "wall"
	if is_active:
		_rebuild_ghost()

# ---------------------------------------------------------------- призрак

func _physics_process(_delta: float) -> void:
	if not is_active:
		return
	if player == null or not is_instance_valid(player):
		_invalidate_placement_state()
		return
	var origin: Node3D = player.get("pivot") if player.get("pivot") else player
	var forward := -origin.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		_invalidate_placement_state()
		return
	var target := player.global_position + forward.normalized() * 3.6
	var snapped := Vector2i(roundi(target.x / GRID), roundi(target.z / GRID))
	var cell_changed := snapped != _ghost_cell
	var old_valid := _ghost_valid
	var old_blocked := _ghost_blocked
	if cell_changed:
		_ghost_cell = snapped
		var world := Vector3(float(snapped.x) * GRID, 0.0, float(snapped.y) * GRID)
		if _ghost:
			_ghost.position = world
	# Physics-space queries run only in the physics callback; the cached result
	# is consumed by input events between physics ticks.
	_refresh_placement_state(snapped)
	if cell_changed or old_valid != _ghost_valid or old_blocked != _ghost_blocked:
		_apply_ghost_color()
		_update_hint()

func _invalidate_placement_state() -> void:
	var state_changed := _ghost_valid or _ghost_blocked
	_placement_checked_cell = Vector2i(9999, 9999)
	_ghost_valid = false
	_ghost_blocked = false
	if state_changed:
		_apply_ghost_color()
		_update_hint()

func _refresh_placement_state(cell: Vector2i) -> void:
	_placement_checked_cell = cell
	var in_bounds := _cell_is_valid(cell)
	_ghost_blocked = in_bounds and not _placement_space_clear(cell)
	_ghost_valid = in_bounds and not _ghost_blocked

func _placement_space_clear(cell: Vector2i) -> bool:
	var world := get_world_3d()
	if world == null:
		return false
	var data: Dictionary = BuildableScript.kind_data(current_kind)
	var footprint: Vector3 = data["footprint"]
	if _placement_shape == null:
		_placement_shape = BoxShape3D.new()
	if _placement_query == null:
		_placement_query = PhysicsShapeQueryParameters3D.new()
	_placement_shape.size = footprint + Vector3(0.08, 0.08, 0.08)
	_placement_query.shape = _placement_shape
	_placement_query.transform = Transform3D(Basis.IDENTITY, Vector3(
		float(cell.x) * GRID, footprint.y * 0.5, float(cell.y) * GRID))
	_placement_query.collision_mask = WB.BUILD_BLOCKER_LAYER
	_placement_query.collide_with_bodies = true
	_placement_query.collide_with_areas = false
	return world.direct_space_state.intersect_shape(_placement_query, 1).is_empty()

func _cell_is_valid(cell: Vector2i, use_camp_core: bool = true,
		include_footprint: bool = true) -> bool:
	var world := Vector2(float(cell.x) * GRID, float(cell.y) * GRID)
	var anchor := Vector2.ZERO
	if use_camp_core:
		var core := REG.node3d(get_tree(), "camp_core")
		if core and is_instance_valid(core):
			anchor = Vector2(core.global_position.x, core.global_position.z)
	var radius_padding := 0.0
	if include_footprint:
		var footprint: Vector3 = BuildableScript.kind_data(current_kind)["footprint"]
		radius_padding = Vector2(footprint.x, footprint.z).length() * 0.5
	return not _occupied.has(cell) and world.distance_to(anchor) + radius_padding <= MAX_RADIUS

func _update_hint() -> void:
	if _hint == null:
		return
	var data: Dictionary = BuildableScript.kind_data(current_kind)
	var cost_parts: Array[String] = []
	for id in (data["cost"] as Dictionary).keys():
		cost_parts.append("%s x%d" % [_ru_name(String(id)), int(data["cost"][id])])
	var status := "МОЖНО СТРОИТЬ" if _ghost_valid else (
		"ЗАНЯТО" if _occupied.has(_ghost_cell) else (
			"МЕШАЕТ ПРЕПЯТСТВИЕ" if _ghost_blocked else "СЛИШКОМ ДАЛЕКО"))
	var cost_text := ", ".join(PackedStringArray(cost_parts))
	_hint.text = "%s\n%s\n%s" % [String(data["name"]), cost_text, status]
	_hint.modulate = Color(0.6, 1.0, 0.6) if _ghost_valid else Color(1.0, 0.55, 0.45)

func _ru_name(id: String) -> String:
	var names := {"scrap": "хлам", "circuits": "электроника", "stimpak": "стимпак",
		"radaway": "радавейн", "water": "вода", "food": "еда", "ammo": "патроны"}
	return String(names.get(id, id))

# ---------------------------------------------------------------- постройка

func try_place() -> bool:
	if not is_active:
		return false
	# Input может прийти между physics ticks — используем последний результат
	# безопасного запроса и не обращаемся к PhysicsDirectSpaceState здесь.
	if _placement_checked_cell != _ghost_cell or not _cell_is_valid(_ghost_cell):
		_ghost_valid = false
		_ghost_blocked = false
		_apply_ghost_color()
		_update_hint()
	if not _ghost_valid:
		GameState.log_msg("Здесь строить нельзя.")
		return false
	var data: Dictionary = BuildableScript.kind_data(current_kind)
	if not GameState.spend_items(data["cost"]):
		GameState.log_msg("Не хватает материалов на «%s»." % String(data["name"]))
		return false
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
			remove_child(child)
			child.queue_free()
	_occupied.clear()
	var restored: Array = []
	for entry in GameState.camp_objects:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var raw_x: Variant = entry.get("x", null)
		var raw_z: Variant = entry.get("z", null)
		if typeof(raw_x) not in [TYPE_INT, TYPE_FLOAT] or typeof(raw_z) not in [TYPE_INT, TYPE_FLOAT]:
			continue
		var x_number := float(raw_x)
		var z_number := float(raw_z)
		if absf(x_number) > 1000.0 or absf(z_number) > 1000.0:
			continue
		var kind := String(entry.get("kind", "wall"))
		if not BuildableScript.KINDS.has(kind):
			continue
		var gx := int(raw_x)
		var gz := int(raw_z)
		if x_number != float(gx) or z_number != float(gz):
			continue
		var cell := Vector2i(gx, gz)
		# При повторной записи одной клетки сохраняем только первое корректное
		# здание; иначе в сцене появятся дубликаты с одной записью занятости.
		if _occupied.has(cell):
			continue
		# Сохраняем здания из старых сейвов, где радиус считался от (0, 0),
		# и новые размещения, где он отсчитывается от ядра C.A.M.P.
		var in_legacy_radius := _cell_is_valid(cell, false, false)
		var in_camp_radius := _cell_is_valid(cell, true, false)
		if not in_legacy_radius and not in_camp_radius:
			continue
		var clean_entry := {"x": gx, "z": gz, "kind": kind}
		restored.append(clean_entry)
		spawn_from_entry(clean_entry)
	GameState.camp_objects = restored
	if restored.size() > 0:
		GameState.log_msg("C.A.M.P. восстановлен: %d построек." % restored.size())

## Освобождает клетку и удаляет её запись при уничтожении постройки.
func release_buildable(gx: int, gz: int, buildable: Node) -> void:
	var cell := Vector2i(gx, gz)
	if _occupied.get(cell) == buildable:
		_occupied.erase(cell)
	GameState.camp_objects = GameState.camp_objects.filter(func(entry):
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		return int(entry.get("x", 0)) != gx or int(entry.get("z", 0)) != gz)
	if cell == _ghost_cell and is_active:
		_placement_checked_cell = Vector2i(9999, 9999)
		_ghost_valid = false
		_ghost_blocked = false
		_apply_ghost_color()
		_update_hint()

func occupied_count() -> int:
	return _occupied.size()

func cell_for_position(pos: Vector3) -> Vector2i:
	return Vector2i(roundi(pos.x / GRID), roundi(pos.z / GRID))
