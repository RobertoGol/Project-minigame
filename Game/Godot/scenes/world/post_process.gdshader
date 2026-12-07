shader_type canvas_item;

// Кинематографичная постобработка: виньетка, зерно, лёгкая аберрация
// и цветокоррекция «тёплые света / холодные тени».

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float vignette_strength : hint_range(0.0, 3.0) = 0.9;
uniform float grain_amount : hint_range(0.0, 0.2) = 0.028;
uniform float aberration : hint_range(0.0, 0.01) = 0.0009;
uniform vec3 shadow_tint = vec3(0.92, 0.98, 1.05);
uniform vec3 highlight_tint = vec3(1.05, 1.0, 0.92);
uniform float contrast : hint_range(0.5, 2.0) = 1.04;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - vec2(0.5);
	float dist = length(dir);

	vec3 color;
	color.r = texture(screen_texture, uv + dir * aberration).r;
	color.g = texture(screen_texture, uv).g;
	color.b = texture(screen_texture, uv - dir * aberration).b;

	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color *= mix(shadow_tint, highlight_tint, smoothstep(0.1, 0.9, luma));
	color = (color - vec3(0.5)) * contrast + vec3(0.5);

	float vig = 1.0 - vignette_strength * pow(clamp(dist * 1.35, 0.0, 1.0), 2.6);
	color *= vig;

	float grain = fract(sin(dot(uv * vec2(1280.0, 720.0) + TIME * 37.0,
		vec2(12.9898, 78.233))) * 43758.5453);
	color += (grain - 0.5) * grain_amount;

	COLOR = vec4(color, 1.0);
}
