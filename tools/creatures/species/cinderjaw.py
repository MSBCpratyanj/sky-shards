"""Cinderjaw, the Walking Forge: an ape on its knuckles that carries a basalt causeway like a tortoise carries its shell.
Six-sided columns stand on its back around a crater; two doors of iron close the furnace in its chest.
A boss: no saddle. About 6 m tall. Own meshes: weak (the fire in the chest), seams, crater, eyes, plate1..plate4 (armour that
breaks off: left and right shoulder, left and right brow of the shell), cracks2, cracks3."""
from sculpt import *
from rimehorn import giant, solid, bent, shard, rift

COAL, BASALT, STONE, PALE, ASH = '#2a2028', '#4b3a44', '#74606a', '#a08a88', '#e2cbb0'
HIDE0, HIDE1, HIDE2 = '#4a2530', '#7c3f3a', '#b56a4c'
LAVA, HOT, EMBER = '#ff7a1c', '#ffd676', '#c93a16'
TOP = V(0, -.55, 4.05)          # middle of the shell


def rocky(tone=1.0, ash=.75):
    """Stone lit from above, with ash on what lies flat."""
    return lambda v, n: np.clip(mix(mix(mix(COAL, BASALT, smooth(-.8, -.1, n[:, 2])), STONE, smooth(-.1, .75, n[:, 2])), ASH, ash * smooth(.72, 1.0, n[:, 2])) * tone, 0, 1)

def column(at, way, length, radius, seed, bevel=.035):
    """A six-sided basalt column with a tilted head. M.t 0..1 along it."""
    r = np.random.default_rng(seed); tilt = r.uniform(-.25, .25, 2); p = []
    for i in range(6):
        a = i * math.pi / 3 + r.uniform(-.10, .10); q = radius * r.uniform(.93, 1.05); x, y = math.cos(a) * q, math.sin(a) * q; p += [(x, y, 0), (x, y, length + x * tilt[0] + y * tilt[1])]
    m = hull(p, bevel); t = np.clip(m.v[:, 2] / length, 0, 1); m = m.at(frame(at, way, (.3, 1, .2))); m.t = t; return m


