extends RefCounted

# Фабрика мультяшных материалов в духе Log Horizon.

const TOON_SHADER = preload("res://scenes/world/toon_character.gdshader")
const OUTLINE_SHADER = preload("res://scenes/world/toon_outline.gdshader")

static func material(albedo: Color, outline: Color = Color(0.03, 0.03, 0.04),
		rim_strength: float = 0.28, outline_size: float = 0.016) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("albedo", albedo)
	mat.set_shader_parameter("roughness", 0.72)
	mat.set_shader_parameter("metallic", 0.0)
	mat.set_shader_parameter("rim_strength", rim_strength)
	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = OUTLINE_SHADER
	outline_mat.set_shader_parameter("outline_color", outline)
	outline_mat.set_shader_parameter("outline_size", outline_size)
	mat.next_pass = outline_mat
	return mat

static func emissive(albedo: Color, emission: Color, energy: float = 2.0,
		outline_size: float = 0.01) -> ShaderMaterial:
	var mat := material(albedo, Color(0.02, 0.02, 0.03), 0.2, outline_size)
	mat.set_shader_parameter("emission_color", emission)
	mat.set_shader_parameter("emission_energy", energy)
	return mat

static func metal(albedo: Color, outline_size: float = 0.014) -> ShaderMaterial:
	var mat := material(albedo, Color(0.02, 0.02, 0.03), 0.45, outline_size)
	mat.set_shader_parameter("metallic", 0.65)
	mat.set_shader_parameter("roughness", 0.38)
	return mat
