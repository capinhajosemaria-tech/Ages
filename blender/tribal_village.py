"""The buildings of a grown Tribal village, after zé's pictures (design/edificios B5, B7, B10, B11), the
quarry, and the outcrop it digs. Run: python blender/tribal_village.py [name ...]  ->  game/assets/models/tribal/<name>.glb"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesh_kit import *
from tribal_buildings import OUT, RED, OCHRE, PURPLE, P, TAU, gable, thatch_cone, garland, bench, spear, shield, hide_frame, totem
from land_marks import slab, GREY

PALE = GREY * 1.12


def ladder(k, a, b, w=.5, rungs=5):
    a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); s = unit(np.cross(d, V(0, 0, 1) if abs(d[2]) < .3 else V(1, 0, 0))) * w / 2
    for g in (-1, 1): k.pole([a + s * g, b + s * g + d * .25], .055, .05, 6)
    for i in range(rungs): q = a + (b - a) * (i + .7) / rungs; k.pole([q - s * 1.3, q + s * 1.3], .04, seg=5); k.lash(q + s, d, .07, 2)


def stakes(k, a, b, h=1.9, r=.13, lean=0.):
    """A row of sharpened trunks side by side, bound with two rails."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(2, int(L / (r * 1.9))); s = unit(np.cross(b - a, V(0, 1, 0)))
    for i in range(n + 1):
        q = a + (b - a) * i / n; y = h + k.r(-.14, .16); k.pole([q - V(0, .25, 0), q + V(0, y, 0) + s * lean], r * k.r(.92, 1.06), r * .9, 7)
        k.lathe(q + V(0, y - .02, 0) + s * lean, [(r * .9, 0), (0, .42)], 6, 'plain', CUT)
    for y in (h * .35, h * .78): k.pole([a + V(0, y, 0) + s * .14, b + V(0, y, 0) + s * .14], .055, seg=5, wob=.02)


def deck(k, x0, x1, z0, z1, y):
    n = max(2, int((x1 - x0) / .3))
    for i in range(n): k.plank(V(x0 + (x1 - x0) * (i + .5) / n, y + k.r(-.015, .015), (z0 + z1) / 2), ((x1 - x0) / n * .93, .07, z1 - z0 + k.r(-.1, .1)), 0)


def boulders(k, spots, tint=PALE):
    for x, z, r, f in spots: k.stone((x, r * f * .55, z), r, tint * k.r(.9, 1.06), 2, f, 'rock', .13)


def stone_outcrop(k):
    """Grey rock breaking out of the grass: worth digging."""
    boulders(k, ((0, .4, 2.6, 1.05), (-2.6, .9, 1.9, .95), (2.5, 1.2, 1.7, .9), (.9, -1.6, 1.5, .8), (-1.7, -1.4, 1.2, .8), (3.9, -.4, 1.0, .75), (-4.1, -.5, 1.1, .7)))
    for x, z, h, a in ((-.7, 1.5, 3.6, .3), (1.5, 1.7, 3.0, -.4), (-2.2, 2.2, 2.5, .8)): slab(k, (x, 0, z), (1.5, h, 1.1), a, k.r(-.15, .15), PALE)
    for i in range(26): a, r = k.r(0, TAU), k.r(3.2, 6.0); k.stone((math.cos(a) * r, .06, math.sin(a) * r * .85), k.r(.12, .42), PALE * k.r(.85, 1.05), 1, .7, 'rock')
    for i in range(20): a, r = k.r(0, TAU), k.r(3.4, 6.0); k.tuft((math.cos(a) * r, 0, math.sin(a) * r * .85), k.r(.35, .65))
    for i in range(4): a = k.r(0, TAU); k.flowers((math.cos(a) * 5, 0, math.sin(a) * 4), 5, .35, ((.95, .94, .9), OCHRE)[i % 2])


