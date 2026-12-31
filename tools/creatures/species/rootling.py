from sculpt import *
import sculpt

# Colours of the field guide
BARK, LIMB, PALE, FACE, FACE2, JAW, TWIG, TWIG2 = '#5c4230', '#83543f', '#d6946c', '#b07e5a', '#e6bd90', '#8a5a43', '#62392c', '#96604a'
LEAF, LIME, SUN, CORAL, CORAL2, BUD = '#46693a', '#94a455', '#eadb90', '#a53437', '#e4705c', '#ffd68a'
GREEN, POLE = '#77834c', '#a87a4a'
PAINT['root'] = dict(cell=.15, line=.34, thin=.020, lip=.30, tone=.17, warm=.08, fade=.20, relief=.0024, facet=.30, mottle=.14, big=3, stroke=.10, stretch=(1, 1, .3), fine=34, edge=.50, width=.016, rough=.84, sky=.24, bump=.0012)
PAINT['mask'] = dict(cell=.22, line=.18, thin=.016, lip=.18, tone=.09, warm=.06, fade=.35, relief=.001, facet=.20, mottle=.11, big=3, stroke=.07, stretch=(1, 1, 1), fine=40, edge=.35, width=.014, rough=.80, sky=.22, bump=.0006)
for _k in ('root', 'mask'): kit.PAINTED[_k] = sculpt._painted(_k)

def heal(m, rounds=12):
    """Triangles that the simplification folded over become dark slits: their corners move to the middle of their neighbours."""
    for _ in range(4):                                                                      # edges with more or fewer than two faces: folds inside the skin
        e = {}
        for q in m.f:
            for i in range(len(q)): x = tuple(sorted((q[i], q[(i + 1) % len(q)]))); e[x] = e.get(x, 0) + 1
        odd = [x for x, n in e.items() if n != 2]; to = np.arange(len(m.v))
        if not odd: break
        for a, b in odd:
            if to[a] == a and to[b] == b: m.v[a] = (m.v[a] + m.v[b]) / 2; to[b] = a
        faces = {}
        for q in m.f:
            q = [int(to[i]) for i in q]; q = tuple(x for i, x in enumerate(q) if x != q[i - 1])
            if len(q) > 2 and len(set(q)) == len(q): faces.setdefault(tuple(sorted(q)), []).append(q)
        used = [q[0] for q in faces.values() if len(q) == 1]; keep = sorted({i for q in used for i in q}); new = {i: j for j, i in enumerate(keep)}; m = M(m.v[keep], [tuple(new[i] for i in q) for q in used])
    F = [q[:3] for q in m.f] + [(q[0], q[2], q[3]) for q in m.f if len(q) > 3]; F = np.array(F); near = [set() for _ in m.v]
    for a, b, c in F: near[a] |= {b, c}; near[b] |= {a, c}; near[c] |= {a, b}
    for _ in range(rounds):
        n = np.cross(m.v[F[:, 1]] - m.v[F[:, 0]], m.v[F[:, 2]] - m.v[F[:, 0]]); N = np.zeros_like(m.v)
        for i in range(3): np.add.at(N, F[:, i], n)
        N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]; u = n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
        mid = np.array([m.v[list(q)].mean(0) if q else m.v[i] for i, q in enumerate(near)]); span = np.array([np.linalg.norm(m.v[list(q)] - m.v[i], axis=1).mean() if q else 1 for i, q in enumerate(near)])
        pit = np.sum((mid - m.v) * N, 1) > .45 * span; m.v[pit] = mid[pit]                              # single corners that sank in
        N2 = np.array([N[list(q)].mean(0) if q else N[i] for i, q in enumerate(near)]); bad = np.sum(u * N2[F].mean(1), 1) < .30
        if not bad.any(): break
        for i in np.unique(F[bad]): m.v[i] = m.v[list(near[i])].mean(0)
    return m

