"""Small mesh kit for STRATA's buildings: every piece is made from numbers, so a building can be changed
and made again. Pieces are gathered by material and written to a .glb that Godot imports.
Axes are the game's: x right, y up, the door looks to -z. Needs Blender (its own Python, or pip install bpy)."""
import fcntl, json, math, os, struct
import numpy as np
import bpy  # Blender as a module (pip install bpy): it brings mathutils
from mathutils.bvhtree import BVHTree

TAU = math.tau
def V(*a): return np.array(a, float)
def unit(v): return v / max(1e-9, np.linalg.norm(v))
def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)

# Plain colours (as seen on screen).
BARK, CUT, ROPE = (.43, .29, .18), (.83, .66, .43), (.62, .47, .28)
CLAY, CLAY_DARK, STONE, BONE = (.68, .36, .22), (.45, .23, .15), (.56, .57, .58), (.91, .86, .72)
DARK, LEAF, EMBER, CLOTH = (.10, .07, .05), (.30, .46, .18), (1., .5, .12), (.16, .34, .62)
WHITE = (1, 1, 1)


class Kit:
    def __init__(s, seed=1):
        s.rng = np.random.default_rng(seed)
        s.parts = {}
        s.spots = []   # [kind, x, y, z, strength]: where the game puts light and smoke (data/common/spots.json)
    def r(s, a, b): return float(s.rng.uniform(a, b))

    def add(s, mat, v, uv, f, tint=WHITE, out=None, nrm=None, ao=None):
        """out: a point inside (or one per face) the faces must look away from.
        nrm: normals to use instead of the ones worked out from the faces. ao: the shade of each corner, 0 dark .. 1
        (or worked out in write)."""
        v, uv, f = np.asarray(v, float), np.asarray(uv, float), np.asarray(f, int)
        if out is not None:
            a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
            bad = np.einsum('ij,ij->i', np.cross(b - a, c - a), (a + b + c) / 3 - out) < 0
            f = f.copy(); f[bad] = f[bad][:, [0, 2, 1]]
        t = np.asarray(tint, float)
        if t.ndim == 1: t = np.tile(t, (len(v), 1))
        s.parts.setdefault(mat, []).append((v, uv, lin(t), f, np.full((len(v), 3), np.nan) if nrm is None else np.asarray(nrm, float), np.full(len(v), np.nan) if ao is None else np.asarray(ao, float)))

    # --- wood -------------------------------------------------------------
    def pole(s, pts, r0, r1=None, seg=7, mat='wood', tint=None, ends=True, wob=0.):
        """A branch or trunk along the points, cut ends showing pale wood."""
        pts = [np.asarray(p, float) for p in pts]; r1 = r0 if r1 is None else r1
        if wob and len(pts) == 2:
            a, b = pts; n = 4
            pts = [a + (b - a) * i / n + (s.rng.normal(size=3) * wob if 0 < i < n else 0) for i in range(n + 1)]
        k = s.r(.8, 1.12); tint = np.array(tint if tint is not None else WHITE) * k
        n = len(pts); d = unit(pts[-1] - pts[0]); x = unit(np.cross(d, V(0, 1, .01) if abs(d[1]) < .9 else V(1, 0, 0))); y = np.cross(d, x)
        row, u0 = s.rng.integers(6), s.r(0, 1); v, uv = [], []; L = 0
        for i, p in enumerate(pts):
            if i: L += np.linalg.norm(p - pts[i - 1])
            r = r0 + (r1 - r0) * i / (n - 1)
            for j in range(seg + 1):
                a = TAU * (j % seg) / seg
                v.append(p + (x * math.cos(a) + y * math.sin(a)) * r)
                uv.append((u0 + L * .4, (row + .12 + .76 * abs(2 * j / seg - 1)) / 6))
        f, o = [], []
        for i in range(n - 1):
            for j in range(seg):
                q = i * (seg + 1) + j
                f += [(q, q + 1, q + seg + 1), (q + 1, q + seg + 2, q + seg + 1)]; o += [(pts[i] + pts[i + 1]) / 2] * 2
        s.add(mat, v, uv, f, tint, np.array(o))
        if ends:
            for p, r, q in ((pts[0], r0, pts[-1]), (pts[-1], r1, pts[0])):
                ring = [p + (x * math.cos(TAU * j / seg) + y * math.sin(TAU * j / seg)) * r for j in range(seg)]
                inner = [p + (w - p) * .55 for w in ring]
                c = CUT if mat == 'wood' else tuple(tint)
                t = [np.array(c) * .72] * seg + [np.array(c)] * seg + [np.array(c) * .8]
                fs = [(j, (j + 1) % seg, seg + j) for j in range(seg)] + [((j + 1) % seg, seg + (j + 1) % seg, seg + j) for j in range(seg)] + [(seg + j, seg + (j + 1) % seg, 2 * seg) for j in range(seg)]
                s.add('plain', ring + inner + [p], np.zeros((2 * seg + 1, 2)), fs, t, p + (q - p) * .2)

    def plank(s, c, size, rot=0., tilt=None, tint=WHITE, mat='planks'):
        """A box; rot turns it round y, tilt is a 3x3 matrix applied first."""
        h = np.asarray(size, float) / 2; ax = int(np.argmax(size)); row = s.rng.integers(6); u0 = s.r(0, 1)
        R = V(math.cos(rot), 0, math.sin(rot)), V(0, 1, 0), V(-math.sin(rot), 0, math.cos(rot))
        R = np.array(R).T
        if tilt is not None: R = R @ tilt
        v, uv, f = [], [], []
        for a in range(3):
            for sg in (-1, 1):
                b, d = [i for i in range(3) if i != a]; q = len(v)
                for sb, sd in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = np.zeros(3); p[a], p[b], p[d] = sg * h[a], sb * h[b], sd * h[d]
                    o = [i for i in range(3) if i != ax]; w = p[o[0]] / size[o[0]] + p[o[1]] / size[o[1]]
                    v.append(np.asarray(c) + R @ p); uv.append((u0 + p[ax] * .4, (row + .5 + w * .38) / 6))
                f += [(q, q + 1, q + 2), (q, q + 2, q + 3)]
        s.add(mat, v, uv, f, np.array(tint) * s.r(.82, 1.1), np.asarray(c, float))

    def rope(s, pts, r=.035, tint=ROPE): s.pole(pts, r, seg=5, mat='plain', tint=tint, ends=False)

    def lash(s, p, axis, r, turns=3):
        """Rope wound where poles cross."""
        axis = unit(np.asarray(axis, float)); x = unit(np.cross(axis, V(.3, .9, .2))); y = np.cross(axis, x)
        for t in range(turns):
            c = np.asarray(p) + axis * (t - (turns - 1) / 2) * .055
            s.rope([c + (x * math.cos(TAU * j / 7) + y * math.sin(TAU * j / 7)) * r for j in range(8)], .03)

    def ring(s, c, r, y, rad=.04, n=26, mat='wood', wav=.03, gap=None):
        pts = []
        for j in range(n + 1):
            a = TAU * j / n
            if gap and abs((a + math.pi / 2 + math.pi) % TAU - math.pi) < gap:
                if len(pts) > 1: s.pole(pts, rad, seg=5, mat=mat, tint=ROPE if mat == 'plain' else None, ends=False)
                pts = []; continue
            rr = r + (s.r(-wav, wav) if 0 < j < n else 0)
            pts.append(np.asarray(c) + V(math.cos(a) * rr, y + (s.r(-wav, wav) if 0 < j < n else 0), math.sin(a) * rr))
        if len(pts) > 1: s.pole(pts, rad, seg=5, mat=mat, tint=ROPE if mat == 'plain' else None, ends=False)

    # --- thatch -----------------------------------------------------------
    def thatch(s, at, n, clumps, reps, layers=2, mat='thatch', shade=1.):
        """One row of thatch. at(t, d, lift): point at t (0..1 along the row), d (0 top .. 1 eave)."""
        row = (.158, .405, .645)[s.rng.integers(3)]; u0 = s.r(0, 1); v, uv, t = [], [], []
        ds = (0, .5, 1.)
        for i in range(n + 1):
            e = s.r(-.05, .05) if 0 < i < n else 0
            for d in ds:
                v.append(at(i / n, d + e * d, .0)); uv.append((u0 + reps * i / n, row + .215 * d)); t.append(np.array(WHITE) * shade * (.8 + .2 * d))
        f = [];
        for i in range(n):
            for k in range(2):
                q = i * 3 + k; f += [(q, q + 1, q + 3), (q + 1, q + 4, q + 3)]
        s.add(mat, v, uv, f, t)
        # Loose bundles over it, each ending in torn points.
        for L in range(layers):
            for c in range(clumps):
                m = (c + s.r(.1, .9)) / clumps; w = s.r(.55, 1.25) / clumps
                d0 = s.r(.05, .3) + .42 * L; d1 = min(1.22, d0 + s.r(.5, .72)) if L < layers - 1 else s.r(1.0, 1.2)
                skew = s.r(-.35, .35) * w; lift = .035 + .05 * L; tone = shade * s.r(.88, 1.14)
                tips = 3 + int(s.rng.integers(3)); v, uv, t, f = [], [], [], []; uu = s.r(0, 1); vv = (.17, .42, .665)[s.rng.integers(3)]
                m0 = min(max(m, w / 2), 1 - w / 2)
                for a in (-.42, .42): v.append(at(m0 + a * w, d0, lift * .3)); uv.append((uu + a * .1, vv)); t.append(tone * .72)
                dm = d0 + (d1 - d0) * .62
                for i in range(tips + 1):
                    a = i / tips - .5
                    v.append(at(m0 + a * w + skew * .6, dm + s.r(-.04, .04), lift)); uv.append((uu + a * .12, vv + .055)); t.append(tone)
                for i in range(tips):
                    a = (i + s.r(.3, .7)) / tips - .5
                    v.append(at(m0 + a * w * 1.12 + skew, d1 + s.r(-.13, .06), lift * s.r(.6, 1.5))); uv.append((uu + a * .13, vv + .095)); t.append(tone * 1.1)
                f.append((0, 2, 1)); f += [(1, 2 + i, 3 + i) for i in range(tips)]
                f += [(2 + i, 3 + tips + i, 3 + i) for i in range(tips)]
                # Here and there a bundle gone grey-brown with age, or green with moss.
                age = s.r(0, 1); hue = np.array((.70, .66, .62)) if age < .10 else np.array((.74, .84, .5)) if age < .14 and mat == 'thatch' else np.array([1., s.r(.93, 1.02), s.r(.78, 1.)])
                s.add(mat, v, uv, f, np.array(t)[:, None] * hue)

    def cone_row(s, c, r0, y0, r1, y1, clumps=40, n=30, wav=.03, shade=1., gap=None, layers=2, mat='thatch'):
        """A ring of thatch from radius r0 at height y0 out to r1 at y1. gap: half angle left open at the door."""
        c = np.asarray(c, float); nn = unit(V(y0 - y1, r1 - r0, 0)); ph = s.r(0, 6)
        def at(t, d, lift):
            a = t * TAU if gap is None else -math.pi / 2 + gap + t * (TAU - 2 * gap)
            r = r0 + (r1 - r0) * d + nn[0] * lift + wav * math.sin(a * 5 + ph); y = y0 + (y1 - y0) * d + nn[1] * lift - .04 * d * d
            return c + V(math.cos(a) * r, y, math.sin(a) * r)
        s.thatch(at, n, clumps, max(1, round(TAU * r1 / 2.6)), layers, mat, shade)

    def slope_row(s, a, b, down, d0, d1, clumps=18, lift0=0., shade=1.):
        """A row of thatch on a flat slope: a-b is the ridge, down the vector from ridge to eave."""
        a, b, down = (np.asarray(x, float) for x in (a, b, down)); nn = unit(np.cross(b - a, down)); nn = nn if nn[1] > 0 else -nn
        s.thatch(lambda t, d, lift: a + (b - a) * t + down * (d0 + (d1 - d0) * d) + nn * (lift0 + lift - .05 * d * d), 12, clumps, 2, 2, 'thatch', shade)

    # --- round and rough things ------------------------------------------
    def lathe(s, c, prof, seg=12, mat='plain', tint=CLAY, reps=2, vs=1.):
        c = np.asarray(c, float); v, uv, f, o = [], [], [], []; L = 0; tt = []
        for i, (r, y) in enumerate(prof):
            if i: L += math.dist(prof[i], prof[i - 1])
            for j in range(seg + 1):
                a = TAU * (j % seg) / seg; v.append(c + V(math.cos(a) * r, y, math.sin(a) * r)); uv.append((reps * j / seg, L * vs)); tt.append(np.array(tint) * (.9 + .1 * (i % 2)))
        for i in range(len(prof) - 1):
            for j in range(seg):
                q = i * (seg + 1) + j; f += [(q, q + seg + 1, q + 1), (q + 1, q + seg + 1, q + seg + 2)]
        s.add(mat, v, uv, f, tt)

    def pot(s, c, r=.28, h=.55, tint=CLAY):
        k = s.r(.88, 1.1); t = np.array(tint) * k
        s.lathe(c, [(0, 0), (r * .55, 0), (r * .95, h * .3), (r, h * .5), (r * .8, h * .75), (r * .5, h * .86), (r * .62, h), (r * .5, h * .98), (r * .4, h * .8), (0, h * .75)], tint=t)
        s.ring(c, r * .93, h * .64, .018, 12, 'plain', 0)

    def bowl(s, c, r=.3, fill=None, tint=CLAY):
        s.lathe(c, [(0, 0), (r * .5, 0), (r * .9, r * .35), (r, r * .62), (r * .88, r * .6), (r * .6, r * .4), (0, r * .4)], tint=tint)
        if fill is not None:
            for i in range(11):
                a, q = s.r(0, TAU), r * .62 * math.sqrt(s.r(0, 1)); s.stone(np.asarray(c) + V(math.cos(a) * q, r * .48 + (r - q) * .15, math.sin(a) * q), r * .2, tint=np.array(fill) * s.r(.8, 1.2), sub=0)

    def basket(s, c, r=.3, h=.42, fill=None):
        s.lathe(c, [(0, 0), (r * .78, 0), (r * .95, h * .5), (r, h), (r * .9, h), (r * .8, h * .6), (0, h * .6)], mat='wicker', tint=(1.25, 1.1, .85), reps=2, vs=1.1)
        s.ring(c, r * .97, h, .035, 14, 'plain', .005)
        if fill is not None:
            for i in range(14):
                a, q = s.r(0, TAU), r * .72 * math.sqrt(s.r(0, 1)); s.stone(np.asarray(c) + V(math.cos(a) * q, h * .85 + (r - q) * .3, math.sin(a) * q), r * .24, tint=np.array(fill) * s.r(.75, 1.2), sub=0)

    def stone(s, c, r, tint=STONE, sub=1, flat=.8, mat='plain', rough=.1):
        p = (1 + 5 ** .5) / 2
        v = [unit(V(*q)) for q in ((-1, p, 0), (1, p, 0), (-1, -p, 0), (1, -p, 0), (0, -1, p), (0, 1, p), (0, -1, -p), (0, 1, -p), (p, 0, -1), (p, 0, 1), (-p, 0, -1), (-p, 0, 1))]
        f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
        for _ in range(sub):
            mid, g = {}, []
            def m(a, b):
                k = (min(a, b), max(a, b))
                if k not in mid: mid[k] = len(v); v.append(unit(v[a] + v[b]))
                return mid[k]
            for a, b, d in f: ab, bd, da = m(a, b), m(b, d), m(d, a); g += [(a, ab, da), (b, bd, ab), (d, da, bd), (ab, bd, da)]
            f = g
        v = np.array(v); v *= s.rng.uniform(.95 - rough * 1.3, .95 + rough * 1.3, (len(v), 1)); y = v[:, 1].copy()
        v = v * np.array([s.r(.85, 1.2), flat * s.r(.85, 1.1), s.r(.85, 1.2)]) * r; a = s.r(0, TAU)
        v = v @ np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
        t = np.asarray(tint, float)[None] * (s.r(.85, 1.1) * (.88 + .16 * y))[:, None]
        s.add(mat, v + np.asarray(c), np.zeros((len(v), 2)), f, np.clip(t, 0, 1), np.asarray(c, float))

    def fire(s, c, r=.5):
        c = np.asarray(c, float)
        for i in range(10):
            a = TAU * i / 10 + s.r(-.08, .08); s.stone(c + V(math.cos(a) * r, .06, math.sin(a) * r), .16, sub=0)
        for i in range(7):
            a = TAU * i / 7; s.pole([c + V(math.cos(a) * r * .72, .04, math.sin(a) * r * .72), c + V(math.cos(a + 2.6) * .06, .3, math.sin(a + 2.6) * .06)], .05, .04, 5)
        for i in range(9):
            a = s.r(0, TAU); s.stone(c + V(math.cos(a), 0, math.sin(a)) * s.r(0, r * .5) + V(0, .05, 0), .09, (.16, .13, .12), 0, .6)
        s.flame(c + V(0, .06, 0), r * .42, .85 * (r / .5)); s.spot('fire', c + V(0, .75, 0), r / .5)

    def spot(s, kind, p, big=1.): s.spots.append([kind] + [round(float(q), 3) for q in p] + [round(float(big), 2)])

    def flame(s, c, r=.2, h=.8, n=7):
        """Tongues of fire over embers. uv: which tongue, and how high up it."""
        c = np.asarray(c, float)
        for i in range(n):
            a = TAU * i / n + s.r(-.3, .3); d = 0 if i == 0 else r * s.r(.35, .95); q = c + V(math.cos(a) * d, 0, math.sin(a) * d); hh = h * (1 if i == 0 else s.r(.35, .78)); w = r * (.62 if i == 0 else s.r(.28, .45)); kind = s.r(0, 1); m = 6
            prof = ((.55, 0), (1., .16), (.86, .34), (.5, .6), (.2, .82), (0, 1)); v, uv, f = [], [], []
            for g, y in prof:
                for j in range(m): b = TAU * j / m; v.append(q + V(math.cos(b) * w * g, y * hh, math.sin(b) * w * g)); uv.append((kind, y))
            for y in range(len(prof) - 1):
                for j in range(m): e, o = y * m + j, y * m + (j + 1) % m; f += [(e, o, e + m), (o, o + m, e + m)]
            s.add('flame', v, uv, f)
        for i in range(8):
            a = s.r(0, TAU); q = c + V(math.cos(a), 0, math.sin(a)) * r * s.r(.3, 1.3); g = r * .22
            s.add('flame', [q + V(-g, 0, -g), q + V(g, 0, -g), q + V(g, 0, g), q + V(-g, 0, g), q + V(0, g, 0)], [(.5, .62)] * 4 + [(.5, .4)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)])

    def torch(s, p, h=1.9, big=1., lean=(0, 0, 0)):
        """A burning brand on a pole stuck in the ground."""
        p = np.asarray(p, float); t = p + V(0, h, 0) + np.asarray(lean, float)
        s.pole([p - V(0, .2, 0), t], .05, .045, 6, wob=.012); s.lathe(t - V(0, .1, 0), [(.05, 0), (.1, .1), (.12, .26), (.07, .3), (0, .3)], 7, 'plain', (.25, .17, .12))
        for y in (-.04, .06, .15): s.ring(t, .1 + y * .12, y, .016, 8, 'plain', 0)
        s.flame(t + V(0, .16, 0), .1, .46, 5); s.spot('torch', t + V(0, .5, 0) + unit(V(p[0], 0, p[2]) + 1e-6) * .12, big)

    def pane(s, at, w, h):
        """The dark inside of a doorway or window, brightest low in the middle when lamps are lit. at(x, y): -1..1."""
        v, t, f = [], [], []; n, m = 5, 6
        for j in range(m):
            for i in range(n):
                x, y = 2 * i / (n - 1) - 1, 2 * j / (m - 1) - 1; k = math.exp(-(x * x * .9 + (y + .55) ** 2 * .75)); v.append(at(x * w / 2, y * h / 2)); t.append(np.array((1., .60 + .12 * k, .25 + .12 * k)) * (.28 + .72 * k))
        for j in range(m - 1):
            for i in range(n - 1): q = j * n + i; f += [(q, q + 1, q + n), (q + 1, q + n + 1, q + n)]
        s.add('pane', v, np.zeros((n * m, 2)), f, np.array(t))

    def tripod(s, c, r=.62, h=1.35, pot=True):
        """Three poles over a fire and a pot hung from them."""
        c = np.asarray(c, float); top = c + V(0, h, 0)
        for i in range(3): a = TAU * i / 3 + .5; o = V(math.cos(a), 0, math.sin(a)); s.pole([c + o * r, top + o * -.12 + V(0, .16, 0)], .034, .028, 5, wob=.01)
        s.lash(top, V(0, 1, 0), .07, 3)
        if pot: s.rope([top, top - V(0, .38, 0)], .014); s.lathe(top - V(0, .72, 0), [(0, 0), (.13, .02), (.2, .13), (.19, .24), (.14, .3), (.17, .34), (.13, .33), (0, .26)], 10, 'plain', (.24, .2, .19))

    def feather(s, p, d, L=.45, tint=(.93, .9, .84)):
        """A feather hung at p along d, dark at its tip."""
        p, d = np.asarray(p, float), unit(np.asarray(d, float)); w = unit(np.cross(d, V(.2, .3, 1))) * L * .11
        s.add('cloth', [p, p + d * L * .3 + w, p + d * L * .3 - w, p + d * L * .75 + w * .9, p + d * L * .75 - w * .9, p + d * L], np.zeros((6, 2)), [(0, 1, 2), (1, 3, 2), (2, 3, 4), (3, 5, 4)], np.array([(.8, .7, .5), tint, tint, (.35, .28, .22), (.35, .28, .22), (.2, .15, .12)]))

    def antlers(s, c, k=1., yaw=0.):
        c = np.asarray(c, float); w = lambda x, y, z: c + V(math.cos(yaw) * x + math.sin(yaw) * z, y, -math.sin(yaw) * x + math.cos(yaw) * z) * k
        for g in (-1, 1):
            s.pole([w(g * .06, 0, 0), w(g * .3, .16, -.05), w(g * .46, .42, -.03), w(g * .42, .72, .02)], .035 * k, .012 * k, 5, 'plain', np.array(BONE) * .82, False)
            for a, b in (((.3, .16, -.05), (.26, .42, -.16)), ((.42, .34, -.03), (.62, .52, -.1)), ((.46, .5, 0), (.6, .74, .02))): s.pole([w(g * a[0], *a[1:]), w(g * b[0], *b[1:])], .022 * k, .008 * k, 4, 'plain', np.array(BONE) * .85, False)

    def roll(s, a, b, r=.16, tint=WHITE):
        """A skin rolled up and tied."""
        a, b = np.asarray(a, float), np.asarray(b, float); s.pole([a, b], r, r * .94, 9, 'hide', tint, True)
        for t in (.22, .78): s.lash(a + (b - a) * t, b - a, r * 1.05, 2)

    def meat_rack(s, c, L=1.6, rot=0., h=1.45, what='meat', n=6):
        """Two crossed trestles and a bar with strips of meat or fish drying on it."""
        c = np.asarray(c, float); d = V(math.cos(rot), 0, math.sin(rot)); w = V(-d[2], 0, d[0])
        for g in (-1, 1):
            for e in (-1, 1): s.pole([c + d * g * L / 2 + w * e * .34, c + d * g * L / 2 - w * e * .07 + V(0, h + .14, 0)], .042, .034, 5)
            s.lash(c + d * g * L / 2 + V(0, h, 0), V(0, 1, 0), .08, 2)
        s.pole([c - d * (L / 2 + .2) + V(0, h + .05, 0), c + d * (L / 2 + .2) + V(0, h + .07, 0)], .04, seg=5)
        for i in range(n):
            q = c + d * L * (-.42 + .84 * i / max(1, n - 1)) + V(0, h, 0); k = s.r(.75, 1.15)
            if what == 'fish':
                t = np.array((.55, .62, .66)) * k; b = q - V(0, .06, 0); g = d * .075
                s.add('plain', [b, b - V(0, .12, 0) + g, b - V(0, .12, 0) - g, b - V(0, .32, 0) + w * .03, b - V(0, .34, 0) - w * .03, b - V(0, .42, 0), b - V(0, .54, 0) + g, b - V(0, .54, 0) - g, b - V(0, .2, 0) + w * .05, b - V(0, .2, 0) - w * .05], np.zeros((10, 2)), [(0, 1, 8), (0, 8, 2), (1, 5, 8), (2, 8, 5), (0, 9, 1), (0, 2, 9), (1, 9, 5), (2, 5, 9), (5, 6, 7)], t)
            else:
                t = np.array((.62, .2, .16)) * k; g = d * .06; y = .42 * k
                s.add('cloth', [q + g * .6 + w * .03, q - g * .6 + w * .03, q + g - V(0, y * .6, 0) + w * .05, q - g - V(0, y * .55, 0) + w * .05, q + g * .5 - V(0, y, 0) + w * .02, q - g * .4 - V(0, y * 1.05, 0) + w * .02], np.zeros((6, 2)), [(0, 1, 2), (1, 3, 2), (2, 3, 4), (3, 5, 4)], np.array([.8, .8, 1, 1.1, 1.25, 1.1])[:, None] * t)

    def wattle(s, pts, h=.75, step=.42):
        """A woven fence along the points."""
        pts = [np.asarray(p, float) for p in pts]
        for a, b in zip(pts, pts[1:]):
            L = np.linalg.norm(b - a); n = max(1, round(L / step)); d = (b - a) / n; w = unit(np.cross(d, V(0, 1, 0)))
            for i in range(n + 1): q = a + d * i; s.pole([q - V(0, .15, 0), q + V(0, h + s.r(.05, .22), 0)], .035, .03, 5)
            rows = int(h / .085)
            for y in range(rows):
                u = V(0, .06 + y * .085, 0); s.pole([a + d * i * .5 + u + (w * (.045 if ((i // 2 + y) % 2) else -.045) if i % 2 else 0) + V(0, s.r(-.01, .01), 0) for i in range(2 * n + 1)], .034, .034, 4, 'plain', np.array((.55, .40, .25)) * s.r(.8, 1.2), False)

    def litter(s, c, rx, rz, n=40):
        """Straw, chips and small stones trodden into a yard."""
        for i in range(n):
            a, q = s.r(0, TAU), math.sqrt(s.r(0, 1)); p = np.asarray(c, float) + V(math.cos(a) * q * rx, .04, math.sin(a) * q * rz); e = s.r(0, TAU); d = V(math.cos(e), 0, math.sin(e)) * s.r(.08, .2); w = V(-d[2], 0, d[0]) * .09
            if i % 5: s.add('cloth', [p - d, p + w, p + d + V(0, .015, 0), p - w], np.zeros((4, 2)), [(0, 1, 2), (0, 2, 3)], np.array((.80, .66, .38)) * s.r(.7, 1.1), nrm=[V(0, 1, 0)] * 4)
            else: s.stone(p - V(0, .02, 0), s.r(.05, .1), np.array(STONE) * s.r(.85, 1.1), 0, .6)

    def slabs(s, a, b, w=.9, n=5):
        """Flat stones laid from a to b."""
        a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; o = unit(np.cross(d, V(0, 1, 0)))
        for i in range(n):
            for g in ((-.5, .5) if i % 2 else (0,)): s.stone(a + d * (i + .5) / n + o * g * w * .55 + V(0, .0, 0), s.r(.24, .32), (.60, .59, .56), 1, .22, 'rock', .06)

    def flowers(s, c, n=6, spread=.4, tint=(.96, .82, .25)):
        c = np.asarray(c, float); s.tuft(c, .34, 9, spread=.25)
        for i in range(n):
            a, q = s.r(0, TAU), spread * math.sqrt(s.r(0, 1)); b = c + V(math.cos(a) * q, 0, math.sin(a) * q); t = b + V(s.r(-.04, .04), s.r(.24, .46), s.r(-.04, .04))
            s.pole([b, t], .01, seg=3, mat='leaf', tint=(.35, .5, .18), ends=False); s.stone(t, .045, np.array(tint) * s.r(.85, 1.1), 0, .6, 'leaf')

    def bundle(s, p, h=.4, tint=LEAF):
        """Herbs hung by their stalks."""
        p = np.asarray(p, float); s.rope([p + V(0, .12, 0), p], .012)
        for i in range(8):
            a = TAU * i / 8 + s.r(-.3, .3); o = V(math.cos(a), 0, math.sin(a)); w = V(-math.sin(a), 0, math.cos(a)) * .035; k = s.r(.7, 1.15); q = o * h * s.r(.22, .4)
            s.add('leaf', [p - w * .4, p + w * .4, p + q * .7 - V(0, h * .55 * k, 0) + w * 1.6, p + q * .7 - V(0, h * .55 * k, 0) - w * 1.6, p + q - V(0, h * k, 0)], np.zeros((5, 2)), [(0, 1, 2), (0, 2, 3), (3, 2, 4)], np.array(tint) * s.r(.75, 1.25))

    def tuft(s, c, h=.5, n=9, tint=(.4, .52, .2), spread=.22):
        c = np.asarray(c, float)
        for i in range(n):
            a = s.r(0, TAU); o = V(math.cos(a), 0, math.sin(a)); w = V(-o[2], 0, o[0]) * .025; k = h * s.r(.6, 1.2); b = c + o * s.r(0, .1)
            s.add('leaf', [b - w, b + w, b + o * spread * .4 + V(0, k * .6, 0) - w * .7, b + o * spread * .4 + V(0, k * .6, 0) + w * .7, b + o * spread + V(0, k, 0)], np.zeros((5, 2)), [(0, 1, 2), (1, 3, 2), (2, 3, 4)], np.array([.6, .6, 1, 1, 1.25])[:, None] * np.array(tint) * s.r(.85, 1.15))

    def skull(s, c, k=1., yaw=0., horns=True):
        c = np.asarray(c, float); R = np.array([[math.cos(yaw), 0, math.sin(yaw)], [0, 1, 0], [-math.sin(yaw), 0, math.cos(yaw)]])
        w = lambda *p: c + R @ (V(*p) * k)
        prof = [(.0, .16, 0), (.17, .12, 0), (.2, 0, .0), (.12, -.2, -.05), (.1, -.36, -.08), (0, -.4, -.06)]
        v, f = [], []
        for x, y, z in prof:
            for j in range(6): a = TAU * j / 6; v.append(w(math.cos(a) * x, y, z + math.sin(a) * x * .75))
        for i in range(5):
            for j in range(6): q, e = i * 6 + j, i * 6 + (j + 1) % 6; f += [(q, e, q + 6), (e, e + 6, q + 6)]
        s.add('plain', v, np.zeros((len(v), 2)), f, BONE, c)
        for x in (-.09, .09): s.stone(w(x, .0, -.14), .05 * k, DARK, 0)
        if horns:
            for g in (-1, 1): s.pole([w(g * .13, .1, 0), w(g * .34, .13, 0), w(g * .46, .26, -.03), w(g * .46, .42, -.04)], .05 * k, .012 * k, 5, 'plain', np.array(BONE) * .8, False)

    def hide(s, at, tint=WHITE, n=7, ragged=.12):
        """A skin: at(a, b) gives the point for a, b in -1..1. Its edge is torn."""
        v, uv, f = [at(0, 0)], [(.5, .5)], []; m = 3 * n; k = s.r(0, 1), s.r(0, 1)
        for g in (.5, 1.):
            for j in range(m):
                a = TAU * j / m; e = 1 / max(abs(math.cos(a)), abs(math.sin(a))) ** .75; q = g * e * (1 + (s.r(-ragged, ragged) if g == 1 else 0))
                x, y = math.cos(a) * q, math.sin(a) * q; v.append(at(x, y)); uv.append((x, y))
        f = [(0, 1 + j, 1 + (j + 1) % m) for j in range(m)]
        for j in range(m): e = (j + 1) % m; f += [(1 + j, 1 + m + j, 1 + e), (1 + e, 1 + m + j, 1 + m + e)]
        s.add('hide', v, np.array(uv) * .22 + k, f, np.array(tint) * s.r(.85, 1.1))

    def log_pile(s, c, L=1., r=.13, rows=3, rot=0.):
        d = V(math.cos(rot), 0, math.sin(rot)); w = V(-d[2], 0, d[0])
        for y in range(rows):
            for i in range(rows + 1 - y):
                q = np.asarray(c) + w * (i + y / 2 - rows / 2) * r * 2.05 + V(0, r + y * r * 1.75, 0) + d * s.r(-.06, .06)
                s.pole([q - d * L / 2, q + d * L / 2], r * s.r(.88, 1.04), seg=8)

    def stump(s, c, r=.3, h=.42):
        s.lathe(c, [(r * 1.25, 0), (r, h * .4), (r * .96, h)], 11, 'bark', WHITE, 1, .8)
        c = np.asarray(c, float) + V(0, h, 0)
        s.lathe(c, [(r * .96, 0), (r * .7, .012), (r * .68, .012), (r * .3, .012), (0, .012)], 11, 'plain', CUT)

    # --- shade and writing ------------------------------------------------
    def write(s, path, rays=40, reach=2.2):
        """Joins the pieces, smooths normals, works out how shaded each corner is and writes the .glb."""
        mats = {}
        for m, ps in s.parts.items():
            n = 0; vs, us, cs, fs, ns, sh = [], [], [], [], [], []
            for v, u, c, f, o, a in ps: ns.append(o); sh.append(a); vs.append(v); us.append(u); cs.append(c); fs.append(f + n); n += len(v)
            v, f = np.concatenate(vs), np.concatenate(fs)
            fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
            _, idx = np.unique(np.round(v, 4), axis=0, return_inverse=True); idx = idx.ravel()
            acc = np.zeros((idx.max() + 1, 3))
            for k in range(3): np.add.at(acc, idx[f[:, k]], fn)
            nrm = acc[idx]; nrm /= np.maximum(np.linalg.norm(nrm, axis=1), 1e-9)[:, None]
            if m in ('thatch', 'leaf', 'hide'): nrm[nrm[:, 1] < -.2] *= -1
            own = np.concatenate(ns); given = ~np.isnan(own[:, 0]); nrm[given] = own[given]
            mats[m] = [v, np.concatenate(us), np.concatenate(cs), f, nrm, np.concatenate(sh)]
        allv = [m[0] for m in mats.values()]; off = np.cumsum([0] + [len(v) for v in allv])
        g = 40.; vv = np.concatenate(allv + [np.array([(-g, 0, -g), (g, 0, -g), (g, 0, g), (-g, 0, g)])])
        ff = np.concatenate([m[3] + o for m, o in zip(mats.values(), off)] + [np.array([(0, 1, 2), (0, 2, 3)]) + off[-1]])
        tree = BVHTree.FromPolygons(vv.tolist(), ff.tolist())
        q = np.random.default_rng(3).normal(size=(rays, 3)); q /= np.linalg.norm(q, axis=1)[:, None]
        blob, views, accs, prims, names = b'', [], [], [], []
        def put(a, kind, target, comp):
            nonlocal blob
            b = a.tobytes(); views.append(dict(buffer=0, byteOffset=len(blob), byteLength=len(b), target=target)); blob += b + b'\0' * (-len(b) % 4)
            d = dict(bufferView=len(views) - 1, componentType=comp, count=a.size if kind == 'SCALAR' else len(a), type=kind)
            if kind == 'VEC3': d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
            accs.append(d); return len(accs) - 1
        tris = 0
        for name, (v, u, c, f, n, told) in mats.items():
            ao = np.where(np.isnan(told), 1., told)
            if name not in ('flame', 'pane'):
                cache = {}
                for i in np.flatnonzero(np.isnan(told)):
                    key = tuple(np.round(v[i], 2)) + tuple(np.round(n[i], 1))
                    if key not in cache:
                        d = unit(n[i] + V(0, .35, 0)); o = v[i] + d * .05; hit = 0
                        for w in q:
                            w = unit(w + d * 1.05); h = tree.ray_cast(o.tolist(), w.tolist(), reach)
                            if h[0] is not None: hit += 1 - .6 * h[3] / reach
                        cache[key] = 1 - hit / rays
                    ao[i] = cache[key]
            col = np.concatenate([np.clip(c, 0, 1.6) / 1.6, ao[:, None]], 1)
            prims.append(dict(material=len(names), attributes=dict(POSITION=put(v.astype('<f4'), 'VEC3', 34962, 5126), NORMAL=put(n.astype('<f4'), 'VEC3', 34962, 5126),
                TEXCOORD_0=put(u.astype('<f4'), 'VEC2', 34962, 5126), COLOR_0=put(col.astype('<f4'), 'VEC4', 34962, 5126)), indices=put(f.astype('<u4').ravel(), 'SCALAR', 34963, 5125)))
            names.append(name); tris += len(f)
        js = dict(asset=dict(version='2.0', generator='STRATA mesh_kit'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name='building')],
            meshes=[dict(primitives=prims)], materials=[dict(name=n) for n in names], buffers=[dict(byteLength=len(blob))], bufferViews=views, accessors=accs)
        j = json.dumps(js).encode(); j += b' ' * (-len(j) % 4)
        with open(path, 'wb') as fh: fh.write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(blob)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(blob), b'BIN\0') + blob)
        key = '/'.join(path[:-4].split('/')[-2:]); book = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'data', 'common', 'spots.json')
        with open(book + '.lock', 'w') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX); d = json.load(open(book)) if os.path.exists(book) else {'_note': 'Where the models have fires, torches, lit windows and smoke: [kind, x, y, z, strength]. Written by blender/mesh_kit.py with each model.'}
            if s.spots: d[key] = s.spots
            else: d.pop(key, None)
            with open(book, 'w') as fh: fh.write('{\n' + ',\n'.join(' %s: %s' % (json.dumps(q), json.dumps(d[q])) for q in sorted(d, key=lambda q: (q != '_note', q))) + '\n}\n')
        print(path.split('/')[-1], tris, 'triangles')