def quarry(k):
    """A cut face of rock at the back with a ladder up it; a shed, sledge and heaps of broken stone."""
    boulders(k, ((-3.6, 3.5, 1.2, 1.3), (-1.6, 3.9, 1.6, 1.5), (.9, 4.0, 1.7, 1.5), (3.1, 3.7, 1.4, 1.2), (4.2, 2.6, .9, .9), (-4.4, 2.3, .8, .8)))
    for row, (z, d) in enumerate(((3.0, 1.3), (2.0, 1.1), (1.2, .7))):   # benches cut into it, block by block
        x = -3.7 + row * .5
        while x < 3.5 - row * .9:
            w = k.r(.7, 1.25); h = (2.9, 1.7, .65)[row] + k.r(-.28, .28)
            k.plank(V(x + w / 2, h / 2 - .1, z + k.r(-.1, .1)), (w * .97, h + .2, d), k.r(-.05, .05), tint=PALE * k.r(.92, 1.1), mat='rock'); x += w
    ladder(k, (2.6, 0, .7), (2.5, 2.9, 2.2), .55, 7)
    # A lean-to of thatch for the masons.
    for x in (-4.0, -1.6): k.pole([V(x, -.1, -2.4), V(x, 2.25, -2.4)], .1, wob=.02); k.pole([V(x, -.1, -.3), V(x, 1.7, -.3)], .1, wob=.02); k.pole([V(x, 2.35, -2.7), V(x, 1.65, .05)], .075); k.lash(V(x, 2.15, -2.4), V(0, 1, 0), .13)
    for z, y in ((-2.4, 2.32), (-.3, 1.78)): k.pole([V(-4.3, y, z), V(-1.3, y, z)], .08, wob=.02)
    for i in range(3): k.slope_row(V(-4.35, 2.5, -2.85), V(-1.25, 2.5, -2.85), V(0, -.8, 3.1), max(0, i / 3 - .1), (i + 1) / 3 + .02, 12, .1 - .04 * i, 1.)
    k.stump((-3.3, 0, -1.4), .42, .5); k.stone((-3.3, .72, -1.4), .3, PALE, 1, .8, 'rock'); k.stump((-2.2, 0, -1.7), .3, .35)
    for x, a in ((-2.6, .3), (-2.35, -.2)):   # mauls: a stone bound to a haft
        k.pole([V(x, 0, -.35), V(x + a * .4, 1.15, -.25)], .035, seg=5); k.stone(V(x + a * .4, 1.15, -.25), .15, STONE, 1, .75); k.lash(V(x + a * .37, 1.05, -.26), V(a, 1, 0), .05, 3)
    # The sledge with its load, on rollers.
    for z in (-2.6, -1.7): k.pole([V(.2, .22, z), V(2.9, .22, z), V(3.4, .5, z)], .09, .08, 7)
    for x in (.6, 1.5, 2.4): k.plank(V(x, .33, -2.15), (.28, .07, 1.15)); k.pole([V(x + .3, .08, -2.9), V(x + .3, .08, -1.4)], .08, seg=7, mat='bark')
    for x, z, y, r in ((.8, -2.3, .55, .33), (1.4, -1.95, .57, .36), (2.05, -2.3, .55, .32), (1.2, -2.2, 1.0, .28)): k.stone((x, y, z), r, PALE * k.r(.92, 1.08), 1, .8, 'rock', .14)
    for g in (-1, 1): k.rope([V(3.4, .5, -2.15 + g * .45), V(4.1, .2, -2.15 + g * .15), V(4.4, .05, -2.5)], .03)
    # Heaps, chips and baskets.
    for cx, cz, n in ((3.3, .2, 16), (-.2, .3, 12), (.1, -3.3, 7)):
        for i in range(n): a, r = k.r(0, TAU), k.r(0, .8); k.stone((cx + math.cos(a) * r, .12 + (.8 - r) * .45, cz + math.sin(a) * r * .8), k.r(.16, .3), PALE * k.r(.85, 1.1), 1, .8, 'rock', .14)
    for i in range(34): k.stone((k.r(-4, 4.2), .03, k.r(-3.4, 1.2)), k.r(.04, .11), PALE * k.r(.8, 1.05), 0, .7)
    k.basket((-.9, 0, -.9), .36, .5, STONE); k.basket((-1.0, 0, -3.0), .32, .42, STONE); k.pot((-3.9, 0, -3.0), .24, .5); k.torch((-.95, 0, -2.4), 1.7, 1.0); k.torch((4.1, 0, -1.1), 1.7, 1.0)
    for i in range(9): k.tuft((k.r(-4.4, 4.4), 0, (4.0, -3.7)[i % 2]), k.r(.35, .55))


