// Moves the limbs of a man made by blender/troops.py. UV: the limb a corner belongs to, and what it is
// (1 his army's colour, 2 skin, 3 hair, 4 fur, 5 plain cloth). INSTANCE_CUSTOM, from Men.doing():
// x  how far through two paces (0..1) + the kind of blow or fall (0, 1, 2)
// y  how much he walks (0..0.99) + 2 x how closed his shield wall is (eighths) + 32 x how much he runs (eighths)
// z  below 0 how far he has fallen; 0..1 the time since his blow landed; 1..2 how far he has drawn back
//    for the next one; 2..3 how much he cheers
// w  readiness (0..0.99) + 2 x (8 + how hard he was just struck in eighths, below 8 from behind)
uniform vec3 off_hand = vec3(-0.29, 0.97, -0.27);
uniform vec3 hand = vec3(0.34, 0.99, -0.22);
uniform int trade = 0;   // 0 spear and shield, 1 sling, 2 bow, 3 a villager: his arms swing, and he bends to his work

vec3 tip(vec3 v, float a) { float s = sin(a), c = cos(a); return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c); }
vec3 spin(vec3 v, float a) { float s = sin(a), c = cos(a); return vec3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c); }
vec3 roll(vec3 v, float a) { float s = sin(a), c = cos(a); return vec3(v.x * c - v.y * s, v.x * s + v.y * c, v.z); }

float struck_by(vec4 how) { return floor(how.w * 0.5) / 8.0 - 1.0; }   // -1..1, below 0 from behind

