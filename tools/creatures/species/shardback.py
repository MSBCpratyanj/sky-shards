"""Shardback, a boar of dark stone with a crest of violet crystals. Its stones are traced from the drawing (see View in ashstalker.py)."""
from ashstalker import *
from thornmaw import tile, rimlit

# Colours of the field guide
STONE_, SHADE, WARM, CHEEK = '#6a5768', '#3f3440', '#917069', '#8f7084'
SAND, SAND2, TUSK, HOOF = '#c9a08c', '#8f6e60', '#edcfb4', '#4b343a'
D = View(38, 9, 295, (534, 495, .908))

PALE, SPIKE = '#b99aa6', ((-.34, 0), (.34, 0), (.52, .30), (.42, .66), (.04, 1.0), (-.38, .62), (-.52, .32))

def quartz(base, tip, r, seed=0, lean=.75, flat=.8, sides=6):
    """Broad crystal with a sharp slanted roof whose point stands on the side to which it leans. M.up = 0 at the foot, 1 at the tip; M.rim = 1 on
    its bevelled edges; its large faces are divided into inner facets, each with its own M.t."""
    g = np.random.default_rng(seed); a, b = V(base), V(tip); w = unit(b - a); L = np.linalg.norm(b - a); y = V(0, -1, 0); y = unit(y - w * (y @ w)); x = np.cross(w, y); q = []
    for t, h in ((0, .58), (.27, 1.0), (.60, .62)):
        for i in range(sides):
            f = 2 * math.pi * (i + .5 + g.uniform(-.14, .14)) / sides; back = math.cos(f); q.append(a + w * L * (t + (t > .5) * .13 * back) + (x * math.sin(f) * flat + y * back) * r * h * g.uniform(.93, 1.07) - y * r * lean * .55 * t)
    bev = min(.011, r * .07); m = hull(q + [b + y * r * .10], bev); v, fs, t, e = [], [], [], []
    for p in m.f:
        P_ = m.v[list(p)]; n = len(P_); area = .5 * np.linalg.norm(sum(np.cross(P_[i] - P_[0], P_[(i + 1) % n] - P_[0]) for i in range(n))); long = max(np.linalg.norm(P_[i] - P_[i - 1]) for i in range(n)); thin = area / long < bev * 1.7
        if thin or area < .004: tri = [list(P_)]
        else:
            z = g.uniform(.5, 1.5, n); c = (P_ * (z / z.sum())[:, None]).sum(0); tri = [[P_[i], P_[(i + 1) % n], c] for i in range(n)]
        for T in tri: o = len(v); v += T; fs.append(tuple(range(o, o + len(T)))); t += [g.uniform()] * len(T); e += [float(thin)] * len(T)
    m = M(np.array(v), fs); m.t = np.array(t); m.rim = np.array(e); m.up = np.clip((m.v - a) @ w / L, 0, 1); return m

def shard(base, way, up, L, w, th, seed=0):
    """Pointed stone like a scale of the mane: narrow foot, widest at a third, a ridge along its middle."""
    g = np.random.default_rng(seed); fr = frame(base, up, way); j = lambda: g.uniform(.92, 1.08)
    q = [(x * w * j(), y * L * j(), z * th) for x, y, z in ((-.32, 0, 0), (.32, 0, 0), (-.5, .34, .1), (.5, .30, .1), (-.36, .66, .1), (.33, .70, .1), (0, 1, .15), (-.30, 0, -.8), (.30, 0, -.8), (-.38, .34, -.6), (.38, .30, -.6), (-.08, .10, .85), (.06, .42, 1.0), (.02, .72, .7))]
    bev = .008; m = hull([(fr @ np.append(V(*p), 1))[:3] for p in q], bev); return edged(m, bev, seed)

