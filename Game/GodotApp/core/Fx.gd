extends RefCounted

## Лёгкие эффекты без ассетов: искры при попадании и пепел при смерти врага.
##
## Оптимизация: CPUParticles3D на 6–10 частиц, one_shot, сам удаляется по
## таймеру; на низких настройках качества (PerfDirector.quality_step >= 2)
## эффекты не создаются вовсе. Одновременно живёт не больше EFFECTS_CAP
## систем — на мобиле это страхует от «мусорных» кадров.

const EFFECTS_CAP := 10

static func _allowed() -> bool:
	var perf := Engine.get_main_loop().root.get_node_or_null("PerfDirector")
	if perf == null:
		return true
	return int(perf.quality_step) < 2

static func _live_count(tree: SceneTree) -> int:
	var group := tree.get_nodes_in_group("fx_burst")
	return group.size()

## Вспышка искр в точке удара. color — цвет материала врага/крови.
static func hit_sparks(tree: SceneTree, parent: Node3D, pos: Vector3,
		color: Color = Color(1.0, 0.72, 0.30), count: int = 8) -> void:
	print("[GameplayTest] Fx.hit_sparks entered")
	var trace := parent != null and parent.find_child("GameplayKillProbe", true, false) != null
	if trace:
		print("[GameplayTest] Fx.hit_sparks entered")
	if parent == null:
		if trace:
			print("[GameplayTest] Fx.hit_sparks: null parent")
		return
	var allowed := _allowed()
	if trace:
		print("[GameplayTest] Fx.hit_sparks allowed=%s" % str(allowed))
	if not allowed:
		return
	var live_count := _live_count(tree)
	if trace:
		print("[GameplayTest] Fx.hit_sparks live_count=%d" % live_count)
	if live_count >= EFFECTS_CAP:
		return
	_burst(tree, parent, pos, color, count, 0.35, 3.2, trace)
	if trace:
		print("[GameplayTest] Fx.hit_sparks burst complete")

## Пепел/пыль на месте смерти врага — крупнее и медленнее искр.
static func death_puff(tree: SceneTree, parent: Node3D, pos: Vector3,
		color: Color = Color(0.55, 0.5, 0.42), count: int = 10) -> void:
	if parent == null or not _allowed() or _live_count(tree) >= EFFECTS_CAP:
		return
	_burst(tree, parent, pos + Vector3(0, 0.7, 0), color, count, 0.9, 1.6)

static func _burst(tree: SceneTree, parent: Node3D, pos: Vector3, color: Color,
		count: int, lifetime: float, speed: float, trace: bool = false) -> void:
	if trace:
		print("[GameplayTest] Fx._burst entered")
	var p := CPUParticles3D.new()
	p.add_to_group("fx_burst")
	p.amount = count
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = true
	p.local_coords = false
	p.position = pos
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -6.0, 0)
	pm.scale_min = 0.4
	pm.scale_max = 0.9
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	quad.material = mat
	p.mesh = quad
	if trace:
		print("[GameplayTest] Fx._burst configured particle")
	parent.add_child(p)
	if trace:
		print("[GameplayTest] Fx._burst added particle")
	# Живёт ровно столько, сколько нужно частицам — дальше сам себя убирает.
	var timer := tree.create_timer(lifetime + 0.2, false)
	if trace:
		print("[GameplayTest] Fx._burst timer created")
	timer.timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())
	if trace:
		print("[GameplayTest] Fx._burst timer connected")
