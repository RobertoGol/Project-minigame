extends "res://scenes/enemies/Enemy.gd"

## Рейдовый босс (Альфа-Бегемот): телеграфирует удар по площади красным
## кругом на земле, даёт 1.4 с на выход из зоны.

const WB := preload("res://core/WorldBuilder.gd")

var slam_cooldown: float = 6.0
var _slam_timer: float = 6.0
var _telegraph: MeshInstance3D
var _telegraph_time: float = 0.0
var _telegraph_hit: bool = false

func _ready() -> void:
	enemy_id = "behemoth"
	is_boss = true
	scale_mult = 1.35
	super._ready()
	_build_telegraph()

func _build_telegraph() -> void:
	_telegraph = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.02
	cyl.radial_segments = 20
	_telegraph.mesh = cyl
	_telegraph.scale = Vector3(4.4, 1.0, 4.4)
	_telegraph.material_override = WB.mat(Color(1.0, 0.15, 0.10, 0.45), 0.0, 1.0,
		Color(1.0, 0.2, 0.1), 2.4)
	_telegraph.position = Vector3(0, 0.05, 0)
	_telegraph.visible = false
	_telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_telegraph)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_slam_timer -= delta
	if _telegraph_time > 0.0:
		_telegraph_time -= delta
		var grow := 4.4 * (1.0 + (1.4 - _telegraph_time) * 0.2)
		_telegraph.scale = Vector3(grow, 1.0, grow)
		if _telegraph_time <= 0.0 and not _telegraph_hit:
			_telegraph_hit = true
			_telegraph.visible = false
			_resolve_slam()
		return
	if _slam_timer <= 0.0 and aggro > 0.0 and hp > 0.0:
		_slam_timer = slam_cooldown
		_telegraph_time = 1.4
		_telegraph_hit = false
		_telegraph.visible = true
		GameState.log_msg("Альфа-Бегемот заносит кулак — уходите из красного круга!")

func _resolve_slam() -> void:
	if not is_instance_valid(_player):
		return
	var dist := global_position.distance_to(_player.global_position)
	if dist <= 4.6:
		GameState.damage_player(34.0, "heavy", "slam")
		GameState.log_msg("Ударная волна! HP: %d" % int(GameState.hp))
	else:
		GameState.log_msg("Вы успели выйти из зоны удара.")
