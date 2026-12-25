shader_type sky;
render_mode use_half_res_pass;
// The sky of every hour: its colours, the sun or the moon, drifting painted clouds and the stars.
uniform vec3 top : source_color = vec3(0.3, 0.5, 0.8);
uniform vec3 horizon : source_color = vec3(0.7, 0.8, 0.85);
uniform vec3 cloud_lit : source_color = vec3(1.0);
uniform vec3 cloud_dark : source_color = vec3(0.6, 0.65, 0.72);
uniform vec3 sun_at = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 moon_at = vec3(0.0, -1.0, 0.0);
uniform float stars = 0.0;
uniform float cover = 0.5;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 45.164))) * 43758.5453); }

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 c = mix(horizon, top, 1.0 - pow(1.0 - h, 3.2));
	float near_sun = max(dot(d, sun_at), 0.0);
	c += sun_color * (pow(near_sun, 6.0) * 0.18 + pow(near_sun, 60.0) * 0.35) * smoothstep(-0.12, 0.05, sun_at.y);
	float hidden = 0.0;
	vec3 veil = c;
	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.16);
		float t = TIME * 0.0022;
		float n = texture(noise, p * 0.13 + t).r * 0.62 + texture(noise, p.yx * 0.31 - t * 1.4).g * 0.27 + texture(noise, p * 0.9 + t * 2.0).b * 0.11;
		float n2 = texture(noise, p * 0.13 + t + sun_at.xz * 0.02).r;
		hidden = smoothstep(0.62 - cover * 0.24, 0.72 - cover * 0.16, n) * smoothstep(0.01, 0.16, d.y);
		// Lit on the side of the sun, in two or three flat tones like a painting.
		float tone = clamp(0.55 + (n2 - n) * 2.4 + 0.35 * near_sun, 0.0, 1.0);
		tone = floor(tone * 4.0 + 0.5) / 4.0 * 0.6 + tone * 0.4;
		veil = mix(cloud_dark, cloud_lit, tone);
	}
	if (!AT_CUBEMAP_PASS) {
		if (stars > 0.01 && d.y > 0.0) {
			vec3 q = d * 90.0, cell = floor(q);
			float s = hash(cell);
			vec3 at = cell + 0.5 + (vec3(hash(cell + 7.0), hash(cell + 13.0), hash(cell + 29.0)) - 0.5) * 0.6;
			float twinkle = 0.75 + 0.25 * sin(TIME * (1.0 + s * 3.0) + s * 90.0);
			c += vec3(0.85, 0.9, 1.0) * step(0.93, s) * smoothstep(0.22, 0.02, distance(q, at)) * stars * twinkle * (0.3 + 1.4 * fract(s * 91.0)) * smoothstep(0.0, 0.2, d.y);
		}
		c += sun_color * smoothstep(0.99925, 0.9995, dot(d, sun_at)) * 5.0;
		float m = dot(d, moon_at);
		if (m > 0.99) {
			vec3 side = normalize(cross(moon_at, vec3(0.0, 1.0, 0.0)));
			float disc = smoothstep(0.99905, 0.9992, m);
			float dark = smoothstep(0.99905, 0.9994, dot(d, normalize(moon_at + side * 0.021 + vec3(0.0, 0.008, 0.0))));
			c += vec3(0.95, 0.95, 0.85) * disc * (1.0 - dark * 0.9) * stars * 1.8;
		}
		c += vec3(0.35, 0.45, 0.65) * pow(max(m, 0.0), 90.0) * 0.22 * stars;
	}
	COLOR = mix(c, veil, hidden * 0.88);
}
