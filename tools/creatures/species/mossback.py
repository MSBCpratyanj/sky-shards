from kit import *

SKIN, SAND, SHELL, MOSS = '#8f80a3', '#cdb193', '#6a4f6b', ('#2f8a66', '#6fc08a')

def build(k):
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.1, .95), 'root', (0, .4, 1.0))
    k.bone('neck1', (0, .85, 1.05), 'body'); k.bone('neck2', (0, 1.15, 1.2), 'neck1'); k.bone('head', (0, 1.42, 1.34), 'neck2', (0, 1.85, 1.36))
    k.bone('jaw', (0, 1.52, 1.18), 'head', (0, 1.9, 1.16)); k.bone('eye_l', (-.29, 1.70, 1.42), 'head')
    k.chain(['tail1', 'tail2'], [(0, -1.08, .82), (0, -1.28, .72), (0, -1.5, .60)], 'body')
    for n, y, x in (('leg1', .72, -.60), ('leg2', -.72, -.60)):
        k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], [(x * .92, y, .84), (x * 1.06, y + .03, .46), (x * 1.08, y + .02, .13), (x * 1.08, y + .22, .06)], 'body')

    # Skin: body, neck, head, legs and tail in one piece -------------------
    legs = [tube([(x * .86, y, .95), (x, y + .02, .62), (x * 1.03, y + .02, .30), (x * 1.05, y + .04, .0)], [.36, .37, .345, .35], 14, 14) for x in (-.62, .62) for y in (.72, -.72)]
    body = blend([ball((0, 0, .98), (.70, 1.08, .40), 4), ball((0, .75, 1.0), (.50, .42, .34), 3),
        tube([(0, .7, 1.0), (0, 1.12, 1.16), (0, 1.50, 1.36)], [.40, .34, .33], 14, 12),
        ball((0, 1.56, 1.44), (.40, .42, .33), 4), ball((0, 1.86, 1.34), (.335, .29, .235), 4), ball((0, 1.64, 1.26), (.36, .36, .20), 3),
        tube([(0, -.95, .85), (0, -1.25, .72), (0, -1.55, .58)], [.22, .13, .03], 10, 8)] + legs, .035, 5, 4600)
    def hide(v, n):
        z = v[:, 2]; y = v[:, 1]
        t = smooth(.18, .62, z + n[:, 2] * .05)                               # legs: sand at the feet
        torso = smooth(.80, 1.08, z + .1 * n[:, 2]); torso = np.where((np.abs(v[:, 0]) > .26) & (z < .92), t, torso)
        line = 1.05 + .27 * smooth(.9, 1.75, y)                               # throat and chin are sand
        head = smooth(line - .06, line + .10, z + .10 * n[:, 2] - .10 * n[:, 1])
        return mix(SAND, SKIN, np.where(y > 1.0, head, torso))
    k.add(body, hide, 'scales', ['body', 'neck1', 'neck2', 'head', 'tail1', 'tail2'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], fit=True)

    # Face
    smile = [k.on_body((x, 2.8, 1.262 + .42 * x * x), (0, -1, 0), .000)[0] for x in np.linspace(-.29, .29, 13)]
    k.add(tube(smile, .0095, 5, 26), '#4c3b4e', 'skin', 'head')
    p, n = k.on_body((-1, 1.76, 1.47), (1, 0, 0), -.022); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    k.eye(p, unit(n + V(-.2, .35, .05)), .088, ring_color='#6f6184')
    for x in (-.07,):
        p, n = k.on_body((x, 2.8, 1.42), (0, -1, 0), -.004); k.add(ball(p, (.012, .012, .024), 2), '#4c3b4e', 'skin', 'head', mirror=True)

    # Toes
    for leg, y in (('leg1', .72), ('leg2', -.72)):
        for a in (-52, -18, 18, 52):
            d = rot('z', a + 6) @ V(0, 1, 0)
            k.add(ball(V(-.65, y + .04, .075) + d * .335, (.088, .10, .095), 2, rot('z', a + 6)), '#57424f', 'claw', leg + '_l_c', mirror=True)

    # Shell: rows of stone plates, each lying on the one below --------------
    k.add(ball((0, -.08, 1.12), (.80, 1.10, .50), 4), '#4a3650', 'stone', 'body', fit=True, smooth=True)
    r = np.random.default_rng(4)
    for low, count, size, start in ((.05, 11, (.33, .27), 0), (.50, 8, (.34, .28), .5), (.92, 5, (.33, .28), .2)):
        for i in range(count):
            a = 2 * math.pi * (i + start) / count
            d = V(math.sin(a) * math.cos(low), math.cos(a) * math.cos(low), math.sin(low))
            if d[1] > .9: continue                                             # room for the neck
            at = V(0, -.08, 1.12) + d * V(.84, 1.13, .54)
            out = unit(d / V(.84, 1.13, .54) + V(0, 0, 1.0 if low < .3 else .55))  # lower edges stand out
            m = plate(at, out, (d[0], d[1], -1.6), (size[0] * r.uniform(.92, 1.08), size[1] * r.uniform(.95, 1.1)), .15, int(r.integers(999)), 8, .026)
            k.add(m, _shade(SHELL, r.uniform(.9, 1.2)), 'stone', 'body', fit=True)
    k.add(plate((0, -.12, 1.70), (0, 0, 1), (0, 1, 0), (.34, .46), .14, 7, 9, .026), _shade(SHELL, 1.1), 'stone', 'body', fit=True)
    for x, y, z, s in ((-.56, .84, 1.30, .20), (-.36, 1.00, 1.42, .15)):
        k.add(rock((x, y, z), (s, s * 1.15, s * .72), 3, 14, .018), '#84778b', 'stone', 'body', mirror=True)

    # Moss, flowers and crystals on the shell
    def on_shell(x, y): return k.on_body((x, y, 3), (0, 0, -1), .0)
    for i, (x, y, s) in enumerate([(-.30, .62, .22), (.32, .58, .22), (0, .80, .20), (-.62, .10, .20), (.60, .22, .22), (-.60, -.62, .22), (.62, -.55, .22), (0, -.98, .24), (-.42, -.86, .18), (.40, -.88, .18), (-.36, .22, .18), (.40, -.10, .16)]):
        p, n = on_shell(x, y); k.cover(p, unit(n + V(x, y * .6, 0) * .35), s, MOSS, 'body', 46, .11, i, .9)
    p, n = k.on_body((0, 1.44, 3), (0, 0, -1)); k.cover(p, n + V(0, -.5, 0), .20, MOSS, 'head', 34, .10, 40, .6)
    for i, (x, y, s) in enumerate([(-.34, .66, .105), (-.14, .80, .09), (.34, .60, .105), (-.62, -.62, .10), (.60, -.56, .105), (-.30, -.92, .10), (.12, -1.0, .095), (.64, .22, .09), (.16, .84, .085)]):
        p, n = on_shell(x, y); k.flower(p + n * .03, n + V(x * .3, y * .3, .6), s, '#ee7f90', '#f7c868', .17)
    p, n = on_shell(-.12, .40); k.crystals(p, V(-.05, .10, 1), .52, '#55e4ea', 3, 'body', .5, .5, 5)
    p, n = k.on_body((-2, -.02, 1.36), (1, 0, 0)); k.cover(p, n, .16, MOSS, 'body', 34, .10, 60, 1.1); k.crystals(p, unit(n * .6 + V(0, 0, .9)), .27, '#55e4ea', 1, 'body', .5, .5, 6)
    p, n = k.on_body((2, -.30, 1.38), (-1, 0, 0)); k.cover(p, n, .16, MOSS, 'body', 34, .10, 61, 1.1); k.crystals(p, unit(n * .6 + V(0, 0, .9)), .25, '#55e4ea', 2, 'body', .5, .5, 8)

    # Saddle: a platform that bridges the shell -----------------------------
    top = V(0, -.30, 1.90)
    k.sockets(top + V(0, .02, .0), top + V(-.17, .50, .20), (-.50, .22, 1.48), 'body', (0, 2.14, 1.24), 'head', (0, 1.55, 2.0))
    k.layer = 'saddle'
    k.seat(top, .74, .56, .42, emblem='leaves')
    k.handle(top + V(-.27, .52, -.10), top + V(.27, .52, -.10), .26, (0, .12, 1), .030, wood=GOLD)
    for x in (-.24, .24):
        for y in (-.32, .30):
            p, n = k.on_body((x, top[1] + y, 3), (0, 0, -1), -.02)
            k.add(tube([p, V(x, top[1] + y, 1.84)], .040, 8, 3), WOOD, 'wood', 'seat')
            k.add(ring((x, top[1] + y, 1.80), (0, 0, 1), .042, .013, 10, 5), GOLD, 'metal', 'seat')
    k.girth((0, -.30, 1.05), (0, 1, 0), 74, 466, .13, .012, 60, buckles=(200, 340), color=BROWN)
    p, o = k.loop((0, -.30, 1.05), (0, 1, 0), 60, 120, 5, .02)
    k.stirrup((-.70, -.02, 1.52), .22, 'body')
    k.stirrup((.70, -.02, 1.52), .22, 'body', side=1)

    k.layer = 'reinforced'
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .31, .46, -.075), top + V(sx * .33, 0, -.105), top + V(sx * .31, -.44, -.05)], .022, 7, 16), GOLD, 'metal', 'seat', smooth=True)
        for y in (-.2, .15): k.buckle(top + V(sx * .335, y, -.09), (sx, 0, 0), (0, 0, 1), .040, GOLD, 'seat')
        P, O = k.loop((0, -.30, 1.05), (0, 1, 0), 180 if sx < 0 else 0, 181 if sx < 0 else 1, 3, .024)
        k.buckle(P[1], O[1], (0, 0, 1), .10, GOLD, 'skin', emblem=True)
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .30, .53, .02), (sx * .8, .5, 0), (0, 0, 1), .058, bone='seat')
    k.gem(top + V(0, -.45, .43), (0, .9, .3), (0, 0, 1), .045, bone='seat')
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, -.68, 1.38), (-sx, 0, 0), .0)
        k.bag(p + V(sx * .01, 0, -.02), (sx, -.12, .05), (0, 0, 1), (.44, .32, .20), bone='body')
        k.roll(p + V(sx * .11, -.22, .25), p + V(sx * .11, .22, .25), .085)
    k.layer = 'armor'
    for i, (y, w) in enumerate(((1.02, .34), (1.22, .30))):
        P, O = k.loop((0, y, 1.12 + i * .1), (0, 1, .45), 25, 155, 9, .03)
        k.strap(P, O, .19, .025, '#7f7a86', GOLD, ['neck1', 'neck2', 'body'], 'metal')
    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, .10, 1.42), (-sx, 0, 0), .02); k.banner(p + V(sx * .03, 0, .06), (sx, 0, .25), (0, 0, 1), (.24, .42), bone='body')
    k.lantern(top + V(-.30, .60, .06), .06, bone='seat')

def _shade(c, f): return lighter(c, f)
