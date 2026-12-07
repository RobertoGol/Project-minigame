shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

// Контур для мультяшных моделей: обратные грани, выдвинутые по нормали.

uniform vec4 outline_color : source_color = vec4(0.02, 0.02, 0.03, 1.0);
uniform float outline_size : hint_range(0.0, 0.1) = 0.018;

void vertex() {
	VERTEX += NORMAL * outline_size;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
