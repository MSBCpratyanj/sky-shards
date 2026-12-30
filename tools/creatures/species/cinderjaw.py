"""Cinderjaw, the Walking Forge: an ape on its knuckles that carries a basalt causeway like a tortoise carries its shell.
Six-sided columns stand on its back around a crater; two doors of iron stone close the furnace in its chest.
A boss: no saddle. About 6 m tall. Own meshes: weak (the fire in the chest), seams, crater, eyes, plate1..plate4 (armour that
breaks off: left and right shoulder, left and right brow of the shell), cracks2, cracks3."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm
from rimehorn import crack2

COAL, BASALT, STONE, ASH = '#171419', '#322a31', '#6b5a5c', '#d8c6b4'
RUST, EMBER, LAVA, HOT = '#6e3a2c', '#e2451a', '#ff7a1e', '#ffd36b'
TOP = V(0, -.55, 4.05)          # middle of the shell


def column(at, way, length, radius, seed, bevel=.035):
    """A six-sided basalt column with a tilted head."""
    r = np.random.default_rng(seed); w = unit(way); fr = frame(V(at), w, (.3, 1, .2)); tilt = r.uniform(-.22, .22, 2); p = []
    for i in range(6):
        a = i * math.pi / 3 + r.uniform(-.10, .10); x, y = math.cos(a) * radius * r.uniform(.92, 1.05), math.sin(a) * radius * r.uniform(.92, 1.05)
        p += [(x, y, 0), (x, y, length + x * tilt[0] + y * tilt[1])]
    return hull(p, bevel).at(fr)


def stone(v, n): return mix(mix(COAL, BASALT, smooth(-.7, .1, n[:, 2])), STONE, smooth(.25, .95, n[:, 2]))
def ashy(v, n): return mix(stone(v, n), ASH, .80 * smooth(.66, .97, n[:, 2]))


def build(k):
    large(2.0); k.texture = 2048; k.view = 'right'; k.zoom = 1.3
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -1.45, 2.35), 'root', (0, -.4, 2.9)); k.bone('chest', (0, .15, 3.05), 'body', (0, 1.25, 3.35))
    k.bone('neck1', (0, 1.55, 3.35), 'chest'); k.bone('head', (0, 2.05, 3.40), 'neck1', (0, 3.2, 3.2)); k.bone('jaw', (0, 2.20, 3.00), 'head', (0, 3.25, 2.55)); k.bone('eye_l', (-.42, 2.95, 3.62), 'head')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-1.62, 1.05, 3.45), (-2.18, .78, 1.95), (-1.98, 1.42, .62), (-1.95, 1.95, .35)], 'chest')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.98, -1.70, 2.10), (-1.35, -1.02, 1.30), (-1.35, -1.55, .38), (-1.35, -.95, .12)], 'body')
    k.bone('gate_l', (-.72, 1.72, 2.55), 'chest', (0, 1.95, 2.55)); k.bone('shell', TOP, 'chest', TOP + V(0, 0, .8))

    # Body: heavy muscles of dark hide, hardened to stone -----------------------------------------
    parts = [ball((0, -1.35, 2.35), (1.25, 1.15, 1.10), 4), ball((0, .05, 2.95), (1.55, 1.60, 1.35), 4), ball((0, .95, 3.05), (1.40, .95, 1.15), 4), tube([(0, 1.0, 3.35), (0, 1.7, 3.45), (0, 2.2, 3.42)], [1.0, .78, .62], 14, 7)]
    for x in (-1, 1):
        parts += [ball((x * 1.58, 1.02, 3.42), (.86, .84, .84), 4), ball((x * .66, 1.55, 2.95), (.62, .45, .55), 3),
            tube([(x * 1.60, 1.02, 3.35), (x * 2.02, .84, 2.60), (x * 2.18, .80, 2.00), (x * 2.12, 1.05, 1.42), (x * 2.00, 1.36, .80)], [.78, .60, .55, .66, .62], 14, 14),
            tube([(x * .92, -1.62, 2.10), (x * 1.32, -1.12, 1.55), (x * 1.36, -1.10, 1.20), (x * 1.35, -1.45, .70), (x * 1.35, -1.55, .30)], [.82, .60, .50, .40, .44], 12, 12)]
    body = blend(parts, .085, 4, 4200)
    limbs = [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']
    k.add(body, lambda v, n: mix(mix(COAL, '#3a2c33', smooth(-.6, .6, n[:, 2])), RUST, .55 * smooth(.35, 1.0, n[:, 2])), 'skin', ['body', 'chest', 'neck1'] + limbs, fit=True, smooth=True)

    # The shell: fire below, columns above ----------------------------------------------------------
    dome = ball(TOP - V(0, 0, .55), (2.05, 2.35, 1.22), 4); dome = dome.bend(lambda v: np.where(v[:, 2:3] < TOP[2] - .95, v * V(.96, .96, 0) + V(0, 0, TOP[2] - .95), v))
    k.add(dome, LAVA, 'glow', 'shell', smooth=True, glow=.95, group='seams')
    r = np.random.default_rng(4); step = .50; rows = []
    for i in range(-6, 7):
        for j in range(-6, 7):
            x, y = (i + .5 * (j % 2)) * step * .98, j * step * .86
            q = math.hypot(x / 2.18, y / 2.45)
            if q > 1.02: continue
            z = 1.18 * math.sqrt(max(0, 1 - min(q, 1) ** 2)); rows.append((x, y, z, q))
    for n_, (x, y, z, q) in enumerate(rows):
        way = unit(V(x * .30, y * .26, 1.05 - .35 * q)); crater = math.hypot(x, (y + .1) * .95)
        base = V(TOP[0] + x, TOP[1] + y, TOP[2] - .55 + z * .82 - .30)
        if crater < .52: continue
        tall = .62 + r.uniform(-.13, .16) + .62 * math.exp(-((crater - .90) / .42) ** 2) + .16 * math.exp(-((y - 1.2) / .8) ** 2)
        c = column(base, way, tall, step * .515 * r.uniform(.93, 1.02), n_, .03)
        tone = r.uniform(.78, 1.22)
        sulphur = float(np.clip(1.5 - crater * 1.1, 0, .8) * r.uniform(.4, 1)); top = mix(ASH, '#e0b23c', sulphur)
        k.add(c, lambda v, n, top=top, base=base, way=way, tall=tall, tone=tone: mix(mix(EMBER, COAL, smooth(.15, .42, (v - base) @ way / tall)) if False else mix(rgb('#5a1d12') , stone(v, n) * tone, smooth(.18, .48, (v - base) @ way / tall)), top, np.clip(.80 * smooth(.75, 1.0, n[:, 2]) * tone, 0, 1)), 'stone', 'shell', smooth=False)
    k.add(tube([TOP + V(0, -.1, .10), TOP + V(0, -.1, .55)], [.62, .50], 10, 3), HOT, 'glow', 'shell', smooth=True, glow=1.0, group='crater')
    for i in range(7): # crust that swims in the crater
        a = i * 2.4; k.add(rock(TOP + V(math.cos(a) * .10 * i ** .7, -.1 + math.sin(a) * .10 * i ** .7, .56), (.13, .11, .05), i, 10, .01), COAL, 'stone', 'shell')
    # Rim: broad slabs around the shell
    for i in range(18):
        a = (i + .5) * 2 * math.pi / 18; d = V(math.sin(a) * 2.02, math.cos(a) * 2.34, 0)
        if abs(math.sin(a)) < .3 and math.cos(a) > 0: continue
        at = TOP + d * .90 + V(0, 0, -.50)
        k.add(shard(at, unit(d + V(0, 0, -.85)), unit(d + V(0, 0, 1.2)), .95 * r.uniform(.9, 1.15), .82, .34, 300 + i, .035, .9, .35), ashy, 'stone', 'shell', vary=.16)

    # Arms: stone sleeves and fists like anvils -------------------------------------------------------
    def slab_on(at, out, down, size, thick, seed, bone, group=None, mirror=False):
        k.add(plate(at, out, down, size, thick, seed, 7, .035, .45), ashy, 'stone', bone, vary=.14, group=group, mirror=mirror)
    for sx, s in ((-1, 'l'), (1, 'r')):
        A, B, C = (f'leg1_{s}_{p}' for p in 'abc'); X = V(sx, 1, 1)
        for i, (at, out, size) in enumerate((((2.72, .72, 1.95), (1, -.25, .15), (.40, .46)), ((2.72, 1.18, 1.40), (1, .25, .05), (.42, .46)), ((2.35, 1.72, 1.45), (.45, 1, .1), (.42, .48)), ((1.62, 1.60, 1.35), (-.5, 1, .1), (.34, .42)), ((2.40, .42, 1.55), (.5, -1, .1), (.40, .46)), ((2.62, .98, 2.42), (1, .1, .35), (.36, .34)), ((2.0, 1.50, 2.12), (.1, 1, .5), (.36, .34)))):
            slab_on(V(at) * X, V(out) * X, (0, .15, -1), size, .26, 400 + i, B if i != 6 else B)
        # shoulder armour: what can be broken off
        for i, (at, out, size, t) in enumerate((((2.20, 1.05, 4.05), (.75, .15, 1), (.70, .62), .42), ((2.45, 1.10, 3.45), (1, .2, .25), (.62, .52), .36), ((1.95, 1.72, 3.65), (.45, 1, .45), (.52, .50), .32), ((2.20, .38, 3.62), (.7, -.8, .5), (.50, .50), .32))):
            slab_on(V(at) * X, V(out) * X, (0, .1, -1), size, t, 430 + i, A, 'plate%d' % (1 if sx < 0 else 2))
        for i in range(4):
            c = column(V(2.02 + i * .16, .78 + (i % 2) * .42, 4.02 - i * .08) * X, V(.45 + i * .12, -.05, 1) * X, .62 - .08 * i, .19, 460 + i); k.add(c, ashy, 'stone', A, smooth=False, group='plate%d' % (1 if sx < 0 else 2))
        # the fist
        f = V(1.98, 1.50, .55) * X
        k.add(hull([(x * .74 + f[0], y * .72 + f[1] + .10, z + f[2]) for x, y, z in ((-.7, -.9, .46), (.7, -.9, .46), (-.9, .6, .52), (.9, .6, .52), (-1, -.8, -.18), (1, -.8, -.18), (-1, .9, -.05), (1, .9, -.05), (-.8, -.7, -.52), (.8, -.7, -.52), (-.85, .75, -.52), (.85, .75, -.52))], .06), lit(COAL, BASALT), 'metal', C, smooth=False)
        for i in range(4):
            x = (i - 1.5) * .37
            m = hull([(f[0] + x + a * .175, f[1] + .10 + b, f[2] + c) for a, b, c in ((-1, .25, .40), (1, .25, .40), (-1, .82, .30), (1, .82, .30), (-1, .98, -.10), (1, .98, -.10), (-1, .80, -.52), (1, .80, -.52), (-1, .2, -.52), (1, .2, -.52))], .045)
            k.add(m, ashy, 'stone', C, smooth=False, vary=.10)
        for i in range(3):
            x = (i - 1) * .37; k.add(box((f[0] + x, f[1] + .66, f[2] + .06), (.030, .27, .33), .01), LAVA, 'glow', C, glow=.95, group='seams')
        rw = np.random.default_rng(80 + sx); aa = np.linspace(0, 2 * math.pi, 26) # molten joint, uneven like a weld
        k.add(tube([(f[0] + math.cos(a) * .62 * q, f[1] - .08 + math.sin(a) * .58 * q, f[2] + .58 + dz) for a, q, dz in zip(aa, np.r_[rw.uniform(.92, 1.08, 25), 1], np.r_[rw.uniform(-.09, .09, 25), 0])], list(rw.uniform(.045, .13, 26)), 6, 52), LAVA, 'glow', C, glow=.9, group='seams')
        # feet
        for i in range(3):
            k.add(hull([(sx * 1.35 + (i - 1) * .30 + a * .16, -1.45 + b, c) for a, b, c in ((-1, 0, 0), (1, 0, 0), (-1, .62, 0), (1, .62, 0), (-.7, .72, .12), (.7, .72, .12), (-.9, 0, .48), (.9, 0, .48), (-.8, .45, .32), (.8, .45, .32))], .035), ashy, 'stone', f'leg2_{s}_c', smooth=False, vary=.12)
        for i, (at, out, size) in enumerate((((1.86, -1.02, 1.40), (1, .3, .2), (.36, .40)), ((1.40, -.55, 1.40), (.1, 1, .35), (.38, .38)), ((1.80, -1.45, 1.05), (1, -.3, .1), (.32, .36)))):
            slab_on(V(at) * X, V(out) * X, (0, 0, -1), size, .24, 480 + i, f'leg2_{s}_b')

    # Head: a tortoise's beak on an ape's skull, and a lower jaw like a coal shovel ------------------------------
    head = blend([ball((0, 2.45, 3.50), (.74, .72, .62), 4), ball((0, 2.95, 3.42), (.60, .52, .42), 4), tube([(0, 2.8, 3.42), (0, 3.35, 3.22)], [.46, .30], 12, 6)] + [ball((x * .52, 2.62, 3.72), (.26, .42, .22), 3) for x in (-1, 1)] + [ball((x * .56, 2.70, 3.28), (.26, .40, .28), 3) for x in (-1, 1)], .055, 3, 1900)
    k.add(head, lambda v, n: mix(mix(COAL, '#40303a', smooth(-.5, .6, n[:, 2])), RUST, .5 * smooth(.5, 1, n[:, 2])), 'skin', 'head', smooth=True)
    beak = hull([(x, y, z) for x, y, z in ((-.40, 3.02, 3.52), (.40, 3.02, 3.52), (-.52, 3.02, 3.12), (.52, 3.02, 3.12), (-.24, 3.50, 3.42), (.24, 3.50, 3.42), (-.32, 3.55, 3.10), (.32, 3.55, 3.10), (0, 3.72, 3.18), (0, 3.70, 2.86), (0, 3.30, 3.62))], .05)
    k.add(beak, lit(BASALT, STONE, -.3, .9), 'claw', 'head', smooth=False)
    for sx in (-1, 1):
        for i, (y, z, w, l, up) in enumerate(((2.30, 3.98, .52, .85, (.30, 0, 1)), (2.58, 3.94, .40, .72, (.55, .1, .9)))):
            k.add(shard(V(sx * (.24 + .24 * i), y, z), unit(V(sx * .12, 1, -.10)), V(up) * V(sx, 1, 1), l, w, .26, 500 + i, .03, 1, .3), ashy, 'stone', 'head', vary=.1)
        for i in range(3): # columns grow on its cheeks and temples
            k.add(column(V(sx * (.62 + .06 * i), 2.45 - .24 * i, 3.55 - .02 * i), V(sx * (.9 - .1 * i), -.75, .55 + .25 * i), .66 - .06 * i, .15, 520 + i), ashy, 'stone', 'head', smooth=False)
        for i in range(3):
            x = .20 + .13 * i; k.add(cone((sx * x, 3.44 - .20 * i, 3.14), (sx * x, 3.48 - .20 * i, 2.82), .075, (0, .02, 0), 5, 4), STONE, 'claw', 'head')
    e = V(-.40, 3.29, 3.58); o = unit((-.45, .90, .10)); k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1); fr = frame(e, o, (.25, 0, 1))
    k.add(ball((0, 0, -.01), (.155, .075, .075), 3).at(fr), HOT, 'eye', 'eye_l', glow=1.0, mirror=True, group='eyes')
    k.add(ball((0, 0, .03), (.05, .080, .062), 2).at(fr), '#2a0804', 'eye', 'eye_l', mirror=True, group='eyes')
    k.add(shard(e + V(.20, .03, .045), (-1, -.42, .30), (-.15, .75, .65), .62, .30, .13, 77, .02, 1, .3), ashy, 'stone', 'head', mirror=True) # brows over the eyes
    k.add(shard(e + V(.16, .02, -.09), (-1, -.45, .10), (-.2, .8, -.5), .46, .18, .08, 78, .015, 1, .3), stone, 'stone', 'head', mirror=True)
    jaw = hull([(x, y, z) for x, y, z in ((-.58, 2.25, 3.02), (.58, 2.25, 3.02), (-.50, 2.25, 2.62), (.50, 2.25, 2.62), (-.66, 2.95, 2.90), (.66, 2.95, 2.90), (-.56, 3.42, 2.92), (.56, 3.42, 2.92), (-.42, 3.62, 2.86), (.42, 3.62, 2.86), (-.44, 3.45, 2.42), (.44, 3.45, 2.42), (-.46, 2.7, 2.36), (.46, 2.7, 2.36))], .06)
    k.add(jaw, lit(COAL, STONE, -.4, .95), 'stone', 'jaw', smooth=False)
    k.add(box((0, 2.86, 2.93), (.44, .56, .035), .02), HOT, 'glow', 'jaw', glow=1.0, group='seams')
    for sx in (-1, 1):
        for i, (x, y, l, q) in enumerate(((.50, 3.40, .56, .13), (.56, 3.10, .34, .10), (.56, 2.84, .28, .09), (.26, 3.54, .34, .10), (.08, 3.58, .26, .08))):
            k.add(cone((sx * x, y, 2.86), (sx * x * 1.05, y + .05, 2.88 + l), q, (sx * .03, .03, 0), 5, 5), along((sx * x, y, 2.86), (sx * x, y, 2.88 + l), (0, COAL), (.6, STONE), (1, ASH)), 'claw', 'jaw')
        for i in range(3): k.add(box((sx * .655, 2.62 + i * .28, 2.72), (.02, .035, .16), .008), LAVA, 'glow', 'jaw', glow=.9, group='seams')
    k.add(ball((0, 2.35, 3.05), (.42, .34, .22), 3), LAVA, 'glow', 'head', glow=1.0, group='seams')

    # The furnace in its chest ---------------------------------------------------------------------------
    p, n = k.on_body((0, 6, 2.55), (0, -1, 0), 0); c = p + V(0, -.02, 0)
    k.add(ring(c + V(0, .02, 0), (0, 1, -.12), .74, .17, 8, 6, 1.0), lit(COAL, STONE, -.2, 1), 'metal', 'chest', smooth=False)
    k.add(ball(c, (.60, .20, .60), 3), LAVA, 'glow', 'chest', glow=1.0, group='weak')
    k.add(join([crystal(c + V(x, .05, z), V(x * .6, 1, z * .6), l, .13) for x, z, l in ((0, 0, .56), (.26, .12, .40), (-.24, .16, .42), (.10, -.28, .40), (-.18, -.20, .38))]), HOT, 'crystal', 'chest', glow=1.0, group='weak')
    for sx, b in ((-1, 'gate_l'), (1, 'gate_r')):
        k.bones[b]['at'] = V(sx * .74, c[1] + .16, c[2]); q = [(0.01, .70), (.36, .70), (.72, .38), (.72, -.38), (.36, -.70), (.01, -.70)]
        fr = np.eye(4); fr[:3, 0], fr[:3, 1], fr[:3, 2], fr[:3, 3] = V(1, 0, 0), V(0, 0, 1), V(0, -1, 0), c + V(0, .36, 0)
        k.add(kit_bm(slab([(sx * x, z) for x, z in q][::sx], .16, .03).at(fr)), lit(BASALT, STONE, -.2, 1), 'metal', b, smooth=False)
        for z in (-.42, -.14, .14, .42): k.add(box((sx * .34 + 0, c[1] + .385, c[2] + z), (.22, .02, .030), .008), LAVA, 'glow', b, glow=.95, group='seams')
        for z in (-.40, .40): k.add(box((sx * .74, c[1] + .27, c[2] + z), (.09, .11, .13), .03), lit(COAL, BASALT), 'metal', 'chest', smooth=False)
    # Breast and belly plates around it
    for sx in (-1, 1):
        for i, (at, out, size) in enumerate((((.72, 1.95, 3.28), (.35, 1, .30), (.46, .34)), ((1.12, 1.62, 2.72), (.75, 1, 0), (.36, .50)), ((.60, 1.62, 1.86), (.35, 1, -.5), (.46, .34)))):
            q, m = k.on_body(V(at) * V(sx, 1, 1) + V(sx * .6, 2, 0), -unit(V(sx * .3, 1, 0)), .05); slab_on(q, m, (0, 0, -1), size, .26, 540 + i, 'chest')
        # plates on the brow of the shell, that break off as well
        for i, (x, y, w) in enumerate(((.48, 1.62, .62), (1.10, 1.30, .60), (1.62, .78, .52))):
            k.add(shard(V(sx * x, TOP[1] + y, TOP[2] + .42 - .10 * i), unit(V(sx * (.15 + .35 * i), 1, -.18)), V(sx * (.15 + .2 * i), .2, 1), 1.0, w * 1.15, .34, 560 + i, .04, 1, .35), ashy, 'stone', 'shell', vary=.12, group='plate%d' % (3 if sx < 0 else 4))
    # Cracks of the second and third phase
    for i, line in enumerate(([(1.6, 1.8, 3.7), (2.2, 1.3, 3.2), (2.4, .8, 2.7)], [(.4, 1.9, 1.9), (.8, 1.3, 1.6), (1.1, .4, 1.6)])):
        for sx in (-1, 1): crack2(k, [V(sx, 1, 1) * V(p) for p in line], .10, 'cracks2', ['chest', 'leg1_l_a' if sx < 0 else 'leg1_r_a'], i)
    for i, line in enumerate(([(1.3, 1.8, 3.9), (.9, 1.7, 4.2), (.4, 1.9, 4.1)], [(1.4, -.6, 2.2), (1.3, -1.6, 2.4), (.8, -2.4, 2.2)], [(1.5, .9, 2.2), (1.45, .2, 2.4), (1.5, -.5, 2.6)])):
        for sx in (-1, 1): crack2(k, [V(sx, 1, 1) * V(p) for p in line], .10, 'cracks3', ['chest', 'body'], 20 + i)
    k.bone('mouth', (0, 3.4, 2.95), 'head'); k.bone('top', (0, 2.4, 4.6), 'head')
    k.preview_box = [(-2.8, -2.8, -.4), (2.8, 3.8, 5.8)]
    k.preview_hide = ('cracks2', 'cracks3', 'plate1')
