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
    k.pane(lambda x, y: V(.1 - x, .85 + y, z + .06), .95, 1.75); k.spot('window', (.1, 1.0, z + .6), 1.2); k.plank(V(.1 - .3, .85, z + .06), (.33, 1.7, .06)); k.plank(V(.1 - .52, .84, z + .34), (.05, 1.66, .5))
    for x in (-.45, .65): k.pole([V(x, -.2, z + .06), V(x, 1.82, z + .06)], .09)
    k.pole([V(-.65, 1.8, z + .1), V(.85, 1.82, z + .1)], .09)
    for x in (-w * .33, w * .36):
        k.pane(lambda a, b: V(x - a, h * .62 + b, z + .06), .55, .5); k.spot('window', (x, h * .62, z + .5), .5)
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
    # Weathered lashings, a skull over the door, a brand burning beside it, herbs under the eaves, stones at the foot.
    k.skull(V(.1, 2.02, z + .2), .55 if not stone else .9, math.pi); k.torch((1.05 if not stone else 1.35, 0, z + .5), 1.5 if not stone else 2.1, 1.0 if not stone else 1.35)
    for i in range(4): k.bundle(V(-w / 2 + .35 + i * .3, h - .12, z + .16), .34, (LEAF, (.66, .34, .16), (.42, .30, .58))[i % 3])
    for i in range(int(w * 2.2)): k.stone((-w / 2 + w * (i + .5) / int(w * 2.2), .04, -z - .12), k.r(.14, .22), np.array(DRY) * k.r(.85, 1.1), 0, .7, 'rock')
    for g in (-1, 1):
        for j in range(int(d * 1.6)): k.stone((g * (w / 2 + .16), .04, -d / 2 + d * (j + .5) / int(d * 1.6)), k.r(.14, .22), np.array(DRY) * k.r(.85, 1.1), 0, .7, 'rock')
    k.litter((0, 0, z + .8), w * .45, .5, int(w * 5)); k.spot('smoke', (w * .2, h + rise + .5, 0), .9 if not stone else 1.3)
    if stone:
        # The hall of a chief: banners either side of the door, a second brand, carved gable beams, benches.
        k.torch((-1.15, 0, z + .5), 2.1, 1.35)
        for x in (-2.35, 2.55):
            v = [V(x + (j / 3 - .5) * .8, h - .1 - i * .36 - (.22 if i == 5 and j in (1, 2) else 0), z + .2 + .03 * math.sin(i + j)) for i in range(6) for j in range(4)]
            k.add('banner', v, [(j / 3, i / 5) for i in range(6) for j in range(4)], [t for i in range(5) for j in range(3) for t in ((i * 4 + j, i * 4 + j + 4, i * 4 + j + 1), (i * 4 + j + 1, i * 4 + j + 4, i * 4 + j + 5))], (.62, .15, .12)); k.pole([V(x - .5, h - .08, z + .2), V(x + .5, h - .08, z + .2)], .04, seg=5)
        for g in (-1, 1): k.antlers(V(g * (w / 2 + .3), h + rise + .35, 0), 1.1, math.pi / 2)
        for x in (-3.4, 3.6): k.pole([V(x - .7, .2, z + .75), V(x + .7, .2, z + .8)], .17, .15, 9, 'bark')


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


RAMP = 5.0  # how deep a rampart is behind its outer edge (x = 0); men walk on it at y = 3.4


def rampart(k):
    """Three metres of a wall men stand on: the parapet along x = 0, the walk behind it (+x), 3.4 m up."""
    k.plank(V(RAMP / 2 - .3, 1.35, 0), (RAMP + .3, 3.9, 3.0), tint=(.27, .25, .22), mat='plain')
    courses(k, -.52, -1.5, 1.5, -.3, 4.4, -1); courses(k, RAMP - .1, -1.5, 1.5, -.3, 3.3, 1)
    x = .52
    while x < RAMP - .05:  # flagstones
        w = min(k.r(.75, 1.0), RAMP - x); z = -1.5
        while z < 1.45:
            d = min(k.r(.7, 1.15), 1.5 - z); d = 1.5 - z if 1.5 - z - d < .3 else d
            k.plank(V(x + w / 2, 3.33 + k.r(-.012, .012), z + d / 2), (w - .035, .14, d - .035), tint=np.array(FORT) * k.r(.86, 1.06) * V(1.04, 1, .93), mat='rock'); z += d
        x += w
    k.plank(V(-.05, 3.9, 0), (.95, 1.0, 3.0), tint=np.array(FORT) * .8, mat='rock'); k.plank(V(-.05, 4.44, 0), (1.1, .12, 3.0), tint=np.array(FORT) * .95, mat='rock')
    for z in (-1.05, .45): k.plank(V(-.12, 4.76, z), (.72, .6, .85), tint=np.array(FORT) * k.r(.9, 1.1), mat='rock'); k.plank(V(-.12, 5.09, z), (.82, .11, .94), tint=np.array(FORT) * .85, mat='rock')


