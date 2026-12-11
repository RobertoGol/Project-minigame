extends RefCounted

## Боевые эффекты без внешних ассетов: реакции на поверхность и тип удара,
## плюс пепел/пыль при смерти. Эффекты ограничены для мобильных устройств.

const EFFECTS_CAP := 10
const DEFAULT_SURFACE := "flesh"

const SURFACE_PROFILES := {
	"flesh": {
		"color": Color(0.82, 0.20, 0.16), "count": 7, "lifetime": 0.42,
		"speed": 2.8, "spread": 52.0, "radius": 0.10, "gravity": 4.5,
		"scale_min": 0.45, "scale_max": 0.95, "mesh_size": Vector2(0.07, 0.09),
	},
	"metal": {
		"color": Color(1.0, 0.76, 0.26), "count": 9, "lifetime": 0.32,
		"speed": 4.8, "spread": 34.0, "radius": 0.07, "gravity": 8.0,
		"scale_min": 0.35, "scale_max": 0.72, "mesh_size": Vector2(0.035, 0.045),
	},
	"wood": {
		"color": Color(0.72, 0.43, 0.20), "count": 8, "lifetime": 0.55,
		"speed": 3.4, "spread": 46.0, "radius": 0.12, "gravity": 9.0,
		"scale_min": 0.55, "scale_max": 1.2, "mesh_size": Vector2(0.045, 0.14),
	},
	"stone": {
		"color": Color(0.62, 0.67, 0.72), "count": 8, "lifetime": 0.48,
		"speed": 3.8, "spread": 42.0, "radius": 0.10, "gravity": 10.0,
		"scale_min": 0.5, "scale_max": 1.05, "mesh_size": Vector2(0.085, 0.08),
	},
	"earth": {
		"color": Color(0.48, 0.36, 0.24), "count": 7, "lifetime": 0.58,
		"speed": 1.8, "spread": 68.0, "radius": 0.18, "gravity": 3.2,
		"scale_min": 0.75, "scale_max": 1.4, "mesh_size": Vector2(0.12, 0.10),
	},
	"armor": {
		"color": Color(0.78, 0.88, 1.0), "count": 7, "lifetime": 0.28,
		"speed": 4.2, "spread": 30.0, "radius": 0.06, "gravity": 5.0,
		"scale_min": 0.3, "scale_max": 0.68, "mesh_size": Vector2(0.028, 0.05),
	},
	"shield": {
		"color": Color(0.28, 0.76, 1.0), "count": 10, "lifetime": 0.38,
		"speed": 2.4, "spread": 75.0, "radius": 0.16, "gravity": 0.0,
		"scale_min": 0.55, "scale_max": 1.25, "mesh_size": Vector2(0.12, 0.12),
	},
	"vehicle": {
		"color": Color(1.0, 0.48, 0.16), "count": 10, "lifetime": 0.40,
		"speed": 5.0, "spread": 28.0, "radius": 0.08, "gravity": 8.5,
		"scale_min": 0.38, "scale_max": 0.82, "mesh_size": Vector2(0.04, 0.055),
	},
}

static func _allowed() -> bool:
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null or loop.root == null:
		return true
	var perf := loop.root.get_node_or_null("PerfDirector")
	if perf == null:
		return true
	return int(perf.quality_step) < 2

static func _live_count(tree: SceneTree) -> int:
	if tree == null:
		return 0
	return tree.get_nodes_in_group("fx_burst").size()

## Resolve semantic surface on a damageable target or a world collider.
## Nodes can expose hit_surface(); generic geometry propagates hit_surface metadata.
static func surface_for_target(target: Node) -> String:
	if target == null:
		return DEFAULT_SURFACE
	var current: Node = target
	while current != null:
		if current.has_method("hit_surface"):
			var reported := String(current.call("hit_surface"))
			if SURFACE_PROFILES.has(reported):
				return reported
		var metadata_surface := String(current.get_meta("hit_surface", ""))
		if SURFACE_PROFILES.has(metadata_surface):
			return metadata_surface
		if current.is_in_group("vehicle"):
			return "vehicle"
		if current.is_in_group("buildable"):
			return "metal"
		current = current.get_parent()
	# Unknown physics scenery is hard material, not flesh. Damageable actors
	# keep the organic fallback for compatibility with existing call sites.
	return "stone" if target is CollisionObject3D else DEFAULT_SURFACE

## Public, deterministic profile resolver: used by combat and regression tests.
## Source changes the particle spread/speed; damage type adds an elemental tint
## without erasing the distinct base response of wood, flesh, metal, etc.
static func hit_profile(surface: String, damage_type: String = "physical",
		source_type: String = "") -> Dictionary:
	var key := surface if SURFACE_PROFILES.has(surface) else DEFAULT_SURFACE
	var result: Dictionary = SURFACE_PROFILES[key].duplicate()
	var source := source_type.strip_edges().to_lower()
	if source.is_empty():
		source = source_for_damage_type(damage_type)
	match source:
		"projectile":
			result["spread"] = maxf(18.0, float(result["spread"]) * 0.72)
			result["speed"] = float(result["speed"]) * 1.12
		"melee":
			result["spread"] = minf(82.0, float(result["spread"]) * 1.22)
		"explosion", "slam":
			result["count"] = mini(14, int(result["count"]) + 3)
			result["spread"] = minf(88.0, float(result["spread"]) * 1.35)
			result["speed"] = float(result["speed"]) * 1.18
		"magic":
			result["gravity"] = float(result["gravity"]) * 0.45
			result["spread"] = minf(85.0, float(result["spread"]) * 1.2)
	var tint := _damage_tint(damage_type)
	if tint.a > 0.0:
		var base_color: Color = result["color"]
		result["color"] = base_color.lerp(tint, 0.38)
	return result

