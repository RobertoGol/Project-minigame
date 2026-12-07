shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_back;

// Мультяшный материал персонажей в духе Log Horizon:
// ступенчатое освещение, управляемый блик и подсветка контура.

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.72;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.72, 0.84, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.28;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;

void fragment() {
	ALBEDO = albedo.rgb;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	EMISSION = emission_color.rgb * emission_energy + rim_color.rgb * rim * rim_strength;
}