def wall_torch(k):
    """A brand in an iron ring, for the yard side of a wall (it stands out towards +x)."""
    k.plank(V(.04, -.25, 0), (.08, .5, .16), tint=(.2, .19, .19), mat='plain'); k.pole([V(.05, -.35, 0), V(.32, .05, 0)], .045, seg=6); k.lathe((.32, 0, 0), [(.05, 0), (.11, .1), (.12, .24), (0, .26)], 7, 'plain', (.2, .19, .19))
    k.flame((.32, .16, 0), .1, .46, 5); k.spot('torch', (.6, .5, 0), 1.2)


def wall_banner(k):
    """A long red banner with a pale sun, hung down the outside of a wall (towards -x)."""
    n, m = 9, 5; at = lambda a, b: V(-.1 - .05 * math.sin(b * 5 + a * 2) * b, -2.35 * b - (.28 * (1 - abs(2 * a - 1)) if b == 1 else 0), (a - .5) * 1.15); v, t, f = [], [], []
    for i in range(n):
        for j in range(m): v.append(at(j / (m - 1), i / (n - 1))); t.append(np.array((.60, .14, .11)) * (1.0 if 0 < j < m - 1 else .72))
    for i in range(n - 1):
        for j in range(m - 1): q = i * m + j; f += [(q, q + m, q + 1), (q + 1, q + m, q + m + 1)]
    k.add('banner', v, [(j / (m - 1), i / (n - 1)) for i in range(n) for j in range(m)], f, np.array(t)); k.pole([V(-.1, .02, -.7), V(-.1, .02, .7)], .05, seg=6)


def standard(k):
    """What a group carries: a cloth in its army's colour (the game dyes it) under a skull and feathers."""
    k.pole([V(0, -.3, 0), V(0, 3.62, 0)], .045, .036, 7, wob=.008); k.pole([V(-.56, 3.3, -.05), V(.56, 3.32, -.05)], .032, seg=6); k.lash(V(0, 3.3, 0), V(0, 1, 0), .055, 3); k.lash(V(0, 1.25, 0), V(0, 1, 0), .05, 5)
    n, m = 9, 7; v, uv, f, t = [], [], [], []
    for i in range(n):
        y = i / (n - 1)
        for j in range(m):
            x = j / (m - 1); v.append(V(-.47 + .94 * x * (1 - .06 * y) + .03 * y, 3.29 - y * 1.12 - (.24 * abs(2 * x - 1) if i == n - 1 else 0), -.09)); uv.append((x, y)); t.append(WHITE)
    for i in range(n - 1):
        for j in range(m - 1): q = i * m + j; f += [(q, q + m, q + 1), (q + 1, q + m, q + m + 1)]
    k.add('banner', v, uv, f, np.array(t)); k.skull(V(0, 3.66, -.03), .42, 0)
    for g in (-1, 1):
        for i in range(3): k.feather(V(g * (.56 - .05 * i), 3.28, -.05), V(g * (.25 - .16 * i), -1, 0), .4)
    for i in range(3): k.ring(V(0, 0, 0), .05, 2.0 + i * .5, .014, 8, 'plain', 0)


def rampart_kerb(k):
    """A metre of the low edge that keeps men from stepping off the walk."""
    k.plank(V(0, .1, 0), (.34, .32, .97), tint=np.array(FORT) * k.r(.9, 1.05), mat='rock')


def rampart_end(k):
    """The wall across the end of a rampart, beside the gate (5.6 m along z)."""
    k.plank(V(0, 2.0, 0), (.4, 4.6, 5.6), tint=(.27, .25, .22), mat='plain')
    for g in (-1, 1): courses(k, g * .2, -2.8, 2.8, -.3, 4.3, g)
    for i in range(10): k.plank(V(0, -.07 + i * .46, 2.76), (.64, .43, .26), tint=np.array(FORT) * k.r(.86, 1.08), mat='rock')  # corner stones
    k.plank(V(0, 4.36, 0), (.75, .14, 5.9), tint=FORT, mat='rock')


