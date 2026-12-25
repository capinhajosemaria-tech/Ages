shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;
// Sprays of leaves and boughs of fir: cut out of one grey picture (blender/foliage.py) and coloured by the
// model. The light falls on them by the round shape of the whole crown (its normals), not leaf by leaf.
// COLOR.a is the shade inside the crown. Colours come divided by 1.6.

#include "air.gdshaderinc"
uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;
uniform float vary = 0.0;      // how much one plant differs from the next
uniform float sway = 0.0;      // metres the wind moves it, 5 m up
uniform float thin = 0.35;     // light that comes through leaves
uniform bool clears = false;   // gone where there is a road or a yard
uniform sampler2D worn : filter_linear, repeat_disable;
uniform float worn_size = 360.0;

varying vec3 shade;
varying vec3 round_;
varying float clear_;          // 0 lost in the mist .. 1 in plain sight

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = hash(floor(root.xz * 10.0));
	clear_ = known(root.xz);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shade = mix(vec3(1.0), vec3(0.80 + 0.42 * h, 0.88 + 0.22 * h, 0.8 + 0.3 * fract(h * 7.0)), vary) * under_clouds(w.xz);
	float up = max(0.0, w.y - root.y);
	float gust = sin(TIME * 0.9 + root.x * 0.06 + root.z * 0.04) * 0.6 + 0.6;
	vec2 push = vec2(sin(TIME * 1.7 + h * 6.0 + w.y * 0.5), cos(TIME * 1.3 + h * 9.0)) * 0.5 + vec2(0.9, 0.4) * gust;
	w.xz += push * sway * up * up / 25.0;
	// The sprays flutter each on its own.
	w += vec3(sin(TIME * 3.1 + w.x * 2.3 + w.y), sin(TIME * 2.7 + w.z * 2.1), cos(TIME * 3.4 + w.z * 2.3 + w.y)) * 0.022 * (0.5 + gust);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	round_ = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bool lost = clear_ < 0.3;
	if (clears) {
		vec2 k = texture(worn, root.xz / worn_size + 0.5).rg;
		lost = lost || max(k.r, k.g) > 0.12;
	}
	if (lost) VERTEX = vec3(0.0, -3.0, 0.0);
}

void fragment() {
	vec4 leaf = texture(picture, UV);
	// Small in the distance, the leaves would thin out: there they count for more.
	vec2 size = vec2(textureSize(picture, 0));
	vec2 dx = dFdx(UV * size), dy = dFdy(UV * size);
	float level = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = clamp(leaf.a * (1.0 + level * 0.28), 0.0, 1.0);
	// A spray seen from its edge is only a streak: it steps aside (boughs, bottom left in the picture, are bent).
	if (UV.y < 0.5 || UV.x > 0.5) {
		vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
		float seen = abs(dot(face, normalize(VERTEX))) / max(length(face), 1e-12);
		ALPHA *= smoothstep(0.08, 0.36, seen);
	}
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * size;
	vec4 made = clamp(COLOR, 0.0, 1.0);
	vec3 c = min(made.rgb * 1.6 * shade * leaf.r * 1.7, vec3(1.0));
	ALBEDO = mix(mist_colour(), c * mix(0.45, 1.0, made.a), clear_);
	AO = made.a;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = 0.95;
	NORMAL = normalize(round_);
	BACKLIGHT = c * thin * made.a * clear_;
}
