"""Thornmaw, a stone-scaled crocodile with a coral comb."""
from kit import *
from riftclaw import lit, chip, limb, shard, blade, kit_bm, skin, almond

DEEP, PURPLE, PALE, SAND, SANDY = '#3f2a45', '#5d4064', '#845f88', '#a37d66', '#d0a888'
def coral(m): return mix(mix('#b93f4e', '#e2606a', smooth(0, .45, m.t)), '#ffab86', smooth(.45, 1, m.t))

def build(k):
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, .80), 'root', (0, .55, .82))
    k.chain(['neck1', 'head'], [(0, .72, .84), (0, 1.0, .84), (0, 2.0, .86)], 'body')
    k.bone('jaw', (0, 1.02, .66), 'head', (0, 2.0, .56)); k.bone('eye_l', (-.40, 1.27, 1.0), 'head')
    tail = [V(0, -1.02, .74), V(0, -1.38, .62), V(0, -1.72, .58), V(0, -2.00, .70), V(0, -2.12, .98)]
    k.chain(['tail1', 'tail2', 'tail3', 'tail4'], tail, 'body')
    legs = {'leg1': (V(-.48, .50, .78), V(-.88, .42, .54), V(-.93, .62, .13), V(-.96, .92, .05)),
            'leg2': (V(-.42, -.76, .74), V(-.80, -.62, .52), V(-.84, -.84, .13), V(-.88, -.54, .05))}
    for n, p in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], p, 'body')

    # Body, legs and tail in one piece ---------------------------------------
    parts = [ball((0, .46, .80), (.60, .60, .47), 4), ball((0, -.12, .76), (.57, .70, .43), 4), ball((0, -.72, .76), (.50, .52, .40), 4), ball((0, .92, .74), (.47, .42, .46), 3), ball((0, .74, .52), (.42, .40, .27), 3),
             tube([V(0, -.8, .78)] + tail, [.38, .34, .27, .20, .135, .05], 12, 18)]
    for n, (h, b, c, t) in legs.items():
        s = 1 if n == 'leg1' else .95
        for sx in (1, -1):
            F = V(sx, 1, 1); parts.append(tube([h * F + V(-h[0] * sx * .3, 0, 0), (h * .45 + b * .55 + V(-.02, 0, .10)) * F, b * F, (b * .45 + c * .55) * F, (c + V(0, .03, -.13)) * F], [.27 * s, .285 * s, .25 * s, .19 * s, .20 * s], 12, 14))
            parts.append(ball((c + V(0, .10, -.05)) * F, (.21 * s, .24 * s, .10), 3))
    body = blend(parts, .04, 4, 2700)
    def hide(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
        on_leg = smooth(.50, .62, x)
        top = smooth(.90, 1.0, z + .10 * n[:, 2] + .34 * (1 - smooth(-1.35, -.85, y)))
        leg = smooth(.30, .36, z) * smooth(.45, .62, np.sin(v[:, 1] * 11 + z * 9) * .30 + n[:, 2] * .3 + .55)
        return mix(mix(SAND, SANDY, smooth(-.7, .5, n[:, 2])), mix(DEEP, PURPLE, smooth(-.5, .7, n[:, 2])), np.maximum(top * (1 - on_leg), leg * on_leg))
    k.add(body, hide, 'stone', ['body', 'neck1', 'head', 'tail1', 'tail2', 'tail3', 'tail4'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], smooth=False, fit=True)

    # Head --------------------------------------------------------------------
    sk = [(.19, 2.06, .90), (.27, 2.08, .74), (.20, 1.60, 1.00), (.44, 1.56, .70), (.52, 1.12, .70), (.47, 1.10, .98), (.30, 1.18, 1.16), (.33, .78, 1.20), (.50, .74, .76), (.30, 1.98, .72)]
    k.add(hull([(s * x, y, z) for x, y, z in sk for s in (-1, 1)], .02), lit(DEEP, PURPLE), 'stone', 'head', smooth=False, fit=True)
    r = np.random.default_rng(5)
    for y, z, w, ang in ((1.93, .80, .17, (0, 48, 88)), (1.70, .80, .19, (24, 72)), (1.47, .82, .20, (0, 50, 88)), (1.02, .86, .21, (0, 88)), (.86, .88, .21, (28, 66))):
        for a in sorted({s * q for q in ang for s in (-1, 1)}):
            d = V(math.sin(math.radians(a)), 0, math.cos(math.radians(a))); p, n = skin(k, (0, y, z), d, .0)
            k.add(plate(p, unit(n + d * .4), (0, -1, 0), (w * r.uniform(.9, 1.1), w * r.uniform(.8, .95)), .12, int(r.integers(999)), 7, 0), lit(DEEP, PALE, -.5, .9), 'stone', 'head', smooth=False, vary=.14)
    for sx in (-1, 1):
        k.add(rock((sx * .13, 1.98, .965), (.12, .13, .085), 4, 12, .012), lit(DEEP, PALE), 'stone', 'head', smooth=False)     # nostril knobs
        k.add(ball((sx * .17, 2.085, .93), (.035, .03, .022), 2), '#1d1420', 'skin', 'head')
        k.add(hull([(sx * x, y, z) for x, y, z in ((.30, 1.50, 1.05), (.44, 1.46, 1.00), (.56, 1.20, 1.10), (.50, 1.02, 1.16), (.24, 1.05, 1.24), (.22, 1.36, 1.14), (.36, 1.18, 1.27), (.50, 1.08, 1.05), (.48, 1.36, 1.03), (.24, 1.3, 1.02))], .014), lit(PURPLE, PALE), 'stone', 'head', smooth=False)   # brow
        k.add(hull([(sx * x, y, z) for x, y, z in ((.40, 1.52, .90), (.52, 1.34, .80), (.57, 1.08, .80), (.55, 1.05, .92), (.46, 1.50, .74), (.56, 1.08, .70), (.35, 1.3, .75), (.44, 1.34, .92))], .012), lit(DEEP, PURPLE), 'stone', 'head', smooth=False)  # cheekbone
    lip = lambda t: curve([(.0, 2.13, .74), (.20, 2.11, .74), (.32, 1.98, .73), (.41, 1.70, .72), (.47, 1.45, .71), (.54, 1.14, .74), (.54, .86, .78)], 61)[int(t * 60)]
    for i, t in enumerate((.06, .20, .33, .46, .60, .74, .88)):                    # jagged upper lip
        p, q = lip(t), lip(min(1, t + .03)); out = unit(np.cross(unit(q - lip(max(0, t - .03))), V(0, 0, 1)) * V(1, 1, 0)); out = out if out[0] > 0 or t < .1 else -out
        if t < .1: out = V(.25, 1, 0)
        k.add(shard(p * V(-1, 1, 1) + V(0, 0, .15) - out * V(-1, 1, 1) * .03, V(-out[0] * .10, out[1] * .10, -1), out * V(-1, 1, 1), .24 + .03 * (i % 2), .27, .075, 40 + i, .008), lit(DEEP, PALE, -.7, .7), 'stone', 'head', smooth=False, mirror=True, vary=.12)
    # eyes
    e, o, al = V(-.455, 1.33, .945), unit(V(-1, .62, .10)), V(.35, 1, -.30)
    k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    k.add(almond(e - o * .02, o, al, .27, .17, .05), '#1d1226', 'skin', 'eye_l', mirror=True)
    k.add(almond(e, o, al, .22, .13, .055), '#35c46a', 'eye', 'eye_l', glow=.45, mirror=True)
    k.add(almond(e + o * .034, o, (0, 0, 1), .105, .036, .026), '#0a1210', 'eye', 'eye_l', mirror=True)
    k.add(ball(e + o * .056 + V(0, .025, .03), .012, 1), '#ffffff', 'eye', 'eye_l', glow=.5, mirror=True)

    # Lower jaw with tongue and teeth
    jw = [(.20, 2.08, .68), (.26, 1.98, .69), (.16, 2.02, .40), (.40, 1.58, .68), (.34, 1.50, .27), (.50, 1.14, .68), (.48, 1.08, .34), (.27, 1.05, .16), (.47, .86, .62), (.42, .86, .32)]
    jm = hull([(s * x, y, z) for x, y, z in jw for s in (-1, 1)], .02)
    k.add(jm, lambda v, n: mix(mix(SAND, SANDY, smooth(-.7, .6, n[:, 2])), '#7a2f3f', (n[:, 2] > .8) & (np.abs(v[:, 0]) < .47)), 'stone', 'jaw', smooth=False, fit=True)
    k.add(chip(tube([(0, 1.2, .66), (0, 1.6, .69), (0, 1.93, .685)], [.20, .20, .10], 8, 8, .22), .004), '#b95468', 'skin', 'jaw')
    k.add(hull([(s * x, y, z) for x, y, z in ((.24, 1.98, .70), (.38, 1.55, .69), (.44, 1.14, .69), (.20, 1.9, .73), (.38, 1.14, .73)) for s in (-1, 1)]), '#5e2436', 'skin', 'head', smooth=False)
    jl = lambda t: curve([(.0, 2.08, .60), (.18, 2.07, .60), (.27, 1.96, .59), (.385, 1.58, .56), (.49, 1.14, .55), (.47, .90, .54)], 61)[int(t * 60)]
    for row, (dz, dx, h, cnt) in enumerate(((-.21, .90, .17, 5), (-.02, 1.0, .165, 6))):                  # sand scales on it
        for i in range(cnt):
            t = (i + .5 * (row == 0) + .15) / cnt * .96; p = jl(t); q = jl(min(1, t + .04)) - jl(max(0, t - .04)); out = unit(V(q[1], -q[0], 0)); out = -out if out[0] < 0 else out
            if t < .12: out = V(.15, 1, 0)
            pp = V(-p[0] * dx, p[1] - (1 - dx) * .4, p[2] + dz); oo = unit(out * V(-1, 1, 1) + V(0, 0, -.1 - .7 * (row == 0)))
            k.add(plate(pp, oo, (0, 0, 1), (.155, h), .09, int(r.integers(999)), 6, 0), lit(SAND, SANDY, -.8, .6), 'stone', 'jaw', smooth=False, mirror=True, vary=.08)
    for t, h in ((.09, .10), (.24, .19), (.39, .10), (.53, .15), (.68, .09), (.80, .11)):                # teeth rise before the lip
        p = lip(t) * V(-1, 1, 1); q = lip(min(1, t + .03)) - lip(max(0, t - .03)); out = unit(V(q[1], -q[0], 0)); out = (-out if out[0] < 0 else out) * V(-1, 1, 1)
        if t < .1: out = V(-.2, 1, 0)
        k.add(kit_bm(cone(p + out * .045 + V(0, 0, -.09), p + out * .085 + V(0, 0, h - .03), h * .20 + .034, out * .015, 5, 4)), grad('z', (.62, '#c9ac88'), (.85, '#f3e3c4')), 'bone', 'jaw', smooth=False, mirror=True)
    for t, h in ((.16, .06), (.31, .08), (.46, .07), (.61, .06)):
        p = lip(t) * V(-.86, .975, 1); k.add(cone(p + V(0, 0, .02), p + V(0, 0, -h - .03), .04, sides=5, rings=3), '#e6d3b2', 'bone', 'head', smooth=False, mirror=True)

    # Scales on the back: overlapping rows, from the tail forwards --------------
    first = len(k.parts)
    def bone_at(y): return ['neck1', 'body', 'tail1', 'tail2', 'tail3', 'tail4'][int(np.searchsorted([-.75, .98, 1.30, 1.66, 1.93], -y))]
    axis = curve([(.95, .86, .52), (.46, .82, .58), (-.12, .78, .56), (-.75, .77, .50), (-1.02, .74, .36), (-1.38, .62, .27), (-1.72, .58, .20), (-1.98, .69, .14), (-2.10, .92, .09)], 200)
    for i, y in enumerate((-2.07, -1.98, -1.84, -1.68, -1.50, -1.30, -1.08, -.84, -.60, -.36, -.12, .12, .36, .60, .82)):
        c = axis[np.argmin(np.abs(axis[:, 0] - y))]; big = c[2] / .55; j = np.argmin(np.abs(axis[:, 0] - y)); g = axis[min(j + 4, 199)] - axis[max(j - 4, 0)]; back = unit(V(0, g[0], g[1]))
        angs = [-76, -47, -16, 16, 47, 76] if i % 2 else [-62, -31, 0, 31, 62]
        if y > -1.9 and y < -1.0: angs = [-70, -35, 0, 35, 70] if i % 2 else [-90, -52, -17, 17, 52, 90]
        if big < .4: angs = [-60, 0, 60]
        for a in sorted(angs, key=lambda a: -abs(a)):
            up = np.cross(V(1, 0, 0), -back); up = up if up @ V(0, -.4, 1) > 0 else -up
            d = V(math.sin(math.radians(a)), 0, 0) + up * math.cos(math.radians(a)); p, n = skin(k, (0, c[0], c[1]), d, .025 if y < -.95 else .0)
            w = .40 * big ** .8 * r.uniform(.94, 1.08); L = (.42 if abs(a) < 60 else .46) * big ** .55
            k.add(shard(p - back * L * .30, unit(back * 1.0 - n * (back @ n) + V(d[0] * .12, 0, -.35 * abs(d[0]))), unit(n + V(0, .20, 0)), L, w, .085 * big ** .5, i * 11 + int(a) + 90, .008 if big > .6 else 0, blunt=.08),
                  lit(DEEP, PALE, -.35, .9), 'stone', bone_at(y), smooth=False, vary=.13)

    # Coral comb -----------------------------------------------------------------
    def spike(p, n, h, lean=.78, wide=.33, bone='body', twin=True, seed=0):
        n = unit(n); b = unit(V(0, -1, 0) - n * n[1] * -1); at = V(p) - n * .05
        m = kit_bm(blade([at + b * -.02, at + n * h * .40 + b * h * lean * .22, at + n * h * .76 + b * h * lean * .60, at + n * h + b * h * lean * 1.05], [h * wide, h * wide * .92, h * wide * .50, .002], [h * .17, h * .15, h * .07, .002], b, 6, h * .012, seed, .2))
        k.add(m, coral(m), 'crystal', bone, smooth=False, glow=.04 + .10 * m.t)
        if twin:
            a2 = at - b * h * wide * .75 + V(.03, 0, 0); m = kit_bm(blade([a2, a2 + n * h * .32 + b * h * .10, a2 + n * h * .58 + b * h * .32], [h * wide * .60, h * wide * .46, .002], [h * .19, h * .14, .002], b, 4, h * .012, seed + 1, .2)); k.add(m, coral(m), 'crystal', bone, smooth=False, glow=.04 + .10 * m.t)
    def comb(x, y, h, **kw):
        p, n = k.on_body((x, y, 3), (0, 0, -1)); kw.setdefault('bone', bone_at(y)); spike(p, unit(n * .7 + V(x * 1.4, 0, .6)), h, seed=int(abs(y * 100 + x * 37)), **kw)
    comb(0, 1.00, .18, bone='head', twin=False); comb(0, .82, .36); comb(0, .52, .68); comb(0, .14, .52, lean=.55)
    comb(0, -.98, .40, bone='tail1')
    for sx in (-1, 1):
        comb(sx * .26, .74, .30, twin=False); comb(sx * .31, .32, .33); comb(sx * .45, .56, .27, twin=False); comb(sx * .49, .10, .26, twin=False)
        comb(sx * .37, -.84, .30, twin=False); comb(sx * .45, -.62, .24, twin=False)
        comb(sx * .20, -1.14, .20, twin=False, bone='tail1'); comb(sx * .13, -1.46, .14, twin=False, bone='tail2')
    for y, h, b in ((-1.24, .32, 'tail2'), (-1.52, .26, 'tail2'), (-1.77, .24, 'tail3')): comb(0, y, h, bone=b)
    spike(V(0, -2.05, .90), V(0, -.35, 1), .46, -.35, .22, 'tail4', True, 9); spike(V(0, -1.96, .80), V(0, .45, 1), .24, .2, .25, 'tail4', False, 11)

    # Legs: purple slabs, sand toes, dark claws ------------------------------------
    for n, (h, b, c, t) in legs.items():
        s = 1 if n == 'leg1' else .95; A, B, C = n + '_l_a', n + '_l_b', n + '_l_c'
        def ls(m, col, bone, kind='stone'): k.add(m, col, kind, bone, smooth=False, mirror=True, vary=.10)
        for i, (t0, a, w, L, q) in enumerate(((.98, 0, .30, .34, B), (.62, -50, .27, .32, B), (.62, 45, .28, .32, B), (.30, 5, .30, .32, B))):
            p0 = b * t0 + c * (1 - t0); d = rot('z', a) @ V(-1, .12, .05); p, nn = skin(k, p0, d)
            ls(shard(p + V(0, 0, .15), V(0, 0, -1) + d * .06, d, L, w, .075, 90 + i, .0, blunt=.10), lit(DEEP, PALE, -.6, .6), q)
        for i, (x, dy) in enumerate(((-.62, -.08), (-.66, .12), (-.84, .02))):
            p, nn = k.on_body((x if n == 'leg1' else x + .07, h[1] + dy, 2), (0, 0, -1)); ls(plate(p, nn + V(-.2, 0, 0), (-1, 0, -.3), (.15, .16), .09, 60 + i, 7, 0), lit(DEEP, PALE), A)
        f = c + V(0, .10, -.05)
        for i, a in enumerate((62, 24, -12, -48)):
            d = rot('z', a) @ V(0, 1, 0)
            ls(rock(f + d * .20 * s + V(0, 0, -.005), (.10, .10, .082), 8 + i, 12, 0), lit(SAND, SANDY), C)
            ls(kit_bm(blade([f + d * .22 * s + V(0, 0, .02), f + d * .33 * s + V(0, 0, .01), f + d * .42 * s + V(0, 0, -.07)], [.066, .055, .008], [.066, .055, .008], (0, 0, 1), 4, .003, i)), lit('#2e2028', '#6a4c52'), C, 'claw')

    for p in k.parts[first:]:                                                       # straps lie on the scales, too
        if p['kind'] == 'stone' and not any('leg' in b for b in p['weights']): p['fit'] = True
    k._bvh = None

    # Saddle --------------------------------------------------------------------------
    top = V(0, -.44, 1.44); LE = '#6e3f3d'
    k.sockets(top, top + V(-.23, .40, .19), (-.47, -.19, .99), 'body', (0, 2.28, .72), 'head', (0, 1.1, 1.75))
    k.layer = 'saddle'
    k.seat(top, .64, .50, .44, color=LE, shell='#4d2f2f', rim='#5a3634', rim_kind='leather', panel='#5d3537', emblem=None, lean=14)
    k.add(hull([(x, y, z) for x in (-.25, .25) for y, z in ((-.74, 1.36), (-.16, 1.36), (-.72, 1.22), (-.18, 1.22))], .02), '#4d2f2f', 'leather', 'seat')
    for sx in (-1, 1):                                                             # tusk-shaped grips
        q = [top + V(sx * .22, .28, -.07), top + V(sx * .25, .40, .02), top + V(sx * .235, .42, .16), top + V(sx * .20, .50, .28)]
        k.add(tube(q, [.052, .048, .038, .006], 8, 12), grad('z', (1.42, '#b8986c'), (1.68, '#efe0bd')), 'bone', 'seat', smooth=True)
        k.add(ring(q[1], q[2] - q[0], .052, .014, 10, 5), GOLD, 'metal', 'seat'); k.add(ring(q[2], q[3] - q[1], .042, .010, 10, 5), GOLD, 'metal', 'seat')
        k.add(hull([top + V(sx * x, y, z) for x, y, z in ((.20, .22, -.12), (.30, .22, -.12), (.20, .22, -.02), (.29, .22, -.02), (.21, .34, -.10), (.28, .34, -.10), (.21, .34, .0), (.28, .34, .0))], .012), '#5a3634', 'leather', 'seat')
        k.add(hull([top + V(sx * x, y, z) for x, y, z in ((.26, .20, -.07), (.26, -.26, -.07), (.31, .16, -.30), (.31, -.22, -.30), (.345, .16, -.30), (.345, -.22, -.30), (.30, .20, -.07), (.30, -.26, -.07))], .012), LE, 'leather', 'seat')
    k.girth((0, -.04, .80), (0, 1, 0), 0, 360, .13, .012, 60, buckles=(200, 340), color=LE)
    k.girth((0, -.36, .78), (0, 1, 0), 0, 360, .11, .012, 60, buckles=(192, 348), color='#5a3634')
    k.stirrup((-.50, -.19, 1.32), .19, 'body', size=.09, width=.05); k.stirrup((.50, -.19, 1.32), .19, 'body', size=.09, width=.05, side=1)
    k.layer = 'reinforced'
    B = rot('x', 14)
    arch = [B @ V(x, 0, z) + top + V(0, -.31, .03) for x, z in ((-.25, .06), (-.25, .24), (-.17, .43), (0, .485), (.17, .43), (.25, .24), (.25, .06))]
    k.add(tube(arch, .020, 7, 30), GOLD, 'metal', 'seat', smooth=True)
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .285, .26, -.03), top + V(sx * .30, .05, -.08), top + V(sx * .30, -.28, -.05)], .022, 7, 12), GOLD, 'metal', 'seat', smooth=True)
        k.add(hull([top + V(sx * x, y, z) for x, y, z in ((.27, -.26, -.10), (.33, -.26, -.10), (.27, -.20, .02), (.33, -.22, .0), (.26, -.40, .12), (.29, -.40, .12), (.27, -.40, -.08), (.31, -.40, -.08))], .010), GOLD, 'metal', 'seat')
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .345, -.03, -.17), (sx, 0, .1), (0, 0, 1), .055, '#ff7d78', 'seat')
    k.gem(B @ V(0, .03, .30) + top + V(0, -.31, .03), (0, 1, .25), (0, 0, 1), .05, '#ff7d78', 'seat')
    k.layer = 'armor'
    for sx in (-1, 1):
        b = 'leg1_l_a' if sx < 0 else 'leg1_r_a'
        for i, (x, z, w) in enumerate(((.64, 1.17, .20), (.84, 1.03, .19), (.99, .83, .17))):
            k.add(plate((sx * x, .46, z), (sx * (.5 + i * .5), .05, 1 - i * .3), (sx, 0, -.6), (w * 1.15, w * .72), .06, 5 + i, 8, .012), '#b39c8c', 'metal', b)
            k.add(ball((sx * (x + .02), .46, z + .045), .035, 1), GOLD, 'metal', b)
        k.strap([(sx * .48, .46, 1.24), (sx * .64, .46, 1.20)], [(sx * .4, 0, 1)] * 2, .10, .014, LE, bone=['body', b])
    k.layer = 'bags'
    k.roll((-.30, -.93, 1.40), (.30, -.93, 1.40), .105, '#6e4340', 'body')
    k.add(hull([(x, y, z) for x in (-.20, .20) for y, z in ((-.80, 1.33), (-1.02, 1.30), (-.80, 1.12), (-1.0, 1.10))], .015), '#4d2f2f', 'leather', 'body')
    for sx in (-1, 1): p, n = k.on_body((sx * 2, -.62, 1.0), (-sx, 0, 0), .02); k.bag(p + V(0, 0, .06), (sx, -.1, .35), (0, 0, 1), (.26, .22, .13), bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.20, 1.06), (-sx, 0, 0), .04); k.banner(p + V(sx * .03, 0, .06), (sx, 0, .30), (0, 0, 1), (.22, .44), '#7b3f6b', bone='body')
    # bridle around the upper snout, rings and reins
    P, O = k.loop((0, 1.62, .84), (0, 1, 0), -8, 188, 24, .07); k.strap(P, O, .085, .014, LE, bone='head')
    for sx, q in ((-1, P[-1]), (1, P[0])):
        k.add(ring(q + V(sx * .03, 0, -.03), (sx, 0, 0), .068, .017, 14, 6), GOLD, 'metal', 'head')
        k.rein([q + V(sx * .04, -.05, -.04), (sx * .62, 1.22, .66), (sx * .66, .72, 1.08), (sx * .50, .16, 1.34), top + V(sx * .27, .36, .0)], .015, LE, ['head', 'neck1', 'body', 'seat'])
