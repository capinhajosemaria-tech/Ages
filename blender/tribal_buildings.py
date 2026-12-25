"""The Tribal buildings, after zé's Gemini pictures (design/edificios B1, B2, B3-alt, B4, B9).
Run: python blender/tribal_buildings.py [name ...]  ->  game/assets/models/tribal/<name>.glb"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesh_kit import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'models', 'tribal')
RED, OCHRE, PURPLE = (.62, .15, .12), (.80, .55, .22), (.42, .30, .58)
P = lambda c, a, r, y=0.: np.asarray(c, float) + V(math.cos(a) * r, y, math.sin(a) * r)
FRONT = -math.pi / 2


def round_wall(k, c, r, h, door=.3, base=.8, posts=11, windows=()):
    """Plaster over a dry stone foot, posts and rails outside, a dark doorway to -z."""
    n = 40
    for mat, y0, y1, rr, vs, tint in (('dry_stone', -.1, base, r + .07, 2.4, WHITE), ('daub', base, h, r, 4.2, (1.22, 1.2, 1.12))):
        v, uv, f, o = [], [], [], []
        for j in range(n + 1):
            a = FRONT + door + (TAU - 2 * door) * j / n
            for y in (y0, (y0 + y1) / 2, y1):
                v.append(P(c, a, rr + k.r(-.02, .02), y)); uv.append((a * rr / vs, -y / vs))
        for j in range(n):
            for i in range(2): q = j * 3 + i; f += [(q, q + 1, q + 3), (q + 1, q + 4, q + 3)]
        k.add(mat, v, uv, f, tint, np.asarray(c, float) + V(0, h / 2, 0))
    k.lathe(np.asarray(c, float), [(r * .9, 0), (r * .9, h)], 18, 'plain', DARK)
    for i in range(posts):
        a = FRONT + door + .06 + (TAU - 2 * door - .12) * i / (posts - 1)
        k.pole([P(c, a, r + .13, -.1), P(c, a + k.r(-.01, .01), r + .1, h + .15)], .12, .1, wob=.015)
        k.lash(P(c, a, r + .11, h - .22), V(0, 1, 0), .145, 2); k.lash(P(c, a, r + .12, base + .02), V(0, 1, 0), .15, 2)
        if i % 2: k.stone(P(c, a, r + .3, .02), .2, STONE, 1, .7)
    for y in (base + .02, h - .22): k.ring(c, r + .1, y, .06, 40, wav=.015, gap=door)
    w = math.sin(door) * r
    for g in (-1, 1): k.pole([V(c[0] + g * w, -.1, c[2] - r - .12), V(c[0] + g * w, h - .15, c[2] - r - .1)], .13)
    k.pole([V(c[0] - w - .25, h - .2, c[2] - r - .16), V(c[0] + w + .25, h - .17, c[2] - r - .16)], .12)
    k.pane(lambda x, y: V(c[0] + x, (h - .2) / 2 + y, c[2] - r + .2), w * 2, h - .2); k.spot('window', (c[0], 1.1, c[2] - r - .5), 1.25)
    # A skin hung across half the doorway, and a log for a threshold.
    k.hide(lambda a, b: V(c[0] + w * .52 + a * w * .42 + .06 * math.sin(b * 3), h * .56 + b * h * .42, c[2] - r + .02 - .07 * math.sin(a * 5 + b)), (1.1, .95, .85), 6)
    k.pole([V(c[0] - w, .02, c[2] - r - .1), V(c[0] + w, .03, c[2] - r - .1)], .1)
    for a in windows:
        q = P(c, a, r + .0, base + .85); yaw = -(a - FRONT)
        t = V(-math.sin(a), 0, math.cos(a)); n = V(math.cos(a), 0, math.sin(a)); k.pane(lambda x, y: q + n * .07 + t * x + V(0, y, 0), .62, .62); k.spot('window', q + n * .5, .6)
        t = V(-math.sin(a), 0, math.cos(a)); o = V(math.cos(a), 0, math.sin(a)) * .07
        for y in (-.33, .33): k.pole([q + o - t * .4 + V(0, y, 0), q + o + t * .4 + V(0, y, 0)], .05, seg=5)
        for g in (-1, 1): k.pole([q + o + t * g * .32 - V(0, .36, 0), q + o + t * g * .32 + V(0, .36, 0)], .05, seg=5)


def thatch_cone(k, c, rows, clumps=11., rope_rows=(), top=True):
    """rows: (r0, y0, r1, y1) from the eave up."""
    for i, (r0, y0, r1, y1) in enumerate(rows):
        k.cone_row(c, r0, y0, r1, y1, int(clumps * r1), 32, .04, 1.0 + .02 * i)
        if i in rope_rows:
            q = .45; rr, y = r0 + (r1 - r0) * q, y0 + (y1 - y0) * q + .1
            k.ring(c, rr + .05, y, .035, 26, wav=.025)
            for j in range(max(5, int(rr * 4))):
                a = TAU * j / max(5, int(rr * 4)) + k.r(-.1, .1)
                for g in (-1, 1): k.pole([P(c, a - g * .07 / rr * 1.4, rr - .12, y + .2), P(c, a + g * .07 / rr * 1.4, rr + .2, y - .2)], .022, seg=4)
    if top:
        r0, y0 = rows[-1][0], rows[-1][1]
        for i in range(26):
            a = TAU * i / 26 + k.r(-.1, .1); g = k.r(.5, 1)
            k.pole([P(c, a, r0 * .9, y0 - .15), P(c, a, r0 * .55, y0 + .22), P(c, a + .1, r0 * (.7 + .7 * g), y0 + .5 + .3 * g)], .035, .02, 4, 'thatch', (1.0, .93, .75), False)
        for y in (.16, .22, .28): k.ring(V(*c), r0 * .72, y0 + y, .035, 12, 'plain', .0)


def totem(k, b, h=2.5):
    """A post carved with two faces and painted."""
    k.pole([b - V(0, .2, 0), b + V(0, h, 0)], .19, .16, 9, tint=(.95, .85, .75))
    for y, t in ((h * .40, RED), (h * .74, OCHRE)):
        # A brow, a nose, deep eyes and a mouth full of teeth, cut out of the front of the post.
        for e in (-.33, .33): k.ring(b, .195, y + e, .03, 12, 'plain', 0)
        k.plank(b + V(0, y + .19, -.17), (.36, .09, .12), tint=t, mat='plain'); k.plank(b + V(0, y + .04, -.2), (.075, .26, .1), tint=np.array(BARK) * 1.35, mat='plain')
        for g in (-1, 1):
            k.plank(b + V(g * .095, y + .09, -.165), (.09, .07, .05), tint=DARK, mat='plain'); k.stone(b + V(g * .095, y + .09, -.187), .022, BONE, 0, 1.)
            k.plank(b + V(g * .15, y - .04, -.115), (.05, .2, .06), g * .7, tint=t, mat='plain')
        k.plank(b + V(0, y - .17, -.165), (.23, .1, .06), tint=DARK, mat='plain')
        for g in (-.075, -.025, .025, .075): k.plank(b + V(g, y - .15, -.195), (.032, .05, .02), tint=BONE, mat='plain')
    k.antlers(b + V(0, h, 0), .85)
    for g in (-1, 1): k.feather(b + V(g * .2, h - .05, 0), V(g * .3, -1, 0), .42)


def shield(k, p, yaw, tint, r=.42):
    """A round hide shield hung on a wall; it looks along -z turned by yaw."""
    p = np.asarray(p, float); n, x = V(math.sin(yaw), 0, -math.cos(yaw)), V(math.cos(yaw), 0, math.sin(yaw)); m = 14
    at = lambda q, a, o: p + x * math.cos(a) * q + V(0, math.sin(a) * q, 0) + n * o
    v, t = [p + n * .12], [np.array(BONE)]
    for q, o, c in ((r * .22, .1, BONE), (r * .24, .1, tint), (r * .66, .07, tint), (r * .68, .07, BONE), (r * .92, .03, BONE), (r, .0, BARK)):
        for j in range(m): v.append(at(q, TAU * j / m, o)); t.append(np.array(c) * k.r(.92, 1.05))
    f = [(0, 1 + j, 1 + (j + 1) % m) for j in range(m)]
    for y in range(5):
        for j in range(m): a, b = 1 + y * m + j, 1 + y * m + (j + 1) % m; f += [(a, a + m, b), (b, a + m, b + m)]
    k.add('plain', v, np.zeros((len(v), 2)), f, np.array(t), p - n)
    for g in (-.5, 0, .5): k.feather(at(r * .95, -math.pi / 2 + g, .03), V(g * .4, -1, 0), .32)


def rafters(k, c, r, y, n=16, out=.35):
    for i in range(n): a = TAU * (i + .3) / n; k.pole([P(c, a, r - .7, y + .42), P(c, a, r + out, y - .1)], .055, seg=5)


def garland(k, a, b, sag, things, bones=False):
    a, b = np.asarray(a, float), np.asarray(b, float); at = lambda t: a + (b - a) * t - V(0, sag * 4 * t * (1 - t), 0)
    k.rope([at(i / 8) for i in range(9)], .018)
    for i in range(things):
        p = at((i + .5) / things) - V(0, .1, 0); q = k.rng.integers(5 if bones else 4)
        if q == 4:
            for d in (-.06, .06): k.pole([p + V(d, .05, 0), p + V(d, -.28, 0)], .022, seg=5, mat='plain', tint=BONE)
        else: k.bundle(p, k.r(.3, .45), (LEAF, (.42, .5, .2), PURPLE, (.66, .34, .16))[q])


def bench(k, c, L=1.4, rot=0., h=.42):
    d = V(math.cos(rot), 0, math.sin(rot)); w = V(-d[2], 0, d[0]); c = np.asarray(c, float)
    k.plank(c + V(0, h, 0), (L, .1, .36), -rot)
    for g in (-1, 1):
        for e in (-1, 1): k.pole([c + d * g * L * .36 + w * e * .2, c + d * g * L * .33 + w * e * .1 + V(0, h, 0)], .05, seg=5)


def spear(k, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); k.pole([a, b], .03, seg=5)
    x = unit(np.cross(d, V(1, 0, .2))) ; y = np.cross(d, x)
    k.add('plain', [b - d * .05 + x * .02, b + d * .1 + x * .085, b + d * .42, b + d * .1 - x * .085, b + d * .1 + y * .03, b + d * .1 - y * .03], np.zeros((6, 2)),
          [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 5), (1, 2, 5), (2, 3, 5), (3, 0, 5)], (.62, .64, .66), b + d * .12)
    k.lash(b - d * .08, d, .045)


def hide_frame(k, c, rot=0., w=.9, h=1.3, tint=WHITE):
    c = np.asarray(c, float); d = V(math.cos(rot), 0, math.sin(rot)); up = unit(V(-d[2] * .28, 1, d[0] * .28)); n = np.cross(d, up)
    at = lambda x, y: c + d * x * w / 2 + up * (h * .55 + y * h / 2) + n * .02
    for g in (-1, 1):
        k.pole([at(g, -1.25), at(g, 1.2)], .045, seg=5); k.pole([at(-1.2, g), at(1.2, g)], .045, seg=5)
        for e in (-1, 1): k.lash(at(g, e), n, .07, 2)
        k.pole([at(g, .9), at(g, .9) - n * .55 - up * h * 1.0], .04, seg=5)
    k.hide(lambda a, b: at(a * .74, b * .78) + n * .03 * math.sin(a * 3 + b * 2), tint, 6)
    for i in range(5):
        t = -.7 + 1.4 * i / 4
        for p, q in ((at(-1, t), at(-.7, t * .9)), (at(1, t), at(.7, t * .9)), (at(t, 1), at(t * .9, .74)), (at(t, -1), at(t * .9, -.74))): k.rope([p, q], .012)


def chief_hut(k):
    c = V(.7, 0, .75); r, h = 3.0, 2.55
    round_wall(k, c, r, h, .27, .85, 13, (FRONT + .95, FRONT - 1.35, FRONT + 2.4))
    rafters(k, c, 3.75, h + .1, 20)
    rows = [(3.0, 3.15, 4.1, 2.2), (2.35, 3.75, 3.35, 2.92), (1.65, 4.42, 2.65, 3.5), (.95, 5.15, 1.95, 4.17), (.36, 5.95, 1.22, 4.9)]
    thatch_cone(k, c, rows, 11, (3, 4))
    # Skulls and herbs strung round the roof.
    angs = [FRONT + x for x in (-1.5, -.75, 0, .75, 1.5)]; pt = lambda a, r1=2.72, y=3.72: P(c, a, r1, y)
    for i in range(4): garland(k, pt(angs[i]), pt(angs[i + 1]) + V(0, 0, 0), -.0, 0)
    for i, a in enumerate(angs):
        q = P(c, a, 2.92, 3.5); yaw = -(a - FRONT)
        if i % 2: k.skull(q + V(0, .1, 0), 1.15, yaw)
        else: k.bundle(q + V(0, .1, 0), .6); k.bundle(q + V(.12, .08, 0), .5, PURPLE)
    k.skull(V(c[0], h + .02, c[2] - r - .34), .9, 0)
    for a in (FRONT + .55, FRONT + 1.3, FRONT + 1.75, FRONT - .75): k.bundle(P(c, a, r + .2, h - .35), .5, (LEAF, (.66, .34, .16))[int(a * 10) % 2])
    # The arbour before the door.
    X, Z = (-1.75, 1.95 - .5), (-4.2, -2.3)
    for x in X:
        for z in Z: k.pole([V(x, -.1, z), V(x + k.r(-.05, .05), 2.32, z)], .1, .08, wob=.03); k.lash(V(x, 2.2, z), V(0, 1, 0), .13)
    for z in Z: k.pole([V(X[0] - .35, 2.33, z), V(X[1] + .35, 2.36, z)], .075, wob=.02)
    for i in range(6): x = X[0] + (X[1] - X[0]) * i / 5; k.pole([V(x, 2.44, Z[0] - .3), V(x + k.r(-.1, .1), 2.44, Z[1] + .3)], .05, seg=5, wob=.02)
    garland(k, V(X[0], 2.25, Z[0]), V(X[1], 2.25, Z[0]), .1, 8, True); garland(k, V(X[0], 2.2, Z[0]), V(X[0], 2.2, Z[1]), .08, 5)
    # Yard: fire, pots, stumps, brushwood, his banner.
    k.fire((3.3, 0, -3.3), .55); k.tripod((3.3, 0, -3.3), .7, 1.45)
    k.stump((2.15, 0, -3.35), .3, .42); k.bowl((2.15, .43, -3.35), .22, None, STONE); k.pole([V(2.2, .5, -3.35), V(2.4, .82, -3.3)], .035, .05, 5, 'plain', STONE)
    k.stump((4.35, 0, -2.6), .34, .4); k.pot((4.35, .41, -2.6), .2, .32)
    k.pot((2.7, 0, -2.55), .3, .62); k.pot((4.5, 0, -3.5), .27, .46)
    k.bowl((-2.6, 0, -3.5), .4, LEAF); k.bowl((-3.3, 0, -3.0), .33, OCHRE); k.basket((-2.5, 0, -2.6), .34, .5, RED); k.basket((-3.2, 0, -2.2), .3, .42, OCHRE)
    for i in range(16): a = k.r(0, TAU); k.pole([V(4.55, 0, .2) + V(math.cos(a), 0, math.sin(a)) * .3, V(4.3, 1.75, .35) + V(math.cos(a), 0, math.sin(a)) * .22], .028, seg=4)
    k.ring(V(4.42, 0, .28), .22, .95, .035, 10, 'plain', 0)
    k.log_pile((-4.2, 0, .6), 1.3, .13, 3, 1.4)
    k.spot('smoke', (3.3, 1.0, -3.3), .8); k.spot('smoke', (c[0], 6.3, c[2]), 1.1)
    k.slabs((-.15, 0, -4.4), (.5, 0, -2.5), 1.0, 5); k.litter((1.2, 0, -3.3), 3.4, 1.0, 60)
    k.torch((X[0] - .5, 0, Z[0] - .1), 1.75, 1.2, (-.1, 0, -.08)); k.torch((X[1] + .5, 0, Z[0] + .3), 1.75, 1.2, (.1, 0, -.08))
    # Benches by the fire, a carved post of the ancestors, a painted shield and spears by the door.
    k.pole([V(2.2, .17, -4.25), V(3.6, .17, -4.35)], .17, .15, 9, 'bark'); k.pole([V(4.5, .16, -4.2), V(5.1, .16, -3.1)], .16, .14, 9, 'bark')
    totem(k, V(-3.0, 0, -3.9)); k.antlers((c[0], h + .3, c[2] - r - .3), .9)
    for g in (-1, 1): spear(k, V(c[0] + g * 1.25, 0, c[2] - r - .62), V(c[0] + g * 1.1, 2.35, c[2] - r - .2))
    shield(k, P(c, FRONT - .52, r + .28, 1.35), -(-.52), RED); shield(k, P(c, FRONT + .72, r + .28, 1.3), -.72, OCHRE)
    # A woven fence round the back, with the kitchen garden inside it.
    k.wattle([P(V(0, 0, 0), a, 1) * V(5.1, 0, 4.2) for a in np.linspace(.12, math.pi - .35, 11)], .72)
    for i in range(5): k.flowers(P(V(0, 0, 0), .35 + i * .5, 1) * V(4.65, 0, 3.85), 7, .3, (OCHRE, (.62, .45, .85), (.95, .94, .9))[i % 3])
    for i in range(9): a = angs[0] + (angs[-1] - angs[0]) * (i + .5) / 9; k.feather(P(c, a, 3.02, 3.42), P(V(0, 0, 0), a, .25, -1), .5)
    b = V(-4.6, 0, -2.6); k.pole([b, b + V(0, 5., 0)], .085, .06); k.pole([b + V(-.15, 4.6, 0), b + V(1.35, 4.62, 0)], .05, seg=5); k.lash(b + V(0, 4.6, 0), V(1, 0, 0), .1)
    v, uv, f = [], [], []
    for i in range(7):
        for j in range(5): y = i / 6; v.append(b + V(.12 + j * .28, 4.55 - y * (1.9 + (.28 if j % 2 else -.1) * (i == 6)), .1 * math.sin(y * 5 + j) * y)); uv.append((j / 4, y))
    for i in range(6):
        for j in range(4): q = i * 5 + j; f += [(q, q + 5, q + 1), (q + 1, q + 5, q + 6)]
    k.add('banner', v, uv, f, np.array([np.array(CLOTH) * (1.0 if i // 5 % 6 not in (1,) else 1.25) for i in range(35)]))
    k.skull(b + V(0, 5.1, 0), .7, 0)
    for i in range(7): a = k.r(0, TAU); k.tuft(P(c, a if abs(a - 4.71) > .8 else 1., 3.45), .5)


def hut(k, kind=0):
    """kind 0: skins on the roof and a fire; 1: a porch of skins and drying fish; 2: a stone foot and a garden."""
    c = V(0, 0, .35); r = 2.05
    k.lathe(c, [(r - .42, 0), (r - .55, 1.6)], 20, 'plain', DARK)
    k.cone_row(c, r - .1, 1.75, r + .2, .0, 40, 28, .02, 1.0, .34, 3)
    for i in range(12):
        a = FRONT + .36 + (TAU - .72) * i / 11; k.pole([P(c, a, r + .28, -.1), P(c, a, r - .1, 1.8)], .07, .055, 6, wob=.02)
    for y, q in ((.55, .2), (1.2, .1)): k.ring(c, r + q, y, .045, 30, wav=.02, gap=.36)
    for g in (-1, 1): k.pole([V(g * .78, -.1, c[2] - r - .15), V(g * .72, 1.72, c[2] - r + .0)], .1)
    k.pole([V(-1.0, 1.68, c[2] - r - .08), V(1.0, 1.7, c[2] - r - .08)], .09)
    k.pole([V(-.75, 1.62, c[2] - r - .32), V(.75, 1.62, c[2] - r - .32)], .17, seg=9, mat='hide', tint=(1.3, 1.15, 1.0))
    for x in (-.5, .5): k.lash(V(x, 1.62, c[2] - r - .32), V(1, 0, 0), .19, 2)
    rows = [(1.95, 2.15, 2.65, 1.3), (1.45, 2.9, 2.15, 1.95), (.85, 3.5, 1.62, 2.7), (.42, 3.85, 1.05, 3.28)]
    thatch_cone(k, c, rows, 11, (), False)
    prof = [(2.72, 1.38), (2.2, 2.08), (1.68, 2.78), (1.08, 3.38), (.5, 3.9)]
    for i in range(11): a = TAU * (i + .5) / 11; k.pole([P(c, a, q + .02, y + .1) for q, y in prof], .05, .04, 5)
    for q, y in ((2.42, 1.86), (1.72, 2.8), (1.02, 3.52)): k.ring(c, q, y, .04, 26, wav=.02)
    for i, (a, y, q) in enumerate(((FRONT - .75, 2.15, 2.2), (FRONT + .5, 2.35, 2.05), (FRONT + 1.5, 2.1, 2.22), (FRONT - 2.2, 2.3, 2.1), (FRONT + 2.6, 2.2, 2.17))):
        # Skins patch the thatch.
        k.hide(lambda x, z, a=a, y=y, q=q: P(c, a + x * .3, q - z * .24 + .07, y + z * .31 + .0), (1.15, 1, .95))
    k.lathe(c, [(.5, 3.84), (.34, 3.75), (0, 3.7)], 12, 'plain', DARK)
    for i in range(8): a = TAU * i / 8 + k.r(-.1, .1); k.pole([P(c, a, .5, 3.72), P(c, a + 2.9, .42, 4.55 + k.r(-.12, .15))], .05, .04, 5)
    k.ring(c, .17, 4.12, .04, 10, 'plain', 0)
    k.spot('smoke', c + V(0, 4.3, 0), .9); k.spot('window', c + V(0, 1.0, -r - .55), 1.15)
    k.pane(lambda x, y: c + V(x, .85 + y, -r + .32), 1.4, 1.7)
    k.litter((0, 0, -2.3), 2.3, .5, 26); k.ring(c, r - .05, 1.72, .05, 30, wav=.02)
    if kind == 0:
        k.fire((-1.05, 0, -2.45), .42); bench(k, (-2.35, 0, -1.9), 1.15, 2.3); k.spot('smoke', (-1.05, .7, -2.45), .55)
        k.basket((1.25, 0, -2.2), .26, .3, OCHRE); k.basket((1.8, 0, -2.0), .32, .5); k.pot((2.35, 0, -1.75), .24, .55)
        k.log_pile((2.55, 0, -.6), .9, .1, 3, 1.3); k.roll((-2.62, .16, -.9), (-2.5, .16, .1), .15, (1.1, .95, .85))
        hide_frame(k, (2.62, 0, 1.4), -1.35, .8, 1.1)
    elif kind == 1:
        # An awning of skins before the door.
        for g in (-1, 1): k.pole([V(g * 1.15, -.1, -2.75), V(g * 1.1, 1.75, -2.75)], .06, wob=.02); k.lash(V(g * 1.1, 1.66, -2.75), V(0, 1, 0), .09, 2)
        k.pole([V(-1.35, 1.72, -2.75), V(1.35, 1.7, -2.75)], .05, wob=.015)
        k.hide(lambda a, b: V(a * 1.2, 1.98 + b * .24 - .06 * math.cos(a * 4.5) * (1 - b) * .5, -2.28 + b * .52), (1.15, 1., .9), 8)
        k.meat_rack((2.45, 0, -1.6), 1.5, 1.9, 1.35, 'fish', 7); k.fire((-1.95, 0, -2.2), .36); k.spot('smoke', (-1.95, .7, -2.2), .5)
        k.basket((-2.55, 0, -1.0), .3, .42, (.55, .62, .66)); k.pot((-2.6, 0, -.35), .23, .5, CLAY_DARK); k.stump((-1.1, 0, -2.75), .19, .34)
        for i in range(3): k.pole([V(2.5, .05, .2 + i * .1), V(2.2, 2.1, .55 + i * .16)], .028, seg=4)   # fishing poles
        k.bowl((1.35, 0, -2.6), .24, OCHRE)
    else:
        for i in range(24): a = FRONT + .42 + (TAU - .84) * i / 23; k.stone(P(c, a, r + .42, .08), k.r(.2, .27), np.array((.60, .57, .52)) * k.r(.85, 1.1), 1, .75)
        # Rows of greens behind a low woven fence.
        k.wattle([V(1.35, 0, -2.75), V(2.8, 0, -2.75), V(2.8, 0, -.3)], .42, .36)
        for x in (1.75, 2.1, 2.45):
            for z in np.arange(-2.4, -.7, .3):
                if (x, z) > (1.8, -9) or z < -1.9: k.tuft((x, 0, z), .26, 7, (.34, .55, .2), .2)
        bench(k, (-1.75, 0, -2.45), 1.2, .15); k.pot((-2.45, 0, -1.75), .26, .55); k.basket((-1.1, 0, -2.35), .24, .32, RED)
        k.torch((-.98, 0, -2.75), 1.45, .8); garland(k, V(-.95, 1.5, c[2] - r - .2), V(.95, 1.5, c[2] - r - .2), .08, 6)
        k.log_pile((-2.6, 0, .2), 1.0, .1, 3, 1.5)
    for i in range(5): k.tuft(P(c, k.r(.2, 2.9), 2.5), .42)
    for i in range(2): k.flowers(P(c, k.r(.4, 2.7), 2.55), 5, .22, ((.95, .94, .9), OCHRE, (.62, .45, .85))[kind])


def hut_1(k): hut(k, 1)


def hut_2(k): hut(k, 2)


def gatherers(k):
    c = V(-1.0, 0, .75); r, h = 2.1, 2.1
    round_wall(k, c, r, h, .36, .75, 9, (FRONT - 1.4,))
    # Woven panels low on the wall.
    v, uv, f = [], [], []
    for j in range(25):
        a = FRONT + .38 + (TAU - .76) * j / 24
        for y in (0, .78): v.append(P(c, a, r + .1, y)); uv.append((a * r / 1.1, -y / .62))
    for j in range(24): f += [(2 * j, 2 * j + 1, 2 * j + 2), (2 * j + 1, 2 * j + 3, 2 * j + 2)]
    k.add('wicker', v, uv, f, (1.15, 1.05, .9), c + V(0, .4, 0))
    rafters(k, c, 2.6, h + .1, 14)
    thatch_cone(k, c, [(1.95, 2.85, 2.85, 1.75), (1.35, 3.65, 2.2, 2.6), (.75, 4.45, 1.55, 3.4), (.28, 5.15, .98, 4.2)], 11, (1, 3))
    # The lean-to of planks on its right.
    for x, z in ((3.45, -1.9), (3.5, 1.5)): k.pole([V(x, -.1, z), V(x, 1.9, z)], .095, wob=.02); k.pole([V(x, 1.3, z), V(x - .5, 1.85, z)], .05, seg=5)
    k.pole([V(3.5, 1.93, -2.25), V(3.5, 1.93, 1.85)], .08); k.pole([V(1.0, 2.45, -1.9), V(1.0, 2.45, 1.7)], .08)
    for z in (-1.9, -.2, 1.5): k.pole([V(.8, 2.5, z), V(3.75, 1.96, z)], .06)
    th = math.atan2(-.58, 2.8); T = np.array([[math.cos(th), -math.sin(th), 0], [math.sin(th), math.cos(th), 0], [0, 0, 1]])
    for i in range(15): z = -2.2 + i * .275; k.plank(V(2.4 + k.r(-.06, .06), 2.32 + k.r(-.02, .03), z), (3.0 + k.r(-.15, .1), .055, .25), 0, T)
    for x in (1.6, 3.1): k.rope([V(x, 2.36 + (2.4 - x) * .207 + .05, z) for z in (-2.35, -1, 0, 1, 1.8)], .03)
    garland(k, V(3.45, 1.75, -1.9), V(3.5, 1.75, 1.5), .08, 8); garland(k, V(1.1, 2.1, -1.95), V(3.4, 1.8, -1.95), .06, 6)
    k.basket((2.9, 0, .9), .42, .55, (.5, .35, .2)); k.basket((2.1, 0, 1.3), .36, .5, RED); k.pot((2.95, 0, -.1), .34, .62, CLAY_DARK); k.basket((2.0, 0, .3), .34, .4, OCHRE)
    k.pot((1.0, 0, -2.0), .3, .68); k.basket((1.55, 0, -1.95), .32, .42, LEAF)
    k.stump((2.55, 0, -2.65), .27, .38); k.bowl((2.55, .39, -2.65), .22, None, STONE); k.bowl((3.35, 0, -2.75), .33, LEAF); k.bowl((1.75, 0, -3.05), .33, (.55, .38, .2))
    for x, z, a in ((.55, -2.75, .2), (2.3, -.85, -.1)):
        d, w = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a)); q = V(x, .03, z)
        k.add('wicker', [q + d * .7 + w * .42, q - d * .7 + w * .42, q - d * .7 - w * .42, q + d * .7 - w * .42], [(1, 0), (0, 0), (0, 1), (1, 1)], [(0, 1, 2), (0, 2, 3)], (1.6, 1.45, .95), q - V(0, 1, 0))
    k.bowl((-2.55, 0, -2.2), .36, (.5, .32, .18)); k.bowl((-3.1, 0, -1.6), .32, RED); k.pot((-2.75, 0, -1.2), .34, .62, (.62, .45, .30))
    for x in (-3.55, -2.1):
        for g in (-1, 1): k.pole([V(x, -.05, -2.85 + g * .35), V(x, 1.35, -2.85 - g * .06)], .045, seg=5)
        k.lash(V(x, 1.22, -2.85), V(0, 1, 0), .08)
    k.pole([V(-3.8, 1.26, -2.85), V(-1.85, 1.28, -2.85)], .045, seg=5); garland(k, V(-3.5, 1.22, -2.85), V(-2.1, 1.22, -2.85), 0, 5)
    for i in range(5): k.tuft(P(c, k.r(.8, 3.6), 2.45), .45)
    k.meat_rack((-2.9, 0, 2.4), 1.7, .75, 1.4, 'meat', 6); k.fire((-.35, 0, -2.95), .34); k.spot('smoke', (-.35, .6, -2.95), .5); k.spot('smoke', (c[0], 5.5, c[2]), .8)
    k.torch((3.72, 0, -2.45), 1.6, .9); k.litter((.3, 0, -2.5), 3.3, .8, 44); k.slabs((-1.0, 0, -3.3), (-1.0, 0, -1.75), .8, 4)
    spear(k, V(-2.35, 0, -1.55), V(-2.0, 2.2, -1.15)); shield(k, P(c, FRONT + .66, r + .25, 1.25), -.66, (.30, .46, .24), .36)
    k.antlers((c[0], h + .1, c[2] - r - .3), .8); k.roll((1.2, .15, 1.95), (2.3, .15, 2.0), .15); k.roll((1.3, .4, 1.97), (2.2, .4, 2.0), .13, (1.25, 1.1, .95))
    k.wattle([V(-3.75, 0, .4), V(-3.7, 0, 3.1), V(-1.6, 0, 3.2)], .6)
    for i in range(3): k.flowers(P(c, 1.0 + i * .75, 2.6), 6, .25, ((.95, .94, .9), (.62, .45, .85), OCHRE)[i])


def gable(k, x0, x1, z0, z1, y, top, purlins=True):
    """An open shed: ridge along x. Returns the ridge ends."""
    zm = (z0 + z1) / 2
    for x in (x0, x1):
        for z in (z0, z1): k.pole([V(x, -.15, z), V(x + k.r(-.04, .04), y, z)], .14, .115, 8, wob=.03)
        k.pole([V(x, y, z0 - .45), V(x, y + .02, z1 + .45)], .11, wob=.02); k.pole([V(x, y, zm), V(x, top, zm)], .09)
        for z, g in ((z0, 1), (z1, -1)):
            k.pole([V(x, y - .75, z), V(x, y - .05, z + g * .65)], .065, seg=5); k.lash(V(x, y - .7, z), V(0, 1, 0), .16)
            k.pole([V(x, y - .02, z - g * .5), V(x, top + .3, zm + g * .18)], .075)
    for z, g in ((z0, 1), (z1, -1)):
        k.pole([V(x0 - .5, y + .13, z), V(x1 + .5, y + .13, z)], .1, wob=.02)
        for x, e in ((x0, 1), (x1, -1)): k.pole([V(x, y - .7, z), V(x + e * .65, y + .08, z)], .06, seg=5)
    a, b = V(x0 - .7, top + .12, zm), V(x1 + .7, top + .12, zm)
    for g in (-1, 1):
        down = V(0, y - .32 - top - .1, g * ((z1 - z0) / 2 + .62)); L = 3
        for i in range(L): k.slope_row(a, b, down, max(0, i / L - .12), (i + 1) / L + .02, 15, .07 * (L - i) - .04, .96 + .04 * i)
    k.pole([a - V(.25, -.1, 0), b + V(.25, .1, 0)], .115, wob=.03)
    for x in (x0 + .1, x1 - .1): k.lash(V(x, top + .22, zm), V(1, 0, 0), .15, 4)


def woodcutter(k):
    x0, x1, z0, z1 = -3.0, 1.0, -.9, 2.3; gable(k, x0, x1, z0, z1, 2.15, 3.55)
    for g, x, w in ((-1, -1.9, .7), (-1, .1, .55)):
        k.plank(V(x, 3.02, .70 - .93), (w, .05, .8), 0, np.array([[1, 0, 0], [0, .80, .60], [0, -.60, .80]]))
    # Fence at the back, split wood stacked against it.
    for i in range(17): x = x0 + .1 + i * .24; k.plank(V(x, .62 + k.r(-.05, .06), z1 + .12), (.2, 1.28, .06))
    k.plank(V(-1, .4, z1 + .06), (4., .1, .05)); k.plank(V(-1, .95, z1 + .06), (4., .1, .05))
    for y in range(4):
        for i in range(9 - y):
            q = V(-2.75 + i * .23 + y * .115, .11 + y * .19, 1.6); L = .75 + k.r(-.05, .05); a = k.r(0, TAU)
            tri = [V(math.cos(a + TAU * j / 3) * .14, math.sin(a + TAU * j / 3) * .14, 0) for j in range(3)]
            v = [q + t - V(0, 0, L / 2) for t in tri] + [q + t + V(0, 0, L / 2) for t in tri]
            t = [CUT, np.array(CUT) * .85, np.array(BARK) * 1.1] * 2
            k.add('plain', v, np.zeros((6, 2)), [(0, 1, 2), (3, 4, 5)] + [z for j in range(3) for z in ((j, (j + 1) % 3, 3 + j), ((j + 1) % 3, 3 + (j + 1) % 3, 3 + j))], t, q)
    def trestle(c, L, rot):
        c = np.asarray(c, float); d = V(math.cos(rot), 0, math.sin(rot)); w = V(-d[2], 0, d[0])
        for g in (-1, 1):
            for e in (-1, 1): k.pole([c + d * g * L * .33 + w * e * .38, c + d * g * L * .33 - w * e * .06 + V(0, .72, 0)], .055, seg=5)
            k.pole([c + d * g * L * .33 + w * .3 + V(0, .2, 0), c + d * g * L * .33 - w * .3 + V(0, .2, 0)], .04, seg=5)
        for e in (-1, 1): k.pole([c - d * L / 2 + w * e * .17 + V(0, .84, 0), c + d * L / 2 + w * e * .17 + V(0, .84, 0)], .17, .155, 9, 'bark')
    trestle((-2.75, 0, -1.75), 1.9, .12); trestle((-.1, 0, 1.2), 1.7, 0)
    k.log_pile((-3.45, 0, .6), 1.5, .16, 2, 1.57); k.log_pile((.0, 0, -2.45), 1.5, .16, 2, .15)
    k.stump((1.95, 0, -1.35), .4, .5)
    k.pole([V(1.95, .52, -1.35), V(2.3, .98, -1.75), V(2.42, 1.3, -1.95)], .035, .04, 5); q = V(1.9, .62, -1.3)
    k.plank(q, (.34, .22, .07), .8, tint=(.55, .57, .6), mat='plain'); k.lash(q + V(.05, .06, -.05), V(.4, .5, -.4), .07)
    for i in range(16): a, d = k.r(0, TAU), k.r(.5, 1.3); k.plank(V(1.95, .025, -1.35) + V(math.cos(a), 0, math.sin(a)) * d, (k.r(.1, .28), .035, k.r(.05, .1)), a, tint=CUT, mat='plain')
    k.basket((2.7, 0, -.1), .36, .52)
    for i in range(9): a = k.r(0, TAU); k.pole([V(2.7, .2, -.1), V(2.7, .85 + k.r(0, .2), -.1) + V(math.cos(a), 0, math.sin(a)) * .32], .035, seg=5, tint=(1.4, 1.35, 1.2))
    for c, up in ((V(2.35, 0, 1.5), True), (V(3.2, .22, .9), False)):
        for i in range(26):
            a, q = k.r(0, TAU), k.r(0, .24); o = V(math.cos(a) * q, 0, math.sin(a) * q)
            if up: k.pole([c + o * 1.5, c + o * .8 + V(0, .75, 0), c + o * 1.7 + V(0, 1.6 + k.r(-.2, .2), 0)], .022, seg=4, ends=False)
            else: k.pole([c + V(-.1, o[0], o[2] - .75), c + V(0, o[0] * .8, o[2]), c + V(.1, o[0], o[2] + .75)], .022, seg=4, ends=False)
        if up: k.ring(c, .24, .75, .035, 10, 'plain', 0)
        else:
            for g in (-.04, .04): k.rope([c + V(math.cos(TAU * j / 8) * .25, math.sin(TAU * j / 8) * .25, g) for j in range(9)], .03)
    k.torch((-3.35, 0, -1.55), 1.7, 1.0); k.torch((1.35, 0, -1.0), 1.7, 1.0); k.litter((.2, 0, -1.6), 3.4, 1.1, 60); k.litter((1.9, 0, -1.3), 1.1, .9, 30)
    # A saw-horse with a trunk half stripped of its bark, axes on the post, a rope coil and the woodcutter's meal.
    k.pole([V(-3.1, .32, -2.55), V(-.9, .3, -2.7)], .24, .2, 10, 'bark'); k.pole([V(-1.75, .31, -2.64), V(-.88, .3, -2.7)], .215, .19, 10, tint=(1.3, 1.2, 1.0))
    for x, z in ((-2.7, -2.58), (-1.3, -2.68)): k.pole([V(x, .06, z - .4), V(x, .06, z + .4)], .07, seg=6)
    for z, y in ((-.55, 1.35), (.05, 1.3)): k.pole([V(1.16, y - .45, z), V(1.16, y + .35, z + .05)], .03, seg=5); k.plank(V(1.18, y + .28, z - .06), (.06, .16, .3), 0, tint=(.50, .52, .56), mat='plain')
    for i in range(4): k.ring(V(1.18, 0, .75), .17, 1.1 + i * .02, .028, 12, 'plain', .02)
    k.bowl((.55, 0, -1.25), .2, OCHRE); k.stump((3.1, 0, -2.1), .3, .28); k.stump((-3.4, 0, 2.0), .27, .36)
    for x in (-2.2, -.9): garland(k, V(x, 2.0, -1.0), V(x + 1.0, 2.0, -1.0), .06, 3)
    for p in ((3.4, 0, -1.8), (-3.7, 0, -.9), (-3.5, 0, 2.4), (1.4, 0, 2.6), (3.5, 0, 2.3)): k.tuft(p, .45)


def war_camp(k):
    gable(k, -4.2, .2, -.2, 3.4, 2.2, 3.75)
    for c, L, r in ((V(-3.2, 0, 1.4), 2.6, 1.57), (V(-1.2, 0, 2.7), 2.4, 0)): bench(k, c, L, r, .75); k.plank(c + V(0, .72, .2) if r == 0 else c + V(.2, .72, 0), (L, .09, .3), -r)
    for x in (-1.9, -1.2, -.5): k.stone((x, .95, 2.75), .17, (.36, .37, .38))
    k.log_pile((-3.2, 0, 1.4), 1.6, .15, 1, 1.57); k.bundle(V(-3.2, 1.0, .7), .3, OCHRE)
    for x in (-1.9, -1.1, -.35): k.basket((x, 0, 2.2), .32, .4, STONE if x > -1 else None)
    k.stone((2.4, .55, .55), .75, sub=2, flat=1.45); bench(k, (2.5, 0, -.35), 1.6, .1, .55)
    for x in (2.0, 2.55, 3.0): k.stone((x, .68, -.35), .12)
    hide_frame(k, (-4.9, 0, -1.2), 1.2); hide_frame(k, (-5.0, 0, -3.0), 1.4, tint=(1.3, 1.1, .9))
    for x in (1.5, 4.3):
        for g in (-1, 1): k.pole([V(x, -.05, 2.6 + g * .55), V(x, 1.7, 2.6 - g * .1)], .065)
        k.lash(V(x, 1.55, 2.6), V(0, 1, 0), .11)
    for y, z in ((1.55, 2.6), (.4, 2.25)): k.pole([V(1.1, y, z), V(4.7, y, z)], .06)
    for i in range(7): x = 1.8 + i * .38; spear(k, V(x, 0, 2.1), V(x + k.r(-.04, .04), 2.35 + k.r(-.15, .2), 2.75))
    for x in (2.0, 3.0): # straw men to practise on
        c = V(4.65, 0, -3.6 + (x - 2) * 2.0); k.pole([c, c + V(0, 2.05, 0)], .08); k.pole([c + V(-.75, 1.45, 0), c + V(.75, 1.47, 0)], .06)
        k.cone_row(c, .1, 1.72, .36, 1.05, 12, 12); k.cone_row(c, .3, 1.15, .42, .5, 12, 12); k.stone(c + V(0, 1.95, 0), .22, (.85, .70, .40), flat=1.1); k.ring(c, .36, 1.12, .035, 10, 'plain', 0)
    for i in range(15): x = -5.0 + i * .36; k.pole([V(x, -.2, 4.55), V(x, 1.75 + k.r(-.15, .25), 4.6)], .15, .13); k.lathe(V(x, 1.7, 4.6), [(.14, 0), (0, .5)], 6, 'plain', CUT)
    k.pole([V(-5.2, 1.1, 4.4), V(.3, 1.12, 4.4)], .06)
    for p in ((1.1, .2, -4.0), (3.9, .15, .4), (-4.6, .15, -3.9)): k.stone(p, .32)
    # The warriors' fire with logs to sit on, torches, painted shields on the wall, a skull on a stake.
    k.fire((.6, 0, -2.9), .6); k.tripod((.6, 0, -2.9), .75, 1.5); k.spot('smoke', (.6, 1.0, -2.9), .9)
    for a in (2.6, 3.9, .3): q = V(.6, .17, -2.9) + V(math.cos(a), 0, math.sin(a)) * 1.55; t = V(-math.sin(a), 0, math.cos(a)) * .75; k.pole([q - t, q + t], .17, .15, 9, 'bark')
    for x, z in ((-4.6, -.7), (.6, -.65), (3.2, -4.4), (-2.6, -4.4)): k.torch((x, 0, z), 1.95, 1.15)
    for i, x in enumerate((-4.2, -3.1, -2.0, -.9)): shield(k, V(x, 1.35, 4.38), 0, (RED, OCHRE, CLOTH, (.30, .46, .24))[i], .4)
    totem(k, V(4.9, 0, -4.4), 2.3); totem(k, V(-4.9, 0, -4.4), 2.3)
    k.meat_rack((3.7, 0, 1.05), 1.4, 0, 1.4, 'meat', 6); k.litter((.6, 0, -2.6), 4.4, 1.7, 90)
    k.wattle([V(5.15, 0, -2.8), V(5.2, 0, 1.5), V(5.0, 0, 4.3), V(1.8, 0, 4.6)], .85)
    k.antlers((-2.0, 3.6, -.95), 1.1)
    b = V(1.0, 0, 3.9); k.pole([b, b + V(0, 5.2, 0)], .085, .06); k.pole([b + V(-.15, 4.8, 0), b + V(1.35, 4.82, 0)], .05, seg=5)
    v, uv, f = [], [], []
    for i in range(7):
        for j in range(5): y = i / 6; v.append(b + V(.12 + j * .28, 4.75 - y * (1.9 + (.28 if j % 2 else -.1) * (i == 6)), .1 * math.sin(y * 5 + j) * y)); uv.append((j / 4, y))
    for i in range(6):
        for j in range(4): q = i * 5 + j; f += [(q, q + 5, q + 1), (q + 1, q + 5, q + 6)]
    k.add('banner', v, uv, f, CLOTH); k.skull(b + V(0, 5.3, 0), .7, 0)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for i, fn in enumerate((chief_hut, hut, gatherers, woodcutter, war_camp, hut_1, hut_2)):
        if len(sys.argv) < 2 or fn.__name__ in sys.argv[1:]:
            k = Kit(20 + i); fn(k); k.write(os.path.join(OUT, fn.__name__ + '.glb'))
