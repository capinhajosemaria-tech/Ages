"""What stands on the battle maps: huts, walls, palisades, bridges and the fort. Long things are short
pieces the game sets side by side (their length runs along z), and stretches a little to fit.
Run: python blender/battle_pieces.py [name ...]  ->  game/assets/models/battle/<name>.glb"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesh_kit import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'models', 'battle')
DRY, FORT = (.60, .575, .53), (.66, .63, .57)


def box_wall(k, mat, w, d, y0, y1, vs, tint=WHITE, grow=0.):
    """The four sides of a house, standing on the ground, the picture running round them."""
    w, d = w / 2 + grow, d / 2 + grow; c = [(-w, -d), (w, -d), (w, d), (-w, d), (-w, -d)]; u = 0.
    for (ax, az), (bx, bz) in zip(c, c[1:]):
        L = math.hypot(bx - ax, bz - az); n = max(2, int(L / .7)); v, uv, f = [], [], []
        for i in range(n + 1):
            for y in (y0, (y0 + y1) / 2, y1): v.append(V(ax + (bx - ax) * i / n, y, az + (bz - az) * i / n)); uv.append(((u + L * i / n) / vs, -y / vs))
        for i in range(n):
            for j in range(2): q = i * 3 + j; f += [(q, q + 1, q + 3), (q + 1, q + 4, q + 3)]
        k.add(mat, v, uv, f, tint, V(0, (y0 + y1) / 2, 0)); u += L


def house(k, w, d, h, rise, stone=False):
    """A long hut: plaster (or stone) walls between posts, a thatched roof with its ridge along x, the door to +z."""
    foot = h if stone else .55
    box_wall(k, 'dry_stone', w, d, -.6, foot, 2.4, (1.1, 1.08, 1.05), .05)
    if not stone: box_wall(k, 'daub', w, d, foot, h, 4.2, (1.22, 1.2, 1.12))
    # Gables.
    for g in (-1, 1):
        x = g * w / 2; k.add('daub', [V(x, h, -d / 2), V(x, h, d / 2), V(x, h + rise, 0)], [(0, 0), (d / 4.2, 0), (d / 8.4, -rise / 4.2)], [(0, 1, 2)], (1.15, 1.12, 1.05), V(0, h, 0))
        k.pole([V(x + g * .08, -.2, 0), V(x + g * .06, h + rise + .1, 0)], .1)
        k.pole([V(x + g * .08, h, -d / 2 - .1), V(x + g * .08, h, d / 2 + .1)], .09)
    n = max(3, round(w / 1.5))
    for z in (-d / 2 - .06, d / 2 + .06):
        for i in range(n + 1): x = -w / 2 + w * i / n; k.pole([V(x, -.4, z), V(x + k.r(-.03, .03), h, z)], .1, .085, wob=.012)
        k.pole([V(-w / 2 - .25, h, z), V(w / 2 + .25, h + .02, z)], .1); k.pole([V(-w / 2, foot + .02, z), V(w / 2, foot, z)], .06)
    z = d / 2 + .06
    k.plank(V(.1, .85, z), (.95, 1.75, .1), tint=DARK, mat='plain'); k.plank(V(.1 - .3, .85, z + .06), (.33, 1.7, .06)); k.plank(V(.1 + .05, .84, z + .06), (.33, 1.68, .06))
    for x in (-.45, .65): k.pole([V(x, -.2, z + .06), V(x, 1.82, z + .06)], .09)
    k.pole([V(-.65, 1.8, z + .1), V(.85, 1.82, z + .1)], .09)
    for x in (-w * .33, w * .36):
        k.plank(V(x, h * .62, z), (.55, .5, .12), tint=DARK, mat='plain')
        for g in (-1, 1): k.pole([V(x + g * .28, h * .62 - .34, z + .05), V(x + g * .28, h * .62 + .34, z + .05)], .045, seg=5); k.pole([V(x - .4, h * .62 + g * .27, z + .05), V(x + .4, h * .62 + g * .27, z + .05)], .045, seg=5)
    # Roof.
    top = h + rise + .12; o = .38
    for g in (-1, 1):
        down = V(0, -(rise + .12 + o * .5), g * (d / 2 + o)); rows = max(3, round(np.linalg.norm(down) / .72))
        for i in reversed(range(rows)): k.slope_row(V(-w / 2 - .35, top, 0), V(w / 2 + .35, top, 0), down, i / rows, min(1.03, (i + 1.35) / rows), int(w * 4.6), .05 + .05 * (rows - i) / rows, 1. + .02 * i)
        for x in np.linspace(-w / 2 - .3, w / 2 + .3, n + 2): k.pole([V(x, top + .16, g * .02), V(x, top + .16, 0) + down * .55], .04, seg=5)
        k.pole([V(-w / 2 - .42, top + .15, 0) + down * .5, V(w / 2 + .42, top + .15, 0) + down * .5], .04, seg=5)
        for x in (-w / 2 - .3, w / 2 + .3): k.pole([V(x, top + .3, -g * .3), V(x, top + .04, 0) + down * 1.02], .075, seg=6)
    k.pole([V(-w / 2 - .55, top + .13, 0), V(w / 2 + .55, top + .13, 0)], .12)
    # Life round it.
    k.log_pile((-w / 2 + .55, 0, z + .45), 1.0, .1, 2, 0); k.basket((w / 2 - .5, 0, z + .4), .28, .42, (.8, .55, .22)); k.pot((w / 2 - 1.05, 0, z + .35), .22, .5)
    for i in range(6): k.tuft((k.r(-w / 2, w / 2), 0, -d / 2 - .25), .4)


def field_wall(k):
    """Two metres of dry stone wall, a metre high."""
    k.plank(V(0, .15, 0), (.6, 1.2, 2.0), tint=(.22, .2, .18), mat='plain')
    for r, (y, n, x) in enumerate(((.02, 5, .27), (.3, 6, .25), (.56, 6, .23), (.8, 7, .2))):
        for g in (-1, 1):
            for i in range(n): k.stone((g * (x + k.r(-.03, .03)), y, -1 + 2 * (i + .5 + .3 * (r % 2)) / n), 2.15 / n * .56, np.array(DRY) * k.r(.8, 1.12), 0, .72, 'rock')
    for i in range(6): k.stone((k.r(-.06, .06), 1.0, -.84 + i * .335), .25, np.array(DRY) * k.r(.9, 1.15), 0, .55, 'rock')
    for g in (-1, 1): k.tuft((g * .5, 0, k.r(-.8, .8)), .38); k.stone((g * k.r(.55, .7), 0, k.r(-.8, .8)), .13, DRY, 0, .7, 'rock')


def palisade(k):
    """Two metres of sharpened trunks, lashed to two rails."""
    for i in range(6):
        z = -1 + (i + .5) / 3; h = 2.25 + k.r(-.16, .22); x = k.r(-.03, .03); t = V(x + k.r(-.03, .03), h, z + k.r(-.03, .03))
        k.pole([V(x, -.6, z), t], .175, .155, 7, wob=.012, ends=False); k.lathe(t, [(.155, -.01), (0, .42)], 7, 'plain', np.array(CUT) * k.r(.85, 1.05))
    for y in (.75, 1.65): k.pole([V(-.21, y, -1.05), V(-.21, y + .03, 1.05)], .07, seg=6)
    for z in (-.83, .17): k.lash(V(-.12, 1.66, z), V(0, 1, 0), .19, 2); k.lash(V(-.12, .76, z), V(0, 1, 0), .19, 2)
    for g in (-1, 1): k.stone((g * .3, .02, k.r(-.8, .8)), .2, DRY, 0, .7, 'rock'); k.tuft((g * .34, 0, k.r(-.8, .8)), .36)


def courses(k, x, z0, z1, y0, y1, face, step=.45, size=.85):
    """Dressed blocks in rows on one face of a wall."""
    y, r = y0, 0
    while y < y1 - .1:
        h = min(step * k.r(.92, 1.08), y1 - y); n = max(1, round((z1 - z0) / size)); cut = [z0 + (z1 - z0) * min(1, max(0, (i + (.5 if r % 2 else 0) + k.r(-.08, .08)) / n)) for i in range(n + 1)]
        cut[0] = z0; cut[-1] = z1
        for a, b in zip(cut, cut[1:]):
            if b - a > .08: k.plank(V(x + face * k.r(-.02, .03), y + h / 2, (a + b) / 2), (.22, h - .035, b - a - .035), tint=np.array(FORT) * k.r(.84, 1.1) * V(1, k.r(.97, 1.01), k.r(.92, 1.02)), mat='rock')
        y += h; r += 1


def fort_wall(k):
    """Three metres of curtain wall, 4.5 m high, with merlons (1.2 m thick)."""
    k.plank(V(0, 2.1, 0), (1.1, 4.7, 3.0), tint=(.27, .25, .22), mat='plain')
    for g in (-1, 1): courses(k, g * .52, -1.5, 1.5, -.3, 4.4, g)
    k.plank(V(0, 4.48, 0), (1.4, .16, 3.0), tint=FORT, mat='rock')
    for z in (-1.05, 0.45):
        for g in (-1, 1): k.plank(V(g * .42, 4.9, z), (.42, .72, .82), tint=np.array(FORT) * k.r(.9, 1.1), mat='rock'); k.plank(V(g * .42, 5.3, z), (.5, .12, .9), tint=np.array(FORT) * .85, mat='rock')


def gate(k):
    """Two leaves of oak bound with iron, five metres wide, under a stone arch-beam."""
    for g in (-1, 1):
        for i in range(6): k.plank(V(k.r(-.02, .02), 1.75, g * (.22 + i * .4)), (.28, 3.6 + k.r(-.05, .05), .37), tint=(.75, .68, .62))
        for y in (.6, 1.8, 3.0):
            for x in (-.18, .18): k.plank(V(x, y, g * 1.22), (.07, .2, 2.3), tint=(.2, .2, .22), mat='plain')
            for i in range(5):
                for x in (-.22, .22): k.stone((x, y, g * (.3 + i * .45)), .05, (.32, .32, .34), 0, 1)
        k.plank(V(0, 1.8, g * 2.62), (1.7, 4.2, .5), tint=np.array(FORT) * .95, mat='rock')
    k.plank(V(0, 3.95, 0), (1.8, .7, 5.7), tint=np.array(FORT) * .9, mat='rock')
    for i in range(4): k.plank(V(0, 4.65, -2.1 + i * 1.4), (1.5, .7, .8), tint=np.array(FORT) * k.r(.9, 1.1), mat='rock')
    k.skull(V(-1.05, 3.95, 0), 1.3, math.pi / 2); k.skull(V(1.05, 3.95, 0), 1.3, -math.pi / 2)


def tower(k):
    """A round tower, 3.2 m from middle to wall and 7 m high."""
    k.lathe((0, 0, 0), [(3.0, -.6), (2.85, 6.8), (0, 6.8)], 20, 'plain', (.27, .25, .22))
    y, r = -.4, 0
    while y < 6.8:
        h = .5; n = 20; R = 3.1 - .02 * r
        for i in range(n):
            a = TAU * (i + .5 * (r % 2)) / n + k.r(-.012, .012); c = V(math.cos(a), 0, math.sin(a)) * (R + k.r(-.03, .03)) + V(0, y + h / 2, 0)
            k.plank(c, (.3, h - .035, TAU * R / n - .03), a, tint=np.array(FORT) * k.r(.84, 1.1), mat='rock')
        y += h; r += 1
    for i in range(24): a = TAU * i / 24; k.plank(V(math.cos(a) * 3.05, 6.95, math.sin(a) * 3.05), (.55, .2, .84), a, tint=np.array(FORT) * .85, mat='rock')
    for i in range(12): a = TAU * i / 12; k.plank(V(math.cos(a) * 3.05, 7.45, math.sin(a) * 3.05), (.42, .85, .9), a, tint=np.array(FORT) * k.r(.92, 1.1), mat='rock')
    for i in range(7): k.plank(V(-2.4 + i * .8, 6.9, 0), (.76, .1, 2 * math.sqrt(max(.2, 8.0 - (-2.4 + i * .8) ** 2))))
    for i in range(4): a = TAU * i / 4 + .4; k.plank(V(math.cos(a) * 3.12, 3.9, math.sin(a) * 3.12), (.3, 1.1, .22), a, tint=DARK, mat='plain')
    b = V(0, 6.9, 0); k.pole([b, b + V(0, 3.6, 0)], .09, .06)
    v = [b + V(j * .4, 3.4 - i * .3 - .05 * j, .1 * math.sin(j + i * .5)) for i in range(5) for j in range(5)]
    k.add('cloth', v, np.zeros((25, 2)), [t for i in range(4) for j in range(4) for t in ((i * 5 + j, i * 5 + j + 5, i * 5 + j + 1), (i * 5 + j + 1, i * 5 + j + 5, i * 5 + j + 6))], (.62, .15, .12))


def bridge_deck(k):
    """Half a metre of deck, two metres wide (stretched to the bridge): split trunks on two beams."""
    for i in range(2): k.plank(V(k.r(-.02, .02), -.05 + k.r(-.012, .012), -.13 + i * .26), (2.0, .11, .245), k.r(-.012, .012), tint=(.78, .95, 1.1))
    for x in (-.72, .72): k.pole([V(x, -.22, -.28), V(x, -.22, .28)], .11, seg=6, ends=False)


def bridge_post(k):
    k.pole([V(0, -2.6, 0), V(0, 1.05, 0)], .15, .13, 8, wob=.012); k.lash(V(0, .82, 0), V(0, 1, 0), .17, 3)
    k.stone((0, 1.1, 0), .13, CUT, 0, .5)


def bridge_rail(k):
    """A metre of rail."""
    k.pole([V(0, .85, -.55), V(0, .85, .55)], .065, seg=6); k.pole([V(0, .42, -.55), V(0, .42, .55)], .045, seg=5)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    made = dict(hut=lambda k: house(k, 4.5, 3.2, 1.95, 1.75), hall=lambda k: house(k, 9, 6, 2.9, 3.0, True), field_wall=field_wall, palisade=palisade,
        fort_wall=fort_wall, gate=gate, tower=tower, bridge_deck=bridge_deck, bridge_post=bridge_post, bridge_rail=bridge_rail)
    for i, (n, fn) in enumerate(made.items()):
        if len(sys.argv) < 2 or n in sys.argv[1:]: k = Kit(40 + i); fn(k); k.write(os.path.join(OUT, n + '.glb'))
