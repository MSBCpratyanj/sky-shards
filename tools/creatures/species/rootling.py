from kit import *

BARK, LIMB, PALE, FACE, LEAF, LIME, CORAL, BUD = '#6f5138', '#96623f', '#c08a60', '#c99c74', '#5f8a4a', '#c3cc6a', '#e5655a', '#ffca70'
GREEN, POLE = '#77834c', '#a87a4a'

def build(k):
    k.zoom = .80
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, .30, 1.00), 'root', (0, .32, 1.25)); k.bone('neck1', (0, .36, 1.36), 'body'); k.bone('head', (0, .42, 1.50), 'neck1', (0, .60, 1.85))
    k.bone('jaw', (0, .56, 1.56), 'head', (0, .95, 1.56)); k.bone('eye_l', (-.28, .84, 1.76), 'head'); k.bone('ear_l', (-.38, .42, 1.80), 'head', (-.74, .22, 1.92))
    A = [V(-.20, .34, 1.20), V(-.50, .38, 1.12), V(-.76, .56, 1.08)]; k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], A + [V(-1.02, .74, 1.05)], 'body')
    L1 = [V(-.17, .32, .86), V(-.27, .40, .48), V(-.28, .33, .13)]; k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], L1 + [V(-.30, .60, .05)], 'body')
    L2 = [V(-.20, -1.12, 1.02), V(-.30, -1.02, .55), V(-.31, -1.22, .14)]; k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], L2 + [V(-.33, -.96, .05)], 'body')
    r = np.random.default_rng(6)

    # The sprite: torso, legs of root, twig arms -----------------------------
    def roots(c, ways, size=1.0):
        """Toes of root spreading from an ankle."""
        out = []
        for a, L in ways:
            w = rot('z', a) @ V(0, 1, 0); e = c + w * L; out.append(tube([c + V(0, 0, .05), c + w * L * .5 + V(0, 0, -.005), V(e[0], e[1], .055 * size)], [.085 * size, .070 * size, .060 * size], 9, 8)); out.append(ball((e[0], e[1], .055 * size), .063 * size, 2))
        return out
    parts = [tube([(0, .32, .76), (0, .31, .92), (0, .32, 1.10), (0, .34, 1.28), (0, .38, 1.52)], [.16, .265, .255, .205, .13], 14, 14)]
    for sx in (-1, 1):
        f = V(-sx, 1, 1)
        parts += [tube([L1[0] * f, V(-.24, .36, .72) * f, V(-.265, .40, .56) * f, L1[1] * f, V(-.28, .36, .30) * f, L1[2] * f], [.185, .190, .135, .100, .095, .105], 12, 18)] + roots(V(sx * .28, .33, .09), [(-sx * a, L) for a, L in ((-32, .30), (4, .33), (40, .30), (165, .20))])
        parts += [tube([A[0] * f, (A[0] + A[1]) / 2 * f + V(0, 0, .02), A[1] * f, (A[1] + A[2]) / 2 * f, A[2] * f], [.085, .062, .064, .058, .078], 10, 14)]
        for w, L in ((V(-.35, .90, .25), .26), (V(-.95, .30, .18), .27), (V(-.62, .55, -.70), .22)):
            w = unit(w * f); b = A[2] * f; parts += [tube([b, b + w * L * .55 + V(0, 0, .015), b + w * L + V(0, 0, -.02)], [.066, .050, .056], 9, 8), ball(b + w * L + V(0, 0, -.02), .060, 2)]
    skin = blend(parts, .024, 4, 5200)
    def hide(v, n):
        x, y, z = v.T; hand = smooth(.45, .95, np.abs(x)); foot = smooth(.62, .10, z); hip = smooth(.92, .72, z)
        c = mix(mix(BARK, LIMB, np.maximum(hip, smooth(.22, .40, np.abs(x)))), rgb(PALE), np.maximum(hand, foot) * .85)
        return mix(c, c * .72, smooth(.2, -.8, n[:, 2]) * .5)
    k.add(skin, hide, 'stone', ['body', 'neck1'] + [f'{l}_{s}_{p}' for l in ('leg1', 'arm') for s in 'lr' for p in 'abc'], smooth=True, fit=True)

    # Head: one smooth block of wood with a heavy brow -------------------------
    head = blend([ball((0, .52, 1.74), (.42, .40, .285), 4), ball((0, .72, 1.68), (.385, .33, .215), 4), ball((0, .92, 1.655), (.25, .16, .135), 3), ball((0, .62, 1.56), (.34, .33, .14), 3), ball((0, .74, 1.86), (.27, .22, .115), 3)], .030, 5, 2200)
    def wood(v, n): return mix(mix('#9c6a48', FACE, smooth(1.46, 1.66, v[:, 2])), rgb('#e2c096'), smooth(1.72, 1.98, v[:, 2] + .10 * n[:, 1] + .04 * n[:, 2]))
    k.add(head, wood, 'skin', 'head', smooth=True, fit=True)
    hit = lambda s, d: _hit(head, s, d)
    mouth = []
    for a in np.linspace(-80, 80, 25):
        d = V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0); z = 1.648 - .085 * smooth(12, 80, abs(a)); mouth.append(hit(V(0, .62, z) + d * 2, -d)[0])
    k.add(tube(mouth, [.005] + [.013] * 23 + [.005], 6, 46), '#5a3627', 'skin', 'head'); k.add(tube([p + V(0, 0, .024) + unit(p - V(0, .6, 1.64)) * .004 for p in mouth[4:-4]], [.004] + [.012] * 15 + [.004], 6, 30), '#c89b71', 'skin', 'head', smooth=True)
    p, n = hit(V(0, .60, 1.765) + V(-.62, .78, .02) * 2, V(.62, -.78, -.02)); o = unit(n + V(0, .1, 0)); fr = frame(p, o, (0, 0, 1)); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    k.add(ring(p + o * -.002, o, .102, .017, 18, 6, 1.12, (0, 0, 1)), '#8a5a3f', 'skin', 'head', mirror=True, smooth=True)
    k.add(ball((0, 0, -.012), (.096, .106, .030), 3).at(fr), '#3b211a', 'eye', 'eye_l', mirror=True)
    k.add(ball((.006, 0, .006), (.054, .080, .030), 3).at(fr), lambda v, n: mix('#ffbe3f', '#fff0a8', smooth(-.05, .06, v[:, 2] - p[2])), 'glow', 'eye_l', glow=.6, mirror=True, smooth=True)
    # leaf-shaped ears of bark, splinters on the crown
    prof = (.30, .80, 1.0, .88, .52, .04)
    for b, w, L, W, c in ((V(-.36, .44, 1.79), V(-.80, -.42, .34), .42, .20, '#8b5b40'), (V(-.38, .46, 1.65), V(-.80, -.50, -.16), .27, .14, '#a06a4c')):
        up = V(-.25, .75, .45); m = leaf(b, w, up, L, W, .05, .30, .035, 6, prof); k.add(m, mix(c, lighter(c, .72), m.t), 'bark', 'ear_l', mirror=True, smooth=50)
        m = leaf(b + unit(w) * .05 + unit(up) * .008, w, up, L * .78, W * .60, .05, .30, .008, 6, prof); k.add(m, mix('#7d4a40', '#b0705a', m.t), 'skin', 'ear_l', mirror=True, smooth=50)
    for x, y, L, a in ((0, .62, .22, .1), (-.09, .52, .20, -.35), (.09, .52, .20, .35), (-.02, .42, .24, -.1), (.13, .38, .17, .5), (-.14, .38, .17, -.5), (.04, .30, .20, .2)):
        q, n = hit((x, y, 3), (0, 0, -1)); m = leaf(q - n * .02, unit(V(a, -.75, .62)), V(0, .5, 1), L, .11, .1, -.35, .035, 4, 'plate'); k.add(m, mix(FACE, '#e8cda0' if x else '#b7bb7c', m.t), 'bark', 'head')

    # Branches with coral leaves and glowing buds ------------------------------------
    def branch(points, radii, bone): m = tube(points, radii, 8, len(points) * 4); k.add(m, lambda v, n: mix('#7a4c34', '#9a6545', smooth(-.5, .8, n[:, 2])), 'bark', bone, smooth=True)
    def bud(at, bone, size, color=BUD): k.add(ball(at, (size, size, size * 1.05), 3), lambda v, n: mix(color, '#ffeab0', smooth(.0, .9, n[:, 2])), 'glow', bone, glow=.32, smooth=True)
    def spray(at, way, size, bone, count, seed, face):
        q = np.random.default_rng(seed); w = unit(way); s = unit(np.cross(w, V(0, 0, 1))); u = np.cross(s, w)
        side = unit(np.cross(V(face), w))                                                        # the fan lies across `face`
        for i in range(count):
            a = (i / (count - 1) - .5) * 2; d = unit(w * (1.05 - .70 * abs(a)) + side * a * 1.05 + np.cross(side, w) * (.12 if i % 2 else -.12)); L = size * (1 - .30 * abs(a)) * q.uniform(.9, 1.08)
            up = unit(np.cross(d, side - d * (side @ d)) * 1.0 + side * (.22 if i % 2 else -.22)); up = unit(up - d * (up @ d))
            m = leaf(V(at) - d * .02, d, up, L, L * .52, .16, .26, .022, 6, (.14, .62, 1, .95, .62, .04)); k.add(m, mix('#d04e4c', '#f59078', np.clip(m.t * 1.1 + q.uniform(-.15, .15), 0, 1)), 'leaf', bone, smooth=45)
            k.add(tube([V(at) + d * L * t - up * (.16 * L * t * t - .006) for t in (.02, .35, .68, .95)], [.010, .008, .006, .002], 4, 7), '#f9b098', 'leaf', bone, smooth=True)
    k.bone('crest1', (-.17, .44, 1.94), 'head', (-.80, -.02, 2.50))
    branch([V(-.13, .47, 1.88), V(-.24, .40, 2.03), V(-.42, .27, 2.18), V(-.58, .14, 2.32), V(-.76, .02, 2.42), V(-.86, -.06, 2.54)], [.095, .080, .062, .050, .038, .026], 'crest1')
    branch([V(-.56, .16, 2.30), V(-.60, .13, 2.40), V(-.61, .12, 2.47)], [.034, .028, .024], 'crest1'); branch([V(-.78, .01, 2.44), V(-.88, .02, 2.47), V(-.95, .02, 2.47)], [.030, .024, .020], 'crest1')
    branch([V(-.42, .27, 2.18), V(-.56, .06, 2.20), V(-.68, -.10, 2.20)], [.044, .034, .026], 'crest1')
    bud((-.615, .115, 2.515), 'crest1', .060); bud((-.88, -.075, 2.600), 'crest1', .070); bud((-1.0, .02, 2.475), 'crest1', .058, '#f7ad72'); spray((-.68, -.10, 2.20), (-.55, -.80, -.15), .52, 'crest1', 7, 3, (-.75, .35, .55))
    k.bone('crest2', (.14, .44, 1.96), 'head', (.30, .26, 2.45))
    branch([V(.10, .47, 1.90), V(.16, .42, 2.05), V(.20, .34, 2.20), V(.30, .22, 2.32), V(.36, .14, 2.38)], [.090, .076, .062, .048, .034], 'crest2'); branch([V(.18, .38, 2.12), V(.30, .44, 2.24), V(.40, .48, 2.32)], [.046, .034, .024], 'crest2')
    spray((.36, .14, 2.38), (.15, -.60, .55), .54, 'crest2', 8, 4, (-.70, .55, .45)); spray((.36, .16, 2.38), (-.45, .30, .60), .30, 'crest2', 4, 5, (-.70, .55, .45)); spray((.40, .48, 2.32), (.50, .55, .45), .32, 'crest2', 6, 6, (-.55, .75, .35))
    k.bone('crest3', (.26, .62, 1.90), 'head', (.62, .84, 2.22))
    branch([V(.20, .62, 1.84), V(.34, .68, 1.94), V(.48, .76, 2.02), V(.56, .82, 2.14)], [.062, .046, .036, .026], 'crest3'); branch([V(.47, .755, 2.015), V(.60, .84, 2.03)], [.028, .020], 'crest3')
    bud((.57, .83, 2.20), 'crest3', .060); bud((.655, .87, 2.035), 'crest3', .056, '#f7ad72'); branch([V(.54, .81, 2.10), V(.48, .90, 2.15)], [.022, .016], 'crest3'); bud((.465, .925, 2.175), 'crest3', .056)
    k.add(ball((-.50, .21, 2.27), (.045, .045, .03), 1), '#7a4c34', 'bark', 'crest1', smooth=True)

    # Leaf collar
    for row, (z, R, count, L, W, out) in enumerate(((1.36, .16, 10, .47, .26, .50), (1.43, .15, 9, .37, .21, .85))):
        for i in range(count):
            a = (i + .5 * row) * 2 * math.pi / count; d = V(math.sin(a), math.cos(a), 0); b = V(0, .37, z) + d * R; q = L * (1.0 + .18 * d[1]) * r.uniform(.92, 1.08)
            m = leaf(b, unit(d * out + V(0, 0, -.78 + .22 * row)), unit(d + V(0, 0, .8)), q, W, -.10, -.28, .022, 6, (.35, .85, 1, .88, .5, .03))
            t = r.uniform(-.18, .18); k.add(m, mix(LEAF, LIME, np.clip(m.t * .8 + t + .28 + .12 * row, 0, 1)), 'leaf', ['neck1', 'body'], smooth=45)
            e = unit(d * out + V(0, 0, -.78 + .22 * row)); up = unit(unit(d + V(0, 0, .8)) - e * (unit(d + V(0, 0, .8)) @ e)); k.add(tube([b + e * q * s + up * (.10 * q * s * s + .006) for s in (.05, .4, .75, .96)], [.009, .008, .006, .002], 4, 6), '#d7dd92', 'leaf', ['neck1', 'body'], smooth=True)
    young = len(k.parts)

    # Grown: the trunk has grown backwards ----------------------------------------------
    parts = [tube([(0, .36, .98), (0, .12, 1.04), (0, -.25, 1.13), (0, -.70, 1.17), (0, -1.10, 1.13), (0, -1.36, 1.02), (0, -1.52, .92)], [.20, .275, .285, .295, .30, .20, .07], 14, 24)]
    for sx in (-1, 1):
        f = V(-sx, 1, 1); parts += [tube([L2[0] * f, V(-.28, -1.08, .80) * f, L2[1] * f, V(-.30, -1.12, .32) * f, L2[2] * f], [.24, .205, .140, .125, .155], 12, 16)] + roots(V(sx * .31, -1.22, .10), [(-sx * a, L) for a, L in ((-38, .30), (2, .34), (44, .31), (100, .25), (175, .24))], 1.15)
        parts += [tube([(sx * .20, .02, 1.16), (sx * .26, -.35, 1.24), (sx * .24, -.80, 1.28), (sx * .25, -1.10, 1.08), (sx * .28, -1.18, .80)], [.05, .065, .06, .06, .05], 8, 16)]     # a root that winds along the flank
    for a, w in ((90, .05), (55, .045), (122, .05), (15, .05), (165, .045), (-25, .045), (205, .05), (-62, .04), (240, .04)):   # long ridges of bark
        a = math.radians(a); pts = []
        for y, z, q in ((.20, 1.03, .24), (-.15, 1.10, .275), (-.50, 1.15, .285), (-.85, 1.15, .290), (-1.15, 1.11, .28), (-1.38, 1.00, .17)):
            b = a + .14 * math.sin(y * 5 + a * 3); pts.append(V(math.cos(b) * q, y, z + math.sin(b) * q))
        parts.append(tube(pts, [.02, w, w * .8, w * 1.1, w * .9, .02], 7, 18))
    big = blend(parts, .028, 2, 3800)
    grown = lambda v, n: mix(mix('#7a553b', LIMB, smooth(.2, .9, .5 + .5 * n[:, 2])), rgb(PALE), .8 * smooth(.55, .10, v[:, 2]))
    k.add(big, grown, 'stone', ['body'] + [f'leg2_{s}_{p}' for s in 'lr' for p in 'abc'], smooth=True, fit=True)
    for i, (x, y) in enumerate(((-.13, -.10), (.10, -.40), (-.06, -.62), (.14, -.80))):                              # thin roots under the belly
        k.add(tube([V(x, y, .95), V(x * 1.2, y + .03, .74), V(x * 1.1 + .03, y - .02, .60), V(x * 1.4, y - .05, .54)], [.034, .024, .015, .004], 6, 10), '#8a5d42', 'bark', 'body', smooth=True)
    for i, (x, y) in enumerate(((-.16, .02), (.18, -.02), (-.14, -1.28), (.16, -1.24))):
        p, n = k.on_body((x, y, 1.33 if y > -.5 else 3), (0, 0, -1)); k.cover(p, n, .13, ('#4d7d48', '#93b25e'), 'body', 18, .11, 20 + i, .8)
    for b, w, L in ((V(-.10, -1.36, 1.12), V(-.55, -.75, .50), .40), (V(.10, -1.36, 1.12), V(.55, -.75, .50), .40), (V(0, -1.40, 1.12), V(0, -.85, .75), .44), (V(-.12, -1.38, 1.04), V(-.80, -.60, -.05), .34), (V(.12, -1.38, 1.04), V(.80, -.60, -.05), .34), (V(0, -1.46, 1.02), V(0, -1, .10), .36)):
        m = leaf(b, w, V(0, -.2, 1), L, L * .36, .25, .22, .02, 6); k.add(m, mix('#3f8058', '#9fc070', m.t), 'leaf', 'body', smooth=45)

    # Riding platform ---------------------------------------------------------------------
    seat = V(0, -.60, 1.70); deck = 1.545
    k.sockets(seat, seat + V(-.17, .39, .22), (-.35, -.16, 1.30), 'body', (0, 1.16, 1.58), 'head', (0, .50, 2.72))
    k.layer = 'saddle'
    k.seat(seat, .60, .52, 0, color=GREEN, shell='#4a4a30', rim=POLE, sag=.04)
    for i in range(5): k.add(box((-.29 + i * .145, -.63, deck), (.068, .40, .020), .008, segments=1), [POLE, lighter(POLE, .9), lighter(POLE, 1.08)][i % 3], 'wood', 'body')           # deck
    for y in (-.215, -1.045): k.add(box((0, y, deck - .005), (.405, .032, .045), .010, segments=1), lighter(POLE, .92), 'wood', 'body')
    for x in (-.385, .385): k.add(box((x, -.63, deck - .005), (.030, .42, .045), .010, segments=1), lighter(POLE, .92), 'wood', 'body')
    for y in (-.36, -.90):                                                                                               # bearers that sit on the trunk
        p, _ = k.on_body((0, y, 3), (0, 0, -1)); k.add(hull([(x, y + s * .05, z) for s in (-1, 1) for x, z in ((-.30, deck - .03), (.30, deck - .03), (-.25, p[2] - .10), (.25, p[2] - .10))], .012), lighter(WOOD, .85), 'wood', 'body')
    B = rot('x', 14); foot = seat + V(0, -.315, .02); put = lambda m: M(m.v @ B.T + foot, m.f)                                      # straight backrest with a wooden frame
    k.add(put(box((0, 0, .24), (.255, .040, .185), .03)), GREEN, 'leather', 'seat', smooth=50)
    for x in (-.29, .29): k.add(put(box((x, -.01, .20), (.028, .036, .27), .010, segments=1)), POLE, 'wood', 'seat')
    k.add(put(box((0, -.01, .455), (.32, .040, .030), .010, segments=1)), POLE, 'wood', 'seat')
    k.leaves(B @ V(0, .046, .23) + foot, B @ V(0, 1, 0), B @ V(0, 0, 1), .15, 'seat', '#c9d58e')
    for sx in (-1, 1):                                                                                                     # rails around the back
        k.add(tube([(sx * .37, -.52, deck + .02), (sx * .375, -.53, 1.72), (sx * .375, -.62, 1.86), (sx * .370, -.80, 1.90), (sx * .36, -1.02, 1.905)], [.028, .027, .028, .028, .026], 8, 18), POLE, 'wood', 'body', smooth=True); k.add(tube([(sx * .36, -1.02, deck), (sx * .36, -1.02, 1.93)], .027, 8, 3), POLE, 'wood', 'body', smooth=True)
    k.add(tube([(-.36, -1.02, 1.905), (0, -1.08, 1.91), (.36, -1.02, 1.905)], .026, 8, 9), POLE, 'wood', 'body', smooth=True)
    k.handle((-.17, -.225, deck + .02), (.17, -.225, deck + .02), .34, (0, .06, 1), .026, wood=POLE)
    for y in (-.36, -.84):                                                                                                # ropes and a vine around the trunk
        P, O = k.loop((0, y, 1.15), (0, 1, 0), 100, 440, 28, .010, reach=.45); k.strap(P, O, .060, color='#8f7347', edge='#b2945f', kind='rope'); P, O = k.loop((0, y - .06, 1.15), (0, 1, 0), 100, 440, 24, .014, reach=.45); k.strap(P, O, .034, color='#7f8a4c', edge='#a3ad66', kind='rope')
    for y in (-.76, -.50): k.add(tube([(-.42, y, deck), (-.440, y, 1.30), (-.435, y, 1.04), (-.44, y, .80)], .014, 6, 14, twist=7), '#cfae72', 'rope', 'body', smooth=True)       # rope ladder
    for z in (1.30, 1.06, .82): k.add(tube([(-.44, -.80, z), (-.44, -.46, z)], .026 if z > .9 else .032, 8, 2), POLE, 'wood', 'body', smooth=True)
    for sx in (-1, 1):                                                                                                     # steps for the feet
        for x in (.31, .41): k.strap([(sx * x, -.225, deck - .02), (sx * x, -.19, 1.42), (sx * x, -.17, 1.27)], V(sx * (1 if x > .35 else -1), 0, 0), .030, .010, bone='body')
        k.add(box((sx * .36, -.16, 1.262), (.075, .085, .016), .007), POLE, 'wood', 'body')

    k.layer = 'reinforced'
    for sx in (-1, 1):
        for y in (-.215, -1.045): k.add(box((sx * .385, y, deck - .004), (.040, .044, .054), .010, segments=1), GOLD, 'metal', 'body'); k.add(ball((sx * .428, y, deck), (.012, .016, .016), 1), '#e6c877', 'metal', 'body', smooth=True)
        for z in (deck + .05, 1.905): k.add(ring((sx * .36, -1.02, z), (0, 0, 1), .032, .012, 9, 5), GOLD, 'metal', 'body', smooth=True)
        k.add(ring((sx * .375, -.525, 1.62), (0, 0, 1), .032, .012, 9, 5), GOLD, 'metal', 'body', smooth=True); k.add(put(box((sx * .29, -.01, .455), (.040, .048, .040), .010, segments=1)), GOLD, 'metal', 'seat')
        P, O = k.loop((0, -.36, 1.12), (0, 1, 0), 196 if sx < 0 else -18, 200 if sx < 0 else -14, 3, .030, reach=.45); k.buckle(P[1], O[1], (0, 0, 1), .048)
    for y in (-.80, -.46): k.add(ring((-.44, y, .82), (0, 1, 0), .034, .012, 9, 5), GOLD, 'metal', 'body', smooth=True)
    for y in (-.42, -.63, -.84):
        for sx in (-1, 1): k.add(ball((sx * .417, y, deck), (.010, .016, .016), 1), GOLD, 'metal', 'body', smooth=True)
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem((sx * .30, -.180, deck), (0, 1, 0), (0, 0, 1), .032, '#b9a2ff', 'body')
    k.gem(B @ V(0, .035, .455) + foot, B @ V(0, 1, 0), (0, 0, 1), .034, '#b9a2ff', 'seat')
    c = V(-.44, -1.05, 1.33)                                                                                               # hanging crystal
    k.add(tube([c + V(.06, 0, .22), c + V(0, 0, .22), c + V(0, 0, .15)], .010, 5, 6), GOLD, 'metal', 'body', smooth=True)
    k.add(crystal(c, (0, 0, 1), .125, .052, tip=.75, foot=1.0) + crystal(c, (0, 0, -1), .125, .052, tip=.75, foot=1.0), '#a995ff', 'crystal', 'body', glow=.7)
    for i in range(4): a = i * math.pi / 2 + .4; d = V(math.cos(a), math.sin(a), 0); k.add(tube([c + V(0, 0, .15), c + d * .068 + V(0, 0, .02), c + d * .068 - V(0, 0, .02), c - V(0, 0, .14)], .009, 5, 9), GOLD, 'metal', 'body', smooth=True)
    for z in (.15, -.145): k.add(ball(c + V(0, 0, z), (.030, .030, .020), 2), GOLD, 'metal', 'body', smooth=True)
    k.layer = 'armor'
    for sx in (-1, 1):
        for i, (y, z) in enumerate(((-1.04, 1.06), (-1.22, 1.03), (-1.12, .88))):
            h = k._fit().find_nearest(Vector((sx * .9, y, z))); p, n = V(tuple(h[0])), V(tuple(h[1])); k.add(plate(p + n * .004, n, (0, 0, -1), (.095, .100), .030, i, 6, .008, .5), '#8c8f72', 'metal', ['body', 'leg2_%s_a' % ('l' if sx < 0 else 'r')]); k.add(ball(p + n * .030, .015, 1), GOLD, 'metal', ['body', 'leg2_%s_a' % ('l' if sx < 0 else 'r')])
        p, n = k.on_body((sx * 3, -.02, 1.08), (-sx, 0, 0), .010); k.add(plate(p, n, (0, 0, -1), (.13, .13), .030, 11, 7, .008, .5), '#8c8f72', 'metal', 'body')
    k.layer = 'bags'
    k.roll((-.26, -1.17, deck - .02), (.26, -1.17, deck - .02), .075, '#8b9560', 'body')
    k.bag((.43, -.66, 1.40), (1, 0, 0), (0, 0, 1), (.30, .24, .14), bone='body', buckle=False); k.buckle((.575, -.66, 1.39), (1, 0, 0), (0, 0, 1), .030, GOLD, 'body')
    k.bag((.43, -.36, 1.41), (1, 0, 0), (0, 0, 1), (.18, .19, .11), lighter(BROWN, 1.25), 'body', False)
    k.add(tube([(-.10, -1.13, deck + .07), (-.10, -1.13, deck + .20)], .070, 10, 3), '#b98a54', 'rope', 'body')                    # basket with roots and greens
    for a in range(5): d = V(math.cos(a * 1.26), math.sin(a * 1.26), 0) * .035; m = leaf(V(-.10, -1.13, deck + .19) + d, d * 6 + V(0, 0, 1), (0, 1, 0), .13, .05, .2, .2, .008, 3); k.add(m, mix('#4d8a4e', '#a8cc6c', m.t), 'leaf', 'body')
    k.layer = 'decor'
    k.lantern((.42, -1.05, 1.52), .060, '#ffd56a', 'body', hook=.06)
    for b, w, L in ((V(-.38, -1.02, 1.62), V(-.60, -.55, .55), .26), (V(-.38, -1.02, 1.60), V(-.85, -.30, .05), .24), (V(-.38, -1.02, 1.62), V(-.25, -.85, .60), .26), (V(.38, -1.02, 1.62), V(.60, -.55, .55), .26), (V(.38, -1.02, 1.60), V(.35, -.85, .20), .24), (V(-.38, -1.00, 1.56), V(-.60, .10, -.60), .20)):
        m = leaf(b, w, V(0, -.1, 1), L, L * .36, .25, .22, .014, 5); k.add(m, mix('#4a8a52', '#b2cc70', m.t), 'leaf', 'body', smooth=45)
    s = curve([V(-.385, -.24, deck), V(-.43, -.42, deck - .10), V(-.43, -.60, deck + .05), V(-.42, -.80, deck - .09), V(-.40, -1.02, deck + .03)], 24); k.add(tube(s, .014, 6, 24), '#76864a', 'leaf', 'body', smooth=True)   # vine
    for i in range(2, 23, 3): m = leaf(s[i], unit(V(-.7, (-1) ** i * .5, -.35)), V(-.5, 0, 1), .10, .055, .2, .2, .008, 3); k.add(m, mix('#4a8a52', '#b2cc70', m.t), 'leaf', 'body')
    k.layer = None
    for part in k.parts[young:]:
        if part['layer'] is None: part['layer'] = 'grown'

def _hit(m, start, way):
    """Where a ray meets one mesh."""
    t = getattr(m, 'tree', None)
    if t is None: t = m.tree = BVHTree.FromPolygons([tuple(p) for p in m.v], m.f)
    p, n, _, _ = t.ray_cast(Vector(tuple(V(start))), Vector(tuple(unit(way)))); n = V(tuple(n)); return V(tuple(p)), n if n @ unit(way) < 0 else -n
