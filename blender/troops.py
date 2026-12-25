"""The Tribal troops, after zé's Gemini portraits (kit 2, 08_portraits) and his Spear Warrior (U1).
A man is one mesh. Every corner knows the limb it belongs to and how much of his army's colour it takes
(UV: limb, colour), and game/nature/man.gdshader moves the limbs. He faces -z and stands on y = 0.
Run: python blender/troops.py [name ...]  ->  game/assets/models/troops/<name>.glb and <name>_far.glb"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesh_kit import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'models', 'troops')
TORSO, HEAD, THIGH_L, THIGH_R, SHIN_L, SHIN_R, ARM_L, ARM_R, OFF, WEAPON = range(10)
SKIN, HAIR, BROWN_HAIR = (.86, .62, .46), (.20, .14, .11), (.42, .26, .15)
FUR, FUR_DARK, HIDE_, LEATHER = (.66, .54, .40), (.42, .32, .23), (.62, .44, .27), (.38, .24, .15)
FLINT, WOOD_, WOLF, WOLF_PALE = (.62, .64, .66), (.46, .31, .19), (.50, .50, .50), (.80, .78, .73)
TEAM, DYED = 'team', 'dyed'


def kind_of(limb, mat, c):
    """1 his army's colour, 2 skin, 3 hair, 4 fur, 5 plain cloth, 0 the rest: the game gives every man his own skin, hair and fur."""
    if mat == TEAM: return 1.
    if mat == DYED: return 5.
    c = np.asarray(c, float); c = c.reshape(-1, 3).mean(0); c = np.where(c < .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055); top = c.max(); h = c / max(top, 1e-6)
    near = lambda t, e: np.abs(h - np.array(t) / max(t)).max() < e
    if top > .6 and near(SKIN, .06): return 2.
    if limb == HEAD and .1 < top < .55 and (near(HAIR, .06) or near(BROWN_HAIR, .06)): return 3.
    if limb in (TORSO, HEAD) and (near(FUR, .035) or near(FUR_DARK, .035)): return 4.
    return 0.


class Man:
    """Keeps a small kit for every limb; join() makes them one mesh."""
    def __init__(s, seed, near):
        s.near, s.k, s.seed = near, {}, seed
    def __getitem__(s, limb):
        if limb not in s.k: s.k[limb] = Kit(s.seed * 20 + limb)
        return s.k[limb]
    def join(s):
        out = Kit(1)
        for limb, k in s.k.items():
            for mat, ps in k.parts.items():
                for v, uv, *rest in ps: out.parts.setdefault('man', []).append((v, np.tile([limb, kind_of(limb, mat, rest[0])], (len(v), 1)), *rest))
        return out


