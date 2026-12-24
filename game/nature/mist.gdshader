shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled, depth_draw_never;
// Banks of mist that lie over the land the player has not seen (CityGround), thin where they end.
#include "air.gdshaderinc"
uniform float thick = 0.8;
uniform float turn = 0.0;    // tells one layer from the next

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz + turn * 71.0;
	vec2 drift = TIME * vec2(1.1, 0.5) * (1.0 + turn * 0.5);
	float n = texture(cloud_map, (p + drift) / 130.0).r * 0.55 + texture(cloud_map, (p.yx - drift) / 61.0, 0.5).g * 0.3 + texture(cloud_map, (p + drift * 2.0) / 29.0, 1.0).b * 0.15;
	float puff = smoothstep(0.30, 0.62, n);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = mist_colour() * mix(0.95, 1.4, puff);
	// It thins out towards the edge, and round a camera that goes down into it.
	float hidden = 1.0 - known(at.xz);
	hidden *= hidden * mix(puff, 1.0, hidden);
	ALPHA = hidden * thick * mix(0.45, 1.0, puff) * smoothstep(3.0, 30.0, length(VERTEX));
}
