// Moves the limbs of a man made by blender/troops.py. UV: the limb a corner belongs to, and what it is
// (1 his army's colour, 2 skin, 3 hair, 4 fur, 5 plain cloth). INSTANCE_CUSTOM, from Men.place(): x step (0..1 through two paces),
// y how much he walks + 2 x how closed his shield wall is (eighths), z blow (0..1) or, below 0, how far
// he has fallen, w readiness (0..0.9) + 2 x struck a moment ago.
uniform vec3 off_hand = vec3(-0.29, 0.97, -0.27);
uniform vec3 hand = vec3(0.34, 0.99, -0.22);
uniform int trade = 0;   // 0 spear and shield, 1 sling, 2 bow, 3 a villager: his arms swing, and he bends to his work

vec3 tip(vec3 v, float a) { float s = sin(a), c = cos(a); return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c); }
vec3 spin(vec3 v, float a) { float s = sin(a), c = cos(a); return vec3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c); }
vec3 roll(vec3 v, float a) { float s = sin(a), c = cos(a); return vec3(v.x * c - v.y * s, v.x * s + v.y * c, v.z); }

void move_man(inout vec3 v, inout vec3 n, vec2 uv, vec4 how) {
	int limb = int(uv.x + 0.5);
	float step_ = how.x * 6.28318;
	float wall = floor(how.y * 0.5) / 8.0;
	float walk = how.y - floor(how.y * 0.5) * 2.0;
	float down = max(-how.z, 0.0);
	float k = max(how.z, 0.0);
	float ready = max(mod(how.w, 2.0), wall) * (1.0 - down);
	float blow = sin(min(k * 1.35, 1.0) * 3.14159);
	walk *= 1.0 - down;
	const vec3 HIPS = vec3(0.0, 0.8, 0.0), NECK = vec3(0.0, 1.4, 0.0);
	float stand = ready * (1.0 - walk);

	if (limb >= 2 && limb <= 5) {
		bool left = limb == 2 || limb == 4;
		float g = left ? -1.0 : 1.0;
		float turn = -g * sin(step_) * 0.62 * walk + (left ? 0.42 : -0.32) * stand + (left ? 0.3 : -0.25) * blow + (left ? 0.5 : 0.1) * down;
		if (limb >= 4) {
			float bend = -max(0.0, -g * cos(step_)) * 1.0 * walk - (left ? 0.35 : 0.12) * stand - (left ? 0.7 : 0.2) * down;
			vec3 knee = vec3(0.12 * g, 0.45, -0.01);
			v = tip(v - knee, bend) + knee; n = tip(n, bend);
		}
		vec3 hip = vec3(0.115 * g, 0.8, 0.0);
		v = tip(v - hip, turn) + hip; n = tip(n, turn);
		v.y -= 0.045 * stand + 0.05 * blow;
	} else {
		float gait = sin(step_);
		if (limb == 6 || limb == 8) {
			float a = (trade == 2 ? 0.72 * ready : 0.12 * ready) + 0.32 * wall + 0.12 * gait * walk + 0.9 * down + (trade == 1 ? 0.5 * ready : 0.0);
			if (trade == 3) a = 0.5 * gait * walk + 0.9 * blow + 0.9 * down;
			vec3 shoulder = vec3(-0.27, 1.27, 0.0);
			vec3 moved = tip(off_hand - shoulder, a) + shoulder - off_hand;
			if (limb == 6) { v = tip(v - shoulder, a) + shoulder; n = tip(n, a); }
			else {
				// Shield and bow stay upright and go where the hand goes.
				if (down > 0.0) { v = roll(v - off_hand, down) + off_hand; n = roll(n, down); }
				v += moved + vec3(0.2, 0.02, -0.06) * wall;
			}
		}
		if (limb == 7 || limb == 9) {
			float a = -0.12 * gait * walk + 1.0 * down;
			if (trade == 0) a += 0.15 * ready + 0.75 * blow;
			else if (trade == 3) a += -0.38 * gait * walk + 0.9 * blow;
			else if (trade == 1) a += 2.3 * ready + 0.5 * blow;
			else a += 0.7 * ready;
			vec3 shoulder = vec3(0.27, 1.27, 0.0);
			vec3 moved = tip(hand - shoulder, a) + shoulder - hand;
			if (limb == 7) { v = tip(v - shoulder, a) + shoulder; n = tip(n, a); }
			else {
				vec3 w = v - hand;
				if (trade == 0) {
					// The spear: on the shoulder while walking, level when there is a fight, thrust in the blow.
					float level = mix(0.22 + 0.1 * walk, -1.5, ready * (1.0 - 0.12 * blow)) + 1.2 * down;
					w = tip(w, level); n = tip(n, level);
					w.z -= 0.38 * blow;
				} else if (trade == 1) {
					// The sling whirls over his head.
					float up = 1.45 * ready;
					w = tip(w, up); n = tip(n, up);
					float round_ = -how.x * 6.28318 * 3.0 * ready;
					w = spin(w, round_); n = spin(n, round_);
				} else if (k > 0.0 && k < 0.9 || ready < 0.3) {
					w = vec3(0.0);   // the arrow is away, or still in the quiver
				}
				v = w + hand + moved;
			}
			if (trade == 2) {
				// Draws the string back to his cheek.
				float draw = ready * (1.0 - blow) * 0.2;
				if (limb == 7) v.z += draw * smoothstep(1.2, 0.95, v.y - moved.y * 0.5); else v.z += draw;
			}
		}
		if (limb == 1) {
			float look = 0.12 * sin(how.x * 6.28318 * 0.5 + floor(how.x)) * (1.0 - ready) * (1.0 - walk) - 0.55 * down;
			v = spin(v - NECK, look) + NECK; n = spin(n, look);
			float nod = 0.12 * wall + 0.3 * down;
			v = tip(v - NECK, nod) + NECK; n = tip(n, nod);
		}
		// The trunk carries head and arms: leans into the walk and the blow, turns with each pace.
		float lean = -0.09 * walk - 0.07 * stand - (trade == 3 ? 0.75 : 0.28) * blow;
		float turn = 0.13 * gait * walk + (trade == 0 ? -0.25 * stand + 0.45 * blow : trade == 2 ? -0.35 * ready : 0.3 * blow);
		v = spin(v - HIPS, turn) + HIPS; n = spin(n, turn);
		v = tip(v - HIPS, lean) + HIPS; n = tip(n, lean);
		v.y -= 0.045 * stand + 0.05 * blow;
	}
	v.y += abs(cos(step_)) * 0.045 * walk;
	v.z -= blow * (trade == 0 ? 0.38 : 0.08);
	// Falls on his back.
	if (down > 0.0) {
		float a = 1.5 * down;
		v = tip(v, a); n = tip(n, a);
		v.y += 0.17 * down;
	}
}
