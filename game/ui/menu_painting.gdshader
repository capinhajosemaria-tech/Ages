shader_type canvas_item;
// Brings the painted title picture to life: the sea ripples, clouds drift, the camp fire flickers, the
// low sun breathes. The picture itself is never redrawn, only nudged. Places are in picture coordinates.

uniform vec2 look = vec2(0.0);   // follows the mouse, -1..1
uniform float zoom = 1.03;
uniform vec2 fire = vec2(0.4733, 0.790);
uniform vec2 sun = vec2(0.27, 0.55);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = (UV - 0.5) / zoom + 0.5 + look * vec2(0.008, 0.006);
	float sea = max(smoothstep(0.85, 0.90, uv.y), smoothstep(0.57, 0.62, uv.y) * smoothstep(0.34, 0.26, uv.x));
	float depth = smoothstep(0.55, 1.0, uv.y);
	vec2 ripple = vec2(sin(uv.y * mix(420.0, 130.0, depth) + TIME * 1.5 + 5.0 * noise(uv * 9.0)), 0.5 * sin(uv.x * 60.0 + TIME * 1.1)) * mix(0.0006, 0.0016, depth);
	float flame = smoothstep(0.022, 0.004, length((uv - fire) * vec2(1.78, 0.8)));
	vec2 lick = vec2(noise(vec2(uv.y * 90.0 - TIME * 5.0, TIME)) - 0.5, 0.0) * 0.005 * flame * smoothstep(0.812, 0.78, uv.y);
	vec2 at = uv + ripple * sea + lick;
	vec3 col = texture(TEXTURE, at).rgb;
	// Clouds: two copies of the sky sliding along, fading into one another so neither ever jumps.
	float sky = smoothstep(0.42, 0.30, uv.y) * smoothstep(0.66, 0.44, uv.x + 0.35 * uv.y);
	float p = fract(TIME * 0.018);
	float q = fract(p + 0.5);
	vec3 one = texture(TEXTURE, at + vec2((p - 0.5) * 0.05, 0.0)).rgb;
	vec3 two = texture(TEXTURE, at + vec2((q - 0.5) * 0.05, 0.0)).rgb;
	col = mix(col, mix(one, two, abs(p * 2.0 - 1.0)), sky);
	// Light: glints on the water below the sun, the sun itself, the fire on the huts around it.
	float path = smoothstep(0.20, 0.0, abs(uv.x - sun.x)) * sea;
	col += vec3(1.0, 0.72, 0.38) * path * 0.22 * smoothstep(0.66, 0.92, noise(vec2(uv.x * 70.0, uv.y * 260.0) + vec2(TIME * 0.5, TIME * 1.3)));
	col += vec3(1.0, 0.62, 0.25) * 0.10 * (0.75 + 0.25 * sin(TIME * 0.5)) * smoothstep(0.42, 0.0, length((uv - sun) * vec2(1.0, 1.4)));
	float flicker = 0.7 + 0.3 * noise(vec2(TIME * 6.0, 3.0)) + 0.15 * noise(vec2(TIME * 17.0, 8.0));
	col += vec3(1.0, 0.45, 0.12) * 0.34 * flicker * smoothstep(0.075, 0.0, length((uv - fire) * vec2(1.78, 1.5)));
	COLOR = vec4(col, 1.0);
}
