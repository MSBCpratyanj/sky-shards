"""Thornmaw, a stone-scaled crocodile with a coral comb. Head, legs and comb are traced from the drawing (see View in ashstalker.py)."""
from ashstalker import *

# Colours of the field guide
PURPLE, DEEP, VIOLET = '#74527a', '#45304c', '#a982a6'
SAND, SAND2, CREAM_, CLAW2 = '#d9b293', '#aa8260', '#f2d2b6', '#5b4447'
D = View(38, 8, 265, (532, 449, .988))

def means(m):
    o = np.zeros((len(m.v), 3))
    for q in m.f: o[list(q)] = m.v[list(q)].mean(0)
    return o

TILE = ((-.36, 0), (.36, 0), (.52, .42), (.40, .78), (.05, 1.0), (-.36, .76), (-.52, .40))
def tile(k, at, way, L, w, th, seed=0, shape=TILE, inner=.80):
    """Stone scale moulded to the skin of k, so that it lies close on every curve: its foot low, its free end over the next one. M.rim = 1 on
    the bevelled border."""
    g = np.random.default_rng(seed); at = V(at); hit, n, _, _ = k._fit().find_nearest(Vector(tuple(at))); at, n = V(tuple(hit)), unit(V(tuple(n))); y = unit(V(way) - n * (V(way) @ n)); x = np.cross(y, n)
    def on(a, b, h):
        q = at + x * a * w + y * b * L; hit, m, _, _ = k._fit().find_nearest(Vector(tuple(q))); m = unit(V(tuple(m))); return V(tuple(hit)) + unit(m + n * .6) * h
    O = [(a * g.uniform(.92, 1.08), b * g.uniform(.96, 1.04)) for a, b in shape]; c = V(np.mean([o[0] for o in O]), .48); N = len(O); high = lambda b: th * (.45 + .85 * b)
    I = [tuple(c + (V(*o) - c) * inner) for o in O]; v = [on(*o, -.02) for o in O] + [on(*o, high(o[1]) * .72) for o in O] + [on(*o, high(o[1]) * 1.12) for o in I] + [on(c[0] + g.uniform(-.06, .06), .50, high(.5) * 1.25)]
    f, e = [], []
    for i in range(N):
        j = (i + 1) % N; f += [(i, j, N + j, N + i), (N + i, N + j, 2 * N + j, 2 * N + i), (2 * N + i, 2 * N + j, 3 * N)]; e += [0, 1, 0]
    a = v[f[1][0]]; turn = np.cross(v[f[2][1]] - v[f[2][0]], v[f[2][2]] - v[f[2][0]]) @ n < 0
    m = split(M(np.array(v), [q[::-1] if turn else q for q in f]), seed); m.rim = np.concatenate([[b] * len(q) for q, b in zip(f, e)]).astype(float); return m
def rimlit(m, f, pale, much=.45):
    """Paint f with a light line along the bevel, stronger where it looks up or ahead."""
    return lambda v, n: mix(f(v, n), pale, much * m.rim * (.35 + .65 * smooth(-.3, .7, n[:, 2] + .4 * n[:, 1])))