def stairs(k):
    """Stone stairs from the walk (x = 0, y = 3.4) down to the yard (x = 7), 2.8 m wide."""
    n = 14
    for i in range(n):
        y = 3.4 * (1 - (i + 1) / n) + .12
        for z, w in ((-.72, 1.36), (.68, 1.44)): k.plank(V(7 * (i + .5) / n, y - .16, z), (7 / n + .05, .34, w - .02), tint=np.array(FORT) * k.r(.88, 1.08) * V(1.04, 1, .93), mat='rock')
    for g in (-1, 1):
        for i in range(7):
            top = 3.4 * (1 - i / 7) + .2; k.plank(V(i + .5, top / 2 - .25, g * 1.62), (.98, top + .5, .42), tint=np.array(FORT) * k.r(.84, 1.02), mat='rock')
            k.plank(V(i + .5, top + .03, g * 1.62), (1.02, .1, .5), tint=np.array(FORT) * k.r(.92, 1.08), mat='rock')


def gate_frame(k):
    """Two stone posts and the arch-beam of a gate, five metres wide."""
    for g in (-1, 1): k.plank(V(0, 1.8, g * 2.62), (1.7, 4.2, .5), tint=np.array(FORT) * .95, mat='rock')
    k.plank(V(0, 4.15, 0), (1.8, .7, 5.7), tint=np.array(FORT) * .9, mat='rock')
    for i in range(4): k.plank(V(0, 4.8, -2.1 + i * 1.4), (1.5, .62, .8), tint=np.array(FORT) * k.r(.9, 1.1), mat='rock')
    for x in (-1, 1):
        # Brands in iron rings on both faces of the gate.
        for g in (-1, 1): q = V(x * 1.12, 2.75, g * 2.62); k.pole([q - V(x * .2, .3, 0), q], .045, seg=6); k.lathe(q - V(0, .06, 0), [(.05, 0), (.12, .12), (.13, .28), (0, .3)], 7, 'plain', (.2, .19, .19)); k.flame(q + V(0, .2, 0), .11, .5, 5); k.spot('torch', q + V(x * .35, .5, 0), 1.3)
    k.skull(V(-1.05, 4.15, 0), 1.3, math.pi / 2); k.skull(V(1.05, 4.15, 0), 1.3, -math.pi / 2)


def gate_leaf(k):
    """One leaf of a gate, oak bound with iron; it hangs at z = 0 and reaches to z = 2.4."""
    for i in range(6): k.plank(V(k.r(-.02, .02), 1.85, .22 + i * .4), (.28, 3.7 + k.r(-.05, .05), .385), tint=(.75, .68, .62))
    for y in (.6, 1.8, 3.0):
        for x in (-.18, .18): k.plank(V(x, y, 1.22), (.07, .2, 2.3), tint=(.2, .2, .22), mat='plain')
        for i in range(5):
            for x in (-.22, .22): k.stone((x, y, .3 + i * .45), .05, (.32, .32, .34), 0, 1)


def ram(k):
    """The house of a battering ram: a frame on log wheels under a roof of hides. It rolls to -z; its
    crew walks inside. The beam that swings in it is ram_beam."""
    for x in (-1.2, 1.2):
        k.pole([V(x, .42, -2.3), V(x, .42, 2.3)], .11, .1, 8, wob=.012); k.pole([V(x, 1.75, -2.45), V(x, 1.75, 2.45)], .09, .085, 8, wob=.015)
        for z in (-1.9, 0, 1.9): k.pole([V(x, .3, z), V(x, 1.85, z)], .085, .075); k.lash(V(x, 1.75, z), V(0, 0, 1), .12, 3); k.lash(V(x, .44, z), V(0, 0, 1), .14, 2)
        for z in (-1.45, 1.45):
            s = 1 if x > 0 else -1
            k.pole([V(x + s * .12, .42, z), V(x + s * .32, .42, z)], .42, seg=14, tint=(.8, .72, .64)); k.pole([V(x + s * .3, .42, z), V(x + s * .42, .42, z)], .1, seg=7)
    for z in (-1.9, 0, 1.9):
        for g in (-1, 1): k.pole([V(g * 1.32, 1.62, z), V(-g * .12, 2.72, z)], .075, seg=6)
        k.pole([V(-1.25, 1.75, z), V(1.25, 1.75, z)], .07, seg=6); k.lash(V(0, 2.62, z), V(0, 0, 1), .12, 3)
    k.pole([V(0, 2.66, -2.6), V(0, 2.68, 2.6)], .085, .08, 8, wob=.012)
    # Hides over the roof, each sagging a little, laid like great scales.
    for g in (-1, 1):
        for row, (d0, d1) in enumerate(((.42, 1.12), (-.04, .6))):
            for i in range(4):
                z0 = -2.5 + i * 1.24 + (.12 if row else 0); z1 = z0 + 1.36; n = 5; v, uv, t = [], [], []; tone = np.array((1.0, .92, .84)) * k.r(.72, 1.1)
                for a in range(n + 1):
                    for b in range(n + 1):
                        d = d0 + (d1 - d0) * b / n; z = z0 + (z1 - z0) * a / n
                        edge = .05 * math.sin(a * 2.1 + i * 1.7 + row) if b == n else 0
                        p = V(g * (.02 + 1.55 * (d + edge)), 2.78 - 1.32 * (d + edge) + .05 * (2 - row) * .6 - .07 * math.sin(math.pi * a / n) * math.sin(math.pi * b / n), z)
                        v.append(p); uv.append((a / n * .9 + k.r(0, .02), b / n * .9)); t.append(tone * (.8 + .2 * b / n))
                f = [q for a in range(n) for b in range(n) for q in ((a * (n + 1) + b, (a + 1) * (n + 1) + b, a * (n + 1) + b + 1), (a * (n + 1) + b + 1, (a + 1) * (n + 1) + b, (a + 1) * (n + 1) + b + 1))]
                k.add('hide', v, uv, f, np.array(t), V(0, .5, 0))
    for x, z, y in ((-.55, -2.52, 2.3), (.55, -2.52, 2.3)): k.rope([V(0, 2.66, z), V(x, y, z - .02), V(x * 1.9, y - .55, z)], .035)
    k.skull(V(0, 2.75, -2.62), 1.25, 0)


