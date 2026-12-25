// Everything built or grown: a painted picture or a plain colour, flat faces like carved wood, and the
// shade in the corners that was worked out with the model (COLOR.a). Colours come divided by 1.6.

#include "air.gdshaderinc"
uniform sampler2D picture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool has_picture = false;
uniform vec3 tint = vec3(1.0);
uniform float flatness = 0.85;
uniform float vary = 0.0;      // how much one plant differs from the next
uniform float sway = 0.0;      // metres the wind moves it, 5 m up
uniform float pane = 0.0;      // a dark doorway or window that shines when the lamps are lit
uniform float relief = 0.0;    // how deep the painted strokes are carved
uniform float moss = 0.0;      // green on the upper faces of stones
uniform float thin = 0.0;      // light that comes through leaves
uniform bool clears = false;   // gone where there is a road or a yard
uniform sampler2D worn : filter_linear, repeat_disable;
uniform float worn_size = 360.0;

#ifdef RISING
// A building going up: posts and beams first, then the walls and the roof, from the ground.
instance uniform float risen = 1.0;
instance uniform float top = 4.0;
uniform float early = 1.0;
varying vec3 stands;
#endif

varying vec3 shade;
varying float clear_;          // 0 lost in the mist .. 1 in plain sight

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = hash(floor(root.xz * 10.0));
	clear_ = known(root.xz);
	shade = mix(vec3(1.0), vec3(0.78 + 0.5 * h, 0.86 + 0.26 * h, 0.8 + 0.3 * fract(h * 7.0)), vary);
	shade *= under_clouds((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);
#ifdef RISING
	stands = VERTEX;
#endif
	if (sway > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float up = max(0.0, w.y - root.y);
		float gust = sin(TIME * 0.9 + root.x * 0.06 + root.z * 0.04) * 0.6 + 0.6;
		vec2 push = vec2(sin(TIME * 1.7 + h * 6.0 + w.y * 0.5), cos(TIME * 1.3 + h * 9.0)) * 0.5 + vec2(0.9, 0.4) * gust;
		push += vec2(sin(TIME * 4.0 + w.x * 3.0), cos(TIME * 3.6 + w.z * 3.0)) * 0.22;
		w.xz += push * sway * up * up / 25.0;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
	if (clears) {
		vec2 k = texture(worn, root.xz / worn_size + 0.5).rg;
		if (max(k.r, k.g) > 0.12) VERTEX = vec3(0.0, -3.0, 0.0);
	}
	// What grows deep in the mist does not stick out of it, nor does its shadow.
	if (vary > 0.0 && clear_ < 0.3) VERTEX = vec3(0.0, -3.0, 0.0);
}

void fragment() {
#ifdef RISING
	float torn = (hash(floor(stands.xz * 5.0)) - 0.5) * 0.35;
	if (stands.y > risen * early * (top + 0.4) + torn * (1.0 - risen)) discard;
#endif
	// Clamped: at the edge of a thin face the values run past their ends.
	vec4 made = clamp(COLOR, 0.0, 1.0);
	vec3 c = made.rgb * 1.6 * tint * shade;
	float stroke = 0.0;
	if (has_picture) {
		vec3 t = texture(picture, UV).rgb;
		c *= t;
		stroke = dot(t, vec3(0.4, 0.5, 0.1));
	}
	c = min(c, vec3(1.0));
	ALBEDO = c * mix(0.58, 1.0, made.a);
	AO = made.a;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.95;
	vec3 n = length(NORMAL) > 0.001 ? normalize(NORMAL) : VIEW;
	vec3 f = cross(dFdx(VERTEX), dFdy(VERTEX));
	f = length(f) > 1e-12 ? normalize(f) : n;
	if (dot(f, VIEW) < 0.0) f = -f;
	if (dot(n, f) < 0.0) n = -n;
	n = normalize(mix(n, f, flatness) + VIEW * 0.01);
	// The strokes of the picture stand out in the light, near by.
	float near = relief * (1.0 - smoothstep(14.0, 45.0, length(VERTEX)));
	if (near > 0.0) {
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, n), r2 = cross(n, dx);
		float det = dot(dx, r1);
		if (abs(det) > 1e-9) {
			vec3 grad = sign(det) * (dFdx(stroke) * r1 + dFdy(stroke) * r2) * 0.05 * near / abs(det);
			n = normalize(n - grad * min(1.0, 0.9 / max(length(grad), 1e-5)));
		}
	}
	NORMAL = n;
	if (moss > 0.0) {
		vec3 up = (INV_VIEW_MATRIX * vec4(f, 0.0)).xyz;
		float grown = smoothstep(0.62, 0.95, up.y) * moss * made.a;
		ALBEDO = mix(ALBEDO * max(0.3, 0.72 + 0.42 * up.y), vec3(0.10, 0.16, 0.04), grown);
	}
	ALBEDO = mix(mist_colour(), ALBEDO, clear_);
	BACKLIGHT = c * thin * clear_;
	ALBEDO *= 1.0 - 0.93 * pane;
	EMISSION = c * c * vec3(1.0, 0.72, 0.4) * pane * lamp * 1.5;
}
