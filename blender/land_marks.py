"""Places in the unknown land that the scout finds (data/common/city/sites.json).
Run: python blender/land_marks.py [name ...]  ->  game/assets/models/tribal/<name>.glb"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesh_kit import *
from tribal_buildings import spear, shield, hide_frame, RED, OCHRE

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'models', 'tribal')
GREY = np.array((.60, .59, .56))


def slab(k, c, size, rot=0., tilt=0., tint=GREY):
    """A raw upright stone, narrower at its top, its corners knocked off."""
    c = np.asarray(c, float); w, h, d = size; R = np.array([[math.cos(rot), 0, math.sin(rot)], [0, 1, 0], [-math.sin(rot), 0, math.cos(rot)]]); T = np.array([[1, 0, 0], [0, math.cos(tilt), -math.sin(tilt)], [0, math.sin(tilt), math.cos(tilt)]])
    v, f = [], []; m = 8
    for y, g in ((-.35, 1.05), (.0, 1.), (.38 * h, .97), (.74 * h, .86), (h, .6)):
        for j in range(m): a = TAU * (j + .5) / m; q = 1 / max(abs(math.cos(a)), abs(math.sin(a))) ** .8; v.append(c + R @ T @ V(math.cos(a) * q * w / 2 * g * k.r(.92, 1.08), y + k.r(-.05, .05) * h, math.sin(a) * q * d / 2 * g * k.r(.9, 1.1)))
    for i in range(4):
        for j in range(m): q, e = i * m + j, i * m + (j + 1) % m; f += [(q, q + m, e), (e, q + m, e + m)]
    v.append(c + R @ T @ V(0, h * 1.04, 0)); f += [(4 * m + j, 5 * m, 4 * m + (j + 1) % m) for j in range(m)]
    k.add('rock', v, np.zeros((len(v), 2)), f, tint * k.r(.85, 1.08), c + R @ T @ V(0, h / 2, 0))


def ruins(k):
    """A broken ring of standing stones round an old grave."""
    for i in range(11):
        a = TAU * i / 11 + k.r(-.08, .08); r = 6.2; c = V(math.cos(a) * r, 0, math.sin(a) * r)
        if i in (3, 8): slab(k, c + V(0, .35, 0), (1.0, 2.3, .6), -a + k.r(-.4, .4), 1.45)
        elif i == 6: slab(k, c, (1.1, .8, .7), -a + math.pi / 2)
        else: slab(k, c, (k.r(.9, 1.3), k.r(2.2, 3.4), k.r(.5, .75)), -a + math.pi / 2, k.r(-.12, .12))
        k.tuft(c + V(k.r(-.8, .8), 0, k.r(-.8, .8)), .6); k.stone(c + V(k.r(-1, 1), .1, k.r(-1, 1)), k.r(.15, .35), GREY * .95, 1, .7, 'rock')
    # Two of them still carry their lintel.
    for x in (-1.0, 1.0): slab(k, (x, 0, -6.6), (1.0, 3.3, .8), 0.)
    k.plank(V(0, 3.55, -6.6), (3.3, .6, .95), .04, tint=GREY * 1.02, mat='rock')
    # The grave: big stones under a flat roof, half sunk, with gifts at its mouth.
    for x, z, r in ((-1.1, .1, 1.5), (1.1, .2, 1.5), (0, 1.2, 0)): slab(k, (x, 0, z), (.7 if r else 2.2, 1.5, 2.0 if r else .6), k.r(-.05, .05))
    k.stone((0, 1.85, .3), 1.9, GREY * 1.04, 2, .28, 'rock', .05)
    k.lathe((0, 0, -.2), [(.8, 0), (.8, 1.3), (0, 1.3)], 8, 'plain', DARK)
    k.pot((-.7, 0, -1.5), .26, .5); k.pot((.5, 0, -1.7), .2, .38, CLAY_DARK); k.basket((.05, 0, -1.45), .28, .35, OCHRE); k.skull((1.1, .25, -1.45), .6, .3)
    for i in range(16): a, r = k.r(0, TAU), k.r(1.8, 5.6); k.tuft((math.cos(a) * r, 0, math.sin(a) * r), k.r(.35, .7))
    for i in range(6): a = k.r(0, TAU); k.flowers((math.cos(a) * 3.6, 0, math.sin(a) * 3.6), 5, .35, ((.95, .94, .9), (.62, .45, .85))[i % 2])


def tent(k, c, rot, w=1.5, L=2.6, h=2.0, tint=WHITE):
    """Skins over a ridge pole."""
    c = np.asarray(c, float); d = V(math.cos(rot), 0, math.sin(rot)); s = V(-d[2], 0, d[0])
    k.pole([c - d * (L / 2 + .3) + V(0, h, 0), c + d * (L / 2 + .3) + V(0, h, 0)], .05, seg=6)
    for g in (-1, 1):
        for e in (-1, 1): k.pole([c + d * g * L / 2 + s * e * (w + .1), c + d * g * L / 2 - s * e * .16 + V(0, h + .22, 0)], .045, .036, 6)
        k.lash(c + d * g * L / 2 + V(0, h, 0), V(0, 1, 0), .09, 2)
    for e in (-1, 1):
        for i in range(2): m = c + d * L * (i - .5) * .5; k.hide(lambda a, b, m=m, e=e: m + d * a * L * .29 + s * e * (w * (.5 + b * .52)) + V(0, h * (.5 - b * .52) + .05 + .05 * math.sin(a * 5 + i), 0), np.asarray(tint) * k.r(.85, 1.1))
    k.hide(lambda a, b: c + d * (L / 2 - .1) + s * a * w * .8 * (.55 + b * .5) + V(0, h * (.48 - b * .46), 0), np.asarray(tint) * .8)


def bandits(k, there):
    """Skin tents behind stakes, round a fire. Not there: beaten, the fire dead and the banner down."""
    tent(k, (-3.2, 0, 1.6), .5, tint=(1., .9, .8)); tent(k, (3.0, 0, 2.2), -.6, 1.3, 2.3, 1.8, (.8, .72, .68)); tent(k, (.1, 0, 4.0), 1.45, 1.6, 2.6, 2.1, (.92, .8, .7))
    for i in range(30):
        a = TAU * i / 34 - .95; r = 7.2 + k.r(-.15, .15); b = V(math.cos(a) * r, -.2, math.sin(a) * r); o = V(math.cos(a), 0, math.sin(a))
        if there or i % 5: k.pole([b, b + o * .55 + V(0, k.r(1.7, 2.2), 0)], .085, .015, 6, wob=.012)
    k.litter((0, 0, 0), 5, 5, 90)
    if there: k.fire((0, 0, -.4), .55); k.tripod((0, 0, -.4))
    else:
        for i in range(12): a = TAU * i / 12; k.stone((math.cos(a) * .55, .06, -.4 + math.sin(a) * .55), .16, sub=0)
        for i in range(10): k.stone((k.r(-.4, .4), .04, -.4 + k.r(-.4, .4)), k.r(.06, .12), (.13, .11, .10), 0, .6)
    for a in (.3, 2.6, 4.6): k.pole([V(math.cos(a) * 1.7 - .6, .18, math.sin(a) * 1.7), V(math.cos(a) * 1.7 + .6, .18, math.sin(a) * 1.7 + .2)], .17, .15, 8, 'bark')
    k.basket((-1.6, 0, 3.2), .32, .45, OCHRE); k.pot((1.5, 0, 3.4), .28, .5); k.pot((1.9, 0, 3.0), .2, .4, CLAY_DARK); k.log_pile((4.8, 0, -1.2), 1.1, .12, 3, .6)
    spear(k, (-4.6, 0, -1.0), (-4.3, 2.1, -1.2)); spear(k, (-4.4, 0, -.6), (-4.4, 2.1, -1.1)); shield(k, V(-4.4, .5, -1.45), 0., RED)
    # The stone they sit on: pale blocks broken out of the hill.
    for i in range(9): a, r = 2.2 + k.r(-.3, .3), k.r(4.6, 6.6); k.stone((math.cos(a) * r, .25, math.sin(a) * r), k.r(.45, 1.0), (.70, .69, .66), 1, .75, 'rock', .12)
    if there:
        b = V(2.2, 0, -3.4); k.pole([b, b + V(0, 5.6, 0)], .085, .06); k.pole([b + V(-.7, 5.1, -.06), b + V(.7, 5.12, -.06)], .05, seg=6); k.skull(b + V(0, 5.6, 0), .7, 0)
        v = [b + V((j / 5 - .5) * 1.2, 5.08 - i * .24 - (.25 * abs(j / 2.5 - 1) if i == 8 else 0), -.12) for i in range(9) for j in range(6)]
        k.add('banner', v, [(j / 5, i / 8) for i in range(9) for j in range(6)], [t for i in range(8) for j in range(5) for t in ((i * 6 + j, i * 6 + j + 6, i * 6 + j + 1), (i * 6 + j + 1, i * 6 + j + 6, i * 6 + j + 7))], RED)
        for x in (-2.0, 1.1): k.torch((x, 0, -6.6), 2.0)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for i, (n, fn) in enumerate(dict(ruins=ruins, bandit_camp=lambda k: bandits(k, True), bandit_camp_empty=lambda k: bandits(k, False)).items()):
        if len(sys.argv) < 2 or n in sys.argv[1:]: k = Kit(70 + i); fn(k); k.write(os.path.join(OUT, n + '.glb'))
