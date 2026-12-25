shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// The ground: José's Gemini pictures laid over the colour of the land. COLOR is that colour (as seen on
// screen), UV2 how much of it is wood floor and sand. "worn" is painted by the game: r road, g yard.
#include "air.gdshaderinc"
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D forest_floor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D worn : filter_linear, repeat_disable;
uniform float worn_size = 360.0;
uniform float water_level = 0.0;
// Battle maps: COLOR.a is 0 on cliffs, where nobody walks; only those show bare rock. Steep but
// walkable ground shows earth, and thin lines run along every metre of height.
uniform bool battle = false;
global uniform float ground_detail;   // 0 leaves out the finest strokes, for a slow graphics card

varying vec3 at;
varying float slope;
varying vec3 up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	slope = 1.0 - up.y;
}

vec3 spread(sampler2D t, vec2 p, float size, float swap) {
	// The same picture twice, turned and at another size, so it never shows as tiles.
	if (ground_detail < 0.5) return texture(t, p / size).rgb;
	vec2 q = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8);
	return mix(texture(t, p / size).rgb, texture(t, q / (size * 1.37) + 0.37).rgb, swap);
}

void fragment() {
	vec2 p = at.xz;
	vec4 big = texture(noise, p / 97.0);
	vec4 mid = texture(noise, p / 23.0);
	vec4 fine = texture(noise, p / 6.1);
	float swap = smoothstep(0.4, 0.6, mid.g);
	vec3 land = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));

	// Meadow: greener and drier patches over the painted blades.
	vec3 g = spread(grass, p, 5.2, swap) / vec3(0.198, 0.199, 0.05);
	g.b = g.g;
	vec3 c = land * mix(vec3(1.0), g, 0.72);
	c *= mix(vec3(0.62, 0.80, 0.74), vec3(1.30, 1.07, 0.86), smoothstep(0.28, 0.72, big.r * 0.65 + mid.b * 0.35));
	c *= 0.80 + 0.40 * mid.r;
	// Clover in dark cushions, and spots where the soil shows.
	float clover = smoothstep(0.56, 0.66, texture(noise, p / 11.3 + 0.41).g) * smoothstep(0.35, 0.6, big.g);
	c = mix(c, c * vec3(0.62, 0.86, 0.72), clover * 0.65);
	float soil = smoothstep(0.64, 0.74, fine.g * 0.55 + mid.b * 0.45);
	c = mix(c, vec3(0.24, 0.155, 0.075) * (0.75 + 0.5 * fine.r), soil * 0.55);

	// Floor of the woods: moss, twigs and old leaves.
	float wood = smoothstep(0.35, 0.65, UV2.x + (mid.r - 0.5) * 0.5);
	c = mix(c, spread(forest_floor, p, 6.5, swap) * vec3(1.05, 1.25, 1.1), wood * 0.9);

	// Sand, with a few stones and a damp dark edge at the water.
	float sand = smoothstep(0.38, 0.62, UV2.y + (fine.g - 0.5) * 0.45);
	vec3 s = vec3(0.60, 0.46, 0.27) * (0.8 + 0.4 * fine.r) * (0.9 + 0.2 * mid.g);
	vec3 pebbles = spread(rock, p, 4.0, swap);
	s = mix(s, pebbles * 1.7, smoothstep(0.62, 0.8, mid.r) * 0.55);
	float ripple = sin(p.x * 2.1 + p.y * 3.3 + mid.r * 22.0) * 0.5 + 0.5;
	s *= 0.94 + 0.08 * ripple;
	c = mix(c, s, sand);
	float wet = 1.0 - smoothstep(0.05, 0.42, at.y - water_level + (fine.r - 0.5) * 0.12);
	c = mix(c, c * vec3(0.5, 0.48, 0.47), wet * sand);

	// Steep ground shows stone.
	vec3 stone = spread(rock, p, 5.0, swap) * 1.35;
	if (battle) {
		float cliff = smoothstep(0.3, 0.6, 1.0 - COLOR.a + (fine.g - 0.5) * 0.35) * (1.0 - sand);
		float worn_slope = smoothstep(0.1, 0.24, slope + (fine.g - 0.5) * 0.1 + (mid.r - 0.5) * 0.08) * (1.0 - sand);
		vec3 e = spread(earth, p, 3.2, swap) / vec3(0.080, 0.059, 0.0354);
		c = mix(c, vec3(0.30, 0.20, 0.10) * mix(vec3(1.0), e, 0.55), worn_slope * 0.72);
		// The picture laid from the side, or it would run down the wall in streaks.
		vec3 k3 = pow(abs(up), vec3(3.0));
		vec3 wall = (spread(rock, at.zy, 7.5, swap) * k3.x + spread(rock, at.xy, 7.5, swap) * k3.z + spread(rock, p, 7.5, swap) * k3.y) / (k3.x + k3.y + k3.z);
		float bands = texture(noise, vec2(p.x + p.y, at.y * 9.0) / 60.0).r;
		c = mix(c, wall * mix(1.0, 1.5, bands), cliff);
		// A line every metre of height, every two where it is steep.
		float run = sqrt(max(1.0 - up.y * up.y, 0.0)) / max(up.y, 0.05);
		float every = run > 0.6 ? 2.0 : 1.0;
		float away = abs(fract(at.y / every + 0.5) - 0.5) * every / max(run, 0.03);
		float soft = max(fwidth(at.y) / max(run, 0.03), 0.03);
		c *= 1.0 - 0.42 * (1.0 - smoothstep(0.06, 0.06 + soft, away)) * (1.0 - cliff) * step(0.7, at.y) * smoothstep(0.03, 0.08, run);
	} else {
		float bare = smoothstep(0.045, 0.1, slope + (fine.g - 0.5) * 0.05) * (1.0 - sand);
		c = mix(c, stone, bare * 0.9);
	}

	// Roads and yards: trodden earth with ragged edges, two ruts and grass between them.
	vec2 k = texture(worn, p / worn_size + 0.5).rg;
	float rag = (fine.g - 0.5) * 0.5 + (fine.r - 0.5) * 0.25;
	float road = smoothstep(0.24, 0.42, k.r + rag * 0.55);
	float yard = smoothstep(0.3, 0.55, k.g + rag * 0.9);
	vec3 e = spread(earth, p, 3.2, swap) / vec3(0.080, 0.059, 0.0354);
	vec3 dirt = vec3(0.30, 0.185, 0.092) * mix(vec3(1.0), e, 0.6) * (0.85 + 0.3 * mid.g);
	float rut = (1.0 - smoothstep(0.02, 0.1, abs(k.r - 0.62))) * road;
	dirt *= 1.0 - rut * 0.34;
	float mane = smoothstep(0.86, 0.97, k.r + rag * 0.35) * smoothstep(0.42, 0.55, mid.g);
	float trod = max(road * (1.0 - mane * 0.75), yard);
	float edge = smoothstep(0.02, 0.3, k.r + k.g + rag * 0.4) * (1.0 - trod);
	c = mix(c, c * vec3(0.86, 0.8, 0.7), edge * 0.7);
	c = mix(c, dirt, trod);

	// Bumps from the brightness of the picture, only near by.
	float lum = dot(c, vec3(0.4, 0.5, 0.1));
	float near = 1.0 - smoothstep(20.0, 60.0, length(VERTEX));
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(lum) * r1 + dFdy(lum) * r2);
	// Far off the steps between pixels shrink to nothing: no bumps there, or the light comes out broken.
	if (ground_detail > 0.5 && near > 0.0 && abs(det) > 1e-9) NORMAL = normalize(abs(det) * NORMAL - grad * 0.16 * near);

	ALBEDO = mix(mist_colour(), clamp(c * under_clouds(p), 0.0, 1.0), known(p));
	ROUGHNESS = 0.95;
}