def build(k):
    giant(k, 2.6)
    PAINT['iron'] = dict(PAINT['slate'], cell=1.2, line=.0, facet=.02, mottle=.20, stroke=.14, edge=1.1, width=.035, rough=.50, metal=.35); kit.PAINTED['iron'] = sculpt_make('iron')
    k.guide = dict(size=(720, 600), turn=38, high=5, at=(0, .45, 2.75), wide=8.4, lens=110)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -1.45, 2.35), 'root', (0, -.4, 2.9)); k.bone('chest', (0, .15, 3.05), 'body', (0, 1.25, 3.35))
    k.bone('neck1', (0, 1.55, 3.35), 'chest'); k.bone('head', (0, 2.05, 3.40), 'neck1', (0, 3.2, 3.2)); k.bone('jaw', (0, 2.20, 3.00), 'head', (0, 3.25, 2.55)); k.bone('eye_l', (-.42, 2.95, 3.62), 'head')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-1.62, 1.05, 3.45), (-2.18, .78, 1.95), (-1.98, 1.42, .62), (-1.95, 1.95, .35)], 'chest')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.98, -1.70, 2.10), (-1.35, -1.02, 1.30), (-1.35, -1.55, .38), (-1.35, -.95, .12)], 'body')
    k.bone('gate_l', (-.72, 1.72, 2.55), 'chest', (0, 1.95, 2.55)); k.bone('shell', TOP, 'chest', TOP + V(0, 0, .8))

    # Body: one piece of heavy muscle ------------------------------------------------------------------
    c = Clay(.05)
    c.ball((0, -1.35, 2.35), (1.20, 1.10, 1.05)); c.ball((0, .05, 2.95), (1.55, 1.60, 1.30), .3); c.ball((0, .95, 3.05), (1.35, .92, 1.12), .25); c.limb([(0, 1.0, 3.35), (0, 1.7, 3.45), (0, 2.25, 3.45)], [1.0, .78, .62], .25)
    c.ball((-.64, 1.52, 3.05), (.66, .50, .52), .12); c.ball((-1.62, 1.02, 3.42), (.88, .86, .84), .16)
    c.limb([(-1.62, 1.02, 3.35), (-2.04, .84, 2.60), (-2.18, .80, 2.00), (-2.12, 1.05, 1.42), (-2.00, 1.36, .75)], [.76, .62, .55, .66, .58], .14, 'arm'); c.ball((-1.96, 1.24, 2.62), (.40, .42, .52), .12, tag='arm')
    c.ball((-1.02, -1.50, 2.00), (.68, .84, .82), .15); c.limb([(-.95, -1.60, 2.10), (-1.32, -1.12, 1.50), (-1.36, -1.12, 1.15), (-1.35, -1.45, .70), (-1.35, -1.50, .25)], [.78, .60, .50, .40, .36], .12, 'leg')
    body = c.mesh(6500); limbs = [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']
    k.add(body, lambda v, n: mix(mix(HIDE0, HIDE1, smooth(-.7, .3, n[:, 2] + .3 * n[:, 1])), HIDE2, .75 * smooth(.2, 1.0, n[:, 2] + .35 * n[:, 1])), 'hide', ['body', 'chest', 'neck1'] + limbs, fit=True, smooth=True)
    skin_of(k, body)

    # The shell: fire below, columns above -------------------------------------------------------------
    dome = ball(TOP - V(0, 0, .55), (2.05, 2.35, 1.16), 3); dome.v[:, 2] = np.maximum(dome.v[:, 2], TOP[2] - .95)
    k.add(dome, LAVA, 'magma', 'shell', smooth=True, glow=.95, group='seams')
    r = np.random.default_rng(4); step = .62; n_ = 0
    for i in range(-5, 6):
        for j in range(-5, 6):
            x, y = (i + .5 * (j % 2)) * step, j * step * .87; q = math.hypot(x / 2.05, y / 2.35)
            if q > 1.0: continue
            crater = math.hypot(x, y + .1)
            if crater < .58: continue
            z = 1.16 * math.sqrt(max(0, 1 - q * q)); way = unit(V(x * .34, y * .28, 1.05 - .35 * q)); base = TOP + V(x, y, -.55 + z * .82 - .32); n_ += 1
            tall = .66 + r.uniform(-.14, .18) + .72 * math.exp(-((crater - .95) / .42) ** 2) + .15 * math.exp(-((y - 1.2) / .8) ** 2); m = column(base, way, tall, step * .525 * r.uniform(.93, 1.0), n_, .035); tone = r.uniform(.80, 1.22)
            head = mix(ASH, '#f0b64a', float(np.clip(1.6 - crater * 1.1, 0, .85)) * r.uniform(.4, 1)); col = mix(EMBER, mix(BASALT, STONE, r.uniform(0, .7)), smooth(.22, .52, m.t))
            k.add(m, lambda v, n, m=m, col=col, head=head, tone=tone: np.clip(mix(mix(col, PALE, .55 * smooth(.62, .98, m.t)), head, .85 * smooth(.72, .97, n[:, 2]) * (m.t > .8)) * tone, 0, 1), 'slate', 'shell', smooth=False)
    k.add(tube([TOP + V(0, -.1, .05), TOP + V(0, -.1, .58)], [.66, .58], 12, 3), HOT, 'magma', 'shell', smooth=True, glow=1.0, group='crater')
    for i in range(6): a = i * 2.4; k.add(rock(TOP + V(math.cos(a) * .15 * i ** .7, -.1 + math.sin(a) * .15 * i ** .7, .59), (.17, .14, .06), i, 9, .015), COAL, 'slate', 'shell', smooth=False)
    for i in range(14):                                                                               # rim of broad slabs, like eaves
        a = (i + .5) * 2 * math.pi / 14; d = V(math.sin(a) * 2.02, math.cos(a) * 2.34, 0)
        if abs(math.sin(a)) < .4 and math.cos(a) > 0: continue
        k.add(shard(TOP + d * .84 + V(0, 0, -.42), unit(d + V(0, 0, -1.3)), unit(d + V(0, 0, 1.0)), 1.25 * r.uniform(.92, 1.1), 1.10, .42, 300 + i, .05, .9, .45), rocky(r.uniform(.85, 1.15)), 'slate', 'shell', smooth=False)

    # Arms: sleeves of stone, and fists like anvils ------------------------------------------------------
    def slab(at, out, size, thick, seed, bone, group=None, down=(0, .1, -1), crack=False):
        m = slate(at, out, down, size, thick * 1.12, seed, 7, .25, .045, .16); q = np.random.default_rng(seed); t = q.uniform(.82, 1.22); warm = q.uniform(0, .55) ** 1.5
        k.add(m, lambda v, n: np.clip(mix(mix(mix(rocky(1, .6)(v, n), '#a87a5c', warm), PALE, .35 * np.maximum(m.t, 0)), COAL, .6 * (m.t < 0)) * t, 0, 1), 'slate', bone, group=group, smooth=False)
        if crack:                                                                                         # fire shines through it
            fr = frame(at, out, down); P = lambda x, y: (fr @ np.array([x * size[0], y * size[1], thick, 1]))[:3]
            rift(k, [P(-.62, -.80), P(-.12, -.22), P(.10, .10), P(.02, .86)], .075, group or 'seams', bone, seed, m, LAVA, .012, 9, .05); rift(k, [P(.06, .02), P(.44, -.14), P(.88, -.42)], .055, group or 'seams', bone, seed + 1, m, LAVA, .012, 6, .04)
    for sx, s in ((-1, 'l'), (1, 'r')):
        A, B, C = (f'leg1_{s}_{p}' for p in 'abc'); X = V(sx, 1, 1); G = 'plate%d' % (1 if sx < 0 else 2)
        for i, (at, out, size) in enumerate((((2.70, .84, 1.72), (1, -.10, .20), (.56, .62)), ((2.36, 1.62, 1.55), (.40, 1, .15), (.50, .60)), ((1.56, 1.40, 1.40), (-.8, .7, .1), (.40, .52)), ((2.36, .44, 1.45), (.4, -1, .1), (.50, .58)), ((2.62, 1.28, 1.20), (1, .55, -.1), (.36, .40)))): slab(V(at) * X, V(out) * X, size, .34, 400 + i, B, crack=i == 1)
        k.add(shard(V(2.35, .50, 1.80) * X, V(.25, -.75, .75) * X, V(.5, -.7, -.2) * X, .95, .50, .34, 415, .04, 1, .15), rocky(.95), 'slate', B, smooth=False)      # elbow
        for i, (at, out, size, t) in enumerate((((2.02, 1.00, 4.12), (.62, .10, 1), (.80, .74), .50), ((2.56, 1.02, 3.42), (1, .15, .30), (.74, .62), .44), ((1.92, 1.80, 3.55), (.40, 1, .45), (.62, .60), .38), ((2.10, .22, 3.62), (.65, -.9, .5), (.60, .58), .38))): slab(V(at) * X, V(out) * X, size, t, 430 + i, A, G, crack=i in (1, 2))
        for i, (x, y, L, q) in enumerate(((1.86, .72, .98, .27), (2.26, .98, .78, .24), (1.98, 1.24, .66, .22), (2.42, .60, .52, .19))): k.add(column(V(x, y, 4.05 - .30 * (x - 1.86)) * X, V(.35 + .3 * (x - 1.86), -.12, 1) * X, L, q, 460 + i, .03), rocky(1.05), 'slate', A, smooth=False, group=G)
        f = V(1.98, 1.50, .55) * X                                                                      # the fist
        k.add(hull([(x * .74 + f[0], y * .72 + f[1] + .06, z + f[2]) for x, y, z in ((-.7, -.9, .46), (.7, -.9, .46), (-.9, .6, .52), (.9, .6, .52), (-1, -.8, -.18), (1, -.8, -.18), (-1, .9, -.05), (1, .9, -.05), (-.8, -.7, -.52), (.8, -.7, -.52), (-.85, .75, -.52), (.85, .75, -.52))], .07), rocky(.8, .3), 'slate', C, smooth=False)
        for i in range(4):
            x = (i - 1.5) * .40; h = (.02, .08, .06, -.02)[i]; w = .185
            m = hull([(f[0] + x + a * w, f[1] + .06 + b, f[2] + q) for a in (-1, 1) for b, q in ((.15, .44 + h), (.66, .46 + h), (.98, .24 + h), (1.06, -.12), (.90, -.53), (.15, -.53))], .055); k.add(m, rocky((1.1, .95, 1.05, .9)[i], .6), 'slate', C, smooth=False)
        k.add(hull([(f[0] - sx * (.70 + a * .20), f[1] + b, f[2] + q) for a in (-1, 1) for b, q in ((-.1, .16), (.55, .20), (.80, -.10), (.70, -.42), (0, -.44))], .05), rocky(1.0, .5), 'slate', C, smooth=False)   # thumb
        for i in range(3): x = (i - 1) * .40; k.add(box((f[0] + x, f[1] + .64, f[2] + .02), (.045, .30, .36), .01), LAVA, 'magma', C, glow=.95, group='seams')
        rw = np.random.default_rng(80 + sx); aa = np.linspace(0, 2 * math.pi, 22)                         # molten wrist, uneven like a weld
        k.add(tube([(f[0] + math.cos(a) * .60 * q, f[1] - .10 + math.sin(a) * .56 * q, f[2] + .58 + dz) for a, q, dz in zip(aa, np.r_[rw.uniform(.94, 1.08, 21), 1], np.r_[rw.uniform(-.035, .035, 21), 0])], list(rw.uniform(.10, .145, 22)), 7, 40), LAVA, 'magma', C, smooth=True, glow=.9, group='seams')
        for i in range(3):                                                                              # feet
            k.add(hull([(sx * 1.35 + (i - 1) * .35 + a * .18, -1.42 + b, q) for a, b, q in ((-1, 0, 0), (1, 0, 0), (-1, .66, 0), (1, .66, 0), (-.7, .80, .12), (.7, .80, .12), (-.9, 0, .52), (.9, 0, .52), (-.8, .50, .38), (.8, .50, .38))], .045), rocky((.95, 1.1, 1.0)[i], .5), 'slate', f'leg2_{s}_c', smooth=False)
        for i, (at, out, size) in enumerate((((1.86, -1.06, 1.42), (1, .3, .25), (.46, .50)), ((1.38, -.60, 1.32), (.1, 1, .30), (.46, .48)), ((1.80, -1.50, .92), (1, -.3, .1), (.38, .36)))): slab(V(at) * X, V(out) * X, size, .30, 480 + i, f'leg2_{s}_b')

    # Head: a heavy brow, a beak of stone, and a lower jaw like a coal shovel --------------------------------
    h = Clay(.04)
    h.ball((0, 2.45, 3.52), (.74, .74, .62)); h.ball((0, 3.02, 3.34), (.54, .50, .36), .15); h.ball((-.46, 2.80, 3.22), (.28, .46, .32), .12); h.ball((-.30, 2.95, 3.86), (.34, .28, .18), .10); h.ball((-.34, 3.34, 3.62), (.19, .20, .12), .06, cut=True)
    head = h.mesh(2600)
    k.add(head, lambda v, n: mix(mix(HIDE0, HIDE1, smooth(-.6, .5, n[:, 2] + .3 * n[:, 1])), HIDE2, .7 * smooth(.4, 1.1, n[:, 2] + .4 * n[:, 1])), 'hide', 'head', smooth=True)
    beak = hull([(0, 2.98, 3.84), (-.17, 3.06, 3.76), (.17, 3.06, 3.76), (-.42, 3.18, 3.44), (.42, 3.18, 3.44), (-.54, 3.02, 3.12), (.54, 3.02, 3.12), (-.22, 3.56, 3.52), (.22, 3.56, 3.52), (-.36, 3.60, 3.12), (.36, 3.60, 3.12), (-.10, 3.80, 3.34), (.10, 3.80, 3.34), (0, 3.80, 2.90)], .05)
    k.add(beak, lambda v, n: mix(mix(BASALT, PALE, smooth(-.4, .7, n[:, 2])), ASH, .6 * smooth(.65, 1, n[:, 2])), 'slate', 'head', smooth=False)
    keep = skin_of(k, head)
    for sx in (-1, 1):
        k.add(hull([(sx * (.17 + a * .07) , 3.69 + b * .05, 3.40 + q * .02 + a * .03) for a in (-1, 1) for b in (-1, 1) for q in (-1, 1)], .008), LAVA, 'magma', 'head', glow=.9, group='seams')                                    # nostrils
        k.add(shard(V(sx * .66, 2.62, 4.02), V(-sx * .50, 1, -.36), V(sx * .18, .22, 1), 1.12, .58, .32, 500, .04, 1, .28), rocky(1.05, .7), 'slate', 'head', smooth=False)                 # brows
        k.add(shard(V(sx * .74, 2.55, 3.30), V(-sx * .16, 1, -.02), V(sx, .25, .35), .98, .46, .24, 503, .035, 1, .3), rocky(.95, .5), 'slate', 'head', smooth=False)                      # cheekbones
        k.add(shard(V(sx * .22, 2.60, 4.12), V(sx * .10, -1, .10), V(sx * .3, .1, 1), 1.0, .54, .30, 506, .04, 1, .35), rocky(.9, .7), 'slate', 'head', smooth=False)                       # crown
        for i, (y, z, L, q) in enumerate(((2.72, 3.86, .92, .185), (2.46, 3.80, 1.18, .20), (2.22, 3.62, .86, .18))): k.add(column(V(sx * (.52 + .06 * i), y, z), V(sx * (.72 + .1 * i), -.62, .70 - .15 * i), L, q, 520 + i, .03), rocky(1.05, .75), 'slate', 'head', smooth=False)   # horns
        for i in range(3): x = .19 + .13 * i; y = 3.56 - .17 * i; k.add(bent([(sx * x, y, 3.14), (sx * x, y + .03, 2.95), (sx * x, y + .02, 2.80 + .03 * i)], [.085, .07, .008], 5, 4, 1, (0, 1, 0), .05, i), '#e3cfae', 'horn2', 'head', smooth=False)
    p, n = k.on_body((-.335, 5, 3.62), (0, -1, 0), .02); e = p; o = unit((-.35, .93, .10)); k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1); fr = frame(e, o, (.38, 0, 1))
    k.add(orb((0, 0, 0), (.185, .100, .08), 14, 8).at(fr), lambda v, n: mix('#ff8a1e', '#ffe08a', smooth(-.08, .06, (v - e) @ fr[:3, 1])), 'eye', 'eye_l', glow=1.0, mirror=True, group='eyes')
    k.add(orb((.02, -.01, .055), (.042, .082, .030), 8, 6).at(fr), '#2a0804', 'eye', 'eye_l', mirror=True, group='eyes')
    skin_of(k, body)
    jaw = hull([(-.60, 2.25, 3.02), (.60, 2.25, 3.02), (-.50, 2.25, 2.60), (.50, 2.25, 2.60), (-.72, 2.95, 2.94), (.72, 2.95, 2.94), (-.64, 3.42, 2.95), (.64, 3.42, 2.95), (-.40, 3.76, 2.90), (.40, 3.76, 2.90), (-.42, 3.58, 2.44), (.42, 3.58, 2.44), (-.50, 2.75, 2.32), (.50, 2.75, 2.32), (-.60, 3.35, 2.54), (.60, 3.35, 2.54)], .06)
    k.add(jaw, rocky(1.0, .25), 'slate', 'jaw', smooth=False)
    k.add(shard(V(0, 3.62, 2.98), V(0, -.35, -1), (0, 1, -.1), .74, .60, .22, 530, .035, 1, .35), rocky(1.1, .5), 'slate', 'jaw', smooth=False)                                               # chin
    for sx in (-1, 1): k.add(shard(V(sx * .70, 2.36, 2.76), V(0, 1, .10), (sx, 0, -.1), 1.12, .46, .18, 533, .03, 1, .3), rocky(.9, .4), 'slate', 'jaw', smooth=False)
    k.add(box((0, 2.90, 2.955), (.48, .60, .045), .02), HOT, 'magma', 'jaw', glow=1.0, group='seams')
    k.add(orb((0, 2.42, 3.06), (.46, .40, .24), 10, 7), LAVA, 'magma', 'head', smooth=True, glow=1.0, group='seams')
    for sx in (-1, 1):
        for i, (x, y, L, q) in enumerate(((.54, 3.46, .74, .17), (.62, 3.16, .36, .12), (.62, 2.88, .30, .11), (.28, 3.66, .32, .11), (.09, 3.70, .26, .09))):
            m = bent([(sx * x, y, 2.86), (sx * x * 1.08, y + .06, 2.90 + L * .5), (sx * x * .98, y + .05, 2.92 + L)], [q, q * .8, .01], 6, 5, 1, (0, 1, 0), .06, i); k.add(m, mix(mix('#8d7468', '#e3cfae', smooth(0, .45, m.t)), '#fff1d4', smooth(.6, 1, m.t)), 'horn2', 'jaw', smooth=False)

    # The furnace in its chest ----------------------------------------------------------------------------
    p, n = k.on_body((0, 6, 2.55), (0, -1, 0), 0); c = p + V(0, -.02, 0)
    for i in range(8):                                                                                    # its frame, forged of eight pieces
        a = 2 * math.pi * (i + .5) / 8; d, t = V(math.sin(a), 0, math.cos(a)), V(math.cos(a), 0, -math.sin(a)); k.add(hull([c + d * q + t * s * q * .43 + V(0, y, 0) for q in (.66, .96) for s in (-.92, .92) for y in (-.15, .20 if q < .9 else .12)], .035), lambda v, n: mix('#57464c', '#a88468', smooth(-.2, .9, n[:, 2] + .4 * n[:, 1])), 'iron', 'chest', smooth=False)
        k.add(orb(c + d * .81 + V(0, .17, 0), (.055, .05, .055), 6, 5), '#d2a25a', 'iron', 'chest', smooth=True)
    k.add(orb(c, (.62, .20, .62), 14, 8), LAVA, 'magma', 'chest', smooth=True, glow=1.0, group='weak')
    for i, (x, z, L, q) in enumerate(((0, 0, .62, .19), (.27, .13, .46, .14), (-.26, .17, .48, .14), (.12, -.29, .44, .14), (-.20, -.21, .42, .13))): gemstone(k, c + V(x, .02, z), V(x * .7, 1, z * .7), L, q, '#ffb03a', 'chest', 1.6, i, '#fff0b8', group='weak')
    for sx, b in ((-1, 'gate_l'), (1, 'gate_r')):
        k.bones[b]['at'] = V(sx * .74, c[1] + .16, c[2]); iron = lambda v, n: mix('#4e3f48', '#94767a', smooth(-.5, .9, n[:, 2] + .5 * n[:, 1])); y0, y1 = c[1] + .22, c[1] + .40
        k.add(hull([(sx * x, y, c[2] + z) for x, z in ((.012, .70), (.34, .70), (.70, .36), (.70, -.36), (.34, -.70), (.012, -.70)) for y in (y0, y1)], .035), iron, 'iron', b, smooth=False)
        k.add(hull([(sx * x, y, c[2] + z) for x, z in ((.012, .66), (.13, .66), (.13, -.66), (.012, -.66)) for y in (y1 - .02, y1 + .07)], .02), '#a07a58', 'iron', b, smooth=False)      # the bar where they meet
        for z in (-.36, -.12, .12, .36): k.add(box((sx * .38, y1 + .004, c[2] + z), (.19, .02, .045), .01), LAVA, 'magma', b, glow=.95, group='seams'); k.add(hull([(sx * (.38 + a * .22), y1 + q, c[2] + z + w) for a in (-1, 1) for q, w in ((0, .045), (.075, .06), (0, .10))], .01), iron, 'iron', b, smooth=False)
        for z in (-.42, .42): k.add(box((sx * .76, c[1] + .27, c[2] + z), (.12, .14, .15), .035, segments=1), '#8a6a56', 'iron', 'chest', smooth=False)
    for sx in (-1, 1):                                                                                    # breast and belly plates around it
        for i, (at, size) in enumerate((((.86, 3.34), (.62, .42)), ((1.24, 2.62), (.44, .60)), ((.58, 1.78), (.54, .40)))): q, m = k.on_body((sx * at[0], 6, at[1]), (0, -1, 0), .06); slab(q, m, size, .34, 540 + i, 'chest', down=(0, 0, -1))
        for i, (x, y, w) in enumerate(((.46, 1.55, .82), (1.10, 1.25, .84), (1.70, .75, .76))):           # plates on the brow of the shell, that break off as well
            k.add(shard(V(sx * x, TOP[1] + y, TOP[2] + .42 - .12 * i), unit(V(sx * (.15 + .38 * i), 1, -.14)), V(sx * (.15 + .22 * i), .2, 1), 1.20, w, .42, 560 + i, .05, 1, .32), rocky((1.1, .95, 1.05)[i], .8), 'slate', 'shell', smooth=False, group='plate%d' % (3 if sx < 0 else 4))
    for i, (x, z, w, h) in enumerate(((0, 2.98, .52, .40), (-.84, 2.86, .48, .42), (.84, 2.86, .48, .42), (-.42, 2.36, .46, .44), (.42, 2.36, .46, .44), (-1.16, 2.22, .42, .50), (1.16, 2.22, .42, .50), (0, 1.86, .34, .36))):   # rump
        q, m = k.on_body((x, -6, z), (0, 1, 0), .03); slab(q, m + V(0, 0, .35), (w, h), .32, 600 + i, 'body', down=(0, 0, -1))
    for sx, s in ((-1, 'l'), (1, 'r')):
        for i, (y, z, w, h, b) in enumerate(((-1.45, 2.15, .52, .54, 'a'), (-.95, 2.35, .40, .44, 'a'))): q, m = k.on_body((sx * 6, y, z), (-sx, 0, 0), .02); slab(q, m + V(0, 0, .3), (w, h), .32, 620 + i, f'leg2_{s}_{b}', down=(0, 0, -1))
        q, m = k.on_body((sx * 1.36, -6, .98), (0, 1, 0), .02); slab(q, m, (.36, .40), .28, 630, f'leg2_{s}_b')
        k.add(hull([(sx * 1.35 + a, -1.62 + b, z) for a, b, z in ((-.52, .22, 0), (.52, .22, 0), (-.44, -.34, 0), (.44, -.34, 0), (-.18, -.52, 0), (.18, -.52, 0), (-.46, .20, .50), (.46, .20, .50), (-.36, -.28, .56), (.36, -.28, .56), (0, -.44, .40))], .05), rocky(.95, .4), 'slate', f'leg2_{s}_c', smooth=False)       # heels
    # Cracks of the second and third phase
    for i, line_ in enumerate(([(1.6, 1.8, 3.7), (2.2, 1.3, 3.2), (2.4, .8, 2.7)], [(.4, 1.9, 1.9), (.8, 1.3, 1.6), (1.1, .4, 1.6)])):
        for sx in (-1, 1): rift(k, [V(sx, 1, 1) * V(p) for p in line_], .11, 'cracks2', ['chest', 'leg1_l_a' if sx < 0 else 'leg1_r_a'], i, body, LAVA)
    for i, line_ in enumerate(([(1.3, 1.8, 3.9), (.9, 1.7, 4.2), (.4, 1.9, 4.1)], [(1.4, -.6, 2.2), (1.3, -1.6, 2.4), (.8, -2.4, 2.2)], [(1.5, .9, 2.2), (1.45, .2, 2.4), (1.5, -.5, 2.6)])):
        for sx in (-1, 1): rift(k, [V(sx, 1, 1) * V(p) for p in line_], .11, 'cracks3', ['chest', 'body'], 20 + i, body, LAVA)
    k.bone('mouth', (0, 3.4, 2.95), 'head'); k.bone('top', (0, 2.4, 4.6), 'head')
    k.preview_hide = ('cracks2', 'cracks3')


def sculpt_make(name):
    import sculpt
    return sculpt._painted(name)
