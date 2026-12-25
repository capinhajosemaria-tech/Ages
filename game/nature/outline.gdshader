shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The thin ink line round things: the model again, a little fatter, seen from inside.
#include "air.gdshaderinc"
uniform float width = 0.018;
uniform vec3 ink : source_color = vec3(0.09, 0.055, 0.035);
uniform bool clears = false;   // like the plant it belongs to
uniform sampler2D worn : filter_linear, repeat_disable;
uniform float worn_size = 360.0;

void vertex() {
	float far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * width * clamp(far / 22.0, 0.5, 2.4);
	if (clears) {
		vec2 k = texture(worn, MODEL_MATRIX[3].xz / worn_size + 0.5).rg;
		if (max(k.r, k.g) > 0.12 || known(MODEL_MATRIX[3].xz) < 0.3) VERTEX = vec3(0.0, -3.0, 0.0);
	}
}

void fragment() {
	ALBEDO = ink;
}
