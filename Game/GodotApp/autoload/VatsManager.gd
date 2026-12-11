extends Node

## V.A.T.S. (Fallout 76): замедленное прицеливание по частям тела.
## Мобильная версия — расход AP за выстрел, таймер авто-выхода по AP.

signal vats_toggled(active: bool, target: Node3D)
signal vats_shot(hit: bool, part: String, damage: float)

var is_active: bool = false
var selected_target: Node3D = null
var selected_part: String = "torso"
var ap_drain_per_sec: float = 4.0
var _drain_accum: float = 0.0

const PARTS := ["torso", "head", "arms", "legs"]

const PART_MODIFIERS := {
	"torso": {"chance_mod": 1.0, "dmg_mult": 1.0, "ap_cost": 20.0},
	"head": {"chance_mod": 0.55, "dmg_mult": 2.2, "ap_cost": 30.0},
	"arms": {"chance_mod": 0.75, "dmg_mult": 0.8, "ap_cost": 25.0},
	"legs": {"chance_mod": 0.75, "dmg_mult": 0.8, "ap_cost": 25.0},
}

func _ready() -> void:
	set_process(true)

## Ближайшая живая цель в радиусе — чтобы V.A.T.S. не требовал точного прицела.
func find_target(player_pos: Vector3, max_dist: float = 32.0) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var d := player_pos.distance_to((node as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = node as Node3D
	return best

func toggle_vats(target: Node3D = null) -> void:
	if is_active or target == null:
		is_active = false
		selected_target = null
	else:
		is_active = true
		selected_target = target
		selected_part = "torso"
	emit_signal("vats_toggled", is_active, selected_target)

func cycle_part() -> void:
	if not is_active:
		return
	var idx := (PARTS.find(selected_part) + 1) % PARTS.size()
	selected_part = PARTS[idx]
	GameState.log_msg("V.A.T.S.: цель — " + selected_part.to_upper())

func _process(delta: float) -> void:
	if not is_active:
		return
	if not is_instance_valid(selected_target) or GameState.ap <= 1.0:
		toggle_vats(null)
		return
	# Дренаж AP не чаще 1 раза в секунду (мобильная экономия CPU и UI-сигналов).
	_drain_accum += delta
	if _drain_accum < 1.0:
		return
	GameState.ap = maxf(0.0, GameState.ap - ap_drain_per_sec * _drain_accum)
	_drain_accum = 0.0

func calculate_hit_chance(distance: float, part: String) -> int:
	var base: float = 95.0 - distance * 2.2 + float(GameState.special["P"]) * 3.0 \
		+ float(PerkManager.vats_bonus())
	var mod: float = float(PART_MODIFIERS.get(part, PART_MODIFIERS["torso"])["chance_mod"])
	return clampi(int(base * mod), 5, 95)

func execute_shot(player_pos: Vector3) -> bool:
	if not is_active or not is_instance_valid(selected_target):
		return false
	var mod: Dictionary = PART_MODIFIERS.get(selected_part, PART_MODIFIERS["torso"])
	var cost: float = float(mod["ap_cost"])
	if GameState.ap < cost:
		GameState.log_msg("Недостаточно AP для выстрела.")
		return false
	if int(GameState.inventory.get("ammo", 0)) <= 0:
		GameState.log_msg("Патронов нет!")
		return false

	GameState.ap -= cost
	GameState.inventory["ammo"] = int(GameState.inventory["ammo"]) - 1
	var dist := player_pos.distance_to(selected_target.global_position)
	var chance := calculate_hit_chance(dist, selected_part)
	var hit := randi() % 100 < chance
	var dmg := 0.0
	if hit:
		dmg = (18.0 + float(GameState.special["P"]) * 2.0) * float(mod["dmg_mult"])
		if selected_target.has_method("take_damage"):
			selected_target.take_damage(dmg, selected_part, 35.0,
			WeaponManager.damage_type(), "projectile")
		GameState.log_msg("V.A.T.S.: попадание в %s (%d%%), урон %d." % [selected_part, chance, int(dmg)])
	else:
		GameState.log_msg("V.A.T.S.: промах (%d%%)." % chance)
	GameState.emit_signal("stats_updated")
	emit_signal("vats_shot", hit, selected_part, dmg)
	return hit
