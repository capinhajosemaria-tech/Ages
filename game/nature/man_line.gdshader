shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The ink line round a soldier: his mesh again, a little fatter, seen from inside.
#include "man.gdshaderinc"
uniform float width = 0.011;
uniform vec3 ink : source_color = vec3(0.07, 0.045, 0.03);

void vertex() {
	vec3 made = VERTEX, made_n = NORMAL;
	move_man(VERTEX, NORMAL, UV, INSTANCE_CUSTOM);
	drop_arms(VERTEX, NORMAL, made, made_n, UV, INSTANCE_CUSTOM);
	float far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * width * clamp(far / 14.0, 0.6, 2.6);
}

void fragment() {
	ALBEDO = ink;
}