void move_man(inout vec3 v, inout vec3 n, vec2 uv, vec4 how) {
	int limb = int(uv.x + 0.5);
	float kind = floor(how.x);
	float pace = fract(how.x);
	float step_ = pace * 6.28318;
	float run = floor(how.y / 32.0) / 8.0;
	float wall = floor(mod(how.y, 32.0) * 0.5) / 8.0;
	float walk = mod(how.y, 2.0);
	float down = max(-how.z, 0.0);
	float k = how.z > 0.0 && how.z < 1.0 ? how.z : 0.0;
	float back = how.z >= 1.0 && how.z < 2.0 ? how.z - 1.0 : 0.0;
	float cheer = max(how.z - 2.0, 0.0);
	float hurt = struck_by(how) * (1.0 - down);
	float ready = max(mod(how.w, 2.0), wall) * (1.0 - down) * (1.0 - cheer);
	// The blow lands at once, is held a moment (that is what gives it weight) and is slowly taken back.
	float blow = k > 0.0 ? smoothstep(0.0, 0.07, k) * (1.0 - smoothstep(0.3, 1.0, k)) : 0.0;
	if (trade == 3) blow = sin(min(k * 1.35, 1.0) * 3.14159);   // a villager bends to his work
	back = back * back * (3.0 - 2.0 * back);
	walk *= 1.0 - down;
	const vec3 HIPS = vec3(0.0, 0.8, 0.0), NECK = vec3(0.0, 1.4, 0.0);
	float stand = ready * (1.0 - walk);
	float ease_ = (1.0 - walk) * (1.0 - ready) * (1.0 - down);
	// Falling: the knees give way first, then the body goes over.
	float buckle = smoothstep(0.0, 0.45, down);
	float over = smoothstep(0.12, 1.0, down);
	float sink = 0.045 * stand + 0.06 * blow + 0.07 * back + 0.05 * abs(hurt) + 0.24 * buckle * (1.0 - over);
	float over_arm = trade == 0 && kind == 1.0 ? max(back, blow) : 0.0;
	bool shield = limb == 8, weapon = limb == 9;

	if (limb >= 2 && limb <= 5) {
		bool left = limb == 2 || limb == 4;
		float g = left ? -1.0 : 1.0;
		float turn = -g * sin(step_) * (0.62 + 0.3 * run) * walk + (left ? 0.42 : -0.32) * stand + (left ? 0.3 : -0.25) * blow
			+ (left ? -0.12 : 0.05) * back + (left ? -0.3 : 0.2) * hurt * (1.0 - walk)
			+ (left ? 0.55 : 0.2) * buckle * (1.0 - over * (kind == 1.0 ? 1.1 : 0.4)) + 0.03 * g * sin(step_) * ease_;
		if (limb >= 4) {
			float bend = -max(0.0, -g * cos(step_)) * (1.0 + 0.6 * run) * walk - (left ? 0.35 : 0.12) * stand - 0.12 * back
				- (left ? 0.9 : 0.6) * buckle * (1.0 - 0.45 * over);
			vec3 knee = vec3(0.12 * g, 0.45, -0.01);
			v = tip(v - knee, bend) + knee; n = tip(n, bend);
		}
		vec3 hip = vec3(0.115 * g, 0.8, 0.0);
		v = tip(v - hip, turn) + hip; n = tip(n, turn);
		v.y -= sink;
	} else {
		float gait = sin(step_);
		if (limb == 6 || shield) {
			float a = (trade == 2 ? 0.72 * ready : 0.12 * ready) + 0.32 * wall + 0.12 * gait * walk + 1.6 * over * (kind == 1.0 ? 1.4 : 0.7)
				+ (trade == 1 ? 0.5 * ready - 0.6 * blow : 0.0) + 0.45 * abs(hurt) + 0.9 * cheer + 0.2 * back;
			if (trade == 3) a = 0.5 * gait * walk + 0.9 * blow + 0.9 * down;
			vec3 shoulder = vec3(-0.27, 1.27, 0.0);
			vec3 moved = tip(off_hand - shoulder, a) + shoulder - off_hand;
			if (limb == 6) { v = tip(v - shoulder, a) + shoulder; n = tip(n, a); }
			else v += moved + vec3(0.2, 0.02, -0.06) * wall;   // shield and bow stay upright and go where the hand goes
		}
		if (limb == 7 || weapon) {
			float a = -0.12 * gait * walk * (1.0 + run) + 1.4 * over + 0.3 * abs(hurt);
			if (trade == 0) a += 0.15 * ready + (0.75 * blow - 0.5 * back) * (1.0 - over_arm) + 2.0 * over_arm - 0.45 * blow * over_arm + 2.55 * cheer;
			else if (trade == 3) a += -0.38 * gait * walk + 0.9 * blow;
			else if (trade == 1) a += 2.3 * ready + 0.45 * back - 1.25 * blow + 2.5 * cheer;
			else a += 0.7 * ready + 0.12 * back + 2.4 * cheer;
			vec3 shoulder = vec3(0.27, 1.27, 0.0);
			vec3 moved = tip(hand - shoulder, a) + shoulder - hand;
			if (limb == 7) { v = tip(v - shoulder, a) + shoulder; n = tip(n, a); }
			else {
				vec3 w = v - hand;
				if (trade == 0) {
					// The spear: on the shoulder while walking, level when there is a fight, thrust in the blow
					// (kind 0 at the chest, 1 from over the shoulder, 2 low, at the legs).
					float level = mix(0.22 + 0.1 * walk, -1.5, ready * (1.0 - 0.1 * blow)) - 0.22 * over_arm - (kind == 2.0 ? 0.16 * max(back, blow) : 0.0);
					w = tip(w, level); n = tip(n, level);
					w.z += 0.38 * back - 0.58 * blow;
				} else if (trade == 1) {
					// The sling whirls over his head and is let go forward.
					float up = 1.45 * ready * (1.0 - 0.6 * blow);
					w = tip(w, up); n = tip(n, up);
					float round_ = -pace * 6.28318 * 3.0 * ready * (1.0 - blow);
					w = spin(w, round_); n = spin(n, round_);
				} else if (k > 0.0 && k < 0.92 || ready < 0.3) {
					w = vec3(0.0);   // the arrow is away, or still in the quiver
				}
				v = w + hand + moved;
			}
			if (trade == 2) {
				// Draws the string back to his cheek; the hand springs open when the arrow goes.
				float draw = ready * (0.07 + 0.2 * back + 0.24 * blow);
				if (limb == 7) v.z += draw * smoothstep(1.2, 0.95, v.y - moved.y * 0.5); else v.z += draw;
			}
		}
		if (limb == 1) {
			float look = (0.3 * sin(step_) + 0.12 * sin(step_ * 2.0 + 1.0)) * ease_ - 0.55 * over;
			v = spin(v - NECK, look) + NECK; n = spin(n, look);
			float nod = 0.12 * wall + 0.3 * over - 0.45 * hurt + 0.1 * back - 0.3 * cheer;
			v = tip(v - NECK, nod) + NECK; n = tip(n, nod);
		}
		// The trunk carries head and arms: leans into the walk and the blow, draws back before it, turns
		// with each pace and gives way when he is struck.
		float lean = -(0.09 + 0.24 * run) * walk - 0.07 * stand - (trade == 3 ? 0.75 : 0.3) * blow + 0.13 * back + 0.42 * hurt + 0.1 * cheer - 0.35 * buckle * (1.0 - over);
		float turn = 0.13 * gait * walk * (1.0 + 0.7 * run)
			+ (trade == 0 ? -0.25 * stand - 0.5 * back + 0.65 * blow : trade == 2 ? -0.35 * ready - 0.2 * back : -0.45 * back + (trade == 3 ? 0.3 : 0.5) * blow);
		v = spin(v - HIPS, turn) + HIPS; n = spin(n, turn);
		v = tip(v - HIPS, lean) + HIPS; n = tip(n, lean);
		v.y -= sink;
	}
	v.y += abs(cos(step_)) * (0.045 + 0.06 * run) * walk + abs(sin(step_ * 2.0)) * 0.14 * cheer;
	// Standing about he shifts his weight from one leg to the other.
	v.x += 0.035 * sin(step_) * ease_ * smoothstep(0.1, 0.8, v.y);
	v.z += -blow * (trade == 0 ? 0.42 : 0.1) + back * (trade == 0 ? 0.14 : 0.04) + 0.16 * hurt;
	// Goes over: on his back, on his face or on his side.
	if (down > 0.0) {
		float a = 1.5 * over;
		if (kind == 1.0) { v = tip(v, -a); n = tip(n, -a); v.y += 0.2 * over; }
		else if (kind == 2.0) { v = roll(v, a); n = roll(n, a); v.y += 0.24 * over; }
		else { v = tip(v, a); n = tip(n, a); v.y += 0.17 * over; }
	}
}

void drop_arms(inout vec3 v, inout vec3 n, vec3 made, vec3 made_n, vec2 uv, vec4 how) {
	// What he held slips from his hands and comes to lie flat beside him.
	int limb = int(uv.x + 0.5);
	float over = smoothstep(0.12, 1.0, max(-how.z, 0.0));
	if (over <= 0.0 || limb < 8) return;
	float kind = floor(how.x);
	float side = kind == 1.0 ? -1.0 : 1.0;
	bool shield = limb == 8;
	vec3 from = shield ? off_hand : hand;
	vec3 to = shield ? vec3(-0.78, 0.06, 0.5 * side) : vec3(kind == 2.0 ? 0.35 : 0.62, 0.05, 0.35 * side);
	float turned = (shield ? 0.4 : 0.5) * side;
	vec3 w = spin(tip(made - from, -1.5), turned);
	vec3 m = spin(tip(made_n, -1.5), turned);
	v = mix(v, w + to, over);
	n = normalize(mix(n, m, over) + vec3(0.0, 0.001, 0.0));
}
