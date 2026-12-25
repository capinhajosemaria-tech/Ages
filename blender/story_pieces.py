"""Things only the story needs (game/story/). Rafts are for the battle at the ford: they lie on the beach
and leave one by one. The bow points to -z; the people aboard are the game's own (battle/men.gd).
Run: python blender/story_pieces.py [name ...]  ->  game/assets/models/story/<name>.glb"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mesh_kit import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'models', 'story')
WET, OCHRE = (.80, .74, .68), (.80, .52, .20)


def raft(k):
    """Nine logs lashed to three cross poles, a mast with a sail of skins, a steering oar and what they could carry."""
    for i in range(9):
        x = (i - 4) * .40; a, b = -3.35 + k.r(-.22, .22) + .05 * abs(i - 4), 3.2 + k.r(-.2, .2)
        k.pole([V(x + k.r(-.03, .03), .1, a), V(x, .12 + k.r(-.02, .02), 0), V(x + k.r(-.03, .03), .1, b)], .205, .19, 8, tint=np.array(WET) * k.r(.9, 1.12))
    for z in (-2.4, .1, 2.5):
        k.pole([V(-1.95, .36, z + k.r(-.05, .05)), V(1.95, .36, z + k.r(-.05, .05))], .085, .075, 7, wob=.012)
        for i in range(9): k.lash(V((i - 4) * .40, .2, z), V(1, 0, 0), .245, 1 if i % 2 else 2)
    # A low rail to hold on to, with a shield hung on each side.
    for g in (-1, 1):
        for z in (-2.4, .1, 2.5): k.pole([V(g * 1.72, .2, z), V(g * 1.78, 1.02, z)], .05, .045, 6); k.lash(V(g * 1.76, .92, z), V(0, 1, 0), .075, 2)
        k.pole([V(g * 1.8, .94, -2.6), V(g * 1.76, .9, .1), V(g * 1.8, .95, 2.7)], .04, .038, 6)
    # Mast, stays and sail.
    k.pole([V(0, .1, -.55), V(.03, 4.35, -.6)], .1, .065, 8, wob=.01); k.lash(V(0, .42, -.55), V(0, 1, 0), .13, 4)
    k.pole([V(-1.5, 3.95, -.72), V(1.5, 4.0, -.72)], .055, .05, 7, wob=.01); k.lash(V(.02, 3.97, -.66), V(1, 0, .2), .1, 3)
    for x, z in ((-1.72, 1.9), (1.72, 1.9), (0, -3.1)): k.rope([V(.03, 4.2, -.6), V(x, .5, z)], .017)
    n, m = 9, 11; v, uv = [], []
    for i in range(m):
        for j in range(n):
            a, b = j / (n - 1) * 2 - 1, i / (m - 1)
            belly = .52 * math.sin(math.pi * (.12 + .80 * b)) * (1 - .55 * a * a); v.append(V(a * (1.38 - .10 * b), 3.93 - 2.35 * b - .05 * a * a * b, -.80 - belly)); uv.append((j / (n - 1), b))
    k.add('banner', v, uv, [t for i in range(m - 1) for j in range(n - 1) for t in ((i * n + j, i * n + j + n, i * n + j + 1), (i * n + j + 1, i * n + j + n, i * n + j + n + 1))], (.86, .74, .55))
    for a in (-1, 1): k.rope([V(a * 1.28, 1.58, -.98), V(a * 1.74, .92, .4)], .014)
    # Steering oar over the stern.
    k.pole([V(.35, 1.45, 2.3), V(-.1, -.25, 4.55)], .05, .045, 6); k.plank(V(-.16, -.42, 4.78), (.30, .05, .95), .2, np.array([[1, 0, 0], [0, math.cos(-.64), -math.sin(-.64)], [0, math.sin(-.64), math.cos(-.64)]])); k.pole([V(-.35, .3, 3.0), V(.1, .98, 3.02)], .05, seg=6); k.pole([V(.65, .3, 3.0), V(.2, .98, 3.02)], .05, seg=6); k.lash(V(.15, .9, 3.02), V(0, 0, 1), .1, 3)
    # What they could carry.
    k.basket((-1.15, .3, -1.55), .32, .5, OCHRE); k.basket((-.55, .3, -1.95), .26, .4); k.pot((1.2, .3, -1.7), .28, .55); k.pot((.72, .3, -2.05), .2, .4, CLAY_DARK)
    k.roll(V(.55, .5, -1.25), V(1.45, .5, -1.05), .17); k.roll(V(.62, .5, -.9), V(1.4, .5, -.72), .15, (.8, .7, .6)); k.roll(V(.75, .78, -1.08), V(1.35, .78, -.95), .14, (1, .9, .75))
    k.log_pile((-1.2, .3, 1.55), .9, .08, 2, 1.5)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for i, (n, fn) in enumerate(dict(raft=raft).items()):
        if len(sys.argv) < 2 or n in sys.argv[1:]: k = Kit(90 + i); fn(k); k.write(os.path.join(OUT, n + '.glb'))
