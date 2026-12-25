shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled, depth_draw_never;
// Banks of mist that lie over the land the player has not seen (CityGround), thin where they end.
#include "air.gdshaderinc"
uniform float thick = 0.8;
uniform float thin = 0.35;   // what is left of it between two billows
uniform float turn = 0.0;    // tells one layer from the next

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float cloud(vec2 p, vec2 drift) {
// Soft on purpose (high mip levels): billows, not wool.
	return textureLod(cloud_map, (p + drift) / 230.0, 3.6).r * 0.50 + textureLod(cloud_map, (p.yx - drift * 1.3) / 105.0, 3.6).g * 0.33 + textureLod(cloud_map, (p + drift * 2.2) / 47.0, 3.2).b * 0.17;
}

void fragment() {
	// It thins out towards the edge, and round a camera that goes down into it.
	float hidden = 1.0 - known(at.xz);
	if (hidden < 0.01) discard;
	vec2 p = at.xz + turn * 71.0;
	vec2 drift = TIME * vec2(1.1, 0.5) * (1.0 + turn * 0.4);
	float n = cloud(p, drift);
	float puff = smoothstep(0.38, 0.60, n);
	// Billows: the light falls on the side of each that looks at it.
	vec2 rise = vec2(cloud(p + vec2(6.0, 0.0), drift), cloud(p + vec2(0.0, 6.0), drift)) - n;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-rise.x * 16.0, 1.0, -rise.y * 16.0)), 0.0)).xyz);
	ALBEDO = mist_colour() * mix(vec3(0.74, 0.84, 1.0), vec3(1.62, 1.56, 1.46), puff);
	hidden *= mix(puff, 1.0, hidden * hidden);
	ALPHA = clamp(hidden * mix(thin, 1.0, puff) * thick, 0.0, 1.0) * smoothstep(3.0, 30.0, length(VERTEX));
}
