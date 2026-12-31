from sculpt import *
import sculpt

# Colours of the field guide
CREAM_, CREAM2, TEAL, TEAL2, MINT, SAND = '#d2a98c', '#fbe0c6', '#3f7f6c', '#7dbb9f', '#b9d8b2', '#f0cfa0'
ORANGE, ORANGE2, CORAL, CORAL2, CLAW, CLOTH = '#b8683a', '#e39a55', '#d14a63', '#f58a90', '#4d3a48', '#d06a38'
LEATHER, EDGE = '#63403a', '#a9683f'
# Broad soft feathers: they lie close together, so the shade between them is mild
PAINT['vane'] = dict(PAINT['quill'], ao=.62, lay=.5, veins=0, vein=.66, tint=(.56, .58, .54), grain=.07, rim=.60, mottle=.10, sky=.10, edge=.08); kit.PAINTED['vane'] = sculpt._painted('vane')
PAINT['twig'] = dict(PAINT['coral2'], line=.03, relief=.0006, stroke=.08); kit.PAINTED['twig'] = sculpt._painted('twig')
PAINT['down'] = dict(PAINT['plume'], ao=.50, lay=.7, vein=.08, tint=(.84, .80, .78), grain=.0, stroke=.02, mottle=.05, bump=.0003, rim=.34, edge=.05, sky=.10); kit.PAINTED['down'] = sculpt._painted('down')
PAINT['skin2'] = dict(PAINT['velvet'], mottle=.05, stroke=.07, fine=80, bump=.0006, ao=.8, sky=.14); kit.PAINTED['skin2'] = sculpt._painted('skin2')
PAINT['shank'] = dict(PAINT['hide'], line=.05, relief=.0002, lip=.05, facet=.03, mottle=.10, ao=.8, sky=.12); kit.PAINTED['shank'] = sculpt._painted('shank')

