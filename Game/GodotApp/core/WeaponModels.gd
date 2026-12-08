extends RefCounted

## Lightweight modular 3D weapon assembler.
## Each visible component is a named MeshInstance so palette/UV materials can
## replace the prototype surfaces later without changing the weapon recipes.
const WB := preload("res://core/WorldBuilder.gd")
const Catalog := preload("res://core/WeaponCatalog.gd")

const BODY := Color(0.22, 0.24, 0.25)
const METAL := Color(0.60, 0.63, 0.64)
const WOOD := Color(0.32, 0.23, 0.16)
const ACCENT := Color(0.80, 0.59, 0.25)

static func build_weapon(weapon_id: String, loadout: Dictionary = {},
		scale_mul: float = 1.0) -> Node3D:
	var data: Dictionary = Catalog.WEAPONS.get(weapon_id, Catalog.WEAPONS["fists"])
	var root := Node3D.new()
	root.name = "WeaponModel_" + weapon_id
	root.scale = Vector3.ONE * scale_mul
	root.set_meta("weapon_id", weapon_id)
	root.set_meta("mod_slots", loadout.duplicate(true))
	var archetype := String(data.get("archetype", "melee"))
	var damage_type := String(data.get("damage_type", "physical"))
	var energy_color := _type_color(damage_type)
	if archetype in ["rifle", "pistol", "shotgun", "heavy"]:
		_build_firearm(root, data, loadout, energy_color)
	elif archetype == "bow":
		_build_bow(root, data, energy_color)
	elif archetype in ["magic"]:
		_build_magic(root, data, energy_color)
	elif archetype == "explosive":
		_build_explosive(root, data, energy_color)
	elif archetype == "throw":
		_build_throwable(root, data)
	else:
		_build_melee(root, data, loadout, energy_color)
	return root

static func _type_color(kind: String) -> Color:
	match kind:
		"fire": return Color(1.0, 0.34, 0.12)
		"ice": return Color(0.35, 0.78, 1.0)
		"energy", "shock", "arcane": return Color(0.36, 0.83, 1.0)
		"light": return Color(1.0, 0.86, 0.44)
		"dark": return Color(0.50, 0.35, 0.72)
		"nature": return Color(0.43, 0.82, 0.36)
		"radiation": return Color(0.52, 0.88, 0.30)
	return ACCENT

