// What the hour of the day tells every shader (set by DayCycle), and the shadows of the clouds.
global uniform float lamp;          // 0 by day .. 1 when fires and windows light the dark
global uniform float cloud_shade;   // how much a cloud takes from the sun
global uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;

float under_clouds(vec2 p) {
	// 1 in the sun, less where the shadow of a cloud drifts over the land.
	vec2 drift = TIME * vec2(1.5, 0.7);
	float n = textureLod(cloud_map, (p + drift) / 310.0, 2.0).r * 0.7 + textureLod(cloud_map, (p.yx + drift * 1.3) / 120.0, 2.0).g * 0.3;
	return 1.0 - cloud_shade * smoothstep(0.50, 0.60, n);
}