def ram_beam(k):
    """The swinging beam: a whole trunk with a head of bronze, hung on ropes. It strikes towards -z."""
    k.pole([V(0, 1.15, -2.5), V(0, 1.15, 2.2)], .27, .22, 12, wob=.012, tint=(.8, .72, .66))
    k.pole([V(0, 1.15, -2.42), V(0, 1.15, -2.78)], .33, .3, 12, mat='plain', tint=(.66, .47, .22), ends=True); k.pole([V(0, 1.15, -2.76), V(0, 1.15, -3.02)], .26, .16, 10, mat='plain', tint=(.74, .54, .27), ends=True)
    for g in (-1, 1): k.pole([V(g * .2, 1.3, -2.6), V(g * .42, 1.42, -2.5), V(g * .5, 1.25, -2.36), V(g * .42, 1.08, -2.42)], .09, .045, 7, mat='plain', tint=(.70, .5, .24), ends=False)
    for z in (-1.75, -.6, .6, 1.75): k.lash(V(0, 1.15, z), V(0, 0, 1), .27, 4)
    for z in (-1.7, 1.7):
        for g in (-1, 1): k.rope([V(g * .2, 1.3, z), V(g * .1, 2.6, z)], .035)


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
    for i in range(4): a = TAU * i / 4 + .4; o = V(math.cos(a), 0, math.sin(a)); t = V(-o[2], 0, o[0]); k.pane(lambda x, y: o * 3.3 + t * x + V(0, 3.9 + y, 0), .2, 1.05)
    # A basket of fire on the roof, and a ring of beams under the edge.
    k.lathe((1.3, 6.95, 0), [(.12, 0), (.08, .5), (.34, .75), (.4, 1.0), (.3, .95), (0, .85)], 9, 'plain', (.2, .19, .19)); k.flame((1.3, 7.85, 0), .28, .9, 7); k.spot('fire', (1.3, 8.6, 0), 1.3); k.spot('smoke', (1.3, 8.9, 0), .8)
    for i in range(16): a = TAU * (i + .5) / 16; k.pole([V(math.cos(a) * 2.7, 6.62, math.sin(a) * 2.7), V(math.cos(a) * 3.42, 6.72, math.sin(a) * 3.42)], .09, seg=6)
    b = V(0, 6.9, 0); k.pole([b, b + V(0, 3.6, 0)], .09, .06)
    v = [b + V(j * .4, 3.4 - i * .3 - .05 * j, .1 * math.sin(j + i * .5)) for i in range(5) for j in range(5)]
    k.add('banner', v, [(i / 4, j / 4) for i in range(5) for j in range(5)], [t for i in range(4) for j in range(4) for t in ((i * 5 + j, i * 5 + j + 5, i * 5 + j + 1), (i * 5 + j + 1, i * 5 + j + 5, i * 5 + j + 6))], (.62, .15, .12))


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
        rampart=rampart, rampart_kerb=rampart_kerb, wall_torch=wall_torch, wall_banner=wall_banner, rampart_end=rampart_end, stairs=stairs,
        gate_frame=gate_frame, gate_leaf=gate_leaf, ram=ram, ram_beam=ram_beam, tower=tower, standard=standard, bridge_deck=bridge_deck, bridge_post=bridge_post, bridge_rail=bridge_rail)
    for i, (n, fn) in enumerate(made.items()):
        if len(sys.argv) < 2 or n in sys.argv[1:]: k = Kit(40 + i); fn(k); k.write(os.path.join(OUT, n + '.glb'))
