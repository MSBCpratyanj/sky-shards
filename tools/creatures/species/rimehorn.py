"""Rimehorn, Warden of the Long Winter: a shaggy giant between elk and mammoth. Broad antlers of ice, a coat that hangs
to its knees, and in its chest the last warm thing it knows: a heart of amber, behind a crust of ice.
A boss: no saddle. Shoulders at 4.6 m, antlers up to 8 m. Own meshes: weak (heart), shield (ice crust), horn (the part of
the right antler that breaks), stump, cracks2, cracks3, eyes."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, crack

NIGHT, SLATE, FROST, SNOW = '#1b2440', '#48618c', '#a9c4de', '#f3f8fc'
ICE0, ICE1, ICE2 = '#2a6fae', '#79cdf2', '#eefcff'
HIDE, MUZZLE, HOOF = '#3b3f5c', '#6a6f8d', '#1d2136'
AMBER, HOT = '#ff9a3c', '#ffd27a'


def lock(at, out, down, length, width, seed, rows=4):
    """A heavy lock of hair, a little twisted, with a ridge."""
    r = np.random.default_rng(seed)
    o = unit(out); d = V(down); w = unit(unit(d - o * (d @ o)) + o * r.uniform(.10, .26) + r.normal(0, .08, 3))
    return leaf(at, w, out, length * r.uniform(.82, 1.15), width * r.uniform(.85, 1.15), -.10, -.42, .03, rows, (.55, 1, .92, .62, .03), thin=True)


def antler(k, sx):
    """Beam, broad palm and tines. The outer half of the right one is a mesh of its own."""
    side = V(sx, 1, 1); breaks = sx > 0
    beam = [V(.34, 3.15, 4.42), V(.95, 2.98, 4.86), V(1.62, 2.72, 5.20), V(2.20, 2.42, 5.72)]
    ice = lambda m: mix(mix(ICE0, ICE1, smooth(0, .45, m.t)), ICE2, smooth(.5, 1, m.t))
    lower = tube([p * side for p in beam], [.30, .25, .22, .20], 7, 12)
    k.add(kit_bm(chip(lower, .022, 3)), mix(mix(NIGHT, ICE0, smooth(0, .35, lower.t)), ICE1, smooth(.4, 1, lower.t)), 'crystal', 'head', smooth=False, glow=.05 + .12 * lower.t)
    out = 'horn' if breaks else None
    # the palm: a fan of ice between the tines
    c = V(2.20, 2.42, 5.72)
    tips = [((2.62, 3.75, 6.05), .20), ((3.28, 3.30, 6.75), .22), ((3.72, 2.62, 7.42), .25), ((3.58, 1.72, 7.92), .25), ((2.98, .92, 7.96), .22), ((2.24, .42, 7.42), .18)]
    knots = []
    for i, (tip, rad) in enumerate(tips):
        tip = V(tip); mid = c + (tip - c) * .52 + V(.10, 0, -.10)
        knots.append((c + (tip - c) * .14, mid))
        m = blade([(c + (tip - c) * .10) * side, mid * side, (c + (tip - c) * .80 + V(.03, 0, .04)) * side, tip * side], [rad * .8, rad * 1.05, rad * .62, .01], [.17, .15, .10, .01], V(0, 1, .4), 8, .012, i)
        k.add(kit_bm(m), ice(m), 'crystal', 'head', smooth=False, glow=.10 + .30 * m.t, group=out)
        m = crystal((mid + V(0, .05, .05)) * side, (V(.5, .1, 1) + unit(tip - c) * .6) * side, .62, .085)
        k.add(m, ice(m), 'crystal', 'head', glow=.15 + .35 * m.t, group=out)
    for (a0, a1), (b0, b1) in zip(knots[:-1], knots[1:]):
        am, bm = a1 + (a0 - a1) * .0, b1
        q = [a0, a1 * .92 + b1 * .08, (a1 + b1) / 2 * .80 + c * .20, b1 * .92 + a1 * .08, b0]
        nn = unit(np.cross(a1 - a0, b1 - b0)); pts = [p + nn * d for p in q for d in (-.055, .055)]
        m = kit_bm(hull([p * side for p in pts], .012))
        k.add(m, lambda v, n: mix(ICE1, ICE2, smooth(.2, 1.4, np.linalg.norm(v - c * side, axis=1))), 'crystal', 'head', smooth=False, glow=.16, group=out)
    # brow tines
    for tip, foot, rad in (((.86, 4.55, 4.62), (.72, 3.02, 4.72), .15), ((1.62, 4.05, 5.35), (1.40, 2.80, 5.08), .15)):
        f, t = V(foot), V(tip)
        m = blade([f * side, ((f + t) / 2 + V(.10, .10, -.22)) * side, t * side], [rad, rad * .8, .01], [rad * .8, rad * .6, .01], V(0, .2, 1), 8, .01, 5)
        k.add(kit_bm(m), ice(m), 'crystal', 'head', smooth=False, glow=.08 + .30 * m.t)
    for i in range(7): # small crystals along the beam
        p = curve(beam, 20)[2 + i * 2]; m = crystal(p * side, V(sx * .3 * (i % 3 - 1), .3 * (i % 2) - .1, 1), .34 + .10 * (i % 3), .06); k.add(m, ice(m), 'crystal', 'head', glow=.1 + .3 * m.t)
    if breaks:
        for i, d in enumerate(((.4, .5, .6), (.7, -.2, .7), (.2, .1, 1), (.9, .3, .1), (.3, -.7, .5))):
            m = crystal((c - V(.06, 0, .06)) * side, V(d), .34 + .07 * (i % 3), .10); k.add(m, mix(AMBER, HOT, m.t), 'crystal', 'head', glow=.9, group='stump')


def build(k):
    KINDS['fur'].update(crease=0, tilt=.10, grain=.34, stretch=(1, 1, .12), edge=.35, width=.02); large(2.2); k.texture = 2048; k.view = 'right'; k.zoom = 1.25
    # Bones ------------------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -1.25, 3.05), 'root', (0, .20, 3.35)); k.bone('chest', (0, .70, 3.45), 'body', (0, 1.55, 3.45))
    k.bone('neck1', (0, 1.72, 3.55), 'chest'); k.bone('neck2', (0, 2.30, 3.72), 'neck1'); k.bone('head', (0, 2.78, 3.86), 'neck2', (0, 4.15, 3.15))
    k.bone('jaw', (0, 3.18, 3.28), 'head', (0, 4.15, 2.80)); k.bone('eye_l', (-.45, 3.42, 3.80), 'head'); k.bone('ear_l', (-.46, 2.86, 4.06), 'head', (-1.15, 2.60, 3.92))
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.92, 1.05, 2.55), (-1.02, 1.28, 1.42), (-1.02, 1.08, .42), (-1.02, 1.60, .12)], 'chest')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.84, -1.75, 2.45), (-.96, -1.38, 1.42), (-.98, -1.86, .42), (-.98, -1.36, .12)], 'body')
    TAIL = [V(0, -2.55, 3.10), V(0, -2.85, 2.70), V(0, -2.95, 2.20)]; k.chain(['tail1', 'tail2'], TAIL, 'body')

    # Skin ---------------------------------------------------------------------------
    parts = [ball((0, -1.45, 3.02), (1.12, 1.35, 1.08), 4), ball((0, .15, 3.20), (1.22, 1.55, 1.22), 4), ball((0, .95, 3.62), (1.12, 1.10, 1.22), 4), ball((0, 1.55, 2.95), (.92, .72, 1.05), 4),
        tube([(0, 1.1, 3.65), (0, 2.0, 3.72), (0, 2.75, 3.86)], [.98, .74, .56], 14, 8)]
    for x in (-1, 1):
        parts += [tube([(x * .82, .95, 2.85), (x * .98, 1.22, 1.90), (x * 1.02, 1.28, 1.40), (x * 1.02, 1.14, .85), (x * 1.02, 1.08, .25)], [.72, .50, .40, .36, .42], 14, 14),
            tube([(x * .72, -1.65, 2.80), (x * .92, -1.42, 1.90), (x * .97, -1.42, 1.40), (x * .98, -1.75, .90), (x * .98, -1.86, .25)], [.82, .56, .38, .33, .40], 14, 14)]
    body = blend(parts, .085, 5, 3600)
    legs = [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']
    k.add(body, lambda v, n: mix(mix(NIGHT, HIDE, smooth(.2, 1.6, v[:, 2])), SLATE, .7 * smooth(-.2, .8, n[:, 2])), 'fur', ['body', 'chest', 'neck1', 'neck2'] + legs, fit=True, smooth=True)
    # Head: long, heavy, with an elk's bent nose and brows of ice.
    head = blend([ball((0, 3.00, 3.88), (.60, .62, .58), 4), ball((0, 3.42, 3.66), (.48, .56, .44), 4), tube([(0, 3.30, 3.62), (0, 3.90, 3.36), (0, 4.28, 3.02)], [.44, .37, .36], 14, 9),
        ball((0, 4.33, 2.96), (.37, .30, .33), 3), ball((0, 3.70, 3.55), (.30, .52, .22), 3)] + [ball((x * .40, 3.26, 3.84), (.20, .36, .20), 3) for x in (-1, 1)], .055, 4, 2200)
    k.add(head, lambda v, n: mix(mix(HIDE, MUZZLE, smooth(3.4, 4.4, v[:, 1])), FROST, .75 * smooth(.1, .95, n[:, 2]) * smooth(4.35, 3.7, v[:, 1])), 'fur', 'head', smooth=True)
    jaw = blend([tube([(0, 3.15, 3.28), (0, 3.70, 2.98), (0, 4.18, 2.72)], [.30, .26, .20], 12, 8), ball((0, 4.16, 2.72), (.23, .22, .15), 3)], .05, 3, 700)
    k.add(jaw, lambda v, n: mix(NIGHT, MUZZLE, smooth(3.2, 4.3, v[:, 1])), 'fur', 'jaw', smooth=True)
    for sx in (-1, 1):
        k.add(ball((sx * .21, 4.56, 3.05), (.10, .07, .065), 2, ('y', sx * 28)), '#0b0d1a', 'skin', 'head') # slanted nostrils under a rim
        k.add(tube([(sx * .08, 4.60, 3.10), (sx * .20, 4.62, 3.17), (sx * .33, 4.52, 3.13), (sx * .36, 4.42, 3.02)], [.03, .055, .05, .015], 6, 9), lighter(MUZZLE, 1.15), 'skin', 'head')
    k.add(tube([(0, 4.62, 2.92), (0, 4.60, 2.80), (0, 4.50, 2.72)], [.025, .035, .02], 5, 6), '#23263c', 'skin', 'head')
    rn = np.random.default_rng(9)
    for i in range(22): # rime that its breath leaves on the muzzle
        x = rn.uniform(-.34, .34); y = rn.uniform(3.95, 4.45); hit = BVHTree.FromPolygons([tuple(p) for p in head.v], head.f).ray_cast(Vector((x, y, 5)), Vector((0, 0, -1)))
        if hit[0] is None: continue
        L = rn.uniform(.10, .24); m = crystal(V(tuple(hit[0])) - V(0, 0, .03), V(x * 1.6, -.5, 1), L, L * .24); k.add(m, mix(ICE1, ICE2, m.t), 'crystal', 'head', glow=.05 + .2 * m.t)
    # Tusks of old ice, bent forwards
    for sx in (-1, 1):
        t = blade([V(sx * .30, 3.86, 2.98), V(sx * .62, 4.36, 2.52), V(sx * .66, 5.00, 2.40), V(sx * .40, 5.52, 2.78)], [.16, .15, .11, .01], [.15, .13, .09, .01], V(1, 0, 0), 12, .012, 4, .5)
        k.add(kit_bm(t), mix(mix('#54708f', ICE1, smooth(0, .4, t.t)), ICE2, smooth(.5, 1, t.t)), 'crystal', 'head', smooth=False, glow=.05 + .2 * t.t)
    # Eyes under brows
    e = V(-.50, 3.47, 3.84); o = unit((-.75, .55, .12))
    k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    fr = frame(e, o, (0, -.35, 1))
    k.add(ball((0, 0, 0), (.15, .085, .075), 3).at(fr), '#ffc56b', 'eye', 'eye_l', glow=1.0, mirror=True, group='eyes')
    k.add(ball((0, 0, .03), (.045, .080, .062), 2).at(fr), '#1a0d10', 'eye', 'eye_l', mirror=True, group='eyes')
    k.add(shard(e + V(-.02, .34, .07), (-.18, -1, .26), (-.5, .1, .9), .95, .30, .16, 5, .02), lit(ICE0, ICE2, -.3, .9), 'crystal', 'head', mirror=True, glow=.08)
    k.add(shard(e + V(.03, .26, -.12), (-.10, -1, -.10), (-.8, .1, -.5), .70, .22, .09, 6, .02), lit(NIGHT, SLATE), 'fur', 'head', mirror=True)
    # Ears
    m = leaf((-.44, 2.88, 4.02), (-.92, -.30, .06), (0, .6, .7), .95, .42, .12, .4, .06, 6, (.4, .9, 1, .8, .45, .03)); k.add(m, mix(HIDE, FROST, m.t), 'fur', 'ear_l', mirror=True)
    # Crest of ice on the brow and down the neck
    for i, (y, z, s) in enumerate(((3.62, 3.98, .34), (3.34, 4.22, .50), (3.02, 4.40, .66), (2.62, 4.42, .60))):
        for x in (0, -.16, .16):
            m = crystal((x, y - abs(x) * .4, z - abs(x) * .3 - .08), (x * 2.2, -.55, 1), s * (1 if x == 0 else .62), s * .16); k.add(m, mix(ICE0, ICE2, m.t), 'crystal', 'head', glow=.08 + .30 * m.t)

    antler(k, -1); antler(k, 1)

    # The coat: rows of heavy locks from the belly up, so that the upper ones lie over the lower ------------------
    r = np.random.default_rng(8); locks = {}
    def coat_color(m, at, n, tone):
        z = m.v[:, 2]; c = mix(mix(NIGHT, SLATE, smooth(1.2, 3.0, z)), FROST, smooth(3.0, 4.5, z) * .85)
        c = mix(c, SNOW, smooth(4.2, 4.9, z) * .7)
        c = mix(c, FROST, .75 * smooth(.72, 1.0, m.t)) # rime on every tip
        return np.clip(c * (tone * (.72 + .38 * m.t))[:, None], 0, 1)
    def put(at, out, down, L, W, bones, seed):
        m = lock(at, out, down, L, W, seed); locks.setdefault(tuple(bones), []).append((m, coat_color(m, at, out, r.uniform(.84, 1.16))))
    n_ = 0
    rows = [(-2.62, .10), (-2.2, .32), (-1.8, .50), (-1.4, .5), (-1.0, .5), (-.6, .5), (-.2, .5), (.2, .5), (.6, .5), (1.0, .5), (1.4, .5), (1.8, .5)]
    for sx in (-1, 1):
        for h, (z0, L) in enumerate(((2.05, 1.05), (2.35, 1.15), (2.65, 1.15), (2.98, 1.10), (3.30, 1.05), (3.62, .98), (3.94, .90), (4.24, .80), (4.5, .7))):
            for i in range(24):
                y = -2.55 + i * .205 + (.10 if h % 2 else 0) + r.uniform(-.05, .05)
                top = np.interp(y, [-2.6, -1.8, -.6, .6, 1.2, 2.2], [3.4, 3.95, 4.25, 4.75, 4.75, 4.3])
                if z0 > top + .1: continue
                if y > 1.62 and z0 < 2.7: continue
                try: p, n = k.on_body((sx * 3.2, y, z0 + r.uniform(-.06, .06)), (-sx, 0, 0), -.04)
                except AssertionError: continue
                back = -.55 if z0 > 3.5 else -.22
                L_ = L * (.72 if y < -1.6 and z0 < 2.4 else 1)
                bones = ['body'] if y < .1 else (['body', 'chest'] if y < .8 else ['chest'])
                put(p, n, (sx * .10, back, -1), L_, .34, bones, n_ + h * 100); n_ += 1
    # along the back: a mane that stands up over the shoulders
    for i in range(32):
        y = 2.70 - i * .165
        for x in (-.26, 0, .26):
            try: p, n = k.on_body((x + r.uniform(-.06, .06), y, 7), (0, 0, -1), -.05)
            except AssertionError: continue
            tall = np.interp(y, [-2.6, -1, .4, 1.4, 2.7], [.55, .7, 1.15, 1.10, .7])
            bone = 'neck2' if y > 2.3 else 'neck1' if y > 1.75 else 'chest' if y > .5 else 'body'
            m = lock(p, unit(V(x * 1.5, .6, .7)), unit(V(x * 1.4, -.95, .55 if abs(x) < .1 else .25)), tall, .32, 900 + i * 3 + int(x * 10))
            locks.setdefault((bone,), []).append((m, mix(mix(SLATE, FROST, .5), SNOW, smooth(.1, .8, m.t)) * r.uniform(.88, 1.06)))
    # throat and breast: a long beard on both sides of the heart
    for i in range(80):
        a = r.uniform(-1, 1); y = r.uniform(1.75, 2.75); z0 = 3.4
        try: p, n = k.on_body((np.sign(a) * 3, y, r.uniform(3.25, 3.95)), (-np.sign(a), 0, 0), -.04)
        except AssertionError: continue
        put(p, unit(n + V(0, .2, .2)), (np.sign(a) * .16, -.12, -1), 1.05, .30, ['neck1'] if y < 2.3 else ['neck2'], 2000 + i)
    for i in range(16):
        a = (i / 15 - .5) * 2; put(V(a * .30, 3.35 + .62 * (1 - abs(a)), 2.86 - .16 * (1 - abs(a))), unit(V(a, .7, 0)), (a * .1, -.10, -1), .80, .20, ['jaw'], 2100 + i)
    # skirts around the legs
    for leg, bone, x, y, R in (('leg1', 'leg1_%s_b', 1.02, 1.22, .40), ('leg2', 'leg2_%s_b', .97, -1.52, .38)):
        for s, sx in (('l', -1), ('r', 1)):
            for row, z in enumerate((1.02, 1.36, 1.72)):
                for i in range(9):
                    a = (i + .5 * row) * 2 * math.pi / 9; d = V(math.cos(a), math.sin(a), 0)
                    yy = y - (.12 if leg == 'leg1' else .22) * (1 - row * .5)
                    put(V(sx * x, yy, z) + d * (R + .05 * row), d, d * .12 + V(0, 0, -1), .74, .34, [bone % s] if row < 2 else [(leg + '_%s_a') % s], 2300 + i + row * 10)
    for i in range(16): # tail
        put(TAIL[0] + (TAIL[2] - TAIL[0]) * (i / 15) + r.normal(0, .05, 3), unit(r.normal(size=3) + V(0, -.6, 0)), (0, -.2, -1), .8, .26, ['tail1'] if i < 7 else ['tail2'], 2500 + i)
    for bones, items in locks.items():
        k.add(join([m for m, _ in items]), np.vstack([c for _, c in items]), 'fur', list(bones) if len(bones) > 1 else bones[0], smooth=True)

    # Hooves: split, with crusts of ice -----------------------------------------------------
    for leg, x, y in (('leg1', -1.02, 1.08), ('leg2', -.98, -1.86)):
        for sx in (-1, 1):
            q = [(sx * .02 + sx * a, b, c) for a, b, c in ((0, -.42, 0), (.40, -.34, 0), (.50, .14, 0), (.34, .66, 0), (.04, .60, 0), (0, -.36, .46), (.34, -.28, .46), (.38, .10, .50), (.25, .42, .42), (.02, .38, .42))]
            k.add(hull(q, .035).move((x, y, .0)), lambda v, n: mix(HOOF, SLATE, smooth(.1, .5, v[:, 2])), 'claw', leg + '_l_c', mirror=True, smooth=30)
        for i in range(6):
            a = i * 1.05 + .3; d = V(math.cos(a), math.sin(a), 0); m = crystal(V(x, y, .42) + d * .36, d * .8 + V(0, 0, .75), .34 + .1 * (i % 2), .075); k.add(m, mix(ICE0, ICE2, m.t), 'crystal', leg + '_l_c', glow=.05 + .15 * m.t, mirror=True)

    # Ice on shoulders and back: slabs that have grown there ------------------------------------
    for i, (y, z, s, tilt) in enumerate(((.95, 4.30, 1.0, .5), (.45, 4.18, .85, .2), (1.35, 4.10, .72, .8), (-.10, 3.95, .72, -.1), (.75, 3.80, .66, .5))):
        p, n = k.on_body((-3, y, z), (1, 0, 0), 0)
        for q in range(3):
            m = crystal(p - n * .25 + V(0, (q - 1) * .24 * s, -.06 * abs(q - 1)), n * .9 + V(0, (q - 1) * .5 + tilt * .2 - .3, .85), s * (1.30 if q == 1 else .82), s * (.20 if q == 1 else .14))
            k.add(m, mix(mix(ICE0, ICE1, smooth(0, .5, m.t)), ICE2, smooth(.5, 1, m.t)), 'crystal', 'chest', glow=.06 + .30 * m.t, mirror=True)

    # The heart: amber behind ribs of ice ---------------------------------------------------------
    p, n = k.on_body((0, 6, 2.72), (0, -1, 0), 0); c = p + V(0, .02, 0)
    k.add(ring(c + V(0, .04, 0), (0, 1, -.08), .56, .15, 20, 6, 1.18), '#20273f', 'stone', 'chest')
    heart = join([crystal(c + V(0, -.18, 0) + V(x, 0, z) * .16, V(x * .9, 1, z * .9), L, q, 6, .5, .8) for x, z, L, q in ((0, 0, .72, .26), (-1, .5, .50, .17), (1, .6, .52, .17), (-.7, -1, .46, .16), (.8, -1, .48, .16), (0, 1.5, .44, .15))])
    k.add(heart, lambda v, n: mix(AMBER, HOT, smooth(c[1], c[1] + .5, v[:, 1])), 'crystal', 'chest', glow=1.0, group='weak')
    for i in range(10): # ribs of ice around it
        a = i * 2 * math.pi / 10 + .3; d = V(math.sin(a), 0, math.cos(a) * 1.15); m = blade([c + d * .60, c + d * .66 + V(0, .30, 0), c + d * .44 + V(0, .50, 0)], [.12, .09, .01], [.10, .07, .01], (math.cos(a), 0, -math.sin(a)), 6)
        k.add(kit_bm(m), mix(ICE0, ICE2, m.t), 'crystal', 'chest', smooth=False, glow=.1 + .2 * m.t)
    rs = np.random.default_rng(31) # the crust that shuts it in
    for i in range(16):
        a = i * 2.39996; q = .17 * math.sqrt(i) ; at = c + V(math.cos(a) * q, .46 - q * .25, math.sin(a) * q * 1.15)
        out = V(math.cos(a) * q * 1.3, 1, math.sin(a) * q * 1.3); t = rs.uniform(.75, 1.2)
        k.add(plate(at, out, (0, 0, -1), (.27, .30), .16, 60 + i, 7, .025, .6), lambda v, n, t=t: mix(ICE1, ICE2, np.clip(.35 * t + .5 * smooth(-.3, .8, n[:, 2]), 0, 1)), 'crystal', 'chest', glow=.12, group='shield')
        m = crystal(at, out + rs.normal(0, .25, 3), .46 * t, .10 * t); k.add(m, mix(ICE1, ICE2, m.t), 'crystal', 'chest', glow=.1 + .3 * m.t, group='shield')

    # Cracks that open in the second and in the third phase --------------------------------------------
    for i, (y, z, L) in enumerate(((1.15, 4.20, 1.25), (.70, 4.32, 1.05), (.20, 4.10, 1.10), (-.35, 4.00, .85), (1.45, 3.70, .80), (.55, 3.75, .80))):
        q, n = k.on_body((-3, y, z), (1, 0, 0), 0); m = crystal(q - n * .1, n * 1.1 + V(0, .15 - .2 * (i % 2), .75), L, .15 * L); k.add(m, mix(AMBER, HOT, m.t), 'crystal', 'chest', glow=.45 + .5 * m.t, mirror=True, group='cracks2')
    for i, line in enumerate(([(-.5, 3.1, 4.3), (-.42, 3.6, 3.95), (-.25, 4.1, 3.6)], [(-.55, 2.95, 4.0), (-.55, 3.25, 3.6), (-.35, 3.7, 3.3)])):
        for sx in (-1, 1): crack2(k, [V(sx, 1, 1) * V(p) for p in line], .055, 'cracks3', 'head', 10 + i, head)
    k.bone('mouth', (0, 4.55, 2.85), 'head'); k.bone('top', (0, 3.0, 5.0), 'head')
    k.preview_box = [(-2.8, -2.8, 0), (2.8, 4.6, 8.0)]
    k.preview_hide = ('shield', 'stump')


def crack2(k, points, width, group, bone, seed, on=None):
    """A glowing crack on the skin, in its own mesh."""
    r = np.random.default_rng(seed); tree = BVHTree.FromPolygons([tuple(p) for p in on.v], on.f) if on is not None else k._fit(); q = curve(points, 14) + r.uniform(-.05, .05, (14, 3)); v, f = [], []; P, N = [], []
    for p in q:
        hit, n, _, _ = tree.find_nearest(Vector(tuple(p))); n = V(tuple(n)); P.append(V(tuple(hit)) + n * .06); N.append(n)
    T = np.gradient(np.array(P), axis=0)
    for i in range(14):
        a = unit(np.cross(unit(T[i]), N[i])); w = width * math.sin(math.pi * min(.96, max(.10, i / 13))) * r.uniform(.6, 1.2)
        for x, z in ((-1, -.05), (-.5, .02), (.5, .02), (1, -.05)): v.append(P[i] + a * x * w + N[i] * z)
    for i in range(13):
        for s in range(3): f.append((i * 4 + s, i * 4 + s + 1, i * 4 + s + 5, i * 4 + s + 4))
    k.add(M(v, f), AMBER, 'glow', bone, smooth=True, glow=1.0, group=group)
