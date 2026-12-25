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
uniform sampler2D litter : hint_default_black, filter_linear, repeat_disable;   // leaves on the ground (Plants)
uniform float litter_size = 0.0;
uniform float water_level = 0.0;
// Battle maps: COLOR.a is 0 on cliffs, where nobody walks; only those show bare rock. Steep but
// walkable ground shows earth, and thin lines run along every metre of height.
uniform bool battle = false;
global uniform vec3 sky_low;
global uniform vec3 sky_high;
global uniform float rain;            // wet ground is darker, and puddles stand on trodden earth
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

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

vec3 from_the_side(sampler2D t, float size, float swap) {
	// The picture laid from the side, or it would run down a wall in streaks.
	vec3 k = pow(abs(up), vec3(3.0));
	return (spread(t, at.zy, size, swap) * k.x + spread(t, at.xy, size, swap) * k.z + spread(t, at.xz, size, swap) * k.y) / (k.x + k.y + k.z);
}

vec4 leaves(vec2 p, float size, float many) {
	// Fallen leaves, one to a square, each turned its own way. a: whether one lies here.
	vec2 q = p / size, cell = floor(q);
	float own = hash(cell), other = hash(cell + 31.7);
	vec2 w = q - cell - 0.5 - (vec2(own, other) - 0.5) * 0.5;
	float a = own * 43.0;
	w = vec2(w.x * cos(a) - w.y * sin(a), w.x * sin(a) + w.y * cos(a));
	float shape = abs(w.y) * 2.1 + abs(w.x) * 1.15 + 0.14 * abs(sin(w.x * 26.0));
	vec3 c = other < 0.35 ? vec3(0.62, 0.22, 0.035) : other < 0.65 ? vec3(0.40, 0.095, 0.02) : other < 0.85 ? vec3(0.72, 0.36, 0.06) : vec3(0.24, 0.10, 0.035);
	return vec4(c * (0.75 + 0.5 * own) * (0.8 + 0.6 * step(0.0, w.y)), step(shape, 0.42) * step(hash(cell + 7.3), many));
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
	vec3 c = land * mix(vec3(1.0), g, 0.66);
	c *= mix(vec3(0.66, 0.84, 0.80), vec3(1.26, 1.05, 0.84), smoothstep(0.28, 0.72, big.r * 0.65 + mid.b * 0.35));
	c *= 0.80 + 0.40 * mid.r;
	// Whole stretches of land lie lighter or darker than the next.
	c *= 0.84 + 0.36 * smoothstep(0.3, 0.7, texture(noise, p / 211.0 + 0.23).g);
	// Clover in dark cushions, and spots where the soil shows.
	float clover = smoothstep(0.56, 0.66, texture(noise, p / 11.3 + 0.41).g) * smoothstep(0.35, 0.6, big.g);
	c = mix(c, c * vec3(0.62, 0.86, 0.72), clover * 0.65);
	float soil = smoothstep(0.64, 0.74, fine.g * 0.55 + mid.b * 0.45);
	c = mix(c, vec3(0.24, 0.155, 0.075) * (0.75 + 0.5 * fine.r), soil * 0.55);

	// Floor of the woods: moss, twigs and old leaves.
	float wood = smoothstep(0.35, 0.65, UV2.x + (mid.r - 0.5) * 0.5);
	c = mix(c, spread(forest_floor, p, 6.5, swap) * vec3(1.05, 1.25, 1.1), wood * 0.9);

	// Sand: the meadow turns to straw, then to wind ripples with a few stones, then to a damp dark edge.
	float torn = (fine.g - 0.5) * 0.38 + (mid.r - 0.5) * 0.42;
	float straw = smoothstep(0.06, 0.34, UV2.y + torn * 0.6);
	c = mix(c, vec3(0.44, 0.37, 0.16) * (0.7 + 0.6 * fine.r) * mix(vec3(1.0), g, 0.4), straw * 0.7);
	float sand = smoothstep(0.34, 0.66, UV2.y + torn);
	float dune = mid.r * 9.0 + big.g * 14.0;
	float ripple = sin((p.x * 0.55 + p.y * 0.83) * 5.2 + dune) * 0.5 + 0.5;
	float high = at.y - water_level;
	vec3 s = mix(vec3(0.56, 0.43, 0.26), vec3(0.70, 0.57, 0.36), smoothstep(0.3, 0.7, mid.g * 0.6 + big.b * 0.4)) * (0.86 + 0.28 * fine.r);
	s *= 1.0 - 0.13 * ripple * smoothstep(0.35, 0.6, mid.b + 0.1) * smoothstep(0.35, 0.8, high);
	vec3 pebbles = spread(rock, p, 4.0, swap);
	s = mix(s, pebbles * 1.7, smoothstep(0.66, 0.84, mid.r) * 0.5);
	// The line of the last high water: dark weed and broken shells.
	float tide = 1.0 - smoothstep(0.0, 0.05, abs(high - 0.55 - (mid.g - 0.5) * 0.35 - (fine.r - 0.5) * 0.12));
	s = mix(s, vec3(0.13, 0.10, 0.06), tide * smoothstep(0.42, 0.6, fine.b) * 0.7);
	c = mix(c, s, sand);
	float wet = 1.0 - smoothstep(0.05, 0.46, high + (fine.r - 0.5) * 0.14);
	c = mix(c, c * vec3(0.46, 0.45, 0.46), wet * sand);

	// Steep ground shows stone.
	vec3 lift = vec3(0.0);
	if (battle) {
		float cliff = smoothstep(0.3, 0.6, 1.0 - COLOR.a + (fine.g - 0.5) * 0.35) * (1.0 - sand);
		float worn_slope = smoothstep(0.1, 0.24, slope + (fine.g - 0.5) * 0.1 + (mid.r - 0.5) * 0.08) * (1.0 - sand);
		if (worn_slope > 0.0) {
			vec3 e = from_the_side(earth, 3.2, swap) / vec3(0.080, 0.059, 0.0354);
			c = mix(c, vec3(0.30, 0.20, 0.10) * mix(vec3(1.0), e, 0.55), worn_slope * 0.72);
		}
		if (cliff > 0.0) {
			// Beds of rock one over the other, each its own colour, split by upright joints.
			// Along the wall, turned by eighths: the normal itself would tear the joints apart.
			float way = round(atan(up.x, -up.z + 1e-5) / 0.785398) * 0.785398;
			float along = dot(p, vec2(cos(way), sin(way)));
			float bend = (textureLod(noise, p / 90.0, 3.0).r - 0.5) * 4.0 + (textureLod(noise, p / 31.0, 3.0).g - 0.5) * 0.8;
			float y = (at.y + bend) / 1.5;
			float bed = floor(y), in_bed = fract(y);
			float own = hash(vec2(bed, 3.1));
			float block = along / (1.6 + 2.2 * own) + own * 17.0 + (fine.r - 0.5) * 0.35;
			float in_block = fract(block), stone_ = mix(0.5, hash(vec2(floor(block), bed)), smoothstep(0.22, 0.42, slope));
			vec3 face = from_the_side(rock, 9.0, swap);
			float grain = clamp(dot(face, vec3(0.4, 0.5, 0.1)) / 0.16, 0.45, 1.5);
			vec3 stone = mix(vec3(0.17, 0.155, 0.145), vec3(0.37, 0.315, 0.24), own) * (0.72 + 0.5 * stone_) * mix(1.0, grain, 0.34);
			// At its foot the wall lies down and has no beds or joints to show.
			float wall = smoothstep(0.22, 0.42, slope);
			float seam = smoothstep(0.0, 0.10, in_bed) * smoothstep(0.0, 0.05, 1.0 - in_bed);
			float joint = smoothstep(0.0, 0.035, in_block) * smoothstep(0.0, 0.035, 1.0 - in_block);
			stone *= mix(mix(1.0, 0.28, wall), 1.0, seam) * mix(mix(1.0, 0.5, wall), 1.0, joint) * (0.66 + 0.62 * in_bed);
			// Moss on the ledges and near the top, rain streaks below them.
			float green = smoothstep(0.62, 0.95, in_bed) * smoothstep(0.42, 0.62, texture(noise, p / 9.0 + bed * 0.13).b) + smoothstep(0.25, 0.75, COLOR.a) * 0.8;
			stone = mix(stone, vec3(0.115, 0.15, 0.045) * (0.7 + 0.6 * fine.g), clamp(green, 0.0, 1.0) * 0.75);
			stone *= 1.0 - 0.25 * smoothstep(0.55, 0.75, texture(noise, vec2(along / 9.0, at.y / 60.0)).r) * wall;
			c = mix(c, stone, cliff);
			// Every bed leans out a little over the one under it, every block turns its own way.
			lift = (vec3(0.0, 0.55 * (in_bed - 0.42), 0.0) + vec3(up.z, 0.0, -up.x) * (stone_ - 0.5) * 0.7) * cliff * wall * step(0.5, ground_detail);
		}
		// A line every metre of height, every two where it is steep.
		float run = sqrt(max(1.0 - up.y * up.y, 0.0)) / max(up.y, 0.05);
		float every = run > 0.6 ? 2.0 : 1.0;
		float away = abs(fract(at.y / every + 0.5) - 0.5) * every / max(run, 0.03);
		float soft = max(fwidth(at.y) / max(run, 0.03), 0.03);
		c *= 1.0 - 0.42 * (1.0 - smoothstep(0.06, 0.06 + soft, away)) * (1.0 - cliff) * step(0.7, at.y) * smoothstep(0.03, 0.08, run) * (1.0 - smoothstep(1.1, 1.7, run));
	} else {
		float bare = smoothstep(0.045, 0.1, slope + (fine.g - 0.5) * 0.05) * (1.0 - sand);
		c = mix(c, spread(rock, p, 5.0, swap) * 1.35, bare * 0.9);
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

	// Leaves under the trees that have turned; the wind sweeps them off the road and up against its edge.
	if (litter_size > 0.0) {
		float many = texture(litter, p / litter_size + 0.5).r * step(max(abs(p.x), abs(p.y)), litter_size * 0.5);
		many = clamp(many * (0.35 + 1.5 * fine.g) * (1.0 + edge) * (1.0 - trod * 0.55), 0.0, 1.0);
		if (many > 0.01) {
			float close = 1.0 - smoothstep(35.0, 80.0, length(VERTEX));
			c = mix(c, vec3(0.42, 0.17, 0.035), many * mix(0.42, 0.20, close));
			vec4 a = leaves(p, 0.21, many * 0.9), b = leaves(p + 5.31, 0.29, many * 0.8);
			c = mix(c, b.rgb, b.a * close);
			c = mix(c, a.rgb, a.a * close);
		}
	}

	if (rain > 0.0) {
		c *= 1.0 - 0.30 * rain * (0.5 + 0.5 * max(trod, sand));
		float puddle = smoothstep(0.60, 0.68, mid.b * 0.7 + fine.r * 0.3 + rut * 0.12) * trod * rain * (1.0 - smoothstep(0.02, 0.08, slope));
		float ring = sin(length(fract(p * 0.9 + vec2(hash(floor(p * 0.9)), 0.0)) - 0.5) * 38.0 - TIME * 9.0) * 0.5 + 0.5;
		c = mix(c, mix(sky_low, sky_high, 0.3) * (0.42 + 0.12 * ring), puddle * 0.8);
	}

	// Bumps from the brightness of the picture, only near by.
	float lum = dot(c, vec3(0.4, 0.5, 0.1));
	float near = 1.0 - smoothstep(20.0, 60.0, length(VERTEX));
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(lum) * r1 + dFdy(lum) * r2);
	// Far off the steps between pixels shrink to nothing: no bumps there, or the light comes out broken.
	if (ground_detail > 0.5 && near > 0.0 && abs(det) > 1e-9) NORMAL = normalize(abs(det) * NORMAL - grad * 0.16 * near);
	if (dot(lift, lift) > 0.0) NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(lift, 0.0)).xyz);

	// Under the mist: the same soft billows, for whoever looks in from low down.
	vec3 veil = mist_colour() * mix(vec3(0.80, 0.90, 1.04), vec3(1.40, 1.36, 1.30), smoothstep(0.36, 0.62, textureLod(cloud_map, (p + TIME * vec2(1.1, 0.5)) / 210.0, 3.5).r));
	ALBEDO = mix(veil, clamp(c * under_clouds(p), 0.0, 1.0), known(p));
	ROUGHNESS = 0.95;
}