static func _mat(color: Color, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.72
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material

static func _box(parent: Node3D, part_name: String, size: Vector3, pos: Vector3,
		color: Color, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = part_name
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = pos
	mesh.rotation = rotation
	mesh.material_override = _mat(color, 0.12)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

static func _cylinder(parent: Node3D, part_name: String, radius: float, length: float,
		pos: Vector3, color: Color, axis_to_forward: bool = false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = part_name
	mesh.mesh = WB.cyl_mesh(radius, length, 8)
	mesh.position = pos
	if axis_to_forward: mesh.rotation.x = PI * 0.5
	mesh.material_override = _mat(color, 0.48)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

static func _build_firearm(root: Node3D, data: Dictionary, loadout: Dictionary,
		energy: Color) -> void:
	var id := String(root.get_meta("weapon_id"))
	var style := String(data.get("archetype", "rifle"))
	var base_scale := 0.82 if style == "pistol" else (1.3 if style == "heavy" else 1.0)
	var barrel_len := 0.72
	var barrel_mod := String(loadout.get("barrel", ""))
	if barrel_mod in ["barrel_short", "barrel_smoothbore"]: barrel_len = 0.46
	elif barrel_mod in ["barrel_long", "barrel_sniper", "barrel_recon"]: barrel_len = 1.05
	elif barrel_mod in ["barrel_heavy", "barrel_ported", "barrel_vented"]: barrel_len = 0.82
	elif barrel_mod == "barrel_fluted": barrel_len = 0.88
	var body_type := String(data.get("damage_type", ""))
	var body_color := energy if body_type in ["energy", "fire", "ice", "shock"] else BODY
	_box(root, "ReceiverBody", Vector3(0.24, 0.22, 0.48) * base_scale,
		Vector3(0, 0, 0.12), body_color)
	_box(root, "ReceiverTop", Vector3(0.20, 0.08, 0.39) * base_scale,
		Vector3(0, 0.14, 0.10), METAL)
	var barrel := _cylinder(root, "Barrel", 0.055 * base_scale, barrel_len * base_scale,
		Vector3(0, 0.02, -0.48 * base_scale - barrel_len * base_scale * 0.5), METAL, true)
	barrel.set_meta("slot", "barrel")
	var stock_id := String(loadout.get("stock", ""))
	var is_metal_stock := stock_id in ["stock_stable", "stock_marksman", "stock_recoil"]
	var stock_color := METAL if is_metal_stock else WOOD
	var stock_length := 0.42 if stock_id != "stock_lightweight" else 0.27
	_box(root, "Stock", Vector3(0.18, 0.17, stock_length) * base_scale,
		Vector3(0, -0.015, 0.52 * base_scale), stock_color)
	var grip_id := String(loadout.get("grip", ""))
	var grip_color := METAL if grip_id.begins_with("grip_stabilized") else WOOD.darkened(0.12)
	_box(root, "Grip", Vector3(0.13, 0.22, 0.16) * base_scale,
		Vector3(0, -0.17 * base_scale, 0.18 * base_scale), grip_color)
	if style != "pistol":
		var mag_len := 0.32
		if loadout.get("magazine", "") in ["mag_drum", "mag_drum_light", "mag_large"]: mag_len = 0.46
		_box(root, "Magazine", Vector3(0.14, mag_len, 0.18) * base_scale,
			Vector3(0, -0.17 * base_scale - mag_len * base_scale * 0.5, 0.02), METAL.darkened(0.22))
	if loadout.has("sight") and String(loadout["sight"]) in ["sight_scope", "sight_night",
			"sight_short_scope", "sight_long_scope", "sight_recon", "sight_thermal", "sight_night_vision"]:
		_box(root, "OpticMount", Vector3(0.12, 0.11, 0.20) * base_scale,
			Vector3(0, 0.20 * base_scale, 0.02), BODY)
		_box(root, "OpticGlass", Vector3(0.15, 0.10, 0.12) * base_scale,
			Vector3(0, 0.25 * base_scale, -0.01), energy)
	elif loadout.get("sight", "") == "sight_reflex":
		_box(root, "ReflexSight", Vector3(0.16, 0.10, 0.15) * base_scale,
			Vector3(0, 0.22 * base_scale, 0.02), energy)
	if loadout.get("muzzle", "") in ["muzzle_suppressor", "muzzle_brake", "muzzle_compensator",
			"muzzle_flash_hider", "muzzle_ported", "muzzle_precision", "muzzle_brake_heavy"]:
		var muzzle_id := String(loadout["muzzle"])
		var muzzle_len := 0.30 if muzzle_id == "muzzle_suppressor" else 0.12
		_cylinder(root, "MuzzleAttachment", 0.082 * base_scale, muzzle_len,
			Vector3(0, 0.02, -0.48 * base_scale - barrel_len * base_scale - muzzle_len * 0.48), BODY, true)
	if loadout.get("muzzle", "") == "muzzle_bayonet" or loadout.get("barrel", "") == "barrel_bayonet":
		_box(root, "Bayonet", Vector3(0.055, 0.055, 0.52) * base_scale,
			Vector3(0, -0.04, -0.82 * base_scale - barrel_len * 0.42), METAL)
	var has_elemental_receiver: bool = String(loadout.get("receiver", "")) in [
		"receiver_energy", "receiver_cryo", "receiver_flame", "receiver_crystal",
		"receiver_plasma", "receiver_shock", "receiver_radiant"]
	var has_elemental_magazine: bool = String(loadout.get("magazine", "")) in ["mag_ultracite", "mag_elemental"]
	if has_elemental_receiver or has_elemental_magazine or loadout.get("nozzle", "") != "":
		_box(root, "ElementalReceiver", Vector3(0.27, 0.13, 0.22) * base_scale,
			Vector3(0, -0.005, 0.12), energy)
	if id in ["minigun", "gatling_gun", "gatling_laser", "gatling_plasma", "gauss_minigun"]:
		for i in 3:
			_cylinder(root, "MultiBarrel%d" % i, 0.035 * base_scale, barrel_len * 0.9,
				Vector3((float(i) - 1.0) * 0.10, 0.04, -0.88 * base_scale), energy, true)

static func _build_melee(root: Node3D, data: Dictionary, loadout: Dictionary,
		energy: Color) -> void:
	var id := String(root.get_meta("weapon_id"))
	if id == "fists" or id == "monk_gauntlets":
		_box(root, "Gauntlet", Vector3(0.28, 0.17, 0.30), Vector3(0, 0, -0.18), METAL)
		_box(root, "KnucklePlate", Vector3(0.29, 0.07, 0.12), Vector3(0, 0.08, -0.31), energy)
		return
	_box(root, "Handle", Vector3(0.11, 0.11, 0.28), Vector3(0, 0, 0.20), WOOD)
	_box(root, "Guard", Vector3(0.38, 0.09, 0.10), Vector3(0, 0, 0.02), METAL)
	var blade_type := String(data.get("damage_type", ""))
	var blade_color := energy if blade_type in ["light", "fire", "ice", "dark", "nature"] else METAL
	var blade_id := String(loadout.get("blade", ""))
	var blade_len := 0.70 if float(data.get("range", 3.0)) < 4.0 else 1.02
	var blade_scale := Vector3(0.10, 0.055, blade_len)
	if blade_id in ["blade_weighted", "blade_saw"]:
		blade_scale = Vector3(0.16, 0.09, blade_len)
	if blade_id == "blade_piercing":
		blade_scale = Vector3(0.075, 0.05, blade_len * 1.18)
	_box(root, "Blade", blade_scale, Vector3(0, 0, -0.36 - blade_len * 0.5), blade_color)
	if blade_id == "blade_saw":
		for tooth in 5:
			_box(root, "SawTooth%d" % tooth, Vector3(0.045, 0.04, 0.12),
				Vector3(0.08, 0, -0.40 - float(tooth) * blade_len * 0.14), METAL)
	if blade_id in ["blade_electrified", "blade_heated"]:
		_box(root, "BladeEmitter", Vector3(0.14, 0.08, blade_len * 0.72),
			Vector3(0, 0.012, -0.38 - blade_len * 0.5), energy)
	if loadout.has("rune"):
		_box(root, "RuneInset", Vector3(0.045, 0.025, blade_len * 0.42),
			Vector3(0, 0.04, -0.43), energy)

static func _build_bow(root: Node3D, data: Dictionary, energy: Color) -> void:
	_box(root, "BowGrip", Vector3(0.10, 0.16, 0.16), Vector3(0, 0, 0.1), WOOD)
	var limb_len := 0.78 if String(data.get("archetype")) == "bow" else 0.58
	_box(root, "BowUpperLimb", Vector3(0.08, limb_len, 0.09), Vector3(0, limb_len * 0.5, 0.08), WOOD,
		Vector3(0, 0, -0.12))
	_box(root, "BowLowerLimb", Vector3(0.08, limb_len, 0.09), Vector3(0, -limb_len * 0.5, 0.08), WOOD,
		Vector3(0, 0, 0.12))
	_box(root, "BowString", Vector3(0.025, limb_len * 1.9, 0.025), Vector3(0, 0, -0.08), METAL)
	_box(root, "ArrowShaft", Vector3(0.035, 0.035, 0.76), Vector3(0, 0, -0.28), energy)

static func _build_magic(root: Node3D, _data: Dictionary, energy: Color) -> void:
	_cylinder(root, "StaffShaft", 0.065, 1.05, Vector3(0, 0, 0.10), WOOD, true)
	var orb := MeshInstance3D.new()
	orb.name = "FocusCrystal"
	orb.mesh = WB.sphere_mesh(0.17, 7, 5)
	orb.position = Vector3(0, 0.0, -0.55)
	orb.material_override = _mat(energy, 0.08, 1.3)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(orb)
	_box(root, "CrystalSetting", Vector3(0.26, 0.12, 0.18), Vector3(0, 0, -0.53), ACCENT)

static func _build_explosive(root: Node3D, _data: Dictionary, energy: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = "ExplosiveBody"
	mesh.mesh = WB.sphere_mesh(0.24, 8, 5)
	mesh.material_override = _mat(energy, 0.15)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	_box(root, "Fuse", Vector3(0.08, 0.22, 0.08), Vector3(0, 0.24, 0), ACCENT)
	_box(root, "PullRing", Vector3(0.2, 0.04, 0.04), Vector3(0.1, 0.34, 0), METAL)

static func _build_throwable(root: Node3D, _data: Dictionary) -> void:
	_box(root, "ThrowingBlade", Vector3(0.06, 0.08, 0.48), Vector3(0, 0, -0.1), METAL)
	_box(root, "ThrowingGrip", Vector3(0.13, 0.10, 0.16), Vector3(0, 0, 0.14), WOOD)