def provision_shelter(k):
    """B7: woven walls on stilts under a high thatch, out of reach of damp and mice."""
    F, S, H = 1.35, 1.75, 1.95
    for x in (-S, 0, S):
        for z in (-S, S):
            k.pole([V(x, -.2, z), V(x, F + (H + .1 if x else 0), z)], .14, .12, 8, wob=.015); k.lathe(V(x, F - .28, z), [(.0, 0), (.36, .0), (.36, .07), (0, .07)], 14, 'plain', CUT)
    for x in (-S, 0, S): k.pole([V(x, F - .12, -S - .5), V(x, F - .12, S + .4)], .1)
    deck(k, -S - .45, S + .45, -S - .75, S + .35, F)
    def wall(a, b):
        a, b = np.asarray(a, float), np.asarray(b, float); m = 10; v, uv, f = [], [], []; L = np.linalg.norm(b - a); n = unit(np.cross(b - a, V(0, 1, 0)))
        for j in range(m + 1):
            for y in (0, H / 2, H): v.append(a + (b - a) * j / m + V(0, F + y, 0) + n * .05 * (j % 2)); uv.append((L * j / m / 1.1, -y / .9))
        for j in range(m):
            for i in range(2): q = j * 3 + i; f += [(q, q + 1, q + 3), (q + 1, q + 4, q + 3)]
        k.add('wicker', v, uv, f, (1.2, 1.1, .92), V(0, F + H / 2, 0))
        for t in (.33, .67): q = a + (b - a) * t; k.pole([q + V(0, F, 0), q + V(0, F + H, 0)], .06, seg=6)
        for y in (.15, H - .1): k.pole([a + V(0, F + y, 0) + n * .05, b + V(0, F + y, 0) + n * .05], .055, seg=6)
    wall((S, 0, -S), (S, 0, S)); wall((S, 0, S), (-S, 0, S)); wall((-S, 0, S), (-S, 0, -S)); wall((-S, 0, -S), (-.55, 0, -S)); wall((.55, 0, -S), (S, 0, -S))
    for g in (-1, 1): k.pole([V(g * .55, F, -S - .03), V(g * .55, F + H, -S - .03)], .09)
    k.plank(V(0, F + H / 2, -S + .3), (1.15, H, .05), tint=DARK, mat='plain')
    for g in (-1, 1): k.hide(lambda a, b, g=g: V(g * (.36 - .12 * b) + a * .2, F + H * .52 + b * H * .44, -S - .06 - .05 * math.sin(a * 5)), (1.1, .85, .7), 6)
    ladder(k, (-.05, 0, -3.35), (0, F + .05, -2.55), .7, 4)
    thatch_cone(k, V(0, 0, 0), [(2.6, F + H + .75, 3.35, F + H - .25), (1.9, F + H + 1.6, 2.8, F + H + .55), (1.15, F + H + 2.4, 2.05, F + H + 1.35), (.4, F + H + 3.15, 1.35, F + H + 2.1)], 11, (1, 3))
    for x, z in ((-S, -S), (S, -S), (-S, S), (S, S)): k.pole([V(x, F + H + .05, z), V(x * .2, F + H + 2.2, z * .2)], .07, seg=5)
    k.pot((1.9, 0, -2.45), .3, .6); k.basket((1.2, 0, -2.75), .36, .48, OCHRE); k.basket((-1.9, 0, -2.3), .38, .5); k.pot((2.55, 0, -1.6), .24, .52, CLAY_DARK); k.basket((-1.25, F + .04, -2.15), .24, .34, RED)
    for x in (-.8, .3, 1.0): k.pot((x, 0, .4 + x * .3), .3, .6, (CLAY, CLAY_DARK)[int(x * 2) % 2])
    for c in ((2.6, 0, .2), (2.75, 0, .9)):   # sheaves
        for i in range(18): a, q = k.r(0, TAU), k.r(0, .16); o = V(math.cos(a) * q, 0, math.sin(a) * q); k.pole([V(*c) + o * 1.6, V(*c) + o * .7 + V(0, .5, 0), V(*c) + o * 2.2 + V(0, 1.05, 0)], .022, seg=4, ends=False, mat='thatch')
    k.torch((-2.6, 0, -2.9), 1.6, .9); k.litter((0, 0, -2.6), 2.8, .8, 40); k.spot('window', (0, F + .9, -S - .5), .7)
    for i in range(8): a = k.r(0, TAU); k.tuft((math.cos(a) * 2.9, 0, max(-2, math.sin(a) * 2.9)), k.r(.35, .5))