static func source_for_damage_type(damage_type: String) -> String:
	var normalized := damage_type.to_lower()
	match normalized:
		"bullet", "arrow":
			return "projectile"
		"explosive":
			return "explosion"
		"heavy":
			return "melee"
	if normalized in ["magic", "arcane", "fire", "ice", "energy", "shock",
			"light", "dark", "nature", "radiation", "sound"]:
		return "magic"
	return "melee"

static func _damage_tint(damage_type: String) -> Color:
	match damage_type.to_lower():
		"fire": return Color(1.0, 0.28, 0.08)
		"ice": return Color(0.32, 0.78, 1.0)
		"energy", "light": return Color(0.42, 0.86, 1.0)
		"shock": return Color(0.65, 0.72, 1.0)
		"radiation": return Color(0.48, 0.92, 0.32)
		"magic", "arcane": return Color(0.72, 0.48, 1.0)
		"dark": return Color(0.46, 0.30, 0.62)
		"nature": return Color(0.44, 0.90, 0.44)
		"sound": return Color(0.82, 0.88, 1.0)
		_: return Color(0, 0, 0, 0)

## Material-aware combat hit. Call after gameplay damage/death state is committed,
## so cosmetic particles never interrupt rewards or lethal handling.
static func hit_impact(tree: SceneTree, parent: Node3D, pos: Vector3,
		surface: String = DEFAULT_SURFACE, damage_type: String = "physical",
		source_type: String = "", count_scale: float = 1.0,
		impact_direction: Vector3 = Vector3.ZERO) -> void:
	if parent == null or not is_instance_valid(parent) or not _allowed() \
			or _live_count(tree) >= EFFECTS_CAP:
		return
	var profile := hit_profile(surface, damage_type, source_type)
	var count := clampi(roundi(float(profile["count"]) * count_scale), 3, 14)
	_burst(tree, parent, pos, profile["color"], count,
		float(profile["lifetime"]), float(profile["speed"]),
		float(profile["spread"]), float(profile["radius"]),
		float(profile["gravity"]), float(profile["scale_min"]),
		float(profile["scale_max"]), profile["mesh_size"], impact_direction)

## Legacy call retained for heal/status visuals and existing scripts.
static func hit_sparks(tree: SceneTree, parent: Node3D, pos: Vector3,
		color: Color = Color(1.0, 0.72, 0.30), count: int = 8) -> void:
	if parent == null or not is_instance_valid(parent) or not _allowed() \
			or _live_count(tree) >= EFFECTS_CAP:
		return
	_burst(tree, parent, pos, color, count, 0.35, 3.2, 70.0, 0.16,
		6.0, 0.4, 0.9, Vector2(0.09, 0.09))

## Пепел/пыль на месте смерти врага — крупнее и медленнее искр.
static func death_puff(tree: SceneTree, parent: Node3D, pos: Vector3,
		color: Color = Color(0.55, 0.5, 0.42), count: int = 10) -> void:
	if parent == null or not is_instance_valid(parent) or not _allowed() \
			or _live_count(tree) >= EFFECTS_CAP:
		return
	_burst(tree, parent, pos + Vector3(0, 0.7, 0), color, count, 0.9, 1.6,
		70.0, 0.16, 6.0, 0.4, 0.9, Vector2(0.09, 0.09))

static func _burst(tree: SceneTree, parent: Node3D, pos: Vector3, color: Color,
		count: int, lifetime: float, speed: float, spread: float, radius: float,
		gravity: float, scale_min: float, scale_max: float, mesh_size: Vector2,
		impact_direction: Vector3 = Vector3.ZERO) -> void:
	if tree == null or parent == null or not is_instance_valid(parent):
		return
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = true
	p.local_coords = false
	p.position = pos
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius
	var direction := Vector3.UP
	if impact_direction.length_squared() > 0.001:
		direction = -impact_direction.normalized() + Vector3.UP * 0.25
	pm.direction = direction.normalized()
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -gravity, 0)
	pm.scale_min = scale_min
	pm.scale_max = scale_max
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = mesh_size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	quad.material = mat
	p.mesh = quad
	parent.add_child(p)
	# Only tree members are visible to SceneTree.get_nodes_in_group(), which
	# enforces the mobile effect cap. Tag after attaching to the tree.
	p.add_to_group("fx_burst")
	# Живёт ровно столько, сколько нужно частицам — дальше сам себя убирает.
	tree.create_timer(lifetime + 0.2, false).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())
