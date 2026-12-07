shader_type spatial;

uniform vec4 albedo_color : source_color = vec4(0.4, 0.6, 0.4, 1.0);
uniform int cuts : hint_range(2, 5) = 3;

void fragment() {
	ALBEDO = albedo_color.rgb;
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float stepped = floor(ndotl * float(cuts)) / float(cuts - 1);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * stepped * ATTENUATION;
}
    