def build(k):
    k.texture = 2048; k.warm = .2; k.guide = D.guide(); k.guide_pose = dict(leg1_r_a=(8, 0, 0), leg2_r_a=(10, 0, 0))
    P, r = D.P, np.random.default_rng(5)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, .90), 'root', (0, .50, .94))
    k.chain(['neck1', 'head'], [(0, .70, 1.02), (0, 1.0, 1.10), (0, 1.9, 1.12)], 'body')
    k.bone('jaw', (0, .96, .98), 'head', (0, 2.0, .92)); k.bone('eye_l', P(334, 424, .44), 'head')
    tail = [V(0, -1.08, .80), V(0, -1.42, .67), V(0, -1.72, .60), V(0, -1.95, .68), V(0, -2.08, .95)]
    k.chain(['tail1', 'tail2', 'tail3', 'tail4'], tail, 'body')
    legs = {'leg1': (V(-.48, .42, .88), V(-.90, .18, .66), V(-.91, .46, .15)), 'leg2': (V(-.44, -.68, .82), V(-.84, -.74, .56), V(-.84, -.86, .14))}
    for n, p in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], list(p) + [p[2] + V(-.03, .30, -.08)], 'body')

    # Trunk, legs and tail: clay, cut into faces ---------------------------------------
    c = Clay(.022)
    c.ball((0, .32, .92), (.60, .62, .56)); c.ball((0, -.25, .84), (.57, .74, .47), .12); c.ball((0, -.84, .74), (.48, .58, .38), .12)
    c.ball((0, .84, .80), (.54, .52, .50), .10); c.ball((0, .78, 1.10), (.46, .42, .36), .10)
    c.limb([(0, -.95, .75)] + [q - V(0, 0, .03) for q in tail], [.37, .34, .28, .225, .16, .045], .10)
    for n, (h, b, f) in legs.items():
        s = 1 if n == 'leg1' else .93
        c.limb([h + V(.10, 0, .02), h * .5 + b * .5 + V(0, 0, .05), b, b * .45 + f * .55, f + V(0, .02, -.02)], [.27 * s, .295 * s, .265 * s, .235 * s, .215 * s], .06, 'leg')
        c.ball(f + V(0, .10, -.06), (.235 * s, .24 * s, .125), .05, tag='leg')
        for a in (52, 20, -12, -44): d = rot('z', a) @ V(0, 1, 0); c.ball(f + V(0, .06, -.06) + d * .22 * s, (.088, .11, .10), .02, ('z', a), 'leg')
    c.floor(); size = lambda v: .20 - .07 * smooth(.25, .10, v[:, 2]) - .05 * smooth(-1.2, -1.9, v[:, 1]); body = split(chisel(c.mesh(12000), size, 7), 5)

    sand, purp = lit(body, SAND, SAND2, CREAM_, .40, .10), lit(body, PURPLE, DEEP, VIOLET, .45, .16)
    def sleeve(v, n):
        """> 0 = purple: the back, and the outer and front side of each leg from the wrist to the elbow, with a jagged border."""
        w = np.abs(v[:, 0]); jag = .035 * np.sin(v[:, 1] * 23 + v[:, 2] * 9) + .025 * np.sin(v[:, 2] * 31 + v[:, 0] * 17); far = c.near('leg', v); out = v[:, 2] - line_v(v) + jag
        o = np.where(far < .05, -.3, out)
        for h, b, f in legs.values():
            t = np.clip((v[:, 2] - f[2]) / (b[2] - f[2]), 0, 1); a = f + (b - f) * t[:, None]; q = np.stack([w + a[:, 0], v[:, 1] - a[:, 1]], 1); on = (np.linalg.norm(q, axis=1) < .36) & (far < .05)
            o = np.where(on, np.maximum(o, np.minimum(np.minimum(q @ unit(V(.75, .70)) + .15, v[:, 2] - .275), b[2] + .13 - v[:, 2]) + jag), o)
        return o
    line_v = lambda v: np.interp(v[:, 1], [-2.1, -1.7, -1.1, -.5, .2, 1.2], [.80, .60, .82, .98, 1.02, .98])
    k.add(body, sand, 'slate', ['body', 'neck1', 'tail1', 'tail2', 'tail3', 'tail4'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc'], smooth=False, fit=True, over=(purp, sleeve, .012))
    skin_of(k, body); on_trunk = k._bvh
    def paint(m, up, low, bone, mirror=True, rose=VIOLET, much=.45, vary=.16, kind='slate', **kw): k.add(m, lit(m, up, low, rose, much, vary), kind, bone, smooth=False, mirror=mirror, **kw)
    def lay(out, inn, bone, lift=.03, rise=.03, col=(PURPLE, DEEP, VIOLET), seed=1, guess=.5, thick=.07, **kw): paint(D.panel(out, inn, thick, seed, k, lift, rise, guess, back=False), col[0], col[1], bone, rose=col[2], **kw)

    # Legs: purple stones on sand -------------------------------------------------------
    A, B = 'leg1_l_a', 'leg1_l_b'
    for i, (out, inn, bone, lift) in enumerate((
        ([(522, 480), (546, 466), (572, 469), (588, 484), (570, 498), (540, 499)], [(552, 481)], A, .03),
        ([(486, 510), (510, 497), (536, 515), (530, 545), (516, 556), (505, 563), (489, 540)], [(512, 520)], A, .03),
        ([(553, 505), (570, 484), (612, 489), (660, 520), (672, 534), (618, 537), (565, 538)], [(585, 506), (625, 515)], A, .035))): lay(out, inn, bone, lift * .5, .022, seed=i, guess=(.68, .62, .82, 1.06, 1.08, 1.06, 1.06)[i])
    A, B = 'leg2_l_a', 'leg2_l_b'
    for i, (out, inn, bone, lift) in enumerate((
        ([(722, 478), (745, 463), (775, 463), (802, 480), (770, 485), (738, 494)], [(762, 474)], A, .03),
        ([(712, 508), (738, 490), (768, 500), (776, 530), (752, 566), (728, 550)], [(745, 520)], A, .03),
        ([(770, 500), (800, 483), (832, 510), (840, 532), (802, 530)], [(808, 508)], A, .035))): lay(out, inn, bone, lift * .5, .022, seed=i + 20, guess=(.62, .70, .82, .98, 1.0)[i])
    for n, (h, b, f) in legs.items():                                                  # the sleeve: scales that lie close, down to the wrist
        for i, z in enumerate((.37, .49, .61, .73)):
            t = (z - f[2]) / (b[2] - f[2]); a = f + (b - f) * min(t, 1.1)
            for j, turn in enumerate((-62, -20, 22, 64) if i % 2 else (-84, -42, 0, 42, 84)):
                d = rot('z', turn - 38) @ V(-1, 0, 0)
                if n == 'leg1' and z > .7 and turn > 50: continue
                q, _ = k.on_body(a + d * .42, -d); m = tile(k, q + V(0, 0, .09), (0, .0, -1), .21, .20, .020, i * 9 + j + 300); k.add(m, rimlit(m, lit(m, PURPLE, DEEP, VIOLET, .45, .20), VIOLET, .35), 'slate', n + ('_l_b' if z < b[2] + .08 else '_l_a'), smooth=False, mirror=True)
    for n, (h, b, f) in legs.items():                                                  # dark blunt claws
        s = 1 if n == 'leg1' else .93
        for i, a in enumerate((52, 20, -12, -44)):
            R = rot('z', a); o = f + V(0, .06, -.15) + R @ V(0, .235 * s, 0); q = [o + R @ V(x * w, y, z) for x in (-1, 1) for y, z, w in ((-.03, .005, .090), (-.03, .150, .066), (.10, .003, .076), (.09, .125, .046), (.24, .003, .014))]
            paint(cut([p * V(1, 1, 1) + V(0, 0, max(.004 - p[2], 0)) for p in q], .008, i + 40), '#5f484b', CLAW2, n + '_l_c', rose='#a98682', kind='horn2')

    # Head: upper part, lower jaw ----------------------------------------------------------
    u = Clay(.02); u.ball((0, 1.08, 1.20), (.51, .44, .25)); u.ball((0, 1.50, 1.18), (.41, .50, .175), .10); u.ball((0, 1.84, 1.19), (.34, .20, .16), .06); u.items.append((lambda p: p[..., 2] - (1.055 - .02 * smooth(1.4, 1.0, p[..., 1])), V(-9, -9, -9), V(9, 9, 1.06), .02, None, True))
    j = Clay(.02); j.ball((0, 1.10, .82), (.57, .46, .40)); j.ball((0, 1.50, .86), (.46, .52, .32), .10); j.ball((0, 1.84, .93), (.355, .21, .245), .06); j.items.append((lambda p: 1.065 - p[..., 2], V(-9, -9, 1.06), V(9, 9, 9), .02, None, True))
    up_, jaw = split(chisel(u.mesh(5000), lambda v: np.full(len(v), .15), 3), 1), split(chisel(j.mesh(5000), lambda v: np.full(len(v), .21), 4), 2)
    a_, b_ = lit(up_, PURPLE, DEEP, VIOLET), lit(jaw, SAND, SAND2, CREAM_, .40, .10); mu, mj = means(up_), means(jaw)
    k.add(up_, lambda v, n: mix(a_(v, n), '#5e2436', ((n[:, 2] < -.75) & (mu[:, 2] < 1.10)).astype(float)), 'slate', 'head', smooth=False, fit=True)
    k.add(jaw, lambda v, n: mix(b_(v, n), '#6e2c3c', ((n[:, 2] > .75) & (mj[:, 2] > 1.0)).astype(float)), 'slate', 'jaw', smooth=False, fit=True)
    skin_of(k, up_); first = len(k.parts)
    short = lambda q: (430 - (430 - q[0]) * .80, *q[1:])                                 # the head of the drawing is seen flatter than the body: here it is shorter
    def lay_(out, inn, *a, **kw): lay([short(q) for q in out], [short(q) for q in inn], *a, **kw)
    for i, (out, inn, lift, rise) in enumerate((                                        # snout, lips with their jagged border, cheek, brow
        ([(92, 466), (122, 467), (140, 488), (158, 489), (176, 450), (164, 436), (122, 436), (96, 446)], [(140, 455)], .045, .03),
        ([(174, 452), (192, 489), (199, 489), (218, 467), (228, 450), (210, 430), (163, 434)], [(195, 448)], .05, .03),
        ([(217, 467), (245, 490), (262, 490), (285, 458), (276, 440), (250, 424), (225, 448)], [(252, 450)], .05, .03),
        ([(284, 459), (300, 474), (326, 480), (350, 470), (366, 450), (345, 437), (310, 441), (275, 438)], [(322, 456)], .05, .025),
        ([(358, 455), (384, 464), (412, 467), (432, 448), (430, 430), (411, 411), (378, 416), (358, 438)], [(392, 436)], .05, .035),
        ([(150, 411), (206, 401), (226, 405), (246, 420), (212, 431), (170, 426)], [(200, 414)], .03, .03),
        ([(210, 402), (236, 384), (280, 374), (292, 384), (276, 403), (242, 411)], [(250, 392)], .04, .03),
        ([(226, 407), (276, 402), (280, 420), (300, 432), (268, 436), (246, 424)], [(262, 418)], .03, .03),
        ([(290, 372), (330, 352), (380, 350), (402, 378), (368, 376), (345, 366), (308, 376)], [(345, 358)], .04, .03))): lay_(out, inn, 'head', lift, rise, seed=60 + i, guess=.25)
    lay([(109, 437), (143, 444), (147, 462), (132, 476), (110, 470)], [], 'head', .035, .02, seed=75, guess=.1); lay([(109, 411), (132, 409), (152, 428), (142, 440), (109, 433)], [], 'head', .03, .02, seed=76, guess=.1)     # tip of the snout
    lay_([(296, 432), (322, 410), (352, 396), (372, 404), (366, 426), (345, 442), (318, 443)], [], 'head', .03, 0, ('#33253a', '#2a1c2f', '#33253a'), 80)
    paint(D.panel([short(q) for q in [(274, 406, .30), (278, 394, .28), (311, 374, .30), (346, 366, .34), (370, 376, .40), (404, 380, .50), (409, 386, .52), (396, 398, .52), (370, 393, .535), (344, 401, .535), (316, 413, .50), (290, 425, .42), (276, 418, .34)]], [short(q) for q in [(338, 380, .43), (300, 402, .41), (365, 389, .52)]], .12, 81), '#7a5f80', DEEP, 'head')
    paint(D.knob(k, [short(q) for q in [(102, 426), (114, 402), (148, 396), (172, 411), (152, 430), (124, 432)]], short((134, 408)), .02, .05, .08, 88, .4, .15), PURPLE, DEEP, 'head')
    p = np.array([D.seen(k, *short((x, y)), .045)[0] for x, y in ((146, 420), (152, 413), (162, 414), (161, 421), (153, 425))]); f = (0, 1, 2, 3, 4); f = f if np.cross(p[1] - p[0], p[2] - p[0]) @ D.d > 0 else f[::-1]; k.add(M(p + D.d * .035, [f]), '#241727', 'hide', 'head', smooth=False, mirror=True)
    # the eye: green, with a slit
    e = D.seen(k, *short((334, 424)), .05)[0]; k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    D.ember(k, [short(q) for q in [(308, 432), (322, 421), (338, 413), (353, 409), (351, 420), (341, 429), (324, 434)]], 'eye_l', .042, ('#1f8f4e', '#5fe08a'), (.12, .32), 6)
    D.ember(k, [short(q) for q in [(332, 415), (337, 413), (338, 422), (333, 431), (329, 423)]], 'eye_l', .054, ('#0b1a12', '#0b1a12'), (0, 0), 6); D.ember(k, [short(q) for q in [(341, 415), (346, 413), (346, 418), (342, 419)]], 'eye_l', .056, ('#f4fff4', '#f4fff4'), (.5, .5), 6)
    J = (SAND, SAND2, CREAM_); skin_of(k, jaw)
    for i, (out, inn, lift) in enumerate((                                                # broad sand stones of the jaw
        ([(80, 492), (92, 468), (121, 469), (139, 491), (135, 548), (98, 542)], [(110, 497)], .03),
        ([(138, 491), (206, 494), (215, 520), (205, 566), (175, 564), (134, 547)], [(172, 520)], .02),
        ([(204, 494), (256, 499), (301, 499), (322, 520), (312, 572), (250, 570), (204, 565)], [(258, 525)], .025),
        ([(298, 482), (326, 482), (347, 471), (401, 470), (426, 507), (404, 556), (372, 582), (310, 572), (320, 520)], [(366, 508)], .035))): lay_(out, inn, 'jaw', lift + .018, .016, J, 90 + i, much=.40, vary=.08)
    skin_of(k, join([p['mesh'] for p in k.parts[first - 2:] if not set(p['weights']) & {'jaw_r', 'eye_r'}]))
    T_ = ('#e9c9ac', '#c59f80', '#f8e0c8')
    for i, (out, inn, ls) in enumerate((                                                       # teeth of the lower jaw stand before the lip
        ([(174, 445), (194, 487), (192, 500), (173, 513), (155, 500), (156, 485)], [(173, 484)], .03), ([(206, 480), (219, 469), (246, 494), (240, 514), (221, 520), (205, 505)], [(222, 494)], .025),
        ([(262, 494), (285, 459), (301, 480), (300, 497), (288, 510), (272, 504)], [(284, 486)], .03), ([(104, 478), (116, 446), (130, 480), (126, 496), (108, 494)], [(117, 478)], .03), ([(303, 476), (313, 470), (326, 481), (320, 492), (306, 490)], [(314, 481)], .02))): m = D.knob(k, [short(q) for q in out], short(inn[0]), ls + .022, .04, .08, 100 + i, .6, .2); paint(m, T_[0], T_[1], 'jaw', rose=T_[2], kind='horn2')
    skin_of(k, body); k._bvh = on_trunk

    # Scales on the back: rows that overlap, from the tail forwards --------------------------
    def bone_at(y): return ['neck1', 'body', 'tail1', 'tail2', 'tail3', 'tail4'][int(np.searchsorted([-.72, .98, 1.32, 1.66, 1.90], -y))]
    axis = curve([(.98, 1.08, .44), (.46, .94, .58), (-.12, .86, .52), (-.75, .76, .42), (-1.08, .74, .36), (-1.42, .64, .28), (-1.72, .57, .22), (-1.95, .68, .17), (-2.06, .90, .08)], 200)
    for i, y in enumerate((-2.05, -1.95, -1.83, -1.68, -1.51, -1.33, -1.14, -.94, -.74, -.54, -.34, -.14, .06, .26, .46, .64, .82)):
        o = np.argmin(np.abs(axis[:, 0] - y)); c_ = axis[o]; big = c_[2] / .56; g = axis[min(o + 4, 199)] - axis[max(o - 4, 0)]; back = unit(V(0, g[0], g[1])); up = V(0, back[2], -back[1]); up = up if up[2] > 0 or back[2] > .9 else -up
        if y < -2.0: up = V(0, -1, 0)
        for a in ((-60, 0, 60) if big < .4 else (-80, -48, -16, 16, 48, 80) if i % 2 else (-64, -32, 0, 32, 64)):
            d = V(math.sin(math.radians(a)), 0, 0) + up * math.cos(math.radians(a)); p0 = V(0, c_[0], c_[1])
            try: p, n = k.on_body(p0 + d * 1.5, -d)
            except AssertionError: p, n = k.nearest(p0 + d * .5)
            if c.near('leg', p[None])[0] < -.02: continue
            w = .37 * big ** .75 * r.uniform(.94, 1.10); L = .40 * big ** .55; way = back + V(0, 0, -.50 * abs(d[0]))
            m = tile(k, p - unit(way) * L * .35, way, L, w, .034 * big ** .4, i * 11 + int(a) + 90); k.add(m, rimlit(m, lit(m, PURPLE, DEEP, VIOLET, .5, .22), VIOLET, .40), 'slate', bone_at(y), smooth=False, fit=True)
    k._bvh = None

    # Coral comb --------------------------------------------------------------------------------
    def coral(m, a, b, bone, mirror=False, group=None):
        a, b = V(a), V(b); t = np.clip((m.v - a) @ (b - a) / np.sum((b - a) ** 2), 0, 1); c = mix(mix('#cc4a5e', '#ee6c74', smooth(0, .5, t)), '#ffa886', smooth(.5, 1, t)); w = unit(V(0, .8, .6))
        n = np.zeros_like(m.v)
        for q in m.f: n[list(q)] = unit(np.cross(m.v[q[1]] - m.v[q[0]], m.v[q[2]] - m.v[q[0]]))
        k.add(m, mix(c, '#ffb09c', .50 * smooth(.35, .95, n @ w)) * (.88 + .22 * m.t[:, None]), 'coral2', bone, smooth=False, glow=.03 + .05 * t, mirror=mirror, group=group)
    def blade(out, ridge, X, half, bone, foot, tip, spread=0, group=None, seed=0):
        """Outline in pixels, X = beside the middle at its foot, spread = how much further out its tip stands."""
        f, t = V(*foot), V(*tip); at = lambda q: (q[0], q[1], X + spread * float(np.clip((V(*q) - f) @ (t - f) / np.sum((t - f) ** 2), 0, 1)))
        m = D.fin([at(q) for q in out], [at(q) for q in ridge], half, seed); m.v[:, 2] -= .05; coral(m, D.P(*at(foot)), D.P(*at(tip)), bone, X > 0, group)
    blade([(352, 340), (350, 318), (372, 290), (418, 242), (470, 212), (541, 192), (526, 224), (513, 250), (511, 300), (440, 330)], [(415, 288), (455, 252), (490, 225)], 0, .085, 'body', (440, 320), (541, 192), seed=1)
    blade([(530, 300), (537, 280), (576, 250), (640, 236), (678, 235), (652, 272), (641, 292), (636, 345), (590, 345)], [(585, 292), (618, 262)], 0, .080, 'body', (590, 335), (678, 235), group='bare', seed=2)
    blade([(265, 372), (283, 320), (329, 271), (336, 316), (330, 345), (298, 366)], [(300, 325)], 0, .060, 'neck1', (298, 362), (329, 271), seed=3)
    blade([(234, 388), (236, 360), (251, 341), (263, 363), (262, 380)], [(248, 366)], 0, .035, 'head', (248, 384), (251, 341), seed=4)
    blade([(683, 372), (693, 328), (715, 318), (759, 318), (737, 345), (729, 390)], [(710, 345)], 0, .055, 'body', (705, 380), (759, 318), seed=5)
    blade([(742, 408), (752, 370), (803, 359), (791, 386), (784, 425)], [(768, 385)], 0, .050, 'tail1', (762, 415), (803, 359), seed=6)
    blade([(800, 445), (813, 411), (843, 404), (836, 455)], [(820, 425)], 0, .042, 'tail2', (815, 450), (843, 404), seed=7)
    blade([(850, 470), (880, 414), (895, 470)], [(873, 445)], 0, .042, 'tail2', (873, 470), (880, 414), seed=8); blade([(900, 460), (910, 397), (939, 420), (932, 462)], [(918, 430)], 0, .038, 'tail3', (916, 460), (910, 397), seed=9)
    blade([(903, 326), (931, 350), (962, 388), (964, 430), (930, 425), (921, 378)], [(937, 385)], 0, .042, 'tail4', (945, 425), (903, 326), seed=10)
    blade([(332, 366), (350, 322), (413, 283), (413, 335), (375, 362)], [(370, 325)], .22, .055, 'neck1', (355, 356), (413, 283), .07, seed=11)
    blade([(468, 345), (480, 312), (496, 302), (561, 279), (556, 340), (512, 374), (475, 366)], [(505, 328)], .30, .070, 'body', (492, 356), (561, 279), .09, seed=12)
    blade([(640, 358), (660, 325), (693, 309), (691, 346), (677, 386), (650, 380)], [(668, 345)], .22, .050, 'body', (658, 376), (693, 309), .07, seed=13)
    for i, (out, inn, bone) in enumerate((                                                       # smaller ones between the scales
        ([(398, 366), (416, 340), (448, 331), (446, 360), (426, 376), (406, 374)], (423, 352), 'neck1'), ([(434, 406), (450, 384), (491, 374), (489, 400), (466, 418), (446, 416)], (463, 395), 'neck1'),
        ([(579, 363), (605, 349), (636, 345), (626, 376), (611, 389), (586, 380)], (607, 366), 'body'), ([(521, 383), (540, 369), (563, 369), (559, 389), (541, 398), (526, 393)], (543, 382), 'body'),
        ([(712, 388), (735, 392), (752, 384), (745, 404), (730, 410), (718, 402)], (732, 399), 'tail1'), ([(780, 430), (802, 428), (800, 442), (788, 444)], (792, 436), 'tail1'))):
        m = D.knob(k, out, inn, .035, .055, .08, 120 + i, .5, .35); coral(m, D.P(*out[0], .4), D.P(*out[2], .4), bone, True)
    gear(k)

def gear(k):
    k._bvh = None; top = V(0, -.44, 1.53); LE = '#7a4a42'; SH = '#54352f'; IVORY = '#e6cfae'; rim = '#5e3a34'
    p, n = k.on_body((-3, -.19, 1.12), (1, 0, 0)); fx = min(p[0] - .06, -.56)
    k.sockets(top, top + V(-.23, .40, .19), (fx + .03, -.19, 1.12), 'body', (0, 2.06, 1.0), 'head', (0, 1.1, 1.90))
    k.layer = 'saddle'
    k.seat(top, .64, .50, .44, color=LE, shell=SH, rim=rim, rim_kind='leather', panel='#6b403c', emblem=None, lean=14)
    k.add(hull([(x, y, z) for x in (-.25, .25) for y, z in ((-.74, 1.48), (-.16, 1.48), (-.72, 1.20), (-.18, 1.26))], .02), SH, 'leather', 'seat')
    for sx in (-1, 1):                                                             # tusk-shaped grips
        q = [top + V(sx * .22, .28, -.07), top + V(sx * .25, .40, .02), top + V(sx * .235, .42, .16), top + V(sx * .20, .50, .28)]
        k.add(tube(q, [.052, .048, .038, .006], 8, 12), grad('z', (top[2] - .02, '#b8986c'), (top[2] + .24, '#efe0bd')), 'bone', 'seat', smooth=True)
        k.add(ring(q[1], q[2] - q[0], .052, .014, 10, 5), GOLD, 'metal', 'seat'); k.add(ring(q[2], q[3] - q[1], .042, .010, 10, 5), GOLD, 'metal', 'seat')
        k.add(hull([top + V(sx * x, y, z) for x, y, z in ((.20, .22, -.12), (.30, .22, -.12), (.20, .22, -.02), (.29, .22, -.02), (.21, .34, -.10), (.28, .34, -.10), (.21, .34, .0), (.28, .34, .0))], .012), rim, 'leather', 'seat')
        k.add(hull([top + V(sx * x, y, z) for x, y, z in ((.26, .20, -.07), (.26, -.26, -.07), (.31, .16, -.26), (.31, -.22, -.26), (.375, .16, -.26), (.375, -.22, -.26), (.30, .20, -.07), (.30, -.26, -.07))], .012), LE, 'leather', 'seat')
    k.girth((0, -.19, .90), (0, 1, 0), 0, 360, .13, .012, 60, buckles=(200, 340), color=LE)
    k.girth((0, -.34, .90), (0, 1, 0), 0, 360, .11, .012, 60, buckles=(192, 348), color=rim)
    for sx in (-1, 1): k.stirrup((sx * -fx, -.19, 1.46), .20, 'body', size=.09, width=.05, side=sx)
    k.layer = 'reinforced'
    B = rot('x', 14); arch = [B @ V(x, 0, z) + top + V(0, -.31, .03) for x, z in ((-.25, .06), (-.25, .24), (-.17, .43), (0, .485), (.17, .43), (.25, .24), (.25, .06))]
    k.add(tube(arch, .020, 7, 30), GOLD, 'metal', 'seat', smooth=True)
    for sx in (-1, 1):
        k.add(tube([top + V(sx * .285, .26, -.03), top + V(sx * .30, .05, -.08), top + V(sx * .30, -.28, -.05)], .022, 7, 12), GOLD, 'metal', 'seat', smooth=True)
        k.add(hull([top + V(sx * x, y, z) for x, y, z in ((.27, -.26, -.10), (.33, -.26, -.10), (.27, -.20, .02), (.33, -.22, .0), (.26, -.40, .12), (.29, -.40, .12), (.27, -.40, -.08), (.31, -.40, -.08))], .010), GOLD, 'metal', 'seat')
    k.layer = 'advanced'
    for sx in (-1, 1): k.gem(top + V(sx * .372, -.03, -.17), (sx, 0, .1), (0, 0, 1), .055, '#ff7d78', 'seat')
    k.gem(B @ V(0, .03, .30) + top + V(0, -.31, .03), (0, 1, .25), (0, 0, 1), .05, '#ff7d78', 'seat')
    k.layer = 'armor'; keep = k._fit()
    leg = join([p['mesh'] for p in k.parts if p['layer'] is None and set(p['weights']) == {'leg1_l_a'}] + [k.parts[0]['mesh']]); skin_of(k, leg)
    for sx in (-1, 1):
        b = 'leg1_l_a' if sx < 0 else 'leg1_r_a'
        for i, (x, w) in enumerate(((.62, .20), (.80, .19), (.95, .17))):
            p, n = k.on_body((-x, .34, 3), (0, 0, -1), .05); F = V(-sx, 1, 1); n = unit(n * V(1, .3, 1) + V(0, 0, .4)); k.add(plate(p * F, n * F, (sx, 0, -.6), (w * 1.15, w * .72), .06, 5 + i, 8, .012), '#b39c8c', 'metal', b); k.add(ball((p + n * .045) * F, .035, 1), GOLD, 'metal', b)
    k._bvh = keep
    k.layer = 'bags'
    k.roll((-.30, -.95, 1.44), (.30, -.95, 1.44), .105, '#6e4340', 'body')
    k.add(hull([(x, y, z) for x in (-.20, .20) for y, z in ((-.80, 1.40), (-1.02, 1.34), (-.80, 1.12), (-1.0, 1.04))], .015), SH, 'leather', 'body')
    for sx in (-1, 1): p, n = k.on_body((sx * 2, -.62, 1.12), (-sx, 0, 0), .02); k.bag(p + V(0, 0, .06), (sx, -.1, .35), (0, 0, 1), (.26, .22, .13), bone='body')
    k.layer = 'decor'
    for sx in (-1, 1): p, n = k.on_body((sx * 2, -.38, 1.18), (-sx, 0, 0), .04); k.banner(p + V(sx * .04, 0, .06), (sx, 0, .20), (0, 0, 1), (.22, .44), '#7b3f6b', bone='body')
    skin_of(k, join([p['mesh'] for p in k.parts if p['layer'] is None and set(p['weights']) == {'head'}]))         # bridle around the upper snout
    P_, O = k.loop((0, 1.52, 1.17), (0, 1, 0), -8, 188, 24, .015); k.strap(P_, O, .085, .014, LE, bone='head')
    for sx, q in ((-1, P_[-1]), (1, P_[0])):
        k.add(ring(q + V(sx * .03, 0, -.03), (sx, 0, 0), .068, .017, 14, 6), GOLD, 'metal', 'head')
        k.rein([q + V(sx * .04, -.05, -.04), (sx * .66, 1.20, .96), (sx * .72, .72, 1.28), (sx * .54, .20, 1.52), top + V(sx * .27, .36, .0)], .015, LE, ['head', 'neck1', 'body', 'seat'])
    k._bvh = keep