def elders_fire(k):
    """B5: carved posts in a ring round a great fire, benches, a totem and the elders' shelter."""
    n = 12
    for i in range(n):
        a = -math.pi / 2 + TAU * (i + .5) / n; r = 4.75; q = V(math.cos(a) * r, 0, math.sin(a) * r)
        if i in (0, n - 1): h = 2.5
        else: h = k.r(1.9, 2.4)
        k.pole([q - V(0, .2, 0), q + V(0, h, 0)], .23, .2, 9); k.lathe(q + V(0, h - .02, 0), [(.2, 0), (0, .03)], 9, 'plain', CUT)
        for y, t in ((h * .5, RED), (h * .68, OCHRE), (h * .59, DARK)): k.ring(q, .215, y, .035, 12, 'plain', 0)
        if i == n - 1: continue
        b = -math.pi / 2 + TAU * (i + 1.5) / n; e = V(math.cos(b) * r, 0, math.sin(b) * r)
        if i % 3 != 1: stakes(k, q + (e - q) * .14, q + (e - q) * .86, .75, .1)
        else: garland(k, q + V(0, 1.7, 0), e + V(0, 1.7, 0), .22, 6, True)
    k.fire((0, 0, 0), .85); k.spot('smoke', (0, 1.3, 0), 1.2)
    for i in range(15): a = TAU * i / 15; k.stone((math.cos(a) * 1.15, .12, math.sin(a) * 1.15), .25, STONE, 1, .8)
    for a in (.35, 1.15, 2.7, 3.45, 4.15, 5.3): bench(k, (math.cos(a) * 2.75, 0, math.sin(a) * 2.75), 1.35, a + math.pi / 2, .4)
    totem(k, V(-1.75, 0, 3.55), 3.3)
    # The shelter: a floor on short posts under a small gable.
    x0, x1, z0, z1 = .4, 2.7, 2.6, 4.3; gable(k, x0, x1, z0, z1, 2.0, 2.9); deck(k, x0, x1, z0, z1, .45); bench(k, (1.55, .47, 3.8), 1.6, 0, .35)
    k.hide(lambda a, b: V(1.55 + a * .9, 1.35 + b * .5, 4.3 + .04 * math.sin(a * 4)), (1.1, .95, .85), 6); k.basket((2.95, 0, 2.3), .28, .4, OCHRE); k.pot((3.4, 0, 2.6), .25, .5)
    hide_frame(k, (-3.2, 0, 2.7), 2.3, .8, 1.3); k.skull((-.15, 2.05, 3.6), .8, 0)
    k.litter((0, 0, 0), 3.6, 3.4, 70); k.slabs((0, 0, -5.0), (0, 0, -3.2), 1.1, 5)
    for x in (-1.75, 1.75): k.torch((x, 0, -4.95), 1.8, 1.1)
    for i in range(12): a = k.r(0, TAU); k.tuft((math.cos(a) * 5.0, 0, math.sin(a) * 5.0), k.r(.35, .5))


