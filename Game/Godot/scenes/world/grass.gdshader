shader_type spatial;
render_mode cull_disabled;

// Трава: покачивание от ветра и цвет из MultiMesh.

uniform float sway : hint_range(0.0, 0.5) = 0.055;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.6;

void vertex() {
	float bend = smoothstep(-0.17, 0.18, VERTEX.y);
	float phase = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 1.1;
	VERTEX.x += sin(TIME * sway_speed + phase) * sway * bend;
	VERTEX.z += cos(TIME * sway_speed * 0.7 + phase * 1.3) * sway * 0.5 * bend;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