BROAD = (.30, .54, .76, .92, 1.0, 1.0, .97, .90, .77, .55, .0)
def feather(points, face, width, shape=BROAD, rows=9, cols=4, puff=.09, ridge=.03, thick=.045, back=True):
    """Long broad feather whose quill follows a curve of three points; closed from both sides, with a rounded point."""
    a, b, c = (V(p) for p in points); v, f, A, C = [], [], [], []; X = np.linspace(-1, 1, cols + 1)
    S = np.linspace(0, 1, rows + 1) ** .88
    for t in S:
        p = a * (1 - t) ** 2 + 2 * b * t * (1 - t) + c * t * t; w = unit((b - a) * (1 - t) + (c - b) * t); n = V(face); n = unit(n - w * (n @ w)); s = np.cross(w, n)
        half = max(np.interp(t, np.linspace(0, 1, len(shape)), shape), .02) * width / 2; th = thick * min(1, 4.5 * (1 - t) + .15); hump = min(1, 2.2 * half / width)
        for x in X: v.append(p + s * half * x + n * width * hump * (puff * (1 - abs(x) ** 2) + ridge * (1 - abs(x)))); A.append(t); C.append(x)
        for x in X: v.append(p + s * half * x * .93 + n * width * hump * (puff * (1 - abs(x) ** 2) - th / max(hump, .1) * (.55 + .45 * (1 - abs(x))))); A.append(t); C.append(x)
    N = cols + 1
    for i in range(rows):
        o, q = i * 2 * N, (i + 1) * 2 * N
        for j in range(cols): f += [(o + j, q + j, q + j + 1, o + j + 1)] + ([(o + N + j, o + N + j + 1, q + N + j + 1, q + N + j)] if back else [])
        f += [(o, o + N, q + N, q), (o + cols, q + cols, q + N + cols, o + N + cols)]
    e = rows * 2 * N; f += [(e + j, e + N + j, e + N + j + 1, e + j + 1) for j in range(cols)]
    m = M(v, f); q = m.v[list(m.f[(rows // 2) * ((2 if back else 1) * cols + 2)])]
    if np.cross(q[1] - q[0], q[2] - q[0]) @ V(face) < 0: M_flip(m)
    return sculpt._place(m, A, C)

def build(k):
    k.zoom = .93; k.texture = 2048; k.warm = True; k.green = 1; k.light = 1.25
    k.guide = dict(size=(720, 660), turn=33, high=9, at=(0, -.32, 1.16), wide=3.80, lens=130)
    k.guide_pose = {'leg1_l_a': (-3, 0, 0), 'leg1_l_b': (-9, 0, 0), 'leg1_l_c': (12, 0, 0), 'leg1_r_a': (8, 0, 0), 'leg1_r_b': (4, 0, 0), 'leg1_r_c': (-12, 0, 0)}
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.02, 1.46), 'root', (0, .32, 1.52))
    neck = [(0, .38, 1.62), (0, .52, 1.86), (0, .545, 2.10), (0, .56, 2.30)]
    k.chain(['neck1', 'neck2', 'neck3'], neck, 'body')
    k.bone('head', (0, .57, 2.34), 'neck3', (0, .80, 2.44)); k.bone('jaw', (0, .72, 2.34), 'head', (0, .90, 2.26)); k.bone('eye_l', (-.13, .68, 2.48), 'head')
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.20, .10, 1.28), (-.27, -.21, .93), (-.28, .02, .12), (-.28, .28, .04)], 'body')
    k.chain(['tail1', 'tail2', 'tail3'], [(0, -.42, 1.50), (0, -.75, 1.46), (0, -1.08, 1.36), (0, -1.45, 1.20)], 'body')
    k.bone('fin1_l', (-.34, .22, 1.60), 'body', (-.42, -.25, 1.32))
    NECK = ['body', 'neck1', 'neck2', 'neck3', 'head']
    r = np.random.default_rng(12)

    # Body and neck under the feathers: deep chest, slim throat ----------------------
    c = Clay(.02)
    c.ball((0, -.02, 1.47), (.32, .46, .30)); c.ball((0, .30, 1.50), (.29, .29, .31), .12); c.ball((0, .47, 1.56), (.235, .275, .27), .14); c.ball((0, -.36, 1.52), (.23, .30, .22), .12)
    c.limb([(0, .30, 1.60), (0, .50, 1.74), (0, .555, 1.90), (0, .535, 2.06), (0, .525, 2.20), (0, .555, 2.38)], [.24, .200, .148, .108, .086, .090], .12, 'neck')
    core = c.mesh(2000)
    spine = lambda z: np.interp(z, [1.40, 1.60, 1.74, 1.90, 2.06, 2.20, 2.38], [.30, .36, .47, .55, .535, .525, .555])
    def coat(v, n):
        back = smooth(.06, -.10, v[:, 1] - spine(v[:, 2])) * smooth(1.40, 1.60, v[:, 2]); return mix(mix('#deb698', '#f3ceb2', .45 + .4 * smooth(1.9, 2.2, v[:, 2])), '#5d9a83', np.maximum(back * smooth(1.55, 1.8, v[:, 2]), smooth(.25, .05, v[:, 1]) * smooth(1.36, 1.55, v[:, 2])))
    k.add(core, coat, 'velvet', ['body', 'neck1', 'neck2', 'neck3', 'tail1'], fit=True, smooth=True); skin_of(k, core)

    # Head: small and sleek, a deep hooked beak ----------------------------------------
    h = Clay(.012); h.ball((0, .575, 2.452), (.132, .192, .136)); h.ball((0, .710, 2.420), (.106, .15, .108), .08); h.limb([(0, .535, 2.22), (0, .56, 2.36)], [.080, .105], .08); h.ball((-.128, .690, 2.485), (.026, .052, .048), .035, cut=True); skull = h.mesh(1600)
    k.add(skull, lambda v, n: mix(mix('#dcb096', '#f6c4ac', smooth(-.65, .55, n[:, 2] + .15 * n[:, 1])), '#b9cfae', .55 * smooth(.52, .40, v[:, 1]) * smooth(2.36, 2.50, v[:, 2])), 'skin2', ['head', 'neck3'], smooth=True)
    skin_of(k, skull)
    up_ = tube([(0, .735, 2.408), (0, .800, 2.420), (0, .872, 2.405), (0, .928, 2.352), (0, .950, 2.290), (0, .944, 2.236)], [.086, .093, .081, .054, .026, .003], 18, 20, [1.04, 1.05, 1.08, 1.1, 1.1, 1])
    lo = tube([(0, .73, 2.345), (0, .81, 2.342), (0, .88, 2.325), (0, .915, 2.295)], [.078, .066, .040, .008], 14, 10, .50)
    k.add(up_, lambda v, n: mix(mix('#b3703f', '#d49252', smooth(-.5, .6, n[:, 2])), '#a5653c', smooth(2.34, 2.24, v[:, 2]) * .8), 'horn2', 'head', smooth=True); k.add(lo, '#b9743c', 'horn2', 'jaw', smooth=True)
    for sx in (-1, 1):                                                                            # mouth: along the beak and up into the cheek
        k.add(tube([(sx * .034, .925, 2.300), (sx * .066, .875, 2.322), (sx * .092, .805, 2.326), (sx * .100, .755, 2.332)], [.003, .0055, .006, .006], 5, 10), '#7f4a2c', 'hide', 'head', smooth=True)
        line(k, [(V(sx * 1.5, y, z), V(-sx, 0, 0)) for y, z in ((.775, 2.330), (.735, 2.338), (.695, 2.354), (.665, 2.378))], .0058, '#80503c', rings=12)
        skin_of(k, up_); q, n = k.on_body((sx, .845, 2.462), (-sx, 0, 0), .001); skin_of(k, skull); k.add(orb((0, 0, 0), (.009, .021, .006), 8, 5).at(frame(q, n, (0, 1, -.35))), '#6d3f28', 'hide', 'head', smooth=True)
    p, n = k.on_body((-1, .685, 2.482), (1, 0, 0), -.012); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    eye2(k, p, unit(V(-1, .40, .05)), .046, '#c39a84')

    def quill(points, face, W, cols, bone, a=.30, b=.72, mirror=False, group=None, rows=9, shape=BROAD, kind='vane', puff=.09, ridge=.03, colsn=4, back=True):
        """Broad feather: deep foot, pale rounded end. cols = foot, middle, end; the end begins between a and b."""
        m = feather(points, face, W, shape, rows, colsn, puff, ridge, back=back); t = np.clip(m.t + r.uniform(-.04, .04), 0, 1)
        k.add(m, mix(mix(cols[0], cols[1], smooth(.0, a + .10, t)), cols[2], smooth(a, b, t)), kind, bone, smooth=70, mirror=mirror, group=group)
    def lay(p, w, n, L, W, cols, bone, curl=.10, **kw):
        """Short feather that starts on the skin."""
        p, w, n = V(p), unit(w), unit(n); quill((p, p + w * L * .52 + n * L * curl * .5, p + w * L * .98 - n * L * curl * .5), n, W, cols, bone, back=False, **kw)
    # pale green feathers behind the cheek, below the coral
    for y, z, L, W, w, cols in ((.545, 2.535, .27, .16, (-.10, -1, -.42), ('#dfd6b8', '#c0d2ae', '#a9c8a4')), (.50, 2.46, .28, .16, (-.12, -.70, -.80), ('#b9cba8', '#94bd9c', '#8dbb9b')), (.49, 2.36, .27, .15, (-.04, -.42, -1), ('#8fb795', '#6ea78c', '#78b195'))):
        p, n = k.on_body((-1, y, z), (1, 0, 0), .006); lay(p, V(*w) + n * .10, n, L, W, cols, ['head', 'neck3'], mirror=True, rows=6)
    for x in (-.05, .05, 0): p, n = k.on_body((x, .52, 3), (0, 0, -1), .008); lay(p, (x * 2, -1, -.35), n, .28, .15, ('#dcd8ba', '#a9cba8', '#7fb698'), ['head', 'neck3'], rows=6)
    skin_of(k, core)

    # Coral antlers: thin rounded twigs, spread to the sides, pale at their ends ---------------
    k.chain(['crest1_l', 'crest2_l'], [(-.08, .58, 2.55), (-.30, .36, 2.62), (-.62, .14, 2.72)], 'head')
    a = Clay(.0115)
    def coral(pts, r0, r1): n = len(pts); rad = list(np.linspace(r0, r1, n)); rad = [x - .005 for x in rad]; rad[-1] *= 1.12; a.limb(pts, rad, .024, count=n * 5)
    coral([(-.06, .60, 2.55), (-.10, .55, 2.61), (-.17, .47, 2.65), (-.26, .37, 2.69), (-.33, .29, 2.76), (-.38, .27, 2.84)], .038, .036)
    coral([(-.22, .41, 2.67), (-.245, .41, 2.73), (-.27, .39, 2.785)], .030, .029); coral([(-.27, .35, 2.69), (-.33, .32, 2.685), (-.38, .29, 2.70)], .027, .026)
    coral([(-.07, .53, 2.55), (-.13, .46, 2.545), (-.22, .39, 2.525), (-.36, .30, 2.54), (-.50, .21, 2.60), (-.57, .17, 2.68), (-.62, .16, 2.76)], .042, .036)
    coral([(-.49, .21, 2.60), (-.58, .15, 2.595), (-.67, .11, 2.60)], .034, .034); coral([(-.30, .34, 2.54), (-.31, .32, 2.60)], .026, .024); coral([(-.52, .20, 2.62), (-.51, .22, 2.68), (-.52, .22, 2.71)], .026, .024)
    coral([(-.13, .46, 2.535), (-.20, .40, 2.48), (-.28, .36, 2.45), (-.42, .30, 2.43), (-.50, .26, 2.42), (-.585, .23, 2.455)], .036, .030); coral([(-.47, .27, 2.42), (-.505, .24, 2.35)], .028, .028); coral([(-.28, .36, 2.45), (-.33, .34, 2.40)], .025, .022)
    ant = left_half(a.mesh(3700))
    k.add(ant, lambda v, n: mix(mix('#c05a64', '#d8707a', smooth(.10, .34, -v[:, 0] + .4 * (v[:, 2] - 2.5))), '#ffa9a8', np.clip(.95 * smooth(.44, .66, -v[:, 0]) + .8 * smooth(2.70, 2.85, v[:, 2]), 0, 1)), 'twig', ['head', 'crest1_l', 'crest2_l'], mirror=True, smooth=True)

    # Legs: feathered thighs, angular knees that point back, broad scales like rings, big toes -------
    def banded(pts, rad, first, count, seg=12, deep=.026, flat=1.0, per=4):
        """Tube with a row of broad scales: each ring bulges and ends in a fine groove."""
        m = tube(pts, rad, seg, count, flat); g = np.repeat(np.arange(count), seg); mid = np.repeat(np.array([m.v[i * seg:i * seg + seg].mean(0) for i in range(count)]), seg, 0); on = g >= first
        ph = (g - first) % per; m.v = mid + (m.v - mid) * np.where(on, 1 + deep * np.array([-1.3, .55, .8, .45] if per == 4 else [-1.3, .7, .6])[ph], 1)[:, None]; 
        a = np.tile(np.arange(seg), count) / seg * 2 * math.pi; w = np.where(on & (ph == 0), .0045 - .0052 * (np.sin(a + g * 2.1) > .55), -.02); return m, w
    def orange(v, n): return mix(mix('#cd8450', '#f0a06a', smooth(-.7, .6, n[:, 1] * .5 + n[:, 2] * .6 - .5 * np.sign(v[:, 0]) * n[:, 0] * -1)), '#bd6f48', smooth(.98, 1.18, v[:, 2]))
    leg, gr = banded([(-.185, .10, 1.40), (-.215, .070, 1.24), (-.245, -.060, 1.09), (-.268, -.190, .960), (-.274, -.205, .87), (-.278, -.150, .70), (-.280, -.060, .40), (-.282, .010, .20), (-.282, .02, .07)], [.175, .150, .092, .074, .076, .064, .058, .068, .084], 19, 43, deep=.012, per=3)
    k.add(leg, orange, 'shank', ['body', 'leg1_l_a', 'leg1_l_b', 'leg1_l_c'], mirror=True, smooth=True, over=('#94532f', lambda v, n: gr, .003))
    q = [(-.272 + x * w, y, z) for x in (-1, 1) for w, y, z in ((.070, -.140, 1.035), (.050, -.275, 1.030), (.042, -.345, .965), (.050, -.300, .868), (.068, -.165, .825), (.088, -.165, .930))]
    k.add(hull(q, .015), '#dd935a', 'shank', ['leg1_l_a', 'leg1_l_b'], mirror=True, smooth=45)                    # angular knee cap
    skin_of(k, core)
    foot = V(-.282, .02, 0)
    for a_, L in ((-37, .30), (-2, .36), (34, .30), (178, .16)):
        d = rot('z', a_) @ V(0, 1, 0); toe, gr = banded([foot + V(0, 0, .135), foot + d * L * .30 + V(0, 0, .112), foot + d * L * .66 + V(0, 0, .078), foot + d * L + V(0, 0, .066)], [.066, .069, .066, .062], 1, 14, 10, .016, .94, 4)
        toe.v[:, 2] = np.maximum(toe.v[:, 2], .003); k.add(toe, mix('#c8794a', '#f0a46c', smooth(.02, .13, toe.v[:, 2])), 'shank', 'leg1_l_c', mirror=True, smooth=True, over=('#94532f', lambda v, n, g_=gr: g_, .003))
        m = tube([foot + d * L * .88 + V(0, 0, .066), foot + d * (L + .035) + V(0, 0, .072), foot + d * (L + .110) + V(0, 0, .055), foot + d * (L + .175) + V(0, 0, .010)], [.054, .062, .046, .006], 10, 7); m.v[:, 2] = np.maximum(m.v[:, 2], .002)
        k.add(m, grad('z', (0, '#48343f'), (.07, '#64505a'), (.125, '#8a7079')), 'horn2', 'leg1_l_c', mirror=True, smooth=True)

    # Feathers of neck and chest: small at the throat, large on the chest -------------------------
    DOWN = (.50, .76, .94, 1.0, .97, .85, .63, .34, .02)
    for j, (z, count, L, wd, out) in enumerate(((2.345, 7, .13, .085, .02), (2.285, 8, .16, .10, .03), (2.215, 8, .19, .118, .10), (2.135, 8, .22, .138, .15), (2.05, 8, .26, .165, .19), (1.955, 8, .30, .195, .19), (1.855, 8, .34, .225, .17), (1.745, 8, .37, .25, .18), (1.63, 8, .38, .265, .18), (1.51, 8, .36, .26, .13), (1.39, 7, .28, .24, .04))):
        for i in range(count):
            a_ = 2 * math.pi * (i + .5 * (j % 2)) / count + r.uniform(-.07, .07); o = V(math.sin(a_), math.cos(a_), 0)          # 0 = in front
            if o[1] < (-.45 if j < 8 else .25): continue
            p, n = k.on_body(V(0, spine(z), z) + o * .9, -o, -.008); w = V(o[0] * .10, -.04, -1); w = unit(w - n * (w @ n)) + n * (out * .8 + r.uniform(-.02, .06)); low = smooth(1.70, 1.50, z) * smooth(.2, .8, o[1]); L_ = L * r.uniform(.92, 1.10) * (1 - .30 * low)
            t_ = .35 * smooth(-.1, -.45, o[1]); m = plume(p, w, n, L_, wd * r.uniform(.95, 1.06), DOWN, .08, .02 + .22 * low, 5, 4, .03, .015, twist=r.uniform(-3, 3))
            k.add(m, mix(mix('#c69c80', '#f3ceb2', np.clip(m.t * 1.3 + .12 + r.uniform(-.05, .05), 0, 1)), '#8dbfa2', t_), 'down', NECK, smooth=70)
    MANE = ('#4c8f79', '#5b9c85', '#7fb79c')
    for z, L in ((2.37, .25), (2.27, .27), (2.16, .28), (2.04, .30), (1.92, .32), (1.82, .30)):                               # green mane down the neck
        for x in (-.070, .070, 0):
            p, n = k.on_body((x, spine(z) - .8, z + (.05 if x == 0 else 0)), (0, 1, 0), .010); lay(p, V(x * 3.0, -.45, -1), n + V(x * 14, 0, 0), L * .9, .14, MANE, NECK, rows=6, curl=.05)
    for y, z, w, L, W in ((.42, 1.80, (-.30, -.90, -.42), .34, .19), (.36, 1.72, (-.22, -.8, -.70), .34, .19)):                 # and over the shoulder
        p, n = k.on_body((-1.2, y, z), (1, 0, 0), .012); lay(p, V(*w) + n * .08, n, L, W, MANE, ['body', 'neck1'], mirror=True, rows=6)

    # Back, flank, belly ---------------------------------------------------------------
    for j, (y, L) in enumerate(((.28, .28), (.12, .30), (-.05, .30), (-.22, .34), (-.38, .34))):
        for i in range(7):
            a_ = 90 + (i - 3 + .5 * (j % 2)) * 26; s, d = around(y, 1.47)(a_); p, n = k.on_body(s, d, .004)
            lay(p, V(p[0] * .25, -1, -.75 * abs(p[0])) + n * (.0 if j < 3 else .06), n, L, .24, ('#4a8a75', '#5c9d85' if (i + j) % 2 else '#68a98f', '#80b99d'), 'body' if y > -.2 else ['body', 'tail1'], rows=4, group='bare' if abs(i - 3) < 2 and -.3 < y < .2 else None)
    for i in range(5):
        for j, y in enumerate((.12, -.08, -.26)):
            x = (i - 2) * .11; p, n = k.on_body((x, y, .6), (0, 0, 1), .004); m = plume(p, V(x, -1, -.06) + n * .02, n, .28, .20, 'plume', .06, .0, 4, 3, .08); k.add(m, mix('#b98f75', '#dcb698', m.t * .8), 'down', 'body', smooth=60)
    # wing at the flank: large rounded feathers, the lower ones cream, the upper ones green with a cream end
    G, S = ('#6fb096', '#a6d0ad', '#efd2ac'), ('#c9ab8c', '#e6cbab', '#f8dfc2')
    for i, (y, z, ty, tz, W, cols) in enumerate(((.14, 1.42, -.06, 1.14, .20, S), (.40, 1.56, .36, 1.22, .20, S), (.42, 1.64, .22, 1.26, .23, S), (.30, 1.68, -.10, 1.32, .23, ('#5b9d85', '#86bd9e', '#d9d3ab')), (.42, 1.72, .10, 1.24, .25, ('#8abd9f', '#c3d5b1', '#f3d9b8')), (.40, 1.78, -.05, 1.27, .27, G))):
        p, n = k.on_body((-1.2, y, z), (1, 0, 0), .014 + .010 * i); q, _ = k.on_body((-1.2, ty, max(tz, 1.36)), (1, 0, 0)); q = V(min(q[0], p[0]) - .040 - .012 * i, ty + .04, tz)
        quill((p, (p + q) / 2 + V(-.045, .02, .07), q), V(-1, .12, .25), W, cols, ['body', 'fin1_l'], .30, .85, mirror=True, rows=9, back=False)

    # Tail: a full fan of broad feathers that rise from the rump and fall in an arc to the knees ---------
    T = ['body', 'tail1', 'tail2', 'tail3']
    TAN, OLIVE, GREEN, LIGHT, LOW = ('#7f9d80', '#d2bd94', '#ffd6a8'), ('#4a7f6d', '#6b967c', '#e4b98a'), ('#5fa189', '#83bfa1', '#ffd9a6'), ('#7fbb9f', '#aed3b0', '#ffdcb2'), ('#b89a7c', '#dcc09e', '#f3d5b0')
    def fan(tips, cols, W, a, b, lift=.16, root=.55, y0=-.34, z0=1.50, side=1.0):
        for x, y, z in tips:
            t = V(x, y, z); steep = smooth(1.5, .8, z); p0 = V(np.clip(x * root, -.20, .20), y0 + .10 * steep, z0 - .16 * steep); d = t - p0
            p1 = p0 + d * V(.85, .58 + .24 * smooth(1.0, .6, z), .30) + V(0, 0, lift * abs(d[1]) + .06); face = V(-side if x < -.04 else 0, -.10 + .25 * d[2], .45 if x < -.04 else 1.0)
            quill((p0, p1, t), face, W * r.uniform(.97, 1.03), cols, T, a, b, rows=10, mirror=x < 0)
    fan([(-.26, -.38, 1.08), (-.27, -.58, .97)], LOW, .25, .25, .8, .05, z0=1.40)
    fan([(-.14, -1.45, .47), (0, -1.36, .74)], TAN, .40, .20, .70, side=.6)              # the longest, far below
    fan([(-.28, -1.20, .53), (-.32, -.92, .66)], OLIVE, .38, .42, .95, y0=-.38)
    fan([(-.13, -1.60, 1.06), (0, -1.50, 1.30)], TAN, .40, .20, .70, side=.75, lift=.22, z0=1.56)
    fan([(-.24, -1.30, .84), (-.31, -.68, .86)], OLIVE, .36, .5, 1.0)
    fan([(-.27, -1.10, 1.14), (-.12, -1.38, 1.40)], GREEN, .40, .50, .98, .26, z0=1.62, side=.8)
    fan([(-.08, -1.33, 1.64), (0, -1.28, 1.66)], LIGHT, .33, .35, .95, .22, z0=1.68, side=.55)
    fan([(-.36, -.60, 1.14)], ('#4f927b', '#6aa98e', '#a5c49c'), .30, .5, 1.0, .20, z0=1.60)
    fan([(-.33, -.66, 1.43), (-.17, -.98, 1.56), (0, -1.02, 1.76)], ('#5a9d86', '#78b599', '#b4d4ad'), .31, .5, 1.0, .26, root=.8, y0=-.24, z0=1.70, side=.8)
    for x, y, z, sx in ((-.06, -1.02, 2.00, -1), (.07, -.94, 2.02, 1), (-.02, -.80, 1.97, -.4)):                         # a small tuft that curls up
        quill((V(x * .8, -.44, 1.72), V(x * .9, -.80, 1.80), V(x, y, z)), (sx, .5, .8), .17, ('#5fa189', '#7dbb9f', '#a6cfae'), T, .5, 1.0, rows=7)

    # A rolled blanket on a saddle cloth, as long as it wears no saddle -------------------
    k._bvh = None; hold = skin_of(k, inflate(core, .055)); k.group = 'bare'; ray0 = around(0, 1.47)
    zt = k.on_body((0, -.12, 3), (0, 0, -1))[0][2]
    m, B, O, on = drape(k, lambda u, v: ray0(90 + (u * 2 - 1) * 128, (.10 - .13 * abs(u * 2 - 1) ** 1.6) - .36 * v - .05 * (1 - abs(u * 2 - 1)) * (v - .5)), 18, 4, .014, .022, 1); k.add(m, '#91583a', 'leather', 'skin', smooth=50); trim(k, B, O, .015, '#6b4234', 'leather', sides=4)
    k.girth((0, -.15, 1.47), (0, 1, .0), 0, 360, .085, .030, 40, buckles=(166, 14), color='#5e3a34', edge='#7d4e40')
    q = V(0, 0, zt + .160); R_, L_ = .142, .36
    m = tube([q + V(0, .10 + L_ * x - .20, 0) for x in (-1, -.96, -.32, 0, .32, .96, 1)], [R_ * .93, R_, R_ * 1.01, R_, R_ * 1.01, R_, R_ * .93], 20, 13); k.add(m, lambda v, n: mix('#c4663a', '#ee8a55', smooth(-.8, .8, n[:, 2])), 'skin2', 'body', smooth=50)
    for y, s in ((.10 + L_ - .20, 1), (.10 - L_ - .20, -1)):                                         # its rolled ends
        sp = [q + V(math.cos(t) * R_ * (.94 - .88 * t / 15), y + s * .004, math.sin(t) * R_ * (.94 - .88 * t / 15)) for t in np.linspace(0, 15, 34)]; k.add(tube(sp, .017, 5, 46), '#dc7a46', 'skin2', 'body', smooth=True)
        k.add(tube([q + V(0, y - s * .02, 0), q + V(0, y - s * .002, 0)], R_ * .92, 16, 2), '#8a3f26', 'velvet', 'body')
    for y in (.10, -.30): k.add(tube([q + V(math.sin(t) * (R_ + .008), y, math.cos(t) * (R_ + .008)) for t in np.linspace(0, 2 * math.pi, 25)], .030, 6, 25, .35, up=(0, 0, 1)), '#7d4433', 'leather', 'body', smooth=True)
    k.group = None

    # Saddle ------------------------------------------------------------------------------------
    gear = inflate(core, .078)
    trunk(k, gear); zt = k.on_body((0, -.10, 3), (0, 0, -1))[0][2]; top = V(0, -.12, zt + .10)
    k.sockets(top, top + V(-.17, .42, .24), (-.45, .08, top[2] - .50), 'body', (0, .99, 2.22), 'head', (0, .55, 2.98))
    ray = around(0, 1.47)
    def pad(u, v):
        half = np.interp(v, [0, .10, .25, .42, .55, .70, .88, 1], [44, 60, 66, 54, 60, 66, 56, 40]); return ray(90 + (u * 2 - 1) * half, .22 - .66 * v)
    k.layer = 'saddle'
    m, B, O, on = drape(k, pad, 12, 12, .020, .026, 2); Bp, Op = B, O; k.add(m, LEATHER, 'leather', 'skin', smooth=50); trim(k, B, O, .016, EDGE, 'leather')
    k.seat(top, .56, .40, .36, shell=LEATHER, rim=EDGE, rim_kind='leather', panel=LEATHER, emblem='', caps=None, lean=20)
    e = rot('x', 20) @ V(0, .030, .20) + top + V(0, -.274, .03); eo = rot('x', 20) @ V(0, 1, 0); fr = frame(e, eo, (0, 0, 1))     # the sun
    k.add(orb((0, 0, 0), (.030, .030, .010), 10, 5).at(fr), GOLD, 'metal', 'seat')
    for i in range(10):
        q = rot('z', 36 * i) @ V(0, 1, 0); k.add(leaf(q * .038, q, (0, 0, 1), .036 if i % 2 else .026, .016, 0, .1, .006, 2, (1, .7, .05)).at(fr), GOLD, 'metal', 'seat')
    zp = k.on_body((0, .24, 3), (0, 0, -1))[0][2]; g = V(0, .22, top[2] - .06)
    k.handle(g + V(-.20, 0, 0), g + V(.20, 0, 0), .28, (0, .16, 1), .026, grip=LEATHER, bone='body')
    for sx in (-1, 1):
        q, n = k.on_body(*ray(90 - sx * 42, .20), .02); k.add(tube([g + V(sx * .20, 0, 0), (g + V(sx * .20, 0, 0) + q) / 2 + V(sx * .02, 0, 0), q], .026, 7, 6), GOLD, 'metal', 'body', smooth=True); k.add(box((0, 0, .01), (.045, .035, .016), .006, segments=1).at(frame(q, n, (0, 1, 0))), GOLD, 'metal', 'body')
    # breast strap and belly strap
    C, X = (0, .30, 1.46), (0, .24, .97)
    P, O = k.loop(C, X, 130, 410, 36, .030); P = P + O * (.012 * np.exp(-((np.linspace(130, 410, 36) - 270) / 62) ** 2))[:, None]     # over the breast feathers
    k.strap(P, O, .085, color=LEATHER, edge=EDGE)
    for i in (9, 26): k.buckle(P[i] + O[i] * .014, O[i], np.cross(O[i], unit(X)), .062)
    k.girth((0, -.12, 1.46), (0, 1, 0), 130, 410, .075, .014, 30, buckles=(168, 12), color=LEATHER, edge=EDGE)
    for sx in (-1, 1):
        q = V(sx * .45, .08, top[2] - .30); ps = [k.on_body(*ray(90 - sx * a, .08), .058) for a in (38, 50, 62)]
        k.strap([a for a, _ in ps] + [q + V(0, 0, .02), q - V(0, 0, .02)], [b for _, b in ps] + [V(sx, 0, .3), V(sx, 0, 0)], .055, bone='body', color=LEATHER, edge=EDGE); k.stirrup(q, .12, 'body', side=sx)
    k.layer = 'reinforced'
    trim(k, Bp, Op, .019)
    P, W3 = k.loop(C, X, 268, 272, 3, .040); k.buckle(P[1], W3[1], (0, .5, 1), .10)
    k.add(tube([top + rot('x', 20) @ V(x, 0, z) + V(0, -.274, .03) for x, z in ((-.17, .20), (-.13, .325), (0, .378), (.13, .325), (.17, .20))], .036, 7, 14, 1.1), GOLD, 'metal', 'seat', smooth=True)
    k.layer = 'advanced'
    k.gem(P[1] + W3[1] * .012, W3[1], (0, .5, 1), .088)
    for sx in (-1, 1): a, b = on(.5 + sx * .42, .25); k.gem(a, b, (0, 0, 1), .036)
    k.layer = 'armor'
    cells = [lambda u, v, a0=a0, a1=a1, z0=z0, z1=z1: (V(1.6 * math.sin(math.radians(a0 + (a1 - a0) * u)), .32 + 1.6 * math.cos(math.radians(a0 + (a1 - a0) * u)), z0 + (z1 - z0) * v + .05 * abs(u * 2 - 1)), -V(math.sin(math.radians(a0 + (a1 - a0) * u)), math.cos(math.radians(a0 + (a1 - a0) * u)), 0))
             for a0, a1, z0, z1 in ((-30, 30, 1.60, 1.76), (30, 78, 1.52, 1.72), (-30, -78, 1.52, 1.72))]
    trunk(k, inflate(core, .040)); plates(k, cells, '#8b8790', lift=.082, bone=['body', 'neck1']); trunk(k, gear)
    k.layer = 'bags'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 2, -.30, 1.40), (-sx, 0, 0), .03); p = V(sx * max(abs(p[0]), .36), -.31, 1.36); o = V(sx, -.12, .04)
        k.bag(p, o, (0, 0, 1), (.23, .20, .13), LEATHER, 'body', buckle=False); k.buckle(p + unit(o) * .142 + V(0, 0, -.02), o, (0, 0, 1), .028, bone='body')
        a, b = on(.5 + sx * .44, .80); k.strap([a, (a + p) / 2 + V(sx * .04, 0, .06), p + V(sx * .055, 0, .10)], [b, V(sx, 0, .5), V(sx, 0, .3)], .05, bone='body', color=LEATHER, edge=EDGE)
    q, n = k.on_body((0, -.50, 3), (0, 0, -1), .05); c = V(0, -.53, top[2] + .06)
    k.roll(c + V(-.22, 0, 0), c + V(.22, 0, 0), .082, '#7f8a5e')
    for sx in (-1, 1): k.strap([V(sx * .12, -.36, top[2] - .03), V(sx * .12, -.45, top[2] - .04), c + V(sx * .12, 0, -.088)], V(0, 0, 1), .05, bone='body', color=LEATHER, edge=EDGE)
    k.layer = 'decor'
    for sx in (-1, 1):
        a, b = on(.5 + sx * .47, .62); k.banner(a + b * .01, V(sx, 0, .1), (0, 0, 1), (.12, .24), '#2f8f86', bone='body')
        k.rein([g + V(sx * .19, .03, .22), V(sx * .24, .42, 2.00), V(sx * .15, .60, 2.27), V(sx * .100, .75, 2.335)], .009, LEATHER, ['body', 'neck2', 'neck3', 'head'])
    k.lantern(g + V(-.24, .02, .02), .042, '#ffd56a', 'body', hook=.04)