def well(k):
    """A ring of stones round deep water, a beam to lift the skin."""
    for y in range(4):
        for i in range(14): a = TAU * (i + .5 * (y % 2)) / 14; k.stone((math.cos(a) * .95, .1 + y * .2, math.sin(a) * .95), .2, np.array(STONE) * k.r(.88, 1.12), 1, .72)
    k.lathe((0, 0, 0), [(.8, 0), (.8, .72)], 16, 'plain', DARK); k.lathe((0, .38, 0), [(.8, 0), (0, .0)], 16, 'plain', (.16, .30, .36))
    for x in (-1.15, 1.15):
        for g in (-1, 1): k.pole([V(x, -.1, g * .45), V(x, 2.05, -g * .1)], .075, .065, 7)
        k.lash(V(x, 1.82, 0), V(0, 1, 0), .12)
    k.pole([V(-1.45, 1.86, 0), V(1.45, 1.86, 0)], .085, .08, 8, wob=.01)
    for i in range(5): k.lash(V(-.1 + i * .05, 1.86, 0), V(1, 0, 0), .11, 1)
    k.rope([V(0, 1.8, -.1), V(.02, 1.2, -.12), V(0, .98, -.12)], .025); k.basket((0, .62, -.12), .2, .32)
    for i in range(2): k.slope_row(V(-1.5, 2.62, 0), V(1.5, 2.62, 0), V(0, -.55, -1.0), max(0, i / 2 - .1), (i + 1) / 2, 10, .06 - .03 * i, 1.); k.slope_row(V(-1.5, 2.62, 0), V(1.5, 2.62, 0), V(0, -.55, 1.0), max(0, i / 2 - .1), (i + 1) / 2, 10, .06 - .03 * i, 1.)
    for x in (-1.15, 1.15): k.pole([V(x, 1.8, 0), V(x, 2.6, 0)], .06, seg=6)
    k.pole([V(-1.65, 2.66, 0), V(1.65, 2.66, 0)], .07)
    k.pot((-1.45, 0, -1.0), .26, .55); k.pot((-1.0, 0, -1.45), .2, .42, CLAY_DARK); k.basket((1.4, 0, -1.1), .28, .4); k.stump((1.55, 0, -.2), .25, .3)
    for i in range(18): a = k.r(0, TAU); k.stone((math.cos(a) * k.r(1.25, 1.8), .02, math.sin(a) * k.r(1.25, 1.8)), k.r(.06, .16), STONE, 0, .5)
    for i in range(7): a = k.r(.2, 3); k.tuft((math.cos(a) * 1.7, 0, math.sin(a) * 1.7), k.r(.3, .5), 9, (.30, .55, .2))


def watch_tower(k):
    """Four trunks bound with crossed poles, a floor high over the roofs, a roof and a horn to blow."""
    T, b, t = 4.7, 1.55, 1.05
    leg = lambda x, z, y: V(x * (b + (t - b) * y / T), y, z * (b + (t - b) * y / T))
    for x in (-1, 1):
        for z in (-1, 1): k.pole([leg(x, z, -.2), leg(x, z, T + 2.0)], .16, .12, 9, wob=.01)
    for y0, y1 in ((.3, 2.3), (2.4, 4.4)):
        for s in (-1, 1):
            for p, q in ((leg(-1, s, y0), leg(1, s, y1)), (leg(1, s, y0), leg(-1, s, y1)), (leg(s, -1, y0), leg(s, 1, y1)), (leg(s, 1, y0), leg(s, -1, y1))): k.pole([p, q], .06, seg=6)
        for x, z, X, Z in ((-1, -1, 1, -1), (-1, 1, 1, 1), (-1, -1, -1, 1), (1, -1, 1, 1)): k.pole([leg(x, z, y1), leg(X, Z, y1)], .08, seg=6)
        for x in (-1, 1):
            for z in (-1, 1): k.lash(leg(x, z, y1), V(0, 1, 0), .18, 3)
    deck(k, -1.6, 1.6, -1.6, 1.6, T)
    for s in (-1, 1):
        for i in range(12):
            u = -1.5 + i * .272
            if not (s < 0 and abs(u - .75) < .4): k.pole([V(u, T, s * 1.52), V(u, T + .85 + k.r(-.05, .08), s * 1.52)], .085, .075, 6)
            k.pole([V(s * 1.52, T, u), V(s * 1.52, T + .85 + k.r(-.05, .08), u)], .085, .075, 6)
    ladder(k, (.75, 0, -2.2), (.75, T + .1, -1.6), .6, 11)
    for i, (r0, y0, r1, y1) in enumerate(((1.3, T + 2.5, 2.2, T + 1.75), (.35, T + 3.4, 1.55, T + 2.3))): k.cone_row(V(0, 0, 0), r0, y0, r1, y1, 26 - i * 8, 26, .04, 1.0)
    k.ring(V(0, 0, 0), .32, T + 3.35, .05, 12, 'plain', 0); k.antlers((0, T + 3.35, 0), .8)
    shield(k, (-.75, T + .5, -1.62), 0, RED, .4); shield(k, (-1.64, T + .5, 0), -math.pi / 2, OCHRE, .4); shield(k, (1.64, T + .5, 0), math.pi / 2, CLOTH, .4)
    k.torch((-1.3, T, -1.3), 1.5, 1.1); k.torch((-1.9, 0, -1.9), 1.7, 1.0); k.spot('window', (0, T + 1.0, 0), .8)
    k.log_pile((0, 0, .5), 1.3, .13, 3, 0.); k.basket((-1.9, 0, .4), .3, .42); spear(k, V(1.9, 0, -.6), V(1.5, 2.3, -.4)); spear(k, V(1.95, 0, -.2), V(1.5, 2.2, .0))
    k.litter((0, 0, -1.6), 2, .8, 30)
    for i in range(7): a = k.r(0, TAU); k.tuft((math.cos(a) * 2.2, 0, math.sin(a) * 2.2), k.r(.35, .5))