def edged(m, bev, seed=0):
    """split() that also knows which faces are bevels: M.rim."""
    e = []
    for p in m.f:
        P_ = m.v[list(p)]; n = len(P_); area = .5 * np.linalg.norm(sum(np.cross(P_[i] - P_[0], P_[(i + 1) % n] - P_[0]) for i in range(n))); e += [float(area / max(np.linalg.norm(P_[i] - P_[i - 1]) for i in range(n)) < bev * 1.7)] * n
    o = split(m, seed); o.rim = np.array(e); return o

def build(k):
    k.texture = 2048; k.warm = .2; k.guide = D.guide(1080, 990)
    P, r = D.P, np.random.default_rng(4)
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.15, 1.06), 'root', (0, .45, 1.10))
    k.chain(['neck1', 'head'], [(0, .70, 1.14), (0, .96, 1.06), (0, 1.55, .82)], 'body')
    k.bone('jaw', (0, 1.10, .68), 'head', (0, 1.50, .56)); k.bone('eye_l', P(312, 497, .34), 'head')
    k.chain(['tail1', 'tail2'], [P(858, 432), P(905, 475), P(1010, 495)], 'body')
    legs = {'leg1': (V(-.38, .44, .96), V(-.52, .44, .54), V(-.56, .66, .17)), 'leg2': (V(-.36, -.76, .96), V(-.52, -1.00, .50), V(-.54, -.94, .17))}
    for n, p in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], list(p) + [p[2] + V(0, .22, -.10)], 'body')

    # Trunk and legs: clay, cut into faces ------------------------------------------
    c = Clay(.022)
    c.ball((0, .30, 1.08), (.55, .62, .60)); c.ball((0, -.35, 1.05), (.54, .72, .565), .12); c.ball((0, -.95, .92), (.46, .52, .47), .12); c.ball((0, .84, 1.06), (.42, .40, .46), .12)
    c.limb([(0, -1.2, .98), P(880, 440), P(940, 486)], [.20, .090, .062], .05)
    for n, (h, b, f) in legs.items():
        if n == 'leg1': c.ball(h + V(-.04, .0, -.08), (.25, .33, .40), .05, tag='leg'); c.limb([h + V(-.06, 0, -.15), b + V(0, .03, 0), f + V(0, -.02, .03), f + V(0, .02, -.14)], [.26, .225, .185, .20], .04, 'leg')
        else: c.ball(h + V(-.07, -.02, -.10), (.25, .37, .42), .05, tag='leg'); c.limb([h + V(-.10, 0, -.15), b + V(0, .03, 0), f + V(0, -.02, .03), f + V(0, .02, -.14)], [.26, .215, .175, .195], .04, 'leg')
    c.floor(.04); skin = chisel(c.mesh(11000), lambda v: .15 + .10 * smooth(.10, .5, v[:, 2]), 7)
    body = split(skin, 5); bones = ['body', 'neck1', 'head', 'tail1', 'tail2'] + [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']
    base = lit(body, '#574653', '#4a3b3f', '#7a6070', .35, .14); cuff = lit(body, SAND, SAND2, '#dcb8a0', .5, .12)
    mean = np.zeros((len(body.v), 3))
    for q in body.f: mean[list(q)] = body.v[list(q)].mean(0)
    def hide(v, n): return mix(base(v, n), cuff(v, n), (mean[:, 2] < .285).astype(float))
    k.add(body, hide, 'slate', bones, smooth=False, fit=True); skin_of(k, body)

    def paint(m, up, low, bone, mirror=True, rose='#a88f9e', much=.36, vary=.14, kind='slate', **kw): k.add(m, lit(m, up, low, rose, much, vary), kind, bone, smooth=False, mirror=mirror, **kw)
    # Stones on flank, rump and shoulder -------------------------------------------
    def stone(out, inn, bone='body', lift=.045, rise=.045, up=STONE_, low=SHADE, seed=1, rose='#a88f9e', guess=.45, **kw):
        m = D.panel(out, inn, .10, seed, k, lift, rise, guess, back=False); n = len(out); m.rim = np.repeat(([0.] * (len(m.f) - 4 * n) + [1., 1., 0., 0.] * n), 3); k.add(m, rimlit(m, lit(m, up, low, rose, .36, .16), '#ecc8ae' if up == SAND else PALE, .42), 'slate', bone, smooth=False, mirror=True, fit=bone == 'body', **kw)
    keep = k._bvh
    def on(): k._bvh = keep
    for i, (out, inn, lift, up, bone) in enumerate((
        ([(680, 472), (722, 455), (738, 480), (728, 560), (690, 602), (650, 612), (640, 585), (668, 545)], [(698, 530), (670, 580)], .03, '#6a5358', 'body'),
        ([(560, 405), (618, 400), (652, 435), (676, 472), (670, 540), (636, 586), (612, 545), (606, 490), (580, 440)], [(628, 462), (645, 525)], .045, STONE_, 'body'),
        ([(540, 448), (580, 408), (602, 440), (625, 520), (616, 534), (588, 508), (560, 480)], [(590, 465)], .065, STONE_, 'body'),
        ([(760, 420), (800, 405), (842, 430), (850, 450), (800, 440), (765, 450)], [(805, 422)], .03, '#5c4a58', 'body'),
        ([(795, 392), (835, 405), (872, 440), (874, 466), (845, 448), (805, 420)], [(838, 428)], .05, '#7a5f80', 'body'),
        ([(742, 345), (800, 355), (848, 390), (838, 406), (800, 398), (768, 366)], [(800, 376)], .05, '#7d6284', 'body'),
        ([(724, 346), (776, 362), (802, 395), (796, 422), (738, 416), (730, 375)], [(762, 385)], .06, '#715b6c', 'body'),
        ([(630, 338), (690, 345), (736, 376), (738, 426), (702, 459), (676, 462), (650, 412), (632, 376)], [(690, 392), (672, 372)], .075, STONE_, 'body'),
        ([(638, 298), (690, 296), (746, 318), (746, 332), (728, 353), (690, 342), (640, 332)], [(692, 317)], .07, '#665562', 'body'),
        ([(598, 256), (652, 261), (646, 302), (634, 322), (578, 320), (588, 285)], [(618, 288)], .07, '#5a4955', 'body'))):
        on(); stone(out, inn, bone, lift, up=up, seed=i)
    on(); A1, A2 = 'leg1_l_a', 'leg2_l_a'
    stone([(486, 565), (505, 480), (528, 452), (560, 448), (582, 478), (592, 510), (576, 548), (548, 572), (512, 580), (470, 605)], [(540, 500), (520, 540)], A1, .07, .05, '#5f4d5c', seed=21)
    stone([(540, 578), (570, 545), (590, 519), (622, 535), (642, 602), (626, 622), (612, 584), (576, 606)], [], A1, .09, .03, SAND, SAND2, 22, guess=.82, rose='#e2bda4')
    stone([(462, 622), (500, 585), (548, 570), (580, 600), (560, 636), (545, 646), (477, 689), (457, 665)], [], A1, .10, .035, SAND, SAND2, 28, guess=.82, rose='#e2bda4')
    stone([(613, 580), (628, 620), (600, 690), (590, 686), (543, 648), (560, 634), (576, 602)], [(592, 632)], A1, .10, .035, '#8a6480', '#5d4350', 23, guess=.82)
    stone([(728, 505), (742, 470), (764, 446), (762, 520), (798, 588), (792, 640), (755, 622), (722, 562)], [(752, 560)], A2, .03, .04, '#54444f', seed=24)
    stone([(762, 452), (800, 418), (842, 448), (870, 500), (874, 555), (850, 586), (800, 586), (772, 536), (757, 515)], [(806, 462), (846, 505), (812, 545)], A2, .075, .035, '#67545f', seed=25)
    stone([(797, 583), (862, 578), (866, 625), (852, 656), (795, 642)], [(832, 615)], A2, .05, .04, '#5d4b56', seed=26)
    stone([(864, 600), (890, 618), (894, 675), (852, 692), (818, 660), (858, 642)], [(866, 655)], 'leg2_l_b', .045, .04, '#5d4b56', seed=27)

    on(); g = np.random.default_rng(31)                                                       # back, flank and rump behind the drawing: rows of plates that point backwards and down
    def plate_(p, way, L, w, th, seed, up=STONE_, bone='body', twin=True): m = tile(k, p, way, L, w, th, seed, SPIKE, .82); k.add(m, rimlit(m, lit(m, up, SHADE, '#a88f9e', .40, .20), PALE, .55), 'slate', bone, smooth=False, fit=True, mirror=twin)
    for i, (z, angs) in enumerate(((.66, (14, 44)), (.82, (0.1, 30, 58)), (.98, (20, 48, 76)), (1.14, (12, 38, 64)), (1.28, (0.1, 32, 62)))):
        for a in angs:
            d = V(-math.sin(math.radians(a)), -math.cos(math.radians(a)), .30 if z > 1.1 else .05); q, n = k.on_body(V(0, -.86, z) + d * 1.6, -d); way = V(0, -.8, -.75); way = unit(way - n * (way @ n))
            plate_(q - way * .15, way, .36 * g.uniform(.94, 1.08), .31 * g.uniform(.94, 1.08), .050, 80 + i * 7 + int(a), ('#75607a', STONE_, '#6d5a63')[(i + int(a)) % 3], twin=a > 1)
    for i, (y, xs) in enumerate(((-1.02, (.10, .32)), (-.80, (.20, .42)), (-.56, (.12, .36)))):
        for x in xs: q, n = k.on_body((-x, y, 3), (0, 0, -1)); plate_(q + V(0, .16, 0), (-.12, -1, -.2), .38, .30, .045, 140 + i * 5 + int(x * 20), '#6d5a63')

    # Head -------------------------------------------------------------------------------
    def sides(*q): return [P(*a) * V(s, 1, 1) for a in q for s in (-1, 1)]
    both = lambda *q: [V(a[0] * f, a[1], a[2]) for a in q for f in (-1, 1)]
    paint(cut(both((.10, 1.35, 1.11), (.23, 1.31, 1.09), (.335, 1.22, 1.06), (.37, 1.10, .68), (.25, 1.28, .60), (.42, .92, .80), (.31, .92, 1.24), (.15, 1.00, 1.38), (.30, .88, .52), (.16, 1.36, .74)), .015, 1), '#6a5464', '#4c3a42', 'head', False)
    m = cut(both((.15, 1.24, .95), (.27, 1.20, .84), (.26, 1.22, .60), (.10, 1.34, .925), (.12, 1.62, .895), (.185, 1.60, .82), (.19, 1.60, .69), (.13, 1.58, .60), (.14, 1.24, .54)), .014, 2); paint(m, '#7b5c70', '#4f3a45', 'head', False, '#ad8699', .5)          # the long snout, a step below the brow
    N = frame((0, 1.64, .755), (0, 1, .10), (0, 0, 1)); ro = [(-.10, .185), (.10, .185), (.185, .08), (.21, -.06), (.14, -.165), (-.14, -.165), (-.21, -.06), (-.185, .08)]; at = lambda *q: (N @ np.append(V(*q), 1))[:3]
    m = cut([at(x, y, z) for x, y in ro for z in (-.05, .012)] + [at(x * .84, y * .84, .036) for x, y in ro], .010, 3); k.add(m, lambda v, n: mix('#8f6a84', '#644a5a', smooth(.7, .95, n @ N[:3, 2])), 'slate', 'head', smooth=False)
    for sx in (-1, 1):                                                                     # nostrils like drops
        pts = [(.075, .085), (.045, .02), (.050, -.06), (.082, -.085), (.118, -.055), (.112, .01)]; q = [at(sx * x, y, .040) for x, y in pts]; f = tuple(range(6)); m = M(q, [f if sx < 0 else f[::-1]]); nrm = np.cross(m.v[m.f[0][1]] - m.v[m.f[0][0]], m.v[m.f[0][2]] - m.v[m.f[0][0]])
        if nrm @ N[:3, 2] < 0: m.f = [m.f[0][::-1]]
        k.add(m, '#1f141b', 'hide', 'head', smooth=False)
    paint(cut([V(s * x, y, z) for x, y, z in ((.13, 1.58, .570), (.11, 1.56, .52), (.05, 1.625, .55), (.19, 1.16, .66), (.16, 1.14, .48), (.13, 1.40, .60)) for s in (-1, 1)], .010, 4), '#7b5b6c', '#4c3842', 'jaw', False)
    def spike(outline, ridge, thick, up, low, seed, bone='head', **kw): paint(D.panel(outline, ridge, thick, seed), up, low, bone, rose='#b08a88', much=.50, **kw)
    # brow: two long stones on each side
    def lock(x, y, z, way, L, w, th, seed, up='#6a5562', low='#3c3038', bone='head', lean=.75):
        for f in ((1,) if x == 0 else (-1, 1)):
            m = shard((f * x, y, z), V(way[0] * f, way[1], way[2]), V(way[0] * -.3 * f, .6, lean), L, w, th, seed); k.add(m, rimlit(m, lit(m, up, low, '#a07c7c', .38, .2), '#c9a79c', .5), 'slate', bone, smooth=False)
    lock(0, 1.37, 1.10, (0, -.62, .74), .40, .22, .075, 201, '#705a65'); lock(.15, 1.34, 1.10, (.10, -.64, .72), .38, .19, .070, 202)
    lock(.08, 1.21, 1.23, (.06, -.60, .78), .42, .21, .075, 203); lock(.24, 1.19, 1.20, (.26, -.66, .66), .40, .20, .070, 204)
    lock(0, 1.08, 1.36, (0, -.52, .85), .44, .24, .080, 205, '#705a65'); lock(.18, 1.05, 1.34, (.18, -.60, .74), .42, .22, .075, 206)
    spike([(256, 502, .26), (262, 472, .25), (284, 418, .25), (302, 404, .26), (392, 360, .42), (392, 400, .44), (366, 441, .44), (312, 482, .39), (272, 509, .33)], [(282, 436, .33), (330, 420, .40), (302, 470, .39)], .12, '#665059', '#40323a', 32)
    # cheeks
    spike([(338, 500, .36), (345, 458, .36), (384, 448, .40), (424, 453, .46), (473, 494, .58), (436, 546, .52), (412, 560, .49), (352, 552, .40), (290, 540, .30), (292, 526, .30), (326, 521, .345)], [(362, 520, .405), (402, 504, .49), (420, 478, .50)], .10, CHEEK, '#6b4f55', 33)
    spike([(312, 604, .30), (354, 574, .38), (400, 567, .44), (420, 609, .50), (378, 625, .45), (356, 642, .40), (320, 652, .33)], [(362, 606, .425)], .09, '#876777', '#5f474c', 34)
    head = join([p['mesh'] for p in k.parts if set(p['weights']) == {'head'}]); skin_of(k, head)
    # eye in its dark hollow
    k.bones['eye_l']['at'] = e = P(310, 497, .36); k.bones['eye_r']['at'] = e * V(-1, 1, 1)
    def pane(out, dx, col, glow, kind='glow'):
        q = np.array([P(x, y, .335 + (x - 300) * .0006 + dx) for x, y in out]); f = tuple(range(len(q))); f = f if np.cross(q[1] - q[0], q[2] - q[0]) @ D.d > 0 else f[::-1]; k.add(M(q, [f]), col, kind, 'eye_l', smooth=False, glow=glow, mirror=True)
    paint(D.panel([(276, 506, .32), (310, 482, .35), (342, 470, .375), (342, 505, .375), (324, 522, .35), (288, 526, .325)], [], .10, 36), '#3b2a38', '#2c1f2a', 'head', much=.1)
    pane([(289, 510), (302, 490), (325, 480), (322, 500), (312, 510), (299, 512)], .034, '#e23fb4', .45); pane([(303, 501), (311, 493), (318, 493), (314, 503), (307, 506)], .040, '#ffb8ea', .7)
    k._bvh = keep
    # tusks
    q = [V(-.17, 1.38, .66), V(-.35, 1.58, .56), V(-.55, 1.70, .55), V(-.68, 1.64, .70), V(-.67, 1.44, 1.00)]; t = tube(q, [.080, .120, .135, .098, .005], 6, 7, 1.0, (0, 1, 0)); s_ = np.array([t.t[f[0]] for f in t.f for _ in f]); m = split(t, 6)
    k.add(m, lambda v, n: mix(mix(SAND2, TUSK, smooth(.02, .45, s_)) * (1 - .10 * m.t[:, None]), '#a07c66', .55 * smooth(.1, -.7, n[:, 2])), 'horn2', 'head', smooth=False, mirror=True)

    # Mane: long pointed stones, each row over the next one ------------------------------
    spike([(440, 445, .42), (478, 416, .44), (548, 408, .56), (528, 462, .56), (524, 474, .56), (482, 492, .52), (448, 476, .45)], [(486, 446, .55)], .10, '#5a4854', '#3b3039', 41, 'body')
    spike([(432, 440, .42), (458, 362, .36), (532, 348, .50), (512, 402, .54), (482, 436, .53), (442, 452, .47)], [(480, 392, .50), (462, 430, .50)], .10, '#5d4b57', '#3b3039', 42, 'neck1')
    spike([(376, 440, .40), (398, 392, .36), (463, 344, .44), (462, 386, .47), (436, 432, .48), (430, 450, .47)], [(424, 392, .455), (420, 428, .47)], .10, '#80638a', '#4d3c4c', 43, 'neck1')
    spike([(424, 352, .28), (442, 306, .25), (476, 293, .32), (480, 312, .35), (456, 348, .38)], [(458, 318, .34)], .10, '#5d4b57', '#3b3039', 44, 'body')
    spike([(325, 378, .20), (334, 322, .15), (394, 274, .18), (435, 232, .26), (443, 300, .33), (431, 346, .36), (396, 392, .36), (350, 386, .27)], [(346, 372, .29), (384, 304, .29), (408, 320, .335)], .12, '#6a5460', '#40333c', 45, 'neck1')

    # Crystals ----------------------------------------------------------------------------
    def grow(b, t, X0, X1, rad, bone='body', seed=0, mirror=False, lean=.75, **kw):
        m = quartz(P(*b, X0), P(*t, X1), rad, seed, lean); u = m.up; c = mix(mix('#fb6cbc', '#b950c6', smooth(.0, .36, u)), '#8646c0', smooth(.30, .80, u)); c = mix(c, '#dd74d4', .50 * (m.t > .70)) * (.66 + .46 * m.t[:, None]); n = kit_normals(m)
        c = mix(c, '#e29ae8', .34 * smooth(.35, .95, n @ unit(V(0, .75, .65)))); k.add(m, mix(c, '#f3bdf3', .62 * m.rim), 'horn2', bone, smooth=False, glow=.05 + .16 * (1 - smooth(.0, .5, u)) + .06 * m.rim, mirror=mirror, **kw)
    grow((292, 372), (311, 252), 0, 0, .12, 'neck1', 1); grow((352, 345), (404, 192), 0, 0, .165, 'neck1', 2); grow((458, 330), (548, 124), 0, 0, .26, 'body', 3)
    grow((505, 375), (616, 217), .30, .36, .215, 'body', 4, True); grow((558, 398), (642, 312), .45, .55, .135, 'body', 5, True, .4); grow((575, 392), (658, 372), .50, .60, .115, 'body', 6, True, .3); grow((560, 392), (514, 408), .46, .56, .10, 'body', 7, True, .3)
    grow((645, 318), (752, 203), 0, 0, .27, 'body', 8, group='bare'); grow((748, 352), (826, 262), 0, 0, .17, 'body', 9); grow((806, 382), (874, 304), 0, 0, .13, 'body', 15); grow((690, 320), (742, 262), .22, .30, .11, 'body', 14, True, group='bare')
    for i, (t, X, w) in enumerate((((985, 425), 0, .085), ((1042, 465), .03, .10), ((1040, 530), .05, .10), ((985, 552), 0, .08), ((1022, 498), .14, .08))): grow((925, 484), t, 0, X, w, 'tail2', 20 + i, X > .01, .2)

    # Feet: broad split hooves ----------------------------------------------------------------
    for n, (h, b, f) in legs.items():
        C = n + '_l_c'
        for i, (x, y, w, l, a) in enumerate(((-.088, .135, .092, .150, 8), (.092, .135, .092, .150, -8), (-.205, .02, .070, .125, 45), (.200, .02, .070, .125, -45))):
            q = f + V(x, y, -.17); R = rot('z', a); paint(cut([q + R @ V(u * w * g, v_ * l, z) for u in (-1, 1) for v_, z, g in ((-1, 0, 1), (1.05, 0, .72), (-1, .17, .9), (.10, .175, .72), (.72, .075, .62))], .012, i + 60), '#6b4c4e', HOOF, C, rose='#a07a6c', kind='horn2')
        m = bar([f + V(0, -.005, .135), f + V(0, .005, .02), f + V(0, .02, -.085)], [.205, .225, .240], 9, 70 + int(n[3]), .012, .07); paint(m, SAND, SAND2, C, rose='#e2bda4', much=.45)
    gear(k)

def kit_normals(m):
    n = np.zeros_like(m.v)
    for q in m.f: n[list(q)] = unit(np.cross(m.v[q[1]] - m.v[q[0]], m.v[q[2]] - m.v[q[0]]))
    return n

def gear(k):
    k._bvh = None; top = V(0, -.56, 1.86); LE = '#7a4a42'; SH = '#54352f'; mid = (0, -.44, 1.05)
    p, n = k.on_body((-3, -.20, 1.42), (1, 0, 0)); FOOT = V(p[0] - .10, -.20, 1.42)
    k.sockets(top, top + V(-.18, .36, .21), FOOT, 'body', (0, 1.80, .70), 'head', (0, 1.0, 2.0))
    k.layer = 'saddle'
    k.seat(top, .62, .48, .46, color=LE, shell=SH, rim='#5e3a34', rim_kind='leather', panel='#6b403c', emblem=None, caps=GOLD, lean=12)
    k.handle(top + V(-.19, .30, -.08), top + V(.19, .30, -.08), .26, (0, .10, 1), .034, metal=GOLD, wood='#5e3a34')
    k.add(hull([(x, top[1] + y, z) for x, z in ((-.24, 1.86), (.24, 1.86), (-.32, 1.62), (.32, 1.62)) for y in (-.32, .42)], .02), SH, 'leather', 'seat')
    P_, O = k.loop(mid, (0, 1, 0), 28, 152, 23, .035); k.strap(P_, O, .72, .035, '#4d3440', '#3c2631', 'body')
    for y in (-.12, -.37): k.girth((0, y, 1.05), (0, 1, 0), 0, 360, .13, .016, 40, buckles=(176, 364), color=LE)
    for sx in (-1, 1):
        k.stirrup((sx * -FOOT[0], FOOT[1], FOOT[2] + .34), .20, 'body', size=.088, width=.055, side=sx)
        k.strap([(sx * .26, FOOT[1], 1.80), (sx * .42, FOOT[1], 1.83), (sx * (-FOOT[0] - .02), FOOT[1], 1.80), (sx * -FOOT[0], FOOT[1], FOOT[2] + .32)], [(0, 0, 1), (0, 0, 1), (sx * .7, 0, .7), (sx, 0, 0)], .055, .014, LE, bone='body')
    k.layer = 'reinforced'
    for y in (-.09, -.79):
        P_, O = k.loop((0, y, 1.05), (0, 1, 0), 24, 156, 23, .040); k.strap(P_, O, .10, .055, '#b8923f', '#e0bd68', 'body', 'metal')
        for i in (1, 5, 17, 21): k.add(ball(P_[i] + O[i] * .055, .022, 1), '#8f6f2e', 'metal', 'body')
    for sx in (-1, 1):
        k.add(ring(top + V(sx * .19, .312, .06), (0, .1, 1), .038, .013, 9, 5), GOLD, 'metal', 'seat'); k.add(ring(top + V(sx * .11, .33, .195), (1, 0, 0), .040, .013, 9, 5), GOLD, 'metal', 'seat')
        k.add(tube([top + V(sx * .27, .28, -.05), top + V(sx * .285, .0, -.08), top + V(sx * .27, -.28, -.04)], .024, 7, 10), GOLD, 'metal', 'seat', smooth=True)
    B = rot('x', 12); k.add(tube([B @ V(x, 0, z) + top + V(0, -.305, .03) for x, z in ((-.24, .28), (-.16, .45), (0, .505), (.16, .45), (.24, .28))], .024, 7, 22), GOLD, 'metal', 'seat', smooth=True)
    k.layer = 'advanced'
    k.gem(top + V(0, .355, .185), (0, 1, .2), (0, 0, 1), .052, '#d87cf0', 'seat')
    for y in (-.09, -.79):
        for a in (40, 140): P_, O = k.loop((0, y, 1.05), (0, 1, 0), a, a + 1, 3, .10); k.gem(P_[1], O[1], (0, 0, 1), .045, '#d87cf0', 'body')
    k.layer = 'armor'
    for a0 in (36, 58, 122, 144):
        for y in (-.27, -.61): P_, O = k.loop((0, y, 1.05), (0, 1, 0), a0 - .5, a0 + .5, 3, .072); k.add(plate(P_[1], O[1], (0, 1, 0), (.150, .105), .04, a0 + int(y * 10) + 20, 7, 0), '#8f7a78', 'metal', 'body')
    leg = [p['mesh'] for p in k.parts if set(p['weights']) == {'leg1_l_a'} and p['layer'] is None]; both_ = join(leg); keep = skin_of(k, both_ + both_.mirror())
    for sx in (-1, 1):
        b = 'leg1_l_a' if sx < 0 else 'leg1_r_a'
        for i, (z, w) in enumerate(((1.10, .20), (.92, .19))): p, n = k.nearest((sx * 1.2, .40, z)); k.add(plate(p + V(sx * .035, 0, 0), unit(V(sx, .1, .35)), (0, 0, 1), (w, w * .62), .055, 20 + i, 8, .012), '#8f7a78', 'metal', b); k.add(ball(p + V(sx * .085, 0, .02), .030, 1), GOLD, 'metal', b)
    k._bvh = keep
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, -1.02, 1.20), (-sx, 0, 0), .02); q = p + V(0, 0, .02)
        k.bag(q, (sx, -.12, .12), (0, 0, 1), (.36, .28, .18), bone='body'); k.bag(q + V(sx * .17, -.02, -.05), (sx, -.12, .08), (0, 0, 1), (.24, .18, .10), '#7d4d3e', 'body', buckle=False)
        k.strap([q + V(sx * .03, 0, .14), V(sx * .32, -.90, 1.56), V(sx * .20, -.78, 1.66)], [(sx, 0, .5), (sx * .6, 0, 1), (0, 0, 1)], .08, .016, LE, bone='body')
    k.layer = 'decor'
    for sx in (-1, 1):
        a = 152 if sx < 0 else 28; P_, O = k.loop(mid, (0, 1, 0), a - 8, a - 7, 3, .085) if sx > 0 else k.loop(mid, (0, 1, 0), a + 7, a + 8, 3, .085)
        k.banner(P_[1] + V(sx * .045, 0, .16), (sx, 0, .20), (0, 0, 1), (.26, .50), '#7b3f5b', '#d9b06a', bone='body')
    P_, O = k.loop((0, .12, 1.0), (0, 1, -.42), 150, 390, 40, .03); k.strap(P_, O, .09, .016, LE, bone='skin')
