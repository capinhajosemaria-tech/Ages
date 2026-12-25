shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Fireflies: soft points that wander over the grass and light up by turns.
varying float shine;

void vertex() {
	float h = fract(sin(float(INSTANCE_ID) * 78.233) * 43758.5453);
	float t = TIME * 0.35 + h * 80.0;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(sin(t) + sin(t * 2.3) * 0.5, sin(t * 1.7) * 0.35, cos(t * 0.8) + cos(t * 2.9) * 0.5) * 1.4;
	shine = pow(max(sin(TIME * (0.7 + h * 0.5) + h * 40.0), 0.0), 3.0);
	float far = length((VIEW_MATRIX * vec4(at, 1.0)).xyz);
	shine *= 1.0 - smoothstep(70.0, 110.0, far);
	// Never smaller than a point on the screen.
	vec3 v = VERTEX * (1.0 + far * 0.028) * 1.6;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0) + vec4(v.xy, 0.0, 0.0));
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float core = smoothstep(0.32, 0.05, d), halo = pow(max(1.0 - d, 0.0), 2.0) * 0.35;
	ALBEDO = vec3(0.85, 1.0, 0.30) * (core * 2.4 + halo) * shine;
}