def palisade(k):
    """B11: a gate under a fighting deck, stakes to both sides."""
    G, D, T = 1.7, 1.0, 2.9
    for s in (-1, 1):
        for x in (G, G + 1.7):
            for z in (-D, D): k.pole([V(s * x, -.2, z), V(s * x, T + 1.0, z)], .16, .14, 8, wob=.01); k.lathe(V(s * x, T + .98, z), [(.14, 0), (0, .45)], 6, 'plain', CUT)
        for z in (-D, D):
            k.pole([V(s * G, .3, z), V(s * (G + 1.7), T - .2, z)], .065, seg=6); k.pole([V(s * (G + 1.7), .3, z), V(s * G, T - .2, z)], .065, seg=6)
        k.pole([V(s * (G + 1.7), .3, -D), V(s * (G + 1.7), T - .2, D)], .065, seg=6); k.pole([V(s * (G + 1.7), .3, D), V(s * (G + 1.7), T - .2, -D)], .065, seg=6)
        stakes(k, (s * (G + 1.95), 0, 0), (s * 7.4, 0, 0), 2.35, .15); k.torch((s * (G + .05), 0, -D - .35), 2.0, 1.2)
        k.skull((s * (G + .9), T + .75, -D - .2), .8, 0)
        for i in range(4): x = s * (4.2 + i * .85); k.pole([V(x, -.1, -.9), V(x, 1.15, -2.0)], .07, .02, 6)   # stakes leaning out at whoever comes
    for z in (-D, 0, D): k.pole([V(-G - 1.95, T, z), V(G + 1.95, T, z)], .12, wob=.01)
    n = 24
    for i in range(n): x = -G - 1.85 + (2 * G + 3.7) * (i + .5) / n; k.plank(V(x, T + .13, 0), (.27, .07, 2 * D + .45))
    for i in range(n + 2):
        x = -G - 1.8 + (2 * G + 3.6) * i / (n + 1); k.pole([V(x, T + .15, -D - .05), V(x, T + .95 + k.r(-.08, .1), -D - .05)], .085, .075, 6)
    for i, x in enumerate((-1.5, -.5, .5, 1.5)): shield(k, (x, T + .6, -D - .2), 0, (RED, OCHRE, CLOTH, (.30, .46, .24))[i], .42)
    for s in (-1, 1):   # the two leaves of the gate, ajar
        a, w = s * .5, G - .05; h = V(s * G, 0, -D + .15); d = V(-s * math.cos(a), 0, -math.sin(abs(a)))
        for i in range(6): q = h + d * w * (i + .5) / 6; k.plank(q + V(0, 1.3, 0), (w / 6 * .93, 2.5 + k.r(-.06, .06), .1), math.atan2(d[2], d[0]))
        for y in (.5, 2.1): k.pole([h + V(0, y, -.1), h + d * w + V(0, y, -.1)], .055, seg=6)
    ladder(k, (2.6, 0, D + .9), (2.6, T + .2, D + .15), .6, 7)
    for s in (-1, 1): spear(k, V(s * 2.0, T + .15, .4), V(s * 2.05, T + 2.3, -.6))
    k.basket((-2.6, 0, 1.6), .3, .4, STONE); k.log_pile((-4.6, 0, 1.0), 1.4, .13, 3, 0.); k.litter((0, 0, -1.6), 2.2, 1.2, 40); k.slabs((0, 0, -2.4), (0, 0, 2.2), 1.4, 7)
    for i in range(12): k.tuft((k.r(-7.3, 7.3), 0, k.r(.5, 1.3)), k.r(.35, .55))


ALL = (stone_outcrop, quarry, provision_shelter, elders_fire, well, watch_tower, palisade)
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for i, fn in enumerate(ALL):
        if len(sys.argv) < 2 or fn.__name__ in sys.argv[1:]: k = Kit(120 + i); fn(k); k.write(os.path.join(OUT, fn.__name__ + '.glb'))
