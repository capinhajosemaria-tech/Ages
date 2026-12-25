shader_type spatial;
render_mode skip_vertex_transform, unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Rain: streaks that fall in a box round what the camera looks at, and start again at its top.
uniform vec3 middle = vec3(0.0);
uniform float box = 60.0;      // metres across
uniform float high = 30.0;
global uniform float rain;
global uniform float lamp;
varying float seen;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float i = float(INSTANCE_ID);
	float a = hash(i), b = hash(i + 0.37), c = hash(i + 0.71);
	vec3 way = normalize(vec3(0.16, -1.0, 0.07));
	float t = fract(c + TIME * (0.95 + 0.25 * a));
	vec3 at = vec3(a, 0.0, b) * box;
	// The box moves with the camera, the drops do not.
	at.xz = mod(at.xz - middle.xz, vec2(box)) - box * 0.5 + middle.xz;
	at.y = middle.y + high;
	at += way * t * high * 1.05;
	vec3 v = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec3 long = (VIEW_MATRIX * vec4(way, 0.0)).xyz;
	vec3 side = normalize(cross(long, v));
	float far = length(v);
	VERTEX = v + long * VERTEX.y * 1.3 + side * VERTEX.x * (0.010 + far * 0.0005);
	seen = step(b * 0.999, rain) * smoothstep(1.0, 6.0, far);
}

void fragment() {
	ALBEDO = mix(vec3(0.72, 0.80, 0.86), vec3(0.22, 0.28, 0.40), lamp);
	ALPHA = 0.30 * seen * (1.0 - abs(UV.x - 0.5) * 1.4);
}