def build(k):
    k.texture = 2048; k.warm = True
    k.guide_pose = {'arm_l_a': (0, 0, 42), 'arm_r_a': (0, 0, 12)}; k.guide = dict(size=(720, 660), turn=46, high=8, at=(-.02, .12, 1.18), wide=3.75, lens=120)
    if os.environ.get('YOUNG'): k.preview_hide = ('grown',)                  # pictures of the young form
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, .30, 1.00), 'root', (0, .32, 1.25)); k.bone('neck1', (0, .36, 1.36), 'body'); k.bone('head', (0, .42, 1.50), 'neck1', (0, .60, 1.85))
    k.bone('jaw', (0, .56, 1.56), 'head', (0, .95, 1.56)); k.bone('eye_l', (-.28, .84, 1.76), 'head'); k.bone('ear_l', (-.38, .42, 1.80), 'head', (-.74, .22, 1.92))
    A = [V(-.20, .34, 1.20), V(-.50, .38, 1.12), V(-.76, .56, 1.08)]; k.chain(['arm_l_a', 'arm_l_b', 'arm_l_c'], A + [V(-1.02, .74, 1.05)], 'body')
    L1 = [V(-.17, .32, .86), V(-.27, .40, .48), V(-.28, .33, .13)]; k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], L1 + [V(-.30, .60, .05)], 'body')
    L2 = [V(-.20, -1.12, 1.02), V(-.30, -1.02, .55), V(-.31, -1.22, .14)]; k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], L2 + [V(-.33, -.96, .05)], 'body')
    r = np.random.default_rng(6)
    def toes(q, at, ways, s=1.0):
        """Blunt fingers of root spreading from an ankle."""
        for a, L in ways: w = rot('z', a) @ V(0, 1, 0); q.limb([at + V(0, 0, .09), at + w * L * .45 + V(0, 0, .035), at + w * L + V(0, 0, -.022)], [.080 * s, .070 * s, .066 * s], .035, 'foot', count=7)

    # The sprite: a barrel of a body, round thighs, thin shins, long toes, twig arms -----------------
    c = Clay(.017)
    c.limb([(0, .30, .80), (0, .31, .96), (0, .33, 1.16), (0, .36, 1.34), (0, .39, 1.54)], [.215, .265, .250, .185, .125], .05)
    c.ball((-.205, .345, .770), (.180, .205, .245), .020, ('y', -10), 'thigh')
    c.limb([(-.245, .385, .62), (-.268, .40, .48), (-.278, .36, .30), (-.28, .33, .13)], [.090, .064, .068, .100], .040, 'shin'); toes(c, V(-.28, .33, .085), ((30, .31), (-4, .35), (-40, .31), (168, .20)))
    c.limb([A[0], (A[0] + A[1]) / 2 + V(0, 0, .02), A[1], (A[1] + A[2]) / 2, A[2]], [.080, .058, .062, .052, .072], .04, 'arm')
    for w, L in ((V(-.35, .90, .22), .30), (V(-.95, .30, .20), .32), (V(-.62, .60, -.68), .25)): w = unit(w); c.limb([A[2], A[2] + w * L * .5 + V(0, 0, .02), A[2] + w * L + V(0, 0, -.03)], [.060, .052, .064], .025, 'hand', count=7)
    c.floor(); skin = heal(c.mesh(7600))
    def hide(v, n):
        x, y, z = v.T; tip = np.maximum(smooth(.74, 1.0, np.abs(x)), smooth(.30, .52, np.hypot(np.abs(x) - .28, y - .33)) * (z < .3)); limb = np.maximum(smooth(.95, .72, z), smooth(.26, .42, np.abs(x)))
        a = mix(mix(BARK, '#8a6a48', smooth(-.2, .9, n[:, 1])), mix(LIMB, '#aa7257', smooth(.0, .9, n[:, 2] + .4 * n[:, 1])), limb); return mix(mix(a, PALE, .85 * tip), '#4b2f26', .5 * smooth(-.35, -.95, n[:, 2]) * (z > .12))
    k.add(skin, hide, 'root', ['body', 'neck1'] + [f'{l}_{s}_{p}' for l in ('leg1', 'arm') for s in 'lr' for p in 'abc'], smooth=True, fit=True)

    # Head: a smooth mask of wood, wide mouth, heavy jaw -------------------------------------------
    h = Clay(.015); h.ball((0, .52, 1.745), (.43, .41, .275)); h.ball((0, .76, 1.690), (.37, .32, .205), .10); h.ball((0, .74, 1.86), (.27, .24, .110), .10)
    h.ball((0, .66, 1.560), (.355, .36, .155), .05); h.ball((0, .90, 1.685), (.265, .20, .115), .08); h.ball((-.385, .77, 1.775), (.09, .11, .12), .07, cut=True)
    head = heal(h.mesh(4200)); mz = lambda x: 1.672 - .150 * smooth(.06, .42, np.abs(x))
    k.add(head, lambda v, n: mix(mix('#a87350', FACE, smooth(1.60, 1.76, v[:, 2])), FACE2, np.clip(smooth(1.74, 1.98, v[:, 2] + .10 * n[:, 1] + .05 * n[:, 2]) + .35 * smooth(.3, .9, n[:, 1]), 0, 1)), 'mask', 'head', smooth=True, fit=True,
          over=(lambda v, n: mix('#7a4e3b', '#bf8760', smooth(-.75, .5, n[:, 2] + .5 * n[:, 1])), lambda v, n: np.minimum(mz(v[:, 0]) - v[:, 2], v[:, 1] - .46), .010))
    hold = skin_of(k, head); way = lambda a: V(math.sin(math.radians(a)), math.cos(math.radians(a)), 0)
    def lip(a, up=0): d = way(a); p = k.on_body(V(0, .62, 1.62) + d * 2, -d)[0]; return V(0, .62, mz(np.array([p[0]]))[0] + up) + d * 2, -d
    line(k, [lip(a) for a in np.linspace(-84, 84, 25)], .0135, '#46281f', rings=44); line(k, [lip(a, .024) for a in np.linspace(-70, 70, 19)], .016, '#d7a877', rings=36, sink=.75)
    p, n = k.on_body(V(0, .60, 1.785) + V(-.68, .73, .02) * 2, V(.68, -.73, -.02)); o = unit(n + V(0, .12, 0)); fr = frame(p, o, (0, 0, 1)); k.bones['eye_l']['at'] = p; k.bones['eye_r']['at'] = p * V(-1, 1, 1)
    k.add(ring(p - o * .004, o, .092, .017, 22, 6, 1.12, (0, 0, 1)), lambda v, n: mix('#7b4b38', '#c98f68', smooth(-.2, .9, n[:, 2])), 'mask', 'head', mirror=True, smooth=True)
    k.add(orb((0, 0, -.010), (.090, .102, .028), 20, 9).at(fr), '#351c18', 'eye', 'eye_l', mirror=True, smooth=True)
    k.add(orb((.004, 0, .008), (.048, .074, .028), 16, 9).at(fr), lambda v, n: mix('#ffc65a', '#fff3bd', smooth(-.06, .04, v[:, 2] - p[2])), 'glow', 'eye_l', glow=.25, mirror=True, smooth=True)
    # ears like leaves of bark, a tuft of splinters on the crown
    EAR = (.34, .80, 1.0, .94, .70, .38, .03)
    for b, w, L, W in ((V(-.36, .46, 1.80), V(-.82, -.42, .30), .44, .20), (V(-.385, .48, 1.645), V(-.80, -.50, -.20), .28, .145)):
        face = unit(V(-.35, .85, .25)); m = plume(b, w, -face, L, W, EAR, .16, -.08, 7, 4, .06); m.q[:, 2] = .5; k.add(m, mix('#8b5c46', '#643c31', m.t), 'root', 'ear_l', mirror=True, smooth=50)
        m = plume(b + face * .012 + unit(w) * .02, w, -face, L * .93, W * .86, EAR, .16, -.08, 7, 4, 0); M_flip(m); x_ = np.abs(m.q[:, 1] * 2 - 1); k.add(m, mix(mix('#6f3f35', '#ad6d58', m.t), '#c08a68', smooth(.65, .95, x_)), 'petal2', 'ear_l', mirror=True, smooth=True)
    for i, (x, y, L, a, up_) in enumerate(((0, .66, .22, .08, .55), (-.09, .57, .21, -.30, .70), (.09, .57, .21, .30, .70), (-.02, .48, .28, -.08, 1.2), (.12, .42, .20, .45, .9), (-.13, .42, .20, -.45, .9), (.04, .36, .24, .2, 1.2), (-.05, .32, .20, -.2, 1.0))):
        q, n = k.on_body((x, y, 3), (0, 0, -1), -.012); m = plank(q, V(a, -.80, up_), V(0, .5, 1), L, .125, .035, 'point', i, .08, .007, .8); k.add(m, mix(mix(FACE, FACE2, .5), '#f3dcb0' if i % 3 else '#c2bd7c', np.clip(m.t, 0, 1)), 'timber', 'head', smooth=False)

    # Branches with coral leaves and glowing berries --------------------------------------------------
    skin_of(k, join([skin, head]))
    def branch(points, radii, bone): m = tube(points, radii, 8, len(points) * 4); g = np.random.default_rng(len(k.parts)); m.v = m.v + g.normal(0, .0035, m.v.shape); k.add(m, lambda v, n: mix(TWIG, TWIG2, smooth(-.6, .8, n[:, 2] + .3 * n[:, 1])), 'root', bone, smooth=38)
    def bud(at, bone, size, color=BUD): k.add(orb(at, (size, size, size * 1.04), 14, 10), lambda v, n: mix(color, '#fff0c0', smooth(-.1, .9, n[:, 2])), 'glow', bone, glow=.12, smooth=True)
    def spray(at, way, face, bone, leaves, seed):
        """Fan of coral leaves across `face`: (degrees from the middle, length)."""
        q = np.random.default_rng(seed); f = unit(face); w = unit(V(way) - f * (V(way) @ f))
        for i, (a, L) in enumerate(leaves):
            d = unit(rot(f, a) @ w + f * q.uniform(-.10, .22)); m = plume(V(at) - d * .02, d, unit(f + V(*q.uniform(-.2, .2, 3))), L, L * q.uniform(.50, .58), (.10, .58, .95, 1.0, .80, .46, .02), .02, .18, 7, 4, .025, .14, back=True); e = np.abs(m.q[:, 1] * 2 - 1)
            k.add(m, mix(mix(CORAL, CORAL2, np.clip(.10 + .70 * m.t + .25 * e + q.uniform(-.15, .15), 0, 1)), '#f79a86', .35 * smooth(.75, 1, np.maximum(m.t, e))), 'leaf2', bone, smooth=60)
    k.bone('crest1', (-.17, .44, 1.94), 'head', (-.80, -.02, 2.50))
    branch([V(-.13, .47, 1.88), V(-.24, .40, 2.03), V(-.42, .27, 2.18), V(-.58, .14, 2.32), V(-.76, .02, 2.42), V(-.86, -.06, 2.54)], [.100, .084, .064, .050, .038, .026], 'crest1')
    branch([V(-.56, .16, 2.30), V(-.60, .13, 2.40), V(-.61, .12, 2.47)], [.034, .028, .024], 'crest1'); branch([V(-.78, .01, 2.44), V(-.88, .02, 2.47), V(-.95, .02, 2.47)], [.030, .024, .020], 'crest1')
    branch([V(-.42, .27, 2.18), V(-.56, .06, 2.20), V(-.68, -.10, 2.20)], [.044, .034, .026], 'crest1')
    bud((-.615, .115, 2.525), 'crest1', .062); bud((-.88, -.075, 2.610), 'crest1', .074); bud((-1.0, .02, 2.475), 'crest1', .060, '#f7a968')
    spray((-.67, -.09, 2.21), (-.60, -.75, -.22), (-.72, .52, .45), 'crest1', ((-72, .30), (-44, .41), (-15, .52), (14, .58), (42, .45), (75, .31), (108, .24)), 3)
    k.bone('crest2', (.14, .44, 1.96), 'head', (.30, .26, 2.45))
    branch([V(.10, .47, 1.90), V(.16, .42, 2.05), V(.20, .34, 2.20), V(.26, .22, 2.32), V(.26, .10, 2.40)], [.095, .080, .064, .050, .034], 'crest2'); branch([V(.18, .38, 2.12), V(.30, .44, 2.22), V(.40, .48, 2.30)], [.046, .034, .024], 'crest2')
    spray((.26, .11, 2.39), (-.30, -.65, .55), (-.66, .62, .42), 'crest2', ((-100, .30), (-66, .40), (-34, .52), (-4, .56), (28, .45), (62, .34), (100, .24)), 4); spray((.40, .48, 2.29), (.30, .35, .55), (-.62, .70, .35), 'crest2', ((-88, .22), (-48, .27), (-10, .30), (30, .30), (68, .25), (110, .20)), 6)
    k.bone('crest3', (.26, .62, 1.90), 'head', (.62, .84, 2.22))
    branch([V(.20, .62, 1.84), V(.34, .68, 1.94), V(.48, .76, 2.02), V(.56, .82, 2.14)], [.066, .048, .037, .026], 'crest3'); branch([V(.47, .755, 2.015), V(.60, .84, 2.03)], [.028, .020], 'crest3')
    bud((.57, .83, 2.205), 'crest3', .062); bud((.655, .87, 2.035), 'crest3', .058, '#f7a968'); branch([V(.54, .81, 2.10), V(.48, .90, 2.15)], [.022, .016], 'crest3'); bud((.465, .925, 2.180), 'crest3', .060)

    # Leaf collar: three rows that lie over each other
    for row, (z, R, count, L, W, out) in enumerate(((1.30, .185, 9, .54, .300, .42), (1.38, .160, 9, .46, .270, .72), (1.45, .125, 8, .34, .220, 1.05))):
        for i in range(count):
            a = (i + .5 * (row % 2)) * 2 * math.pi / count; d = V(math.sin(a), math.cos(a), 0); w = unit(d * out + V(0, 0, -.80 + .20 * row)); q = L * r.uniform(.90, 1.08) * (1 + .10 * d[1])
            m = plume(V(0, .37, z) + d * R, w, unit(d + V(0, 0, .5)), q, W * r.uniform(.94, 1.06), (.34, .82, 1.0, .96, .74, .42, .02), .05, .16, 5, 4, .025, .17, back=True, twist=r.uniform(-7, 7)); e = np.abs(m.q[:, 1] * 2 - 1); t = r.uniform(-.16, .16)
            k.add(m, mix(mix(LEAF, LIME, np.clip(.10 + .65 * m.t + t + .10 * row, 0, 1)), SUN, np.clip(.45 * smooth(.35, 1, m.t) * (.7 + t * 2) + .25 * smooth(.75, 1, e), 0, 1)), 'leaf2', ['neck1', 'body'], smooth=60)
    young = len(k.parts)

    # Grown: the trunk has grown backwards ----------------------------------------------
    g = Clay(.022)
    g.limb([(0, .34, 1.00), (0, .10, 1.05), (0, -.28, 1.13), (0, -.72, 1.16), (0, -1.08, 1.13), (0, -1.36, 1.03), (0, -1.54, .93)], [.215, .285, .300, .300, .305, .215, .08], .05)
    g.ball((-.235, -1.10, .90), (.185, .225, .290), .06); g.limb([(-.27, -1.06, .74), (-.30, -1.03, .55), (-.30, -1.12, .33), (-.31, -1.22, .14)], [.175, .145, .132, .160], .06); toes(g, V(-.31, -1.22, .09), ((36, .31), (0, .35), (-42, .32), (-100, .25), (178, .25)), 1.15)
    g.limb([(-.18, .10, 1.10), (-.265, -.30, 1.19), (-.250, -.75, 1.27), (-.265, -1.08, 1.10), (-.36, -1.12, .84), (-.41, -1.06, .60)], [.06, .082, .080, .086, .078, .050], .016)      # roots that wind along the flank
    g.limb([(-.12, .06, .84), (-.22, -.35, .93), (-.27, -.72, 1.02), (-.36, -.98, .92), (-.42, -1.02, .70)], [.05, .074, .076, .080, .04], .016); g.limb([(0, .10, 1.32), (-.07, -.30, 1.415), (-.02, -.75, 1.445), (-.08, -1.15, 1.40), (0, -1.42, 1.16)], [.03, .060, .062, .060, .02], .020)
    g.limb([(-.14, .02, 1.26), (-.18, -.42, 1.36), (-.15, -.90, 1.40), (-.17, -1.30, 1.20)], [.03, .056, .058, .02], .016)
    g.floor(); big = heal(g.mesh(6300))
    def grown(v, n):
        far = np.hypot(np.abs(v[:, 0]) - .31, v[:, 1] + 1.22); return mix(mix(mix('#6d4836', '#9a6449', smooth(-.5, .9, n[:, 2] + .25 * np.sin(v[:, 0] * 21 + v[:, 1] * 6))), PALE, .8 * smooth(.24, .50, far) * (v[:, 2] < .25)), '#46291f', .5 * smooth(-.35, -.95, n[:, 2]) * (v[:, 2] > .12))
    k.add(big, grown, 'root', ['body'] + [f'leg2_{s}_{p}' for s in 'lr' for p in 'abc'], smooth=True, fit=True); k._bvh = None
    for x, y in ((-.13, -.10), (.10, -.40), (-.06, -.62), (.14, -.80)): k.add(tube([V(x, y, .95), V(x * 1.2, y + .03, .74), V(x * 1.1 + .03, y - .02, .60), V(x * 1.4, y - .05, .54)], [.034, .024, .015, .004], 6, 10), LIMB, 'root', 'body', smooth=True)
    for i, (x, y, s) in enumerate(((-.17, .0, .12), (.17, -.04, .12), (-.12, -1.27, .13), (.14, -1.24, .13))): moss(k, (x, y, 1.40 if y > -.5 else 3), (0, 0, -1), s, ('#5b7d3c', '#97a94e', '#d6d67e'), count=26, tuft=.11, thick=.03, seed=20 + i)
    for b, w, L in ((V(-.10, -1.36, 1.12), V(-.55, -.75, .50), .40), (V(.10, -1.36, 1.12), V(.55, -.75, .50), .40), (V(0, -1.40, 1.12), V(0, -.85, .75), .44), (V(-.12, -1.38, 1.04), V(-.80, -.60, -.05), .34), (V(.12, -1.38, 1.04), V(.80, -.60, -.05), .34), (V(0, -1.46, 1.02), V(0, -1, .10), .36)):
        m = plume(b, w, V(0, -.2, 1), L * 1.05, L * .56, (.16, .66, .96, 1.0, .80, .44, .02), .04, .24, 6, 4, .02, .15, back=True); k.add(m, mix('#4a7d45', '#b0c368', np.clip(.1 + m.t * .8 + .2 * np.abs(m.q[:, 1] * 2 - 1), 0, 1)), 'leaf2', 'body', smooth=60)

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
        m = plume(b, w, V(0, -.1, 1), L * 1.1, L * .56, (.16, .66, .96, 1.0, .80, .44, .02), .04, .24, 5, 2, .02, .15, back=True); k.add(m, mix('#4a7d45', '#b0c368', np.clip(m.t, 0, 1)), 'leaf2', 'body', smooth=60)
    s = curve([V(-.385, -.24, deck), V(-.43, -.42, deck - .10), V(-.43, -.60, deck + .05), V(-.42, -.80, deck - .09), V(-.40, -1.02, deck + .03)], 24); k.add(tube(s, .014, 6, 24), '#76864a', 'leaf', 'body', smooth=True)   # vine
    for i in range(2, 23, 3): m = leaf(s[i], unit(V(-.7, (-1) ** i * .5, -.35)), V(-.5, 0, 1), .10, .055, .2, .2, .008, 3); k.add(m, mix('#4a8a52', '#b2cc70', m.t), 'leaf', 'body')
    k.layer = None
    for part in k.parts[young:]:
        if part['layer'] is None: part['layer'] = 'grown'
