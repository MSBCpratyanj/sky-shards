"""Rimehorn, Warden of the Long Winter: a shaggy giant between elk and mammoth. Palms of clear ice on its brow, a coat that
hangs to its knees, and in its chest the last warm thing it knows: a heart of amber, behind a crust of ice.
A boss: no saddle. Shoulders at 4.6 m, antlers up to 8 m. Own meshes: weak (heart), shield (ice crust), horn (the part of
the right antler that breaks), stump, cracks2, cracks3, eyes.
Also has the helpers of the giants Cinderjaw and Sandmaw: giant, solid, bent, tress, rift, shard."""
from sculpt import *
import sculpt

NIGHT, INDIGO, SLATEB, FROST, SNOW = '#2b2650', '#4b4a86', '#7a86c4', '#bccdf0', '#fbf6ee'
FACE0, FACE1, FACE2, MUZ, LIP = '#453f60', '#6f6a92', '#a9a9c8', '#8f7a92', '#c6a6a4'
ICE, ICEP, DEEPICE = '#3fb4e4', '#e6fbff', '#2a5fa8'
AMBER, HOT, HOOF = '#ff9630', '#ffdc8a', '#4a3f58'


# ---------------------------------------------------------------- helpers for giants

def giant(k, f):
    """The painted surfaces made coarser, for a body f times as large as a common creature."""
    k.texture = 2048; k.warm = False
    PAINT['pelt'] = dict(mottle=.12, warm=.06, grain=.34, rim=.20, edge=0, rough=.94, sky=.24, bump=.0030)
    PAINT['magma'] = dict(cell=.10, line=-.35, thin=.06, tone=.10, mottle=.22, big=5, edge=0, rough=.5, sky=0, bump=.001, ao=.1)
    for name in list(PAINT):
        o = dict(sculpt.BASE); o.update(PAINT[name]); o['cell'] *= f; o['width'] *= f; o['big'] /= f; o['fine'] /= f ** .75; o['relief'] *= f; o['bump'] *= f ** .8; PAINT[name] = o
        def make(title, inner=sculpt._painted(name)):
            m = inner(title)
            for n in m.node_tree.nodes:
                if n.type == 'AMBIENT_OCCLUSION': n.inputs['Distance'].default_value = .40 * f
            return m
        kit.PAINTED[name] = make

def solid(m):
    """Faces look outwards; keeps m.t."""
    o = kit._bm(m, lambda bm: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)); o.t = m.t; return o

def bent(points, radii, sides=6, rings=7, flat=1.0, up=(0, 0, 1), dent=.0, seed=0, twist=0.0):
    """Horn, tusk or beam with flat faces. M.t 0..1 along it."""
    m = tube(points, radii, sides, rings, flat, up, twist=twist); r = np.random.default_rng(seed); w = np.interp(m.t, np.linspace(0, 1, len(radii)), radii)
    m.v = m.v + r.uniform(-1, 1, m.v.shape) * (dent * w)[:, None]; return solid(m)

def shard(at, way, up, length, width, thick=.05, seed=0, bevel=.02, ridge=1.0, blunt=0.0):
    """Pointed plate with a ridge: starts at `at`, points along `way`, its outer side looks along `up`. M.t = 0 foot .. 1 point."""
    r = np.random.default_rng(int(seed) % 99991); w, l = width / 2, length; j = lambda a: a * r.uniform(.9, 1.1)
    p = [(-w * j(.70), 0, 0), (w * j(.70), 0, 0), (-w * j(1), l * j(.40), 0), (w * j(1), l * j(.40), 0), (-w * j(.70), l * j(.74), 0), (w * j(.70), l * j(.74), 0), (-w * blunt - w * .04, l, 0), (w * blunt + w * .04, l, .001),
         (0, l * .02, thick * .7), (w * r.uniform(-.2, .2), l * j(.42), thick * ridge), (w * r.uniform(-.12, .12), l * .76, thick * ridge * .75), (-w * .5, l * .10, -thick * .5), (w * .5, l * .10, -thick * .5), (0, l * .6, -thick * .5)]
    m = hull(p, bevel); t = np.clip(m.v[:, 1] / l, 0, 1); y = unit(way); z = unit(V(up) - y * (V(up) @ y)); fr = np.eye(4); fr[:3, 0], fr[:3, 1], fr[:3, 2], fr[:3, 3] = np.cross(y, z), y, z, V(at); m = m.at(fr); m.t = t; return m

