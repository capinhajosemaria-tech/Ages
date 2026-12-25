shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Clear over the shallows, dark over the deep, with small waves, foam on the shore and glints of sun.
uniform sampler2D bed : filter_linear, repeat_disable;   // height of the ground, metres
uniform float bed_size = 540.0;
#include "air.gdshaderinc"
global uniform vec3 sky_low;    // the sky it mirrors: at the horizon, and overhead
global uniform vec3 sky_high;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 at;

float ground(vec2 p) {
	// Smoothed, so the shore curves instead of showing the squares of the land.
	vec2 u = p / bed_size + 0.5;
	float s = 1.1 / bed_size;
	return (texture(bed, u).r * 2.0 + texture(bed, u + vec2(s, s)).r + texture(bed, u + vec2(-s, s)).r + texture(bed, u + vec2(s, -s)).r + texture(bed, u - vec2(s, s)).r) / 6.0;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float t = TIME;
	float depth = max(abs(p.x), abs(p.y)) > bed_size * 0.495 ? 3.0 : at.y - ground(p);
	vec2 a = texture(noise, p / 13.0 + vec2(t * 0.013, t * 0.009)).ba - 0.5;
	vec2 b = texture(noise, p.yx / 5.3 + vec2(-t * 0.021, t * 0.017)).ba - 0.5;
	vec2 c2 = texture(noise, p / 41.0 - vec2(t * 0.004, t * 0.006)).ba - 0.5;
	vec2 w = a + b * 0.8 + c2 * 1.2;
	float far = smoothstep(40.0, 240.0, length(VERTEX));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(w.x * 0.42, 1.0, w.y * 0.42) * vec3(1.0 - far * 0.6, 1.0, 1.0 - far * 0.6)), 0.0)).xyz);

	vec3 shallow = vec3(0.10, 0.34, 0.31), mid = vec3(0.025, 0.165, 0.20), deep = vec3(0.010, 0.072, 0.115);
	vec3 col = mix(mix(shallow, mid, smoothstep(0.1, 1.1, depth)), deep, smoothstep(1.0, 3.4, depth));
	col *= 0.88 + 0.5 * (texture(noise, p / 60.0 + t * 0.002).r - 0.25);
	// Light nets on the bed of the shallows.
	float net = 1.0 - abs(texture(noise, p / 7.0 + vec2(t * 0.02, 0.0) + w * 0.05).g - texture(noise, p.yx / 7.7 - vec2(t * 0.017, 0.0)).g) * 9.0;
	col += vec3(0.10, 0.16, 0.12) * max(net, 0.0) * (1.0 - smoothstep(0.2, 1.3, depth)) * 0.55;

	// Foam: a torn rim, and waves that roll in and fade.
	float n = texture(noise, p / 5.0 + vec2(t * 0.02, -t * 0.013)).g;
	float n2 = texture(noise, p / 17.0).r;
	float rim = 1.0 - smoothstep(0.02, 0.11, depth + (n - 0.5) * 0.28);
	float roll = fract(depth * 1.05 + t * 0.075 + n2 * 1.3);
	float wave = smoothstep(0.80, 0.93, roll) * (1.0 - smoothstep(0.95, 1.0, roll)) * (1.0 - smoothstep(0.35, 1.05, depth)) * smoothstep(0.42, 0.56, n);
	float foam = clamp(rim * 0.75 + wave * 0.6, 0.0, 1.0);

	ALBEDO = mix(col, vec3(0.80, 0.86, 0.84), foam);
	ALPHA = max(mix(0.30, 0.95, smoothstep(0.0, 1.5, depth)), foam) * smoothstep(-0.03, 0.05, depth);
	// The sky in it, stronger the flatter one looks over it.
	vec3 n3 = NORMAL;
	float fresnel = 0.03 + 0.72 * pow(1.0 - clamp(dot(n3, VIEW), 0.0, 1.0), 4.0);
	vec3 mirrored = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n3), 0.0)).xyz;
	EMISSION = mix(sky_low, sky_high, pow(clamp(mirrored.y, 0.0, 1.0), 0.55)) * fresnel * (1.0 - foam);
	float plain = known(p);
	EMISSION *= plain;
	ALBEDO = mix(mist_colour(), ALBEDO * (1.0 - fresnel), plain);
	ALPHA = max(ALPHA, (1.0 - plain) * step(0.0, depth));
	ROUGHNESS = mix(0.16, 0.8, max(foam, 1.0 - plain));
	SPECULAR = 0.55 * plain;
}
