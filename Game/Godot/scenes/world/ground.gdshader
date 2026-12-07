shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Процедурная земля Аппалачии: трава, грязь, мох и мелкая вариация.

uniform vec4 grass_a : source_color = vec4(0.20, 0.31, 0.14, 1.0);
uniform vec4 grass_b : source_color = vec4(0.30, 0.42, 0.19, 1.0);
uniform vec4 dirt : source_color = vec4(0.24, 0.18, 0.12, 1.0);
uniform vec4 moss : source_color = vec4(0.16, 0.26, 0.13, 1.0);
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.42;

varying vec3 world_pos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amplitude * value_noise(p);
		p *= 2.03;
		amplitude *= 0.5;
	}
	return value;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float macro = fbm(p * 0.09);
	float mid = fbm(p * 0.45 + vec2(4.7, 1.3));
	float fine = fbm(p * 2.6);

	vec3 grass = mix(grass_a.rgb, grass_b.rgb, clamp(mid * 1.35, 0.0, 1.0));
	float dirt_mask = smoothstep(0.42, 0.78, macro * 0.75 + mid * 0.4 + dirt_amount * 0.55);
	vec3 color = mix(grass, dirt.rgb, dirt_mask);
	color = mix(color, moss.rgb, smoothstep(0.55, 0.9, fine) * 0.25);
	color *= 0.86 + fine * 0.28;

	ALBEDO = color;
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;

	float bump = (fine - 0.5) * 0.25;
	NORMAL = normalize(NORMAL + vec3(bump * 0.35, 1.0, bump * 0.35) * 0.08);
}