def tress(at, way, up, length, width, seed=0, puff=.20, curl=.10, rows=3, tips=3, prof=(.62, .92, 1.0, .96, .80)):
    """A heavy clump of hair that ends in several points."""
    r = np.random.default_rng(seed); w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n); cols = tips * 2; v, a_, c_, f = [], [], [], []
    L = [(r.uniform(.90, 1.12) * (1 - .10 * abs(j / tips - 1)) if j % 2 else r.uniform(.66, .78)) for j in range(cols + 1)]; L[0], L[-1] = .58, .58; sway = r.uniform(-.10, .10)
    for i in range(rows + 1):
        t = i / rows; h = np.interp(t, np.linspace(0, 1, len(prof)), prof) * width * .5; late = smooth(.30, 1, t)
        for j in range(cols + 1):
            x = j / tips - 1; far = t * (1 + (L[j] - 1) * late)
            v.append(V(at) + w * length * far + s * (h * x + sway * length * t * t) - n * curl * length * far ** 2 + n * width * (puff * (1 - abs(x) ** 2) * (.5 + .5 * math.sin(math.pi * min(1, .15 + t))) + (.045 if j % 2 else -.045) * late)); a_.append(t); c_.append(x)
    for i in range(rows):
        for j in range(cols): a = i * (cols + 1) + j; f.append((a, a + cols + 1, a + cols + 2, a + 1))
    m = M(v, f); p = m.v[list(m.f[len(m.f) // 2])]
    if np.cross(p[1] - p[0], p[2] - p[0]) @ n < 0: M_flip(m)
    return sculpt._place(m, a_, c_)

def rift(k, points, width, group, bone, seed, on, color=AMBER, lift=.05, count=14, jag=.05, power=4):
    """A glowing crack that lies on the mesh `on`, as a mesh of its own."""
    r = np.random.default_rng(seed); tree = BVHTree.FromPolygons([tuple(p) for p in on.v], on.f); q = curve(points, count) + r.uniform(-jag, jag, (count, 3)); v, f, P, N = [], [], [], []
    for p in q: hit, n, _, _ = tree.find_nearest(Vector(tuple(p))); n = V(tuple(n)); n = n if n @ (p - on.v.mean(0)) > 0 else -n; P.append(V(tuple(hit)) + n * lift); N.append(n)
    T = np.gradient(np.array(P), axis=0)
    for i in range(count):
        a = unit(np.cross(unit(T[i]), N[i])); w = width * math.sin(math.pi * min(.96, max(.08, i / (count - 1)))) * r.uniform(.6, 1.25)
        for x, z in ((-1, -.06), (-.45, .02), (.45, .02), (1, -.06)): v.append(P[i] + a * x * w + N[i] * z)
    for i in range(count - 1):
        for s in range(3): f.append((i * 4 + s, i * 4 + s + 1, i * 4 + s + 5, i * 4 + s + 4))
    k.add(M(v, f), color, 'magma', bone, smooth=True, glow=1.0, group=group, power=power)


# ---------------------------------------------------------------- the warden

def ice(m, a=.0, b=1.0): t = a + (b - a) * m.t; return mix(mix(DEEPICE, ICE, smooth(0, .45, t)), ICEP, smooth(.45, 1, t))
def gem_(k, at, way, L, r, bone, seed, glow=.16, group=None, color=ICE, pale=ICEP, tip=.40):
    """Like gemstone(), deep at its foot and white at its point, of fewer triangles."""
    q = np.random.default_rng(seed + 9); p = []
    for i in range(6):
        a = 2 * math.pi * (i + q.uniform(-.16, .16)) / 6; w = q.uniform(.86, 1.12) * r; z = 1 - tip * q.uniform(.7, 1.2)
        for g, h in ((.78, 0), (1.0, .35), (.96, z)): p.append((math.cos(a) * w * g, math.sin(a) * w * g, h * L))
    p.append((r * q.uniform(-.2, .2), r * q.uniform(-.2, .2), L)); m = hull(p, 0); t = np.clip(m.v[:, 2] / L, 0, 1); m = m.at(frame(at, way, (.3, 1, .2))); foot = DEEPICE if color == ICE else kit._lighter(color, .7)
    k.add(m, mix(mix(foot, color, smooth(0, .55, t)), pale, .9 * smooth(.45, 1.0, t)), 'gem', bone, smooth=False, glow=glow * (.5 + .5 * t), group=group)

def antler(k, sx):
    """Beam, broad palm and tines like those of a moose, all of ice. The outer half of the right one is a mesh of its own."""
    S = V(sx, 1, 1); breaks = sx > 0; out = 'horn' if breaks else None; q = lambda *p: V(*p) * S
    beam = bent([q(.30, 3.12, 4.28), q(.86, 2.96, 4.72), q(1.52, 2.74, 5.06), q(2.12, 2.48, 5.58)], [.34, .28, .25, .27], 6, 7, .9, (0, 0, 1), .10, 3)
    k.add(beam, mix(mix('#38416e', DEEPICE, smooth(0, .3, beam.t)), ICE, smooth(.35, 1, beam.t)), 'gem', 'head', smooth=False, glow=.03 + .08 * beam.t)
    burr = [slate(q(.40 + .16 * math.cos(a) * .4, 3.10 + .30 * math.sin(a), 4.36 + .30 * math.cos(a)), q(.5 , .8 * math.sin(a), .8 * math.cos(a)), q(-1, 0, -.6), (.20, .17), .12, i, 7, bevel=.02) for i, a in enumerate(np.linspace(0, 2 * math.pi, 7)[:-1])]
    k.add(join(burr), '#59628f', 'slate', 'head', smooth=False)
    c = V(2.08, 2.46, 5.56)
    tines = [((2.52, 3.86, 6.02), .30), ((3.10, 3.46, 6.72), .33), ((3.58, 2.80, 7.40), .36), ((3.60, 1.92, 7.88), .36), ((3.06, 1.16, 7.86), .33), ((2.36, .70, 7.30), .28)]
    n = unit(V(-.72, .30, .62))                                             # the hollow side of the palm looks inwards and ahead
    for i, (tip, w) in enumerate(tines):
        tip = V(tip); d = tip - c; L = np.linalg.norm(d); side = unit(np.cross(d, n)); rows = [(.02, .55, .16), (.30, 1.0, .19), (.52, .98, .17), (.70, .60, .13), (.86, .34, .08), (1.0, .02, .012)]; v = []
        for t, a, th in rows:
            p = c + d * t - n * .30 * math.sin(math.pi * min(t, 1) * .9) * (1 - .3 * t) + n * .22 * max(t - .6, 0) * 2.5
            for x, z in ((1, 0), (.42, 1), (-.42, 1), (-1, 0), (-.42, -1), (.42, -1)): v.append((p + side * x * w * a + n * z * th) * S)
        f = [(j * 6 + s, j * 6 + (s + 1) % 6, j * 6 + 6 + (s + 1) % 6, j * 6 + 6 + s) for j in range(5) for s in range(6)] + [tuple(range(6)), tuple(range(30, 36))]
        m = M(v, f); m.t = np.repeat([r[0] for r in rows], 6); m.v += np.random.default_rng(i + 3).uniform(-.018, .018, m.v.shape); m = solid(m)
        k.add(m, ice(m, .18, 1.05), 'gem', 'head', smooth=False, glow=.02 + .09 * m.t, group=out)
    for i, (foot, tip, w) in enumerate((((.74, 3.02, 4.66), (.84, 4.62, 4.96), .17), ((1.36, 2.82, 5.00), (1.66, 4.18, 5.66), .16))):   # brow tines
        a, b = V(foot), V(tip); m = bent([a * S, ((a + b) / 2 + V(.12, .16, -.20)) * S, b * S], [w, w * .82, .012], 6, 5, 1, (0, 0, 1), .08, i); k.add(m, ice(m, .15, 1.1), 'gem', 'head', smooth=False, glow=.02 + .09 * m.t)
    for i in range(3): p = curve([V(.9, 2.95, 4.85), V(1.55, 2.73, 5.2), V(2.0, 2.5, 5.6)], 3)[i]; gem_(k, p * S - V(0, 0, .08), V(sx * .1 * (i - 1), -.25, 1), .52 + .10 * i, .10, 'head', 40 + i)
    if breaks:
        for i, d in enumerate(((.4, .5, .6), (.7, -.2, .7), (.2, .1, 1), (.9, .3, .1), (.3, -.7, .5))): gem_(k, (c - V(.10, 0, .08)) * S, V(d), .42 + .09 * (i % 3), .13, 'head', 50 + i, 1.4, 'stump', AMBER, HOT)


def build(k):
    giant(k, 3.0)
    k.guide = dict(size=(720, 700), turn=36, high=4, at=(0, .75, 3.75), wide=9.6, lens=110)
    # Bones ------------------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -1.25, 3.05), 'root', (0, .20, 3.35)); k.bone('chest', (0, .70, 3.45), 'body', (0, 1.55, 3.45))
    k.bone('neck1', (0, 1.72, 3.55), 'chest'); k.bone('neck2', (0, 2.30, 3.72), 'neck1'); k.bone('head', (0, 2.78, 3.86), 'neck2', (0, 4.15, 3.15))
    k.bone('jaw', (0, 3.18, 3.28), 'head', (0, 4.15, 2.80)); k.bone('eye_l', (-.45, 3.42, 3.80), 'head'); k.bone('ear_l', (-.46, 2.86, 4.06), 'head', (-1.15, 2.60, 3.92))
    k.chain(['leg1_l_a', 'leg1_l_b', 'leg1_l_c'], [(-.92, 1.05, 2.55), (-1.02, 1.28, 1.42), (-1.02, 1.08, .42), (-1.02, 1.60, .12)], 'chest')
    k.chain(['leg2_l_a', 'leg2_l_b', 'leg2_l_c'], [(-.84, -1.75, 2.45), (-.96, -1.38, 1.42), (-.98, -1.86, .42), (-.98, -1.36, .12)], 'body')
    TAIL = [V(0, -2.55, 3.10), V(0, -2.85, 2.70), V(0, -2.95, 2.20)]; k.chain(['tail1', 'tail2'], TAIL, 'body')

    # Body: a high hump over the shoulders, a deep chest, heavy legs, in one piece of clay ----------
    c = Clay(.05)
    c.ball((0, -1.40, 2.98), (1.08, 1.32, 1.02)); c.ball((0, .10, 3.12), (1.18, 1.50, 1.14), .3); c.ball((0, .85, 3.62), (.98, 1.15, 1.10), .3); c.ball((0, 1.50, 2.95), (.94, .72, 1.00), .25)
    c.limb([(0, 1.1, 3.62), (0, 2.0, 3.70), (0, 2.80, 3.84)], [.98, .76, .58], .3, 'neck')
    c.ball((-.86, 1.05, 2.90), (.56, .78, .95), .22); c.ball((-.74, -1.62, 2.70), (.60, .92, .92), .22)
    c.limb([(-.86, 1.00, 2.5), (-.99, 1.22, 1.90), (-1.02, 1.28, 1.42), (-1.02, 1.17, .95), (-1.02, 1.12, .32)], [.58, .47, .43, .37, .34], .12, 'leg')
    c.limb([(-.80, -1.62, 2.4), (-.94, -1.42, 1.90), (-.97, -1.42, 1.42), (-.98, -1.74, .95), (-.98, -1.80, .32)], [.66, .50, .40, .35, .34], .12, 'leg')
    body = c.mesh(6000); LEGS = [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']
    k.add(body, lambda v, n: mix(mix(NIGHT, INDIGO, smooth(.1, 2.6, v[:, 2] + .5 * n[:, 2])), SLATEB, .5 * smooth(3.2, 4.6, v[:, 2])), 'coat', ['body', 'chest', 'neck1', 'neck2'] + LEGS, fit=True, smooth=True)
    skin_of(k, body)

    # Head: long and heavy, a broad bent nose, deep eyes under stony brows ----------------------------
    h = Clay(.04)
    h.ball((0, 3.02, 3.86), (.60, .66, .58)); h.limb([(0, 3.2, 3.76), (0, 3.80, 3.50), (0, 4.20, 3.22)], [.50, .40, .38], .15); h.ball((0, 4.34, 3.10), (.45, .40, .37), .15, tag='nose'); h.ball((-.20, 4.60, 3.10), (.20, .16, .19), .10, tag='nose')
    h.ball((-.34, 3.34, 3.52), (.27, .52, .34), .14); h.ball((-.30, 3.52, 3.93), (.24, .40, .15), .10); h.ball((-.50, 3.60, 3.74), (.13, .22, .13), .08, cut=True); h.ball((-.245, 4.76, 3.16), (.085, .10, .065), .05, ('y', -28), cut=True)
    h.ball((0, 3.95, 2.76), (.30, .62, .17), .10, cut=True)                    # room for the lower jaw
    head = h.mesh(3600)
    def face(v, n):
        y, z = v[:, 1], v[:, 2]; a = mix(mix(FACE0, FACE1, smooth(-.7, .5, n[:, 2])), FACE2, .85 * smooth(.35, .95, n[:, 2]) * smooth(4.35, 3.8, y)); b = mix(mix('#5c4a63', MUZ, smooth(-.6, .3, n[:, 2])), LIP, .7 * smooth(.2, .9, n[:, 1]) * smooth(3.4, 2.9, z)); a = mix(a, b, smooth(3.75, 4.25, y - .3 * (z - 3.2)))
        a = mix(a, '#2c1c34', smooth(.03, -.02, np.linalg.norm((np.abs(v) - V(.245, 4.72, 3.16)) / V(1, 1.2, .8), axis=1) - .10)); return mix(a, '#4a2238', smooth(-.55, -.85, n[:, 2]) * smooth(3.5, 3.7, y) * smooth(4.45, 4.3, y))
    k.add(head, face, 'velvet', 'head', smooth=True)
    j = Clay(.04); j.limb([(0, 3.10, 3.22), (0, 3.60, 2.92), (0, 4.10, 2.72), (0, 4.28, 2.74)], [.27, .25, .20, .14], .1, flat=((1, 0, 0), 1.25)); jaw = j.mesh(900)
    k.add(jaw, lambda v, n: mix(mix('#4c3f5e', '#6f5d7a', smooth(3.4, 4.3, v[:, 1])), '#5a2a42', smooth(.65, .9, n[:, 2]) * smooth(3.4, 3.7, v[:, 1])), 'velvet', 'jaw', smooth=True)
    k.add(orb((0, 3.92, 2.93), (.17, .46, .07), 9, 6, ('x', -14)), '#b0586c', 'smooth', 'jaw', smooth=True)
    for sx in (-1, 1):
        for i in range(4): k.add(hull([(sx * (.10 + .10 * i) + a * .055, 4.42 - .035 * i * i + b * .04, 2.80 + z) for a in (-1, 1) for b in (-1, 1) for z in (0, .15)], .012), '#e6d6bd', 'horn2', 'jaw')
    # Tusks of old ice, bent forwards and up
    for sx in (-1, 1):
        t = bent([V(sx * .34, 3.82, 3.02), V(sx * .70, 4.30, 2.54), V(sx * .84, 4.98, 2.38), V(sx * .62, 5.52, 2.76), V(sx * .44, 5.66, 3.20)], [.20, .19, .155, .09, .01], 7, 9, 1, (0, 0, 1), .06, 4)
        k.add(t, mix(mix('#8d86a0', '#a6d6e8', smooth(0, .35, t.t)), ICEP, smooth(.4, 1, t.t)), 'gem', 'head', smooth=False, glow=.03 + .10 * t.t)
        k.add(solid(bent([V(sx * .33, 3.80, 3.04), V(sx * .50, 4.02, 2.82)], [.26, .235], 8, 2, 1, (0, 0, 1), .1, 6)), FACE0, 'hide', 'head', smooth=60)
    # Eyes: embers under heavy brows
    e = V(-.485, 3.62, 3.74); o = unit((-.80, .58, .10)); k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1); fr = frame(e, o, (.12, -.42, 1))
    k.add(ring((0, 0, -.03), (0, 0, 1), .155, .040, 14, 5, .72).at(fr), '#241c34', 'hide', 'head', mirror=True, smooth=True)
    k.add(orb((0, 0, -.02), (.150, .108, .085), 14, 8).at(fr), lambda v, n: mix('#ff8a1e', HOT, smooth(-.09, .09, (v - e) @ fr[:3, 1])), 'eye', 'eye_l', glow=1.0, mirror=True, group='eyes')
    k.add(orb((.01, 0, .045), (.030, .088, .026), 8, 6).at(fr), '#1a0b10', 'eye', 'eye_l', mirror=True, group='eyes')
    k.add(shard(e + V(-.06, -.44, .26), (.30, 1, -.30), (-.62, .12, .8), 1.02, .40, .20, 5, .03, 1, .2), lambda v, n: mix(mix(FACE0, '#6f79ab', smooth(-.3, .7, n[:, 2])), SNOW, .6 * smooth(.75, 1, n[:, 2])), 'slate', 'head', mirror=True, smooth=False)
    k.add(shard(e + V(.02, -.34, -.16), (.16, 1, -.05), (-.9, .1, -.25), .66, .24, .12, 6, .02), '#4c4670', 'slate', 'head', mirror=True, smooth=False)
    # Ears
    b, w = V(-.50, 2.90, 3.98), V(-1.05, -.22, -.12); m = plume(b, w, (.1, .55, .8), 1.25, .56, 'lance', -.16, .22, 7, 4, .06); k.add(m, along(b, b + w, (0, '#8f7a92'), (.5, '#7a6f98'), (1, FROST)), 'plume', 'ear_l', mirror=True, smooth=True)
    m = plume(b + V(.05, -.06, .03), w, (.1, -.35, .9), 1.32, .62, 'lance', .16, .20, 6, 4, 0); k.add(m, mix(INDIGO, FROST, m.t), 'pelt', 'ear_l', mirror=True, smooth=True)

    antler(k, -1); antler(k, 1)

    # The coat: broad clumps, rows from the belly to the back --------------------------------------------
    r = np.random.default_rng(8); hair = {}
    def put(at, out, way, L, W, bone, tone=0.0, white=0.0, tips=3, lift=.16, curl=.10, rows=3, back=False):
        out = unit(out); w = unit(way); w = unit(w - out * (w @ out)) + out * lift; m = tress(at, w, out, L * r.uniform(.88, 1.12), W * r.uniform(.92, 1.1), int(r.integers(1e6)), .20, curl, rows, tips)
        if back: o = M(m.v - out * W * .06, [q[::-1] for q in m.f]); o.t, o.q = m.t.copy(), m.q.copy(); m = m + o                # seen from behind, too
        z = float(np.clip((at[2] - 1.2) / 3.4 + tone + r.uniform(-.10, .10), 0, 1)); base = mix(mix(NIGHT, INDIGO, smooth(0, .5, z)), SLATEB, smooth(.45, 1.0, z)); end = mix(mix(INDIGO, SLATEB, smooth(0, .45, z)), FROST, smooth(.35, .95, z)); q = m.t
        col = mix(mix(base, end, smooth(.05, .85, q)), SNOW, np.clip(white * smooth(.25, .85, q) + .32 * smooth(.80, 1.0, q), 0, 1)); hair.setdefault(bone if isinstance(bone, tuple) else (bone,), []).append((m, col))
    def trunk_bone(y): return 'body' if y < -.1 else ('body', 'chest') if y < .75 else 'chest' if y < 1.6 else ('chest', 'neck1')
    mid = lambda y: V(0, y, float(np.interp(y, [-2.6, -1.2, .6, 1.7], [3.0, 3.0, 3.35, 3.35])))
    for i, (a, L, W, back) in enumerate(((-36, 1.10, .62, .10), (-20, 1.25, .66, .12), (-3, 1.25, .68, .20), (15, 1.15, .66, .30), (33, 1.05, .64, .42), (51, .95, .60, .55), (68, .85, .56, .75))):
        for sx in (-1, 1):
            for y in np.arange(-2.35 + .22 * (i % 2), 1.75, .45):
                d = V(sx * math.cos(math.radians(a)), 0, math.sin(math.radians(a))); y_ = y + r.uniform(-.06, .06)
                try: p, n = k.on_body(mid(y_) + d * 3.5, -d, -.05)
                except AssertionError: continue
                if y_ > 1.35 and p[2] < 2.6: continue
                put(p, n, V(sx * .05, -back, -1), L * (.8 if y_ < -1.9 else 1), W, trunk_bone(y_), white=.75 * smooth(55, 75, a) + .3 * smooth(3.9, 4.4, p[2]))
    for i, a in enumerate(np.linspace(-150, 150, 9)):                       # rump
        for z in (3.45, 2.95, 2.45):
            d = V(math.sin(math.radians(a)) * .6, -1, 0); p, n = k.on_body(V(math.sin(math.radians(a)) * .75, -5, z), (0, 1, 0), -.05); put(p, n, V(p[0] * .3, -.2, -1), 1.0, .58, 'body')
    for i in range(15):                                                     # mane over neck, hump and back: stands up, white with frost
        y = 2.75 - i * .37; tall = float(np.interp(y, [-2.6, -1, .4, 1.4, 2.8], [.62, .80, 1.15, 1.15, .80])); bone = 'neck2' if y > 2.35 else 'neck1' if y > 1.75 else 'chest' if y > .5 else 'body'
        for x in (-.34, 0, .34):
            p, n = k.on_body((x + r.uniform(-.04, .04), y + .15 * (x == 0), 7), (0, 0, -1), -.07); put(p, unit(V(x * 1.4, .75, .75)), V(x * 1.6, -1, .30 if x == 0 else .05), tall, .52, bone, .3, .95, lift=.30 if x == 0 else .16, curl=.22, back=True)
    for i, (y, L) in enumerate(((2.62, .85), (2.25, 1.0), (1.90, 1.1))):   # collar and beard around the neck
        for a in (-62, -40, -18, 4, 26, 48):
            for sx in (-1, 1):
                d = V(sx * math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
                try: p, n = k.on_body(V(0, y, 3.75) + d * 3, -d, -.05)
                except AssertionError: continue
                if p[2] < 3.05 and i == 2: continue
                put(p, unit(n + V(0, .25, 0)), V(sx * .22 * (a < -30), -.42, -1), L * (.75 if a < -30 else 1), .50, 'neck2' if i == 0 else 'neck1', .12, .20 + .3 * (a > 20))
    for sx in (-1, 1):                                                      # breast, on both sides of the heart
        for z, x, L in ((3.42, .30, .60), (3.36, .74, 1.0), (3.0, .92, 1.15), (2.55, 1.0, 1.1), (2.15, .74, .95), (1.98, .30, .8)):
            p, n = k.on_body((sx * x, 5, z), (0, -1, 0), -.05); put(p, n, V(sx * (.45 if x > .5 else .9 if z > 3 else .1), 0, -1), L, .54, 'chest', .08, .12)
    for i in range(9):                                                      # beard of the jaw
        a = i / 8 * 2 - 1; at = V(a * .24, 3.50 + .55 * (1 - abs(a)), 2.80 - .13 * (1 - abs(a))); put(at, unit(V(a * 1.4, .8, -.1)), (a * .1, -.22, -1), .85 - .2 * abs(a), .30, 'jaw', .25, .35, 2)
    for sx in (-1, 1): # cheeks
        for y, z, L in ((3.02, 3.75, .75), (3.05, 3.40, .80), (3.30, 3.24, .60)): put(V(sx * .50, y, z), V(sx, .2, 0), V(sx * .2, -.9, -.8), L, .42, 'head', .15, .25)
    for i, (y, z, L) in enumerate(((3.42, 4.12, .50), (3.10, 4.36, .62), (2.80, 4.42, .70))):
        for x in (-.20, .20): put(V(x * (1 - .2 * i), y, z), (x * 2, .7, .8), V(x * 1.8, -1, .15), L, .40, 'head', .35, .8, lift=.25)
    for x, y, z, L in ((-.30, 3.18, 4.26, .62), (.30, 3.18, 4.26, .62), (0, 3.12, 4.42, .85), (-.16, 3.34, 4.26, .60), (.16, 3.34, 4.26, .60)): put(V(x, y, z), (x, .55, 1), V(x * 1.2, 1, -.55), L, .42, 'head', .30, .75, lift=.22, curl=.20)      # forelock
    for leg, xx, y0, y1, R in (('leg1', 1.02, 1.26, 1.14, .42), ('leg2', .97, -1.44, -1.76, .46)):      # breeches, and feathers over the hooves
        for s, sx in (('l', -1), ('r', 1)):
            for row, (z, L, n_, W, b) in enumerate(((2.02, 1.0, 8, .56, 'a'), (1.52, .88, 8, .52, 'b'), (1.02, .78, 8, .48, 'b'))):
                for i in range(n_):
                    a = (i + .5 * row) * 2 * math.pi / n_; d = V(math.cos(a), math.sin(a), 0); cy = np.interp(z, [.9, 1.45], [y1, y0]); put(V(sx * xx, cy, z) + d * (R - .02 - .03 * row), d, d * .06 + V(0, -.05, -1), L, W, f'{leg}_{s}_{b}', .06 * row, .10 * row, 2, .20, .08)
    for i in range(13): t = i / 12; a = i * 2.4; put(TAIL[0] + (TAIL[2] - TAIL[0]) * t, V(math.cos(a), -.5, .1 * math.sin(a)), (0, -.35, -1), .85, .40, 'tail1' if i < 6 else 'tail2', .1, .3, 2)
    k.add(tube(TAIL, [.24, .15, .06], 7, 6), NIGHT, 'coat', ['body', 'tail1', 'tail2'], smooth=True)
    for bones, items in hair.items():
        m = join([a for a, _ in items]); k.add(m, np.vstack([b for _, b in items]), 'pelt', list(bones) if len(bones) > 1 else bones[0], smooth=52)

    # Hooves: split, with crusts of ice --------------------------------------------------------------------
    for leg, x, y in (('leg1', -1.02, 1.12), ('leg2', -.98, -1.80)):
        for sx in (-1, 1):
            q = [(sx * (.035 + a), b, z) for a, b, z in ((0, -.44, 0), (.40, -.38, 0), (.53, .12, 0), (.40, .62, 0), (.10, .72, 0), (0, .60, 0), (0, -.36, .44), (.34, -.30, .44), (.42, .10, .48), (.27, .40, .46), (0, .42, .46), (.10, .60, .22), (.34, .52, .24))]
            k.add(hull(q, .05).move((x, y, 0)), grad('z', (0, '#2f2740'), (.12, HOOF), (.48, '#8a7d99')), 'horn2', leg + '_l_c', mirror=True, smooth=False)
        for i, a in enumerate((35, 105, 170, 290)):
            d = V(math.cos(math.radians(a)), math.sin(math.radians(a)), 0); gem_(k, V(x, y, .34) + d * .36, d * .8 + V(0, 0, .9), .34 + .20 * (i % 2), .10, leg + '_l_c', i, .06)
            gem_(k, V(-x, y, .34) + d * V(-1, 1, 1) * .36, d * V(-.8, .8, 0) + V(0, 0, .9), .34 + .20 * (i % 2), .10, leg + '_r_c', i, .06)

    # Ice that has grown on its shoulders, in ridges like a mountain ---------------------------------------
    for i, (y, z, L, lean) in enumerate(((1.45, 4.35, .95, .30), (1.00, 4.48, 1.45, .10), (.48, 4.42, 1.75, -.12), (-.05, 4.25, 1.30, -.30), (-.60, 4.05, .95, -.45), (-1.15, 3.90, .70, -.6))):
        for sx in (-1, 1):
            p, n = k.on_body((sx * 3, y, z - .30), (-sx, 0, 0), -.22); gem_(k, p, V(sx * .62, lean, 1), L, .15 + .08 * L, 'chest' if y > .3 else 'body', i * 2 + (sx > 0), .14)
            if i in (1, 2, 3): gem_(k, p + V(sx * .06, .26, -.20), V(sx * .95, lean + .45, .75), L * .58, .15, 'chest' if y > .3 else 'body', 20 + i * 2 + (sx > 0), .12); gem_(k, p + V(sx * .06, -.24, -.26), V(sx * 1.05, lean - .45, .65), L * .46, .13, 'chest' if y > .3 else 'body', 30 + i * 2 + (sx > 0), .12)

    # The heart: amber in a frame of stone, behind ribs of ice --------------------------------------------------
    p, n = k.on_body((0, 6, 2.72), (0, -1, 0), 0); c = p + V(0, .02, 0)
    for i in range(9):
        a = 2 * math.pi * i / 9; d = V(math.sin(a), 0, math.cos(a) * 1.12); k.add(slate(c + d * .60 + V(0, -.02, 0), d * .7 + V(0, 1, 0), d, (.24, .20), .22, i, 9, bevel=.03), mix('#3a3a5e', '#5d6592', .5 * (i % 3)), 'slate', 'chest', smooth=False)
    k.add(orb(c + V(0, -.02, 0), (.50, .10, .56), 14, 6), '#ff7a1c', 'magma', 'chest', smooth=True, glow=.9, group='weak')
    for i, (x, z, L, q) in enumerate(((0, 0, .78, .29), (-1, .5, .58, .21), (1, .6, .60, .21), (-.7, -1, .54, .20), (.8, -1, .56, .20), (0, 1.6, .52, .19))): gem_(k, c + V(x * .17, -.16, z * .17), V(x * .8, 1, z * .8), L, q, 'chest', 60 + i, 1.25, 'weak', '#ff8a24', '#ffd27a')
    for i in range(9):
        a = i * 2 * math.pi / 9 + .35; d = V(math.sin(a), 0, math.cos(a) * 1.12); m = bent([c + d * .66 + V(0, .02, 0), c + d * .74 + V(0, .30, 0), c + d * .50 + V(0, .58, 0)], [.13, .10, .01], 5, 5, 1, (.3, 0, 1), .08, i); k.add(m, ice(m, .1, 1), 'gem', 'chest', smooth=False, glow=.05 + .1 * m.t)
    rs = np.random.default_rng(31)                                         # the crust that shuts it in
    for i in range(14):
        a = i * 2.39996; q = .195 * math.sqrt(i); at = c + V(math.cos(a) * q, .44 - q * .28, math.sin(a) * q * 1.12); out = V(math.cos(a) * q * 1.3, 1, math.sin(a) * q * 1.3); t = rs.uniform(.8, 1.2)
        if i % 2 == 0: m = slate(at, out, (rs.uniform(-.4, .4), 0, -1), (.29, .27), .20, 60 + i, 7, bevel=.03); k.add(m, mix(mix(ICE, ICEP, .35 * t), SNOW, .55 * np.maximum(m.t, 0)), 'gem', 'chest', glow=.07, group='shield', smooth=False)
        gem_(k, at - unit(out) * .10, out + rs.normal(0, .22, 3), .58 * t, .13 * t, 'chest', 80 + i, .16, 'shield')

    # Cracks that open in the second and in the third phase ----------------------------------------------------
    for i, (y, z, L) in enumerate(((1.22, 4.15, 1.35), (.72, 4.25, 1.25), (.20, 4.10, 1.30), (-.35, 3.95, 1.0), (1.45, 3.75, .9), (.50, 3.75, .9))):
        for sx in (-1, 1): q, n = k.on_body((sx * 3, y, z), (-sx, 0, 0), -.1); gem_(k, q, V(sx * 1.15, .15 - .2 * (i % 2), .75), L, .15 * L, 'chest', 100 + i * 2 + (sx > 0), 1.1, 'cracks2', AMBER, HOT)
    for i, line_ in enumerate(([(-.5, 3.1, 4.2), (-.36, 3.7, 3.85), (-.25, 4.15, 3.6)], [(-.6, 2.95, 3.9), (-.60, 3.25, 3.55), (-.45, 3.75, 3.35)])):
        for sx in (-1, 1): rift(k, [V(sx, 1, 1) * V(p) for p in line_], .060, 'cracks3', 'head', 10 + i, head)
    k.bone('mouth', (0, 4.55, 2.85), 'head'); k.bone('top', (0, 3.0, 5.0), 'head')
    k.preview_hide = ('stump', 'cracks2', 'cracks3')
