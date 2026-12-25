"""Trees, bushes, grass and rocks of the temperate land, with a plain version of each tree for far away.
Run: python blender/nature.py  ->  game/assets/models/nature/<name>.glb"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesh_kit import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'models', 'nature')


# Where each spray of leaves is in the picture foliage.png (blender/foliage.py).
MAPLE, BIRCH, FIR, ROUND = (0, 0), (1, 0), (0, 1), (1, 1)


def card(k, p, n, up, size, cell, tint, ao, nrm, cup=.22, far=False):
    """A spray of leaves: a square facing n, its middle pushed out so that it is not flat."""
    x = unit(np.cross(up, n)); y = np.cross(n, x); c = np.array(cell)
    q = [p + (x * a + y * b) * size for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; uv = [(c + V(.5 + a * .496, .5 - b * .496)) / 2 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    t = np.array(tint)
    if far: k.add('foliage', q, uv, [(0, 1, 2), (0, 2, 3)], t, nrm=nrm, ao=[ao] * 4); return
    k.add('foliage', q + [p + n * size * cup], uv + [(c + .5) / 2], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], t, nrm=list(nrm) + [unit(sum(nrm))], ao=[ao * .92] * 4 + [ao])


def cloud(k, c, r, n, size, cell, low, high, heart, flat=.72, far=False, droop=0.):
    """A cushion of sprays round c. heart: the middle of the whole crown; what looks away from it is in the
    light, what looks back at it is in the shade. All sprays share the round shape of cushion and crown."""
    c = np.asarray(c, float); g = math.pi * (3 - 5 ** .5); ph = k.r(0, TAU); hue = np.array((k.r(.93, 1.07), 1., k.r(.88, 1.1))) * k.r(.92, 1.08); crown = unit(c - heart + V(0, .25 * r, 0))
    for i in range(n):
        y = 1 - 1.7 * (i + .5) / n; q = math.sqrt(max(0, 1 - y * y)); a = i * g + ph
        d = unit(V(math.cos(a) * q, y, math.sin(a) * q) + k.rng.normal(size=3) * .16); p = c + d * V(1, flat, 1) * r * k.r(.62, 1.0)
        # Tilted away from the cushion here and there, so that leaves stand out along its edge.
        f = unit(d + k.rng.normal(size=3) * .42 + V(0, .25 - droop, 0)); up = unit(k.rng.normal(size=3) + V(0, .4, 0)); s = size * k.r(.8, 1.2)
        light = .5 + .5 * float(d @ crown); ao = .46 + .54 * min(1, max(0, .62 * light + .38 * (y + .85) / 1.6)) ** .9
        t = (np.array(low) * (1 - light) + np.array(high) * light) * hue * k.r(.88, 1.12)
        x = unit(np.cross(up, f)); z = np.cross(f, x)
        nrm = [unit(unit(p + (x * u + z * w) * s - c) * .75 + crown * .55 + V(0, .3, 0)) for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        card(k, p, f, up, s, cell, np.clip(t, 0, 1), ao, nrm, far=far)


def roots(k, h, r, n=5):
    for i in range(n): a = TAU * i / n + k.r(-.25, .25); d = r * k.r(2.2, 3.); k.pole([V(math.cos(a) * d, -.14, math.sin(a) * d), V(math.cos(a) * r * .9, h * .03, math.sin(a) * r * .9), V(0, h * .12, 0)], r * .28, r * .62, 5, 'bark', ends=False)


def oak(k, h, low, high, near):
    """A broad tree: a short bent trunk that forks, and cushions of leaves with sky between them."""
    r0 = h * .042; bend = V(k.r(-.05, .05), 0, k.r(-.05, .05)) * h; fork = V(0, h * .36, 0) + bend; heart = V(0, h * .62, 0) + bend; seg = 8 if near else 4
    k.pole([V(0, -.3, 0), V(0, h * .1, 0) - bend * .3, V(0, h * .22, 0) + bend * .3, fork], r0 * 1.15, r0 * .8, seg, 'bark', ends=False)
    if near: roots(k, h, r0)
    ends = []
    for ring, (n, out, y, big) in enumerate(((6, .30, .50, .155), (5, .20, .70, .16), (1, .03, .87, .15))):
        for i in range(n):
            a = TAU * i / n + ring * .6 + k.r(-.3, .3); d = h * out * k.r(.8, 1.18); c = V(math.cos(a) * d, h * (y + k.r(-.045, .05)), math.sin(a) * d) + bend; ends.append((c, h * big * k.r(.82, 1.2)))
    for i, (c, r) in enumerate(ends):
        mid = fork + (c - fork) * .5 + V(0, -h * .03, 0) + bend * k.r(-.5, .5); seed = int(k.rng.integers(1 << 30)); j = Kit(seed); j.parts = k.parts
        if near or i % 2 == 0: j.pole([fork - V(0, h * .03, 0), mid, c], r0 * .5, r0 * .14, 5 if near else 3, 'bark', ends=False)
        if near:
            cloud(j, c, r, 40, h * .066, MAPLE, low, high, heart)
            for e in range(2): a = j.r(0, TAU); q = c + V(math.cos(a), j.r(-.4, .3), math.sin(a)) * r * 1.05; cloud(j, q, r * .45, 9, h * .054, MAPLE, low, high, heart)
        else: cloud(j, c, r * 1.05, 11, h * .108, MAPLE, low, high, heart, far=True)


def bough(k, p, a, L, w, drop, tint, ao, near):
    """A bough of fir: it leaves the trunk, bends down under its weight and hangs at both sides like a roof."""
    o = V(math.cos(a), 0, math.sin(a)); s = V(-o[2], 0, o[0]); roll = k.r(-.18, .18); m = 4 if near else 2; v, uv, nr, t, sh, f = [], [], [], [], [], []
    for i in range(m):
        e = i / (m - 1); q = p + o * L * e * (1 - .06 * e) + V(0, L * (.10 * e - drop * e * e), 0); hang = w * (.42 + .1 * e)
        for g in ((-1, 0, 1) if near else (-1, 1)):
            v.append(q + s * g * w * (1 - .1 * e) - V(0, abs(g) * hang * (1 if near else .4) + g * roll * w, 0)); uv.append(((.5 + g * .495) / 2, (1.005 + .99 * e) / 2))
            nr.append(unit(o * (.55 + .5 * e) + s * g * .75 + V(0, .75, 0))); b = .62 + .55 * e; t.append(np.array(tint) * b); sh.append(ao * (.5 + .5 * e))
    c = 3 if near else 2
    for i in range(m - 1):
        for g in range(c - 1): q = i * c + g; f += [(q, q + 1, q + c), (q + 1, q + c + 1, q + c)]
    k.add('foliage', v, uv, f, np.clip(t, 0, 1), nrm=nr, ao=sh)


def pine(k, h, low, high, near, bare=.14, n=None, wide=.235):
    """A fir: whorls of drooping boughs, uneven, with the trunk showing between them. bare: the share of the
    trunk without boughs."""
    r0 = h * .022; lean = V(k.r(-.02, .02), 0, k.r(-.02, .02)) * h; at = lambda t: V(0, h * t, 0) + lean * t * t
    k.pole([V(0, -.3, 0), at(.3), at(.65), at(.97)], r0 * 1.15, r0 * .16, 8 if near else 4, 'bark', ends=False)
    if near:
        roots(k, h * .8, r0)
        for i in range(int(4 + bare * 14)): a = i * 2.4; y = k.r(.08, bare + .06); d = V(math.cos(a), k.r(-.1, .3), math.sin(a)); k.pole([at(y), at(y) + d * h * k.r(.03, .07)], r0 * .22, r0 * .08, 4, 'bark', ends=False)
    n = n or 17
    for i in range(n):
        t = i / (n - 1); y = bare + (.965 - bare) * t ** .92; L = h * (wide * (1 - t) ** .78 + .042) * k.r(.86, 1.1); m = round(8 - 2.6 * t); ph = i * 1.9 + k.r(-.2, .2)
        for b in range(m):
            a = ph + TAU * b / m + k.r(-.22, .22); l = L * k.r(.78, 1.16); u = k.r(.84, 1.14); mix = min(1, .25 + .75 * t + k.r(-.12, .12)); gone = k.r(0, 1)
            if gone < .05 and t < .8: continue
            if not near and (b + i) % 2 and t < .85: continue
            tint = (np.array(low) * (1 - mix) + np.array(high) * mix) * u; e = Kit(int(k.rng.integers(1 << 30))); e.parts = k.parts
            bough(e, at(y + k.r(-.012, .012)), a, l, l * (.44 if near else .68) + h * .010, k.r(.40, .62) - .28 * t, tint, .68 + .3 * t, near)
    # The leader, straight up.
    for a in (0, TAU / 4) if near else (0,): p = at(.93); s = V(math.cos(a), 0, math.sin(a)) * h * .016; q = at(1.04); k.add('foliage', [p - s, p + s, q + s * .3, q - s * .3], [(.12, .55), (.38, .55), (.38, .995), (.12, .995)], [(0, 1, 2), (0, 2, 3)], np.array(high) * 1.05, nrm=[V(0, 1, 0)] * 4, ao=[.9] * 4)


def birch(k, h, low, high, near):
    """A slender white trunk, often two, with loose sprays that let the light through."""
    seg = 7 if near else 4; white = (.90, .88, .82)
    for stem in range(2):
        a0 = k.r(0, TAU); o = V(math.cos(a0), 0, math.sin(a0)); H = h * (1 if stem == 0 else .74); lean = o * h * (.05 if stem == 0 else .17); r0 = h * (.021 if stem == 0 else .015)
        at = lambda t: V(0, H * t, 0) + lean * (t ** 1.4) + (V(0, 0, 0) if stem == 0 else o * .12)
        k.pole([at(0) - V(0, .3, 0)] + [at(t) for t in (.25, .5, .75, .97)], r0 * 1.1, r0 * .25, seg, 'plain', white, False)
        if near:
            for i in range(15 if stem == 0 else 8):
                y = k.r(.02, .62); a = k.r(0, TAU); rr = r0 * (1.1 - .85 * y); q = at(y); w = V(-math.sin(a), 0, math.cos(a)); d = V(math.cos(a), 0, math.sin(a)); g = rr * k.r(.5, .95); z = H * k.r(.003, .008)
                k.add('plain', [q + d * rr * 1.03 - w * g, q + d * rr * 1.1 - V(0, z, 0), q + d * rr * 1.03 + w * g, q + d * rr * 1.1 + V(0, z, 0)], np.zeros((4, 2)), [(0, 1, 2), (0, 2, 3)], (.16, .14, .13), q)
        m = 11 if stem == 0 else 6; heart = at(.68)
        for i in range(m):
            t = i / (m - 1); y = .40 + .56 * t; a = i * 2.4 + stem; d = h * (.155 * (1 - t) ** .7 + .015) * k.r(.8, 1.25); c = at(y) + V(math.cos(a) * d, h * .035, math.sin(a) * d); r = h * (.098 - .032 * t) * k.r(.85, 1.15); e = Kit(int(k.rng.integers(1 << 30))); e.parts = k.parts
            if near: e.pole([at(y - .07), at(y) + (c - at(y)) * .5 - V(0, h * .01, 0), c], r0 * .3, r0 * .1, 4, 'plain', (.62, .55, .47), False); cloud(e, c, r, 17, h * .058, BIRCH, low, high, heart, 1., droop=.35)
            else: cloud(e, c, r * 1.05, 6, h * .084, BIRCH, low, high, heart, 1., True, .35)


def main():
    os.makedirs(OUT, exist_ok=True); made = {}
    def make(name, fn, seed=1, rays=32, reach=1.6):
        if len(sys.argv) > 1 and name not in sys.argv[1:]: return
        k = Kit(seed); fn(k); k.write(os.path.join(OUT, name + '.glb'), rays, reach)
    G = ((.24, .38, .13), (.50, .64, .24)), ((.29, .41, .13), (.58, .67, .26)); N = ((.21, .35, .19), (.44, .58, .29)), ((.25, .38, .17), (.50, .61, .28))
    for i in range(2):
        for near in (True, False):
            e = '' if near else '_far'
            make('oak_%d%s' % (i, e), lambda k: oak(k, 6.6 + i * .8, *G[i], near), 5 + i)
            make('pine_%d%s' % (i, e), lambda k: pine(k, 8.2 - i * 1.4, *N[i], near), 9 + i)
    # The tall pine with a bare trunk, and the trees that have already turned (reference: design/estilo).
    for near in (True, False):
        e = '' if near else '_far'
        make('pine_2' + e, lambda k: pine(k, 10.2, (.24, .34, .16), (.48, .56, .27), near, .38, 14, .19), 13)
        make('oak_gold' + e, lambda k: oak(k, 6.4, (.56, .28, .08), (.95, .62, .20), near), 21)
        make('oak_rust' + e, lambda k: oak(k, 7.0, (.44, .19, .08), (.86, .46, .18), near), 22)
        make('birch_gold' + e, lambda k: birch(k, 7.8, (.62, .36, .10), (.96, .72, .27), near), 23)
    for near in (True, False): make('birch' + ('' if near else '_far'), lambda k: birch(k, 7.4, (.40, .52, .17), (.70, .78, .30), near), 3)
    def bush(k, berries=None, low=(.22, .36, .12), high=(.50, .65, .24)):
        for i in range(7): a = TAU * i / 7; k.pole([V(0, -.08, 0), V(math.cos(a) * .3, .4, math.sin(a) * .3)], .022, .01, 4, 'bark', ends=False)
        for c, r in (((0, .44, 0), .42), ((.42, .30, .2), .3), ((-.36, .32, .26), .32), ((.05, .28, -.42), .31)): cloud(k, c, r, 17, .2, ROUND, low, high, V(0, .1, 0), .85)
        if berries is not None:
            for i in range(22): a, y = k.r(0, TAU), k.r(.25, .8); q = .70 * math.sqrt(1 - (y - .2) ** 2); k.stone((math.cos(a) * q, y, math.sin(a) * q), .055, berries, 0, 1)
    make('bush', bush); make('bush_berries', lambda k: bush(k, (.75, .12, .12)), 2)
    make('bush_gold', lambda k: bush(k, None, (.55, .28, .07), (1., .66, .20)), 4); make('bush_rust', lambda k: bush(k, None, (.42, .15, .05), (.90, .42, .14)), 5)
    def litter(k):
        # Fallen leaves, flat on the ground; the game turns each patch along the slope.
        for i in range(26):
            a, d = k.r(0, TAU), 1.0 * math.sqrt(k.r(0, 1)); c = V(math.cos(a) * d, .035 + k.r(0, .03), math.sin(a) * d); e = k.r(0, TAU); o = V(math.cos(e), k.r(-.25, .25), math.sin(e)) * k.r(.05, .095); w = V(-math.sin(e), k.r(-.25, .25), math.cos(e)) * k.r(.035, .06)
            t = np.array([(.92, .52, .12), (.80, .32, .08), (.62, .24, .08), (.95, .68, .22)][k.rng.integers(4)]) * k.r(.8, 1.1)
            k.add('leaf', [c - o, c + w, c + o * 1.2, c - w], np.zeros((4, 2)), [(0, 1, 2), (0, 2, 3)], [t * .85, t, t * 1.1, t], nrm=[V(0, 1, 0)] * 4)
    make('leaves_fallen', litter, 6, 1)
    def fern(k):
        for i in range(9):
            a = TAU * i / 9 + k.r(-.2, .2); o = V(math.cos(a), 0, math.sin(a)); w = V(-o[2], 0, o[0]); L = k.r(.55, .8); t = np.array((.27, .45, .15)) * k.r(.8, 1.2)
            q = [o * L * d + V(0, y, 0) for d, y in ((0, 0), (.35, .36), (.7, .42), (1.05, .2))]; g = (.02, .12, .1, .0)
            v = [p + w * e * s - V(0, .04 * abs(s) * (e > .05), 0) for p, e in zip(q, g) for s in (-1, 0, 1)]; f = []
            for j in range(3):
                for s in (0, 1): b = j * 3 + s; f += [(b, b + 1, b + 3), (b + 1, b + 4, b + 3)]
            k.add('leaf', v, np.zeros((12, 2)), f, np.repeat([.6, .9, 1.1, 1.25], 3)[:, None] * t)
    make('fern', fern)
    def grass(k, n, h, spread):
        for i in range(n):
            a = TAU * i / n + k.r(-.4, .4); o = V(math.cos(a), 0, math.sin(a)); w = V(-o[2], 0, o[0]) * k.r(.028, .042); y = h * k.r(.55, 1.15); b = o * k.r(.02, spread * .6); s = spread * k.r(.5, 1.3)
            m = b + o * s * .35 + V(0, y * .62, 0)
            # UV.y: 0 at the root, 1 at the tip; the game colours it from the ground under it.
            k.add('grass', [b - w, b + w, m + w * .8, m - w * .8, b + o * s + V(0, y, 0)], [(0, 0), (0, 0), (0, .62), (0, .62), (0, 1)], [(0, 1, 2), (0, 2, 3), (3, 2, 4)], WHITE)
    make('grass', lambda k: grass(k, 11, .42, .3), 4, 1); make('grass_tall', lambda k: grass(k, 14, .78, .34), 6, 1)
    def grass_dry(k):
        # Beach grass: pale and stiff.
        for i in range(24):
            a, d = k.r(0, TAU), k.r(0, .22); o = V(math.cos(a), 0, math.sin(a)); b = o * d; y = k.r(.45, .85); s = k.r(.15, .45); w = V(-o[2], 0, o[0]) * .017
            k.add('leaf', [b - w, b + w, b + o * s * .4 + V(0, y * .65, 0) + w * .8, b + o * s * .4 + V(0, y * .65, 0) - w * .8, b + o * s + V(0, y, 0)], np.zeros((5, 2)), [(0, 1, 2), (0, 2, 3), (3, 2, 4)], np.array([.6, .6, 1, 1, 1.2])[:, None] * np.array((.66, .60, .34)) * k.r(.85, 1.15))
    def flower(k, c):
        for i in range(5):
            a, d = k.r(0, TAU), k.r(.05, .35); b = V(math.cos(a) * d, 0, math.sin(a) * d); y = k.r(.32, .55); t = b + V(k.r(-.05, .05), y, k.r(-.05, .05))
            k.pole([b, t], .012, seg=3, mat='leaf', tint=(.35, .5, .18), ends=False)
            for j in range(5): e = TAU * j / 5; o = V(math.cos(e), .25, math.sin(e)) * .085; w = V(-math.sin(e), 0, math.cos(e)) * .045; k.add('leaf', [t, t + o * .6 + w, t + o * 1.1, t + o * .6 - w], np.zeros((4, 2)), [(0, 1, 2), (0, 2, 3)], np.array(c) * k.r(.9, 1.1))
            k.stone(t + V(0, .015, 0), .028, (.95, .75, .2), 0, 1, 'leaf')
    for n, c in (('white', (.96, .95, .9)), ('yellow', (.98, .80, .2)), ('violet', (.62, .45, .85))): make('flower_' + n, lambda k: flower(k, c), 3, 8)
    def reeds(k):
        for i in range(15):
            a, d = k.r(0, TAU), k.r(0, .4); b = V(math.cos(a) * d, -.25, math.sin(a) * d); e = V(k.r(-.25, .25), k.r(1.1, 1.75), k.r(-.25, .25)); w = V(.028, 0, .01)
            k.add('leaf', [b - w, b + w, b + e * .6 + w, b + e * .6 - w, b + e], np.zeros((5, 2)), [(0, 1, 2), (0, 2, 3), (3, 2, 4)], np.array([.6, .6, 1, 1, 1.2])[:, None] * np.array((.45, .53, .23)))
            if i % 3 == 0: k.pole([b + e * .85, b + e * .85 + V(0, .26, 0)], .04, seg=5, mat='leaf', tint=(.40, .25, .14), ends=False)
    make('reeds', reeds)
    def rocks(k, big, n):
        k.stone((0, big * .28, 0), big, (.60, .59, .56), 1, .78, 'rock', .15); k.stone((big * .55, big * .2, big * .3), big * .66, (.57, .56, .54), 1, .8, 'rock', .15)
        for i in range(n): a = k.r(0, TAU); d = big * k.r(.75, 1.3); r = big * k.r(.18, .5); k.stone((math.cos(a) * d, r * .3, math.sin(a) * d), r, (.58, .57, .54), 1, .75, 'rock')
        for i in range(5): a = k.r(0, TAU); d = big * k.r(1.0, 1.6); k.stone((math.cos(a) * d, .02, math.sin(a) * d), .09, (.6, .58, .54), 0, .7, 'rock')
    make('rock_0', lambda k: rocks(k, 1.0, 5), 8); make('rock_1', lambda k: rocks(k, .55, 4), 12); make('rock_2', lambda k: rocks(k, 1.6, 7), 15, 32, 2.5)
    # Big smooth boulders, flat facets with moss on their backs.
    def boulder(k, r, n):
        k.stone((0, r * .42, 0), r, (.63, .62, .59), 2, .72, 'rock', .045)
        for i in range(n): a = k.r(0, TAU); d = r * k.r(.95, 1.25); q = r * k.r(.12, .3); k.stone((math.cos(a) * d, q * .4, math.sin(a) * d), q, (.60, .59, .55), 1, .8, 'rock', .07)
        for i in range(4): a = k.r(0, TAU); k.tuft((math.cos(a) * r * 1.02, 0, math.sin(a) * r * 1.02), .42)
    make('boulder_0', lambda k: boulder(k, 1.5, 5), 31, 32, 2.5); make('boulder_1', lambda k: boulder(k, 2.3, 7), 37, 32, 3.)
    def driftwood(k):
        k.pole([V(-1.3, .1, 0), V(-.4, .16, .1), V(.5, .12, 0), V(1.4, .3, -.2)], .13, .05, 8, 'plain', (.70, .66, .58)); k.pole([V(.3, .12, .02), V(.8, .4, .35), V(1.0, .62, .4)], .05, .02, 5, 'plain', (.68, .64, .56)); k.pole([V(-.6, .14, .06), V(-.8, .3, -.4)], .04, .02, 5, 'plain', (.66, .62, .55))
    make('driftwood', driftwood, 7)
    def shells(k):
        for i in range(9):
            c = V(k.r(-.8, .8), .02, k.r(-.8, .8)); t = np.array([(.95, .90, .82), (.92, .74, .64), (.80, .76, .72)][i % 3]); e = k.r(0, TAU); r = k.r(.05, .09)
            v = [c + V(0, .05, 0)] + [c + V(math.cos(e + (j / 5 - .5) * 2.6) * r, 0, math.sin(e + (j / 5 - .5) * 2.6) * r) for j in range(6)] + [c - V(math.cos(e), 0, math.sin(e)) * r * .5]
            k.add('plain', v, np.zeros((8, 2)), [(0, 1 + j, 2 + j) for j in range(5)] + [(0, 6, 7), (0, 7, 1)], [t] + [t * (.8 if j % 2 else 1.05) for j in range(6)] + [t * .7], c - V(0, .1, 0))
    make('shells', shells, 8, 8)
    make('grass_dry', lambda k: grass_dry(k), 9, 8)
    make('pebbles', lambda k: [k.stone((k.r(-.8, .8), .02, k.r(-.8, .8)), k.r(.05, .16), np.array((.62, .59, .53)) * k.r(.8, 1.15), 0, .6, 'plain') for i in range(13)], 2)
    def fallen(k):
        k.pole([V(-1.7, .2, 0), V(-.3, .24, .08), V(1.6, .2, -.05)], .24, .17, 9, 'bark'); k.pole([V(.5, .3, 0), V(.8, .85, .3)], .06, .03, 5, 'bark')
        for i in range(9): x = k.r(-1.4, 1.3); k.stone((x, .4, k.r(-.08, .12)), k.r(.09, .17), np.array((.35, .48, .16)) * k.r(.85, 1.15), 0, .4, 'leaf')
        for a in (-1.2, .9): k.tuft((a, 0, .3), .4)
    make('fallen_log', fallen, 4)

if __name__ == '__main__': main()