def tube(k, pts, radii, tint, seg=8, mat='plain', squash=1.):
    """A limb: round through the points, each with its own thickness (squash flattens it front to back)."""
    pts = [np.asarray(p, float) for p in pts]; d = unit(pts[-1] - pts[0]); x = unit(np.cross(d, V(0, 0, 1) if abs(d[2]) < .8 else V(0, 1, 0))); y = np.cross(d, x)
    v, f = [], []
    for p, r in zip(pts, radii):
        for j in range(seg): a = TAU * j / seg; v.append(p + x * math.cos(a) * r + y * math.sin(a) * r * squash)
    n = len(pts)
    for i in range(n - 1):
        for j in range(seg): q, e = i * seg + j, i * seg + (j + 1) % seg; f += [(q, e, q + seg), (e, e + seg, q + seg)]
    v += [pts[0], pts[-1]]
    for j in range(seg): e = (j + 1) % seg; f += [(n * seg, j, e), (n * seg + 1, (n - 1) * seg + e, (n - 1) * seg + j)]
    a, b, c = (np.array([v[t[i]] for t in f]) for i in range(3)); m = (a + b + c) / 3
    axis = np.array([pts[min(n - 1, t[0] // seg)] if t[0] < n * seg else pts[0 if t[0] == n * seg else -1] - (d if t[0] == n * seg + 1 else -d) * .05 for t in f])
    k.add(mat, v, np.zeros((len(v), 2)), f, tint, axis)


def shag(k, at, n, L, w, tint, mat='plain', vary=.18):
    """Pointed locks (fur, a torn hem, hair): at(i / n) gives the root, the way it hangs and the way it faces."""
    for i in range(n):
        p, down, out = (np.asarray(q, float) for q in at((i + .5) / n)); side = unit(np.cross(down, out)) * w * k.r(.8, 1.25); l = L * k.r(.75, 1.25); t = np.array(tint) * k.r(1 - vary, 1 + vary)
        tip = p + down * l + out * k.r(-.01, .02)
        k.add(mat, [p - side, p + side, p + down * l * .55 + out * .022 + side * .75, p + down * l * .55 + out * .022 - side * .75, tip], np.zeros((5, 2)), [(0, 1, 2), (0, 2, 3), (3, 2, 4)], np.array([.8, .8, 1, 1, 1.1])[:, None] * t)


def round_at(c, r, y, down=(0, -1, 0), a0=0., a1=TAU, rz=None, splay=.25):
    def at(t):
        a = a0 + (a1 - a0) * t; o = V(math.cos(a), 0, math.sin(a)); return np.asarray(c) + V(o[0] * r, y, o[2] * (rz or r)), unit(np.asarray(down, float) + o * splay), o
    return at


def body(m, tunic=TEAM, tunic_tint=WHITE, stocky=1.):
    n = m.near; t = m[TORSO]; s = 10 if n else 7
    # Tunic with a belt and a torn hem.
    tube(t, [(0, .74, 0), (0, .84, 0), (0, .98, 0), (0, 1.16, .01), (0, 1.29, .015), (0, 1.36, .02)], np.array([.205, .2, .2, .235, .215, .10]) * stocky, tunic_tint, s, tunic, .76)
    tube(t, [(0, .895, 0), (0, .95, 0)], np.array([.215, .213]) * stocky, LEATHER, s, squash=.79)
    tube(t, [(0, .56, 0), (0, .76, 0)], np.array([.265, .208]) * stocky, tunic_tint, s, tunic, .84)
    if n:
        t.plank(V(0, .922, -.178 * stocky), (.085, .07, .03), tint=(.75, .6, .3), mat='plain')
        shag(t, round_at((0, 0, 0), .262 * stocky, .6, rz=.222 * stocky, splay=.1), 15, .13, .05, tunic_tint, tunic, .1)
        t.stone((.2, .86, -.09), .07, HIDE_, 0, 1.1); t.rope([(.18, .96, -.12), (.2, .9, -.1)], .015)
    tube(t, [(0, 1.3, .01), (0, 1.43, 0)], [.085, .08], SKIN, 7)
    # Legs: bare knees, shins bound in fur, boots.
    for g, th, sh in ((-1, THIGH_L, SHIN_L), (1, THIGH_R, SHIN_R)):
        x = .115 * g
        tube(m[th], [(x, .82, 0), (x, .66, -.005), (x * 1.05, .45, -.01)], [.105, .1, .072], SKIN, 8 if n else 5)
        k = m[sh]; tube(k, [(x * 1.05, .47, -.01), (x * 1.08, .33, .012), (x * 1.08, .1, .01)], [.07, .082, .06], FUR_DARK, 8 if n else 5)
        tube(k, [(x * 1.08, .05, .06), (x * 1.1, .055, -.06), (x * 1.12, .04, -.17)], [.065, .068, .045], LEATHER, 7 if n else 5)
        if n:
            shag(k, round_at((x * 1.06, 0, 0), .078, .43, splay=.5), 9, .09, .03, FUR); k.ring(V(x * 1.08, 0, .01), .083, .3, .012, 8, 'plain', .008); k.ring(V(x * 1.08, 0, .01), .078, .2, .012, 8, 'plain', .008)


def arms(m, sleeve=SKIN, band=LEATHER, left=((-.27, 1.27, .0), (-.35, 1.06, -.02), (-.29, .97, -.27)), right=((.27, 1.27, .0), (.36, 1.05, .03), (.34, .99, -.22))):
    for limb, (a, b, c) in ((ARM_L, left), (ARM_R, right)):
        k = m[limb]; a, b, c = (np.asarray(q, float) for q in (a, b, c)); s = 7 if m.near else 5
        k.stone(a, .098, SKIN if sleeve is SKIN else sleeve, 1 if m.near else 0, 1.); tube(k, [a, (a + b) / 2, b], [.082, .08, .06], sleeve, s); k.stone(b, .062, sleeve, 0, 1.)
        d = unit(c - b); tube(k, [b, b + (c - b) * .4, c], [.06, .066, .045], SKIN, s); k.stone(c + d * .03, .062, SKIN, 0, 1.)
        if m.near: tube(k, [b + (c - b) * .5, c - d * .02], [.066, .055], band, 7); k.ring(V(*((a + b) / 2)), .086, 0, .012, 8, 'plain', .0)


def head(m, hair=None, beard=None, brow=HAIR, skin=SKIN):
    k = m[HEAD]; n = m.near; c = V(0, 1.55, -.005)
    tube(k, [(0, 1.41, -.04), (0, 1.46, -.03), (0, 1.55, -.012), (0, 1.65, 0), (0, 1.715, .01)], [.075, .118, .135, .128, .07], skin, 10 if n else 6, squash=1.05)
    k.add('plain', [(0, 1.585, -.15), (-.024, 1.52, -.143), (.024, 1.52, -.143), (0, 1.522, -.188)], np.zeros((4, 2)), [(0, 1, 3), (0, 3, 2), (1, 2, 3)], np.array(skin) * V(1.0, .88, .84), c)
    for g in (-1, 1):
        k.stone((.052 * g, 1.572, -.137), .017, (.07, .05, .05), 0, 1.25)
        k.plank(V(.054 * g, 1.607, -.137), (.062, .02, .026), -.25 * g, tint=brow, mat='plain')
        if n: k.stone((.137 * g, 1.55, .0), .034, skin, 0, 1.4)
    if n: k.plank(V(0, 1.483, -.137), (.055, .011, .016), tint=(.55, .28, .24), mat='plain')
    if hair is not None:
        tube(k, [(0, 1.50, .045), (0, 1.6, .035), (0, 1.69, .022), (0, 1.755, .02)], [.115, .15, .138, .06], hair, 9 if n else 6)
        if n:
            for y, L, q in ((1.72, .13, .1), (1.63, .16, .142), (1.55, .15, .13)): shag(k, round_at((0, 0, .025), q, y, a0=-.25, a1=math.pi + .25, splay=.25), 11, L, .034, hair, vary=.3)
            shag(k, lambda t: (V(-.11 + .22 * t, 1.70, -.095), unit(V((t - .5) * 1.1, -.55, -.25)), V(0, .3, -1)), 6, .075, .026, hair, vary=.3)
    if beard is not None:
        tube(k, [(0, 1.37, -.085), (0, 1.43, -.085), (0, 1.50, -.055)], [.045, .092, .112], beard, 8 if n else 5)
        if n: shag(k, lambda t: (V(-.09 + .18 * t, 1.465 - .03 * math.sin(math.pi * t), -.125 - .035 * math.sin(math.pi * t)), unit(V((.5 - t) * .5, -1, -.05)), V((t - .5) * .8, .1, -1)), 8, .10, .026, beard, vary=.3); k.plank(V(0, 1.503, -.15), (.095, .022, .02), tint=beard, mat='plain')


def mantle(m, tint, r=.27, y=1.385, L=.14, rows=2):
    """Fur over the shoulders."""
    k = m[TORSO]; tube(k, [(0, 1.23, .01), (0, 1.33, .01), (0, 1.41, .01)], [r + .035, r - .02, .12], tint, 11 if m.near else 7, squash=.80)
    if m.near:
        for i in range(rows): shag(k, round_at((0, 0, .01), r - .10 + .10 * i, y - .055 * i, rz=(r - .10 + .10 * i) * .82, splay=1.0 - .45 * i), 14 + 5 * i, L, .042, tint)


def cloak(m, tint, mat='plain', w=.30, bottom=.62):
    k = m[TORSO]; v, f = [], []; nx, ny = (7, 6) if m.near else (4, 3)
    for i in range(ny):
        y = i / (ny - 1)
        for j in range(nx): x = 2 * j / (nx - 1) - 1; v.append(V(x * (w * .72 + w * .34 * y), 1.34 - (1.34 - bottom) * y - (.05 * (j % 2) if i == ny - 1 else 0), .19 + .09 * y - .13 * abs(x) ** 2.2 + .018 * (j % 2) * y))
    for i in range(ny - 1):
        for j in range(nx - 1): q = i * nx + j; f += [(q, q + nx, q + 1), (q + 1, q + nx, q + nx + 1)]
    k.add(mat, v, np.zeros((len(v), 2)), f, np.array([[.85 + .2 * (i % 2)] for i in range(len(v))]) * np.array(tint), V(0, 1, -1))


def spear_warrior(m):
    n = m.near; body(m, stocky=1.06); arms(m); head(m, HAIR, HAIR); mantle(m, FUR); t = m[TORSO]
    # Topknot tied with a bone.
    h = m[HEAD]; h.pole([V(-.085, 1.775, .02), V(.085, 1.78, .02)], .017, seg=5, mat='plain', tint=BONE, ends=False)
    for g in (-1, 1): h.stone((.09 * g, 1.79, .02), .026, BONE, 0); h.stone((.09 * g, 1.765, .02), .024, BONE, 0)
    for i in range(8 if n else 3): a = TAU * i / 8; h.pole([V(0, 1.75, .02), V(math.cos(a) * .05, 1.85, .02 + math.sin(a) * .05), V(math.cos(a) * .10, 1.87 + .02 * (i % 3), .02 + math.sin(a) * .1)], .02, .005, 4, 'plain', HAIR, False)
    if n:
        for i in range(5): t.pole([V(-.1 + .05 * i, 1.245 - .022 * (2 - abs(i - 2)), -.20), V(-.1 + .05 * i, 1.175 - .022 * (2 - abs(i - 2)), -.215)], .012, .003, 4, 'plain', BONE, False)
        t.pole([V(-.17, .93, -.15), V(-.23, .74, -.17)], .026, .012, 5, 'plain', FLINT, False); t.pole([V(-.16, .95, -.15), V(-.13, 1.04, -.14)], .02, seg=5, mat='plain', tint=LEATHER)
    spear_and_shield(m)


def spear_and_shield(m):
    """A flint head bound on with hide; hide stretched over a hoop."""
    n = m.near
    w = m[WEAPON]; x, z = .345, -.255; w.pole([V(x, .06, z), V(x + .008, .9, z), V(x - .004, 2.02, z)], .021, .018, 6 if n else 4, 'plain', WOOD_, True)
    e = 2.36; w.add('plain', [(x - .006, 1.95, z), (x - .062, 2.07, z), (x + .05, 2.07, z), (x - .006, 2.08, z - .024), (x - .006, 2.08, z + .024), (x - .006, e, z)], np.zeros((6, 2)), [(0, 1, 3), (0, 3, 2), (0, 2, 4), (0, 4, 1), (5, 3, 1), (5, 2, 3), (5, 4, 2), (5, 1, 4)], np.array([.7, .85, 1.15, 1, 1, 1.25])[:, None] * np.array(FLINT), V(x, 2.1, z))
    if n:
        for y in (1.90, 1.93, 1.96, 1.99): w.ring(V(x, 0, z), .027, y, .011, 6, 'plain', 0)
        for g in (-1, 1): w.add('plain', [(x, 1.9, z), (x + .02 * g, 1.9, z - .01), (x + .05 * g, 1.72, z - .02)], np.zeros((3, 2)), [(0, 1, 2)], HIDE_)
    # Shield: hide in the army's colour stretched over a hoop, a boss and painted marks.
    s = m[OFF]; c = V(-.30, .96, -.36); R = .335; q = 18 if n else 9; v = [c + V(0, 0, -.055)] + [c + V(math.cos(TAU * i / q) * R * d, math.sin(TAU * i / q) * R * d, -.055 * (1 - d * d)) for d in (.55, 1.) for i in range(q)]
    f = [(0, 1 + i, 1 + (i + 1) % q) for i in range(q)] + [t_ for i in range(q) for t_ in ((1 + i, 1 + q + i, 1 + (i + 1) % q), (1 + (i + 1) % q, 1 + q + i, 1 + q + (i + 1) % q))]
    s.add(TEAM, v, np.zeros((len(v), 2)), f, (1.1, 1.1, 1.1), c + V(0, 0, .3)); s.add('plain', [p + V(0, 0, .03) for p in v], np.zeros((len(v), 2)), f, np.array(WOOD_) * .8, c + V(0, 0, -.6))
    s.pole([c + V(math.cos(TAU * i / q) * R, math.sin(TAU * i / q) * R, .01) for i in range(q + 1)], .028, seg=5, mat='plain', tint=WOOD_, ends=False)
    s.stone(c + V(0, 0, -.06), .085, FLINT, 1 if n else 0, 1.)
    if n:
        for i in range(8): a = TAU * i / 8 + .2; s.stone(c + V(math.cos(a) * R, math.sin(a) * R, 0), .042, HIDE_, 0, 1.)
        for i in range(4): # painted bows, the chieftain's mark
            a = TAU * i / 4 + .2 + math.pi / 8
            for d, wd in ((.17, .42), (.225, .5)):
                p = [c + V(math.cos(a + wd * g) * d, math.sin(a + wd * g) * d, -.062 * (1 - (d / R) ** 2) - .006) for g in (-1, -.33, .33, 1)]; s.pole(p, .0095, seg=3, mat='plain', tint=(.95, .90, .76), ends=False)


def hoop(k, c, r, thick, q, tint, upright=False):
    """A ring of metal, lying or upright."""
    k.pole([c + (V(math.cos(TAU * i / q) * r, math.sin(TAU * i / q) * r, 0) if upright else V(math.cos(TAU * i / q) * r, 0, math.sin(TAU * i / q) * r)) for i in range(q + 1)], thick, seg=4, mat='plain', tint=tint, ends=False)


def chieftain(m):
    """After his portrait: grey braids, a gold circlet, riveted plates, a great dark fur and a cloak in his army's colour."""
    n = m.near; GREY, GOLD_, PLATE = (.50, .49, .47), (.80, .60, .24), (.60, .54, .42)
    body(m, tunic='plain', tunic_tint=(.34, .24, .16), stocky=1.14); arms(m, sleeve=(.44, .36, .25), band=(.30, .19, .12)); head(m, GREY, GREY, (.30, .29, .28)); cloak(m, WHITE, TEAM, .37, .34); mantle(m, (.27, .18, .12), .33, 1.40, .17, 3)
    t = m[TORSO]; h = m[HEAD]; hoop(h, V(0, 1.655, -.003), .15, .02, 14 if n else 8, GOLD_)
    # Skirt and chest of plates sewn on leather.
    for r_, y in ((.24, .98), (.255, 1.09)):
        for i in range(-2, 3):
            a = -math.pi / 2 + i * .36; t.plank(V(math.cos(a) * r_, y, math.sin(a) * r_ * .84), (.074, .10, .022), a + math.pi / 2, tint=np.array(PLATE) * (.9 + .1 * (i % 2)), mat='plain')
    for i in range(10 if n else 6): a = TAU * i / (10 if n else 6); t.plank(V(math.cos(a) * .265, .70, math.sin(a) * .23), (.10, .20, .02), a + math.pi / 2, tint=LEATHER, mat='plain')
    for g in (-1, 1): t.stone((.275 * g, 1.34, -.02), .12, (.27, .18, .12), 0, .8)
    if n:
        for i in range(7): a = -math.pi / 2 + (i / 6 - .5) * 1.7; t.pole([V(math.cos(a) * .17, 1.30 - .05 * math.cos((i / 6 - .5) * 3), math.sin(a) * .21), V(math.cos(a) * .18, 1.21 - .05 * math.cos((i / 6 - .5) * 3), math.sin(a) * .235)], .016, .004, 4, 'plain', BONE, False)
        t.stone((0, 1.17, -.235), .042, GOLD_, 1, 1.); hoop(t, V(.19, 1.31, -.225), .045, .011, 9, GOLD_, True)
        for g in (-1, 1):
            h.pole([V(.125 * g, 1.62, -.03), V(.145 * g, 1.45, -.07), V(.13 * g, 1.27, -.15)], .03, .016, 6, 'plain', GREY, False); h.stone((.132 * g, 1.30, -.14), .024, GOLD_, 0)
            h.stone((.05 * g, 1.655, -.15), .026, GOLD_, 0); h.pole([V(.10 * g, 1.65, -.125), V(.105 * g, 1.57, -.15)], .013, .003, 4, 'plain', BONE, False)
        h.pole([V(0, 1.42, -.17), V(0, 1.27, -.20)], .034, .014, 6, 'plain', GREY, False)
    spear_and_shield(m)
    hoop(m[OFF], V(-.30, .96, -.38), .335, .018, 14, GOLD_, True)


def slinger(m):
    n = m.near; body(m, stocky=.92); arms(m, right=((.25, 1.27, 0), (.36, 1.08, .06), (.40, .93, -.12)), left=((-.25, 1.27, 0), (-.33, 1.05, -.02), (-.30, .92, -.2)))
    head(m, BROWN_HAIR, None, BROWN_HAIR, np.array(SKIN) * 1.06); h = m[HEAD]; t = m[TORSO]
    # Cap of pelt with ears.
    tube(h, [(0, 1.60, .02), (0, 1.68, .02), (0, 1.76, .02), (0, 1.80, .02)], [.168, .165, .12, .04], FUR, 10 if n else 6)
    for g in (-1, 1): tube(h, [(.12 * g, 1.70, .02), (.17 * g, 1.76, .02), (.21 * g, 1.755, .02)], [.05, .05, .02], FUR_DARK, 6, squash=.6)
    if n:
        shag(h, round_at((0, 0, .02), .16, 1.64, splay=.35), 14, .07, .035, FUR)
        for g in (-1, 1): h.pole([V(.125 * g, 1.58, -.03), V(.14 * g, 1.46, -.07), V(.135 * g, 1.34, -.10)], .026, .014, 5, 'plain', BROWN_HAIR, False); h.ring(V(.137 * g, 0, -.095), .02, 1.365, .009, 6, 'plain', 0)
        for i in range(4): t.rope([V(-.022 + .044 * (i % 2), 1.27 - .04 * i, -.185), V(.022 - .044 * (i % 2), 1.23 - .04 * i, -.19)], .008)
    # Bag of stones on a strap.
    t.pole([V(.17, 1.36, -.05), V(.03, 1.14, -.205), V(-.16, .92, -.17)], .018, seg=4, mat='plain', tint=LEATHER, ends=False); t.pole([V(.17, 1.36, .05), V(.03, 1.14, .2), V(-.18, .92, .12)], .018, seg=4, mat='plain', tint=LEATHER, ends=False)
    t.stone((-.27, .82, -.03), .115, HIDE_, 1 if n else 0, 1.05)
    for i in range(5 if n else 2): t.stone((-.27 + .035 * math.cos(i * 1.3), .925, -.03 + .045 * math.sin(i * 1.3)), .038, STONE, 0)
    # The sling hangs from the hand with a stone in its pouch.
    w = m[WEAPON]; c = V(.405, .92, -.145)
    for g in (-1, 1): w.pole([c, c + V(.03 * g, -.25, 0), c + V(.045 * g, -.5, 0)], .009, seg=3, mat='plain', tint=ROPE, ends=False)
    w.stone(c + V(0, -.53, 0), .058, LEATHER, 0, .7); w.stone(c + V(0, -.50, 0), .045, STONE, 0)


def hunter(m):
    n = m.near; body(m, tunic='plain', tunic_tint=HIDE_, stocky=.97); arms(m, right=((.25, 1.27, 0), (.35, 1.05, .04), (.27, .97, -.2)), left=((-.25, 1.27, 0), (-.33, 1.06, -.05), (-.31, .98, -.30)))
    cloak(m, WHITE, TEAM, .33, .60); mantle(m, FUR_DARK, .265, L=.12); head(m, HAIR); h = m[HEAD]; t = m[TORSO]
    # The wolf's head worn as a hood.
    tube(h, [(0, 1.52, .075), (0, 1.62, .06), (0, 1.73, .03), (0, 1.82, .02)], [.15, .172, .155, .07], WOLF, 10 if n else 6)
    tube(h, [(0, 1.745, -.04), (0, 1.725, -.15), (0, 1.70, -.235)], [.115, .075, .042], WOLF_PALE, 8 if n else 5, squash=.8); h.stone((0, 1.715, -.245), .026, (.08, .07, .07), 0)
    for g in (-1, 1):
        h.add('plain', [(.055 * g, 1.80, .02), (.15 * g, 1.76, .04), (.10 * g, 1.79, .09), (.125 * g, 1.94, .035)], np.zeros((4, 2)), [(0, 1, 3), (1, 2, 3), (2, 0, 3)], np.array(WOLF) * .8, V(.1 * g, 1.8, .05))
        h.stone((.058 * g, 1.772, -.10), .016, (.95, .75, .25), 0)
        if n: shag(h, lambda a, g=g: (V(.15 * g, 1.62 - .12 * a, -.03 + .05 * a), unit(V(-.05 * g, -1, -.15)), V(g, 0, -.3)), 5, .17, .03, WOLF_PALE)
    if n: shag(h, round_at((0, 0, .05), .16, 1.58, a0=.1, a1=math.pi - .1, splay=.4), 10, .16, .04, WOLF)
    # Quiver on the back.
    q0, q1 = V(-.05, .92, .29), V(.13, 1.42, .27); t.pole([q0, q1], .062, .07, 7 if n else 5, 'plain', LEATHER)
    d = unit(q1 - q0)
    for i in range(6 if n else 3): p = q1 + V(.04 * math.cos(i * 1.05), 0, .04 * math.sin(i * 1.05)); t.pole([p - d * .05, p + d * .16], .009, seg=3, mat='plain', tint=WOOD_, ends=False); t.plank(p + d * .15, (.045, .09, .008), i * .6, tint=(.93, .9, .82), mat='plain')
    # The bow, held upright in the left hand; its string.
    s = m[OFF]; c = V(-.315, 1.0, -.35); arc = [c + V(0, y, z) for y, z in ((-.66, .17), (-.52, .06), (-.27, -.01), (0, .0), (.27, -.01), (.52, .06), (.66, .17))]
    s.pole(arc, .021, .015, 5, 'plain', np.array(WOOD_) * .85, False); s.pole([c - V(0, .08, 0), c + V(0, .08, 0)], .03, seg=6, mat='plain', tint=LEATHER, ends=False); s.pole([arc[0], arc[-1]], .005, seg=3, mat='plain', tint=(.9, .86, .74), ends=False)
    # The arrow, in the right hand.
    w = m[WEAPON]; w.pole([V(.27, .985, -.16), V(.27, .985, -.86)], .009, seg=4, mat='plain', tint=WOOD_, ends=False); w.stone((.27, .985, -.88), .028, FLINT, 0, .6)


LOOSE = dict(left=((-.26, 1.27, 0), (-.34, 1.05, .02), (-.33, .86, -.07)), right=((.26, 1.27, 0), (.34, 1.05, .02), (.33, .86, -.07)))


def villager_man(m):
    n = m.near; body(m, DYED, (.62, .60, .56), .95); arms(m, **LOOSE); head(m, BROWN_HAIR, BROWN_HAIR, BROWN_HAIR); t = m[TORSO]
    if n: t.pole([V(-.17, 1.02, -.13), V(-.2, .70, -.17)], .018, seg=5, mat='plain', tint=WOOD_); t.stone((-.205, .70, -.18), .045, FLINT, 0, .8)


def villager_load(m):
    """Bent under a bundle of firewood."""
    n = m.near; body(m, DYED, (.62, .60, .56), 1.); arms(m, left=((-.26, 1.27, 0), (-.36, 1.12, -.12), (-.20, 1.30, -.16)), right=((.26, 1.27, 0), (.36, 1.12, -.12), (.20, 1.30, -.16))); head(m, HAIR, HAIR); t = m[TORSO]
    for i in range(9 if n else 4): a = i * 2.4; r = .05 * math.sqrt(i); c = V(0, 1.27 + math.sin(a) * r, .29 + math.cos(a) * r); t.pole([c + V(-.52 - .04 * (i % 3), .03 * (i % 2), 0), c + V(.5 + .05 * (i % 2), 0, .02)], .036, seg=6 if n else 4, mat='plain', tint=np.array(WOOD_) * (.85 + .1 * (i % 4)))
    for g in (-1, 1): t.pole([V(.20 * g, 1.30, -.17), V(.17 * g, 1.44, .02), V(.2 * g, 1.33, .22)], .014, seg=4, mat='plain', tint=ROPE, ends=False)


def villager_woman(m):
    n = m.near; body(m, DYED, (.62, .60, .56), .88); arms(m, **LOOSE); head(m, BROWN_HAIR, None, BROWN_HAIR, np.array(SKIN) * 1.05); t = m[TORSO]; h = m[HEAD]
    tube(t, [(0, .30, 0), (0, .55, 0), (0, .80, 0)], [.31, .255, .185], (.62, .60, .56), 12 if n else 7, DYED, .9)
    if n:
        shag(t, round_at((0, 0, 0), .30, .33, rz=.27, splay=.08), 18, .09, .05, (.62, .60, .56), DYED, .1); t.ring(V(0, 0, 0), .285, .42, .012, 14, 'plain', 0)
        for g in (-1, 1): h.pole([V(.12 * g, 1.6, .0), V(.135 * g, 1.45, -.06), V(.12 * g, 1.24, -.13)], .034, .016, 6, 'plain', BROWN_HAIR, False)
        for i in range(7): a = -math.pi / 2 + (i / 6 - .5) * 1.8; t.stone((math.cos(a) * .105, 1.335 - .03 * math.cos((i / 6 - .5) * 3), math.sin(a) * .12), .019, (.80, .28, .18) if i % 2 else BONE, 0)
    # A basket of roots and berries on the back.
    t.lathe((0, .92, .30), [(0, 0), (.13, 0), (.165, .18), (.18, .36), (.155, .36), (.12, .28), (0, .28)], 10 if n else 6, 'plain', (.60, .43, .25))
    for i in range(8 if n else 3): a = i * 2.4; t.stone((math.cos(a) * .035 * math.sqrt(i), 1.24, .30 + math.sin(a) * .035 * math.sqrt(i)), .055, ((.72, .30, .14), (.50, .56, .22), (.80, .60, .25))[i % 3], 0)
    for g in (-1, 1): t.pole([V(.10 * g, .98, .18), V(.13 * g, 1.40, .03), V(.12 * g, 1.2, -.18)], .013, seg=4, mat='plain', tint=LEATHER, ends=False)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for i, fn in enumerate((spear_warrior, slinger, hunter, villager_man, villager_woman, villager_load, chieftain)):
        if len(sys.argv) < 2 or fn.__name__ in sys.argv[1:]:
            for near in (True, False): m = Man(60 + i, near); fn(m); m.join().write(os.path.join(OUT, fn.__name__ + ('' if near else '_far') + '.glb'), 24, .6)
