"""Stormshell, a heavy horned snail-tortoise that keeps lightning in its shell. The helpers for carved stone at the top are
also used by the Obsidian Warden and the Hollowjaw."""
from sculpt import *
import sculpt
from riftclaw import chip

# ---------------------------------------------------------------- carved stone

PAINT['carved'] = dict(cell=.27, line=-.17, thin=.016, fade=.60, tone=.09, facet=.11, mottle=.24, big=3.4, warm=.07, stroke=.15, stretch=(1, 1, 1), fine=22, edge=0, rough=.84, sky=.32, bump=.0018)
PAINT['flint'] = dict(PAINT['carved'], cell=.17, line=-.12, tone=.06, facet=.07, sky=.24)

def _edged(kind, width, gain):
    """The painted surface, and on it the bright worn line that every edge between two planes has, however blunt it is."""
    base = sculpt._painted(kind)
    def make(name):
        mat = base(name); t = mat.node_tree; N = kit._Nodes(t); r = t.nodes['PASS_albedo']; col = r.inputs[0].links[0].from_socket
        geo = N('NewGeometry').node; turned = N.m('SUBTRACT', 1.0, N.v('DOT_PRODUCT', N('Bevel', width, samples=5), geo.outputs['Normal'], out='Value'))
        e = N.m('MULTIPLY', N('MapRange', turned, .0015, .024, 0.0, 1.0, interpolation_type='SMOOTHSTEP'), N('MapRange', N('AmbientOcclusion', samples=3, Distance=.07, out='AO'), .74, .93, 0.0, 1.0))
        e = N.m('MULTIPLY', e, N('MapRange', N('TexNoise', N('TexCoord', out='Object'), Scale=7.0, Detail=2.0, out=0), .35, .65, .35 * gain, gain))
        new = N.lerp(col, N.v('ADD', N.v('MULTIPLY', col, (1.75, 1.60, 1.55)), (.07, .05, .055)), e); b = t.nodes['OUT_BSDF']
        for sock in (r.inputs[0], b.inputs['Base Color'], b.inputs['Emission Color']): t.links.new(new, sock)
        return mat
    return make
PAINT['boulder'] = dict(PAINT['carved'], cell=.36, tone=.12, facet=.13, sky=.38)
kit.PAINTED['carved'] = _edged('carved', .026, 1.2); kit.PAINTED['boulder'] = _edged('boulder', .040, 1.5); kit.PAINTED['flint'] = _edged('flint', .011, .85)

def planes(m, amount=.07, seed=0, least=.02):
    """Breaks the large faces of a convex body into several planes: a point somewhere on each is pushed out a little."""
    r = np.random.default_rng(seed); p = list(m.v); c = m.v.mean(0)
    for q in m.f:
        e = m.v[list(q)]; o = sum((np.cross(e[i] - e[0], e[i + 1] - e[0]) for i in range(1, len(e) - 1)), V(0, 0, 0)) / 2; a = np.linalg.norm(o)
        if a < least: continue
        o = unit(o); o = o if o @ (e.mean(0) - c) > 0 else -o
        for _ in range(1 if a < .12 else 2): p.append(r.dirichlet([1.6] * len(e)) @ e + o * math.sqrt(a) * amount * r.uniform(.35, 1.1))
    return hull(p, 0)

def facets(m, color, tone=.13, seed=0):
    """Every plane gets corners of its own and a tone of its own. Gives the mesh and its colours, for k.add(..., smooth=False)."""
    r = np.random.default_rng(seed); v, f, g, n = [], [], [], []
    for q in m.f:
        p = m.v[list(q)]; o = sum((np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(p) - 1)), V(0, 0, 0)); a = len(v); f.append(tuple(range(a, a + len(q)))); v += list(p); n += [unit(o)] * len(q); g += [r.uniform(1 - tone, 1 + tone)] * len(q)
    v, n = np.array(v), np.array(n); c = color(v, n) if callable(color) else np.tile(rgb(color), (len(v), 1)); return M(v, f), np.clip(c * np.array(g)[:, None], 0, 1)

def carve(m, angle=.24):
    """Neighbouring triangles that nearly lie in one plane become one flat facet."""
    def work(bm): bmesh.ops.dissolve_limit(bm, angle_limit=angle, verts=bm.verts, edges=bm.edges); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._bm(m, work)

def ring_of(half):
    """Closed row of points from the left half (front middle ... rear middle)."""
    half = [V(p) for p in half]; return half + [p * V(-1, 1, 1) for p in half[-2:0:-1]] + [half[0]]

def arch(q): return [V(p) for p in q] + [V(p) * V(-1, 1, 1) for p in q[-2::-1]]

def mantle(upper, lower, n, thick, zig=.10, seed=0, middle=(0, 0, 1), closed=False, jitter=.02, mid=.5, puff=1.0, phase=0, lip=.55):
    """One broad plate of armour between two curves, its lower edge cut into points: faceted and thick at the rim. M.t: 0 above, 1 at the rim."""
    r = np.random.default_rng(seed); U, L = (np.array([V(p) for p in q]) if len(q) == n + 1 else curve(q, n + 1) for q in (upper, lower)); c = V(middle); v, t = [], []
    if closed: U, L = U[:-1], L[:-1]
    N = len(U)
    for i in range(N):
        a, b = U[i], L[i]; j, h = ((i - 1) % N, (i + 1) % N) if closed else (max(i - 1, 0), min(i + 1, N - 1)); w = unit(b - a); e = unit(L[h] - L[j] + U[h] - U[j]); o = unit(np.cross(e, w)); o = o if o @ ((a + b) / 2 - c) > 0 else -o
        out = zig * (1 if (i + phase) % 2 == 0 else -.45) * r.uniform(.75, 1.25); b = b + w * out; q = a + (b - a) * (mid + r.uniform(-.06, .06)); d = r.uniform(-jitter, jitter, 3)
        v += [a - o * .02, q + o * (thick * puff + d[0]) + e * d[1] * 1.5, b + o * (thick + d[2]), b + o * thick * (1 - lip) - w * .02, a + (b - a) * .45 - o * .05]; t += [0, .5, 1, 1, 0]
    f = []
    for i in range(N if closed else N - 1):
        a, b = i * 5, (i + 1) % N * 5
        for q in range(4):
            x, y, z, w = a + q, a + q + 1, b + q + 1, b + q
            f += [(x, y, z), (x, z, w)] if (i + q) % 2 else [(x, y, w), (y, z, w)]
    if not closed: f += [(0, 1, 2, 3, 4), tuple((N - 1) * 5 + q for q in range(5))[::-1]]
    m = M(v, f); p = m.v[list(m.f[0])]
    if np.cross(p[1] - p[0], p[2] - p[0]) @ (p.mean(0) - c) < 0: M_flip(m)
    m.t = np.array(t, float); return m

def lit2(dark, mid, light):
    """Dark below, light where it looks up."""
    return lambda v, n: mix(mix(dark, mid, smooth(-.75, .15, n[:, 2])), light, smooth(.25, .95, n[:, 2]) * .8)

def fang(k, a, b, w, bone, bow=(0, 0, 0), foot='#c79a76', tip='#fbeccb', sides=7, rings=6, **kw):
    m = cone(a, b, w, bow, sides, rings, .85, power=.72); k.add(m, mix(foot, tip, smooth(.0, .6, m.t)), 'horn2', bone, smooth=50, **kw)

# ---------------------------------------------------------------- colours of the drawing

SKIN0, SKIN1, SKIN2 = '#523c62', '#80607f', '#b491a6'
SAND0, SAND1 = '#96766c', '#dcb794'
TEAL0, TEAL1, TEAL2, ROSE = '#162f36', '#2c5658', '#5c8f86', '#a07c80'
VOLT, LEA, LEA2, COPPER = '#45dbff', '#5e3b38', '#472c2c', '#d08a3e'
C = V(0, -.74, 1.50)                                                            # middle of the coil

def on_shell(phi, beta, lift=0.0):
    """Point of the crown: phi in the side view (0 = front, 90 = up, 180 = behind), beta sideways (0 = ridge)."""
    f, b = math.radians(phi), math.radians(beta); R = np.interp(phi, [-40, 0, 45, 90, 135, 180, 230], [.90, .96, .99, 1.00, .97, .90, .82]) + lift
    return C + V(-(.76 + lift) * math.sin(b), R * math.cos(b) ** .5 * math.cos(f), R * math.cos(b) ** .5 * math.sin(f))

def coil(phi):
    """Outer radius of the snail coil on the side."""
    return 1.12 * math.exp(-.160 * math.radians(phi))

def bolt(size): return [(x * size, y * size) for x, y in ((.10, 1), (-.42, -.08), (-.06, -.08), (-.22, -1), (.42, .20), (.06, .20), (.34, 1))]

def build(k):
    k.texture = 2048; k.warm = True
    k.guide = dict(size=(720, 660), turn=34, high=7, at=(0, .06, 1.28), wide=4.45, lens=95)
    # Bones ---------------------------------------------------------------
    k.bone('root', (0, 0, 0)); k.bone('body', (0, -.1, 1.0), 'root', (0, .55, 1.0), radius=.10)
    k.chain(['neck1', 'neck2', 'head'], [(0, .95, .98), (0, 1.22, 1.04), (0, 1.46, 1.08), (0, 1.95, 1.08)], 'body')
    k.bone('jaw', (0, 1.48, .86), 'head', (0, 1.92, .76)); k.bone('eye_l', (-.33, 1.86, 1.1), 'head')
    ant = [V(-.17, 1.66, 1.28), V(-.25, 1.72, 1.52), V(-.37, 1.81, 1.72), V(-.53, 1.92, 1.88)]
    k.chain(['ant_l_1', 'ant_l_2', 'ant_l_3'], ant, 'head')
    k.chain(['tail1', 'tail2'], [(0, -1.15, .72), (0, -1.42, .62), (0, -1.72, .52)], 'body')
    legs = {'leg1': (V(-.56, .60, .86), V(-.80, .70, .50), V(-.83, .66, .14), V(-.86, .98, .05)),
            'leg2': (V(-.54, -.72, .82), V(-.79, -.60, .48), V(-.82, -.70, .14), V(-.85, -.38, .05))}
    for n, p in legs.items(): k.chain([n + '_l_a', n + '_l_b', n + '_l_c'], p, 'body')
    limbs = [f'leg{i}_{s}_{p}' for i in (1, 2) for s in 'lr' for p in 'abc']

    # Flesh in one piece of clay, cut into facets ---------------------------
    c = Clay(.022)
    c.ball((0, -.30, .94), (.74, 1.10, .50), tag='trunk'); c.ball((0, .62, .92), (.66, .66, .56), .10, tag='trunk'); c.ball((0, .30, 1.24), (.68, .56, .58), .12, tag='trunk')
    c.limb([(0, .85, .90), (0, 1.22, .86), (0, 1.62, .88)], [.55, .47, .34], .10, 'neck', count=10)
    c.ball((0, 1.02, .66), (.44, .46, .34), .10, tag='neck')
    for n, (h, b, a, t) in legs.items():
        s = 1 if n == 'leg1' else .94
        c.limb([h + V(.10, 0, .02), h * .4 + b * .6 + V(0, 0, .06), b * .4 + a * .6 + V(-.01, 0, 0), a + V(-.01, .04, -.14)], [.34 * s, .375 * s, .335 * s, .385 * s], .05, 'leg', count=12)
        for ang in (62, 14, -34): d = rot('z', ang) @ V(0, 1, 0); c.ball(a * V(1, 1, 0) + V(-.01, .05, .10) + d * .27 * s, (.13, .10, .17), .05, ('z', ang), 'leg')
    c.limb([(0, -1.05, .76), (0, -1.42, .60), (0, -1.74, .47)], [.36, .22, .04], .08, 'tail')
    c.floor(); body = carve(c.mesh(3600, 3), .20)
    def hide(v, n):
        x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]; leg, neck, trunk = c.near('leg', v), c.near('neck', v), c.near('trunk', v)
        base = lit2(SKIN0, SKIN1, SKIN2)(v, n); low = smooth(.98, .66, z + .30 * (x - .15) - .22 * smooth(1.1, 1.6, y)) * smooth(-.9, .2, y) * smooth(-.02, .06, leg)
        return mix(base, mix(SAND0, SAND1, smooth(-.95, .25, n[:, 2] + .95 * n[:, 1])), low)
    b_, c_ = facets(body, hide, .11, 1); k.add(b_, c_, 'carved', ['body', 'neck1', 'neck2', 'head', 'tail1', 'tail2'] + limbs, smooth=False, fit=True)
    skin_of(k, body)

    # Head: a flat wedge with brows, cheeks that sweep back, a beak ------------
    flesh = lit2(SKIN0, SKIN1, SKIN2)
    def two(p): return [(s * x, y, z) for x, y, z in p for s in (-1, 1)]
    def cut(m, col, bone, **kw): m, c_ = facets(m, col, kw.pop('tone', .13), len(k.parts)); k.add(m, c_, kw.pop('kind', 'carved'), bone, smooth=False, **kw)
    def head(p, bev=.0, col=flesh, bone='head', **kw): cut(hull(p, 0), col, bone, fit=True, **kw)
    head(two([(.10, 2.12, 1.05), (.22, 2.04, 1.10), (.37, 1.86, 1.13), (.42, 1.60, 1.12), (.40, 1.36, 1.08), (.14, 1.98, 1.24), (.27, 1.78, 1.28), (.26, 1.40, 1.32), (.09, 1.62, 1.35), (.11, 2.06, .95), (.33, 1.84, .97), (.40, 1.60, .84), (.40, 1.36, .78)]))
    head(two([(.07, 2.14, 1.06), (.12, 2.10, .94), (.09, 2.02, 1.18), (.12, 1.92, .92)]) + [(0, 2.17, 1.02), (0, 2.10, .88)], .010)
    head(two([(.035, 2.12, .95), (.05, 2.02, .95)]) + [(0, 2.13, .77), (0, 2.03, .86)], .006, lambda v, n: np.tile(rgb('#9c6f7c'), (len(v), 1)))
    for sx in (-1, 1):                                                        # brow and the horn of the cheek
        head([(sx * x, y, z) for x, y, z in ((.13, 2.08, 1.17), (.10, 1.92, 1.27), (.33, 1.93, 1.19), (.39, 1.84, 1.17), (.36, 1.66, 1.28), (.42, 1.62, 1.15), (.28, 1.70, 1.33))], .010)
        head([(sx * x, y, z) for x, y, z in ((.34, 1.74, 1.10), (.35, 1.70, 1.24), (.30, 1.45, 1.33), (.48, 1.42, 1.17), (.43, 1.45, .98), (.60, 1.06, 1.05), (.36, 1.20, 1.22), (.47, 1.24, .98))], .012)
    k.add(hull(two([(.24, 1.96, .98), (.26, 1.72, .98), (.19, 1.97, .86), (.26, 1.72, .84), (.08, 2.03, .96)]), 0), '#4a1f2b', 'velvet', 'head', smooth=False)
    cut(hull(two([(.07, 1.97, .875), (.17, 1.90, .88), (.27, 1.74, .90), (.33, 1.52, .84), (.07, 1.90, .76), (.20, 1.74, .66), (.32, 1.46, .62), (.10, 1.50, .52)]), 0), lambda v, n: mix(SAND0, SAND1, smooth(-1, .3, n[:, 2] + .9 * n[:, 1])), 'jaw', fit=True)
    for a, b, w in (((-.150, 2.065, .98), (-.165, 2.10, .77), .058), ((-.310, 1.90, 1.0), (-.33, 1.95, .72), .080)): fang(k, a, b, w, 'head', (-.012, .015, 0), mirror=True)
    e, o = V(-.330, 1.935, 1.085), unit(V(-.72, .78, .16)); k.bones['eye_l']['at'] = e; k.bones['eye_r']['at'] = e * V(-1, 1, 1); fr = frame(e, o, (.42, .42, .80))
    drop = [(math.cos(a) * (.022 + .007 * math.cos(a)), math.sin(a) * .050 * (1 - .15 * math.sin(a))) for a in np.linspace(0, 2 * math.pi, 12, endpoint=False)]
    k.add(hull([(x * 1.5, y * 1.35, z) for x, y in drop for z in (-.05, .006)], .003).at(fr), '#352344', 'velvet', 'eye_l', smooth=40, mirror=True)
    k.add(hull([(x, y, z) for x, y in drop for z in (-.02, .012)] + [(x * .6, y * .6, .026) for x, y in drop], 0).at(fr), '#62d2ff', 'eye', 'eye_l', smooth=True, glow=.6, mirror=True)
    k.add(orb((.004, .018, .026), (.007, .012, .005), 7, 5).at(fr), '#ffffff', 'eye', 'eye_l', glow=.8, mirror=True)

    # Feelers with charged knobs, and the spark between them ------------------
    for sx in (-1, 1):
        s = 'l' if sx < 0 else 'r'; q = [p * V(-sx, 1, 1) for p in [ant[0] + V(.03, -.04, -.12)] + ant]
        k.add(chip(tube(q, [.135, .095, .070, .058, .056], 8, 12), .005, 5 + sx), grad('z', (1.25, SKIN0), (1.5, SKIN1), (1.8, SKIN2)), 'flint', ['head'] + [f'ant_{s}_{i}' for i in (1, 2, 3)], smooth=35)
        k.add(chip(ball(q[-1] + V(sx * .03, .02, .06), .118, 2), .007, 9), lit2('#a98fb0', '#d8bcc6', '#f3dcd8'), 'flint', f'ant_{s}_3', smooth=False, glow=.10)
    a = ant[3] + V(-.03, .02, .17); b = a * V(-1, 1, 1); both_ = ['ant_l_3', 'ant_r_3']
    jag = [a, a + V(-.03, .02, .11), a + V(.05, .0, .13), a + V(.13, .03, .28), a + V(.22, -.01, .24), a + V(.36, .03, .29), a + V(.46, 0, .24), a + V(.55, .02, .27), a + V(.62, -.02, .14), a + V(.76, .02, .10), a + V(.86, 0, .11), b]
    k.add(M(*_polyline(jag, .013)), VOLT, 'glow', both_, smooth=True, glow=1.0)
    k.add(M(*_polyline([b, b + V(.07, -.02, .08), b + V(.05, 0, .14), b + V(.13, 0, .21), b + V(.12, .01, .26), b + V(.20, 0, .29)], .010)), VOLT, 'glow', 'ant_r_3', smooth=True, glow=1.0)

    # Cape: two broad plates of skin over neck and shoulders -------------------
    m = mantle(arch([(-.66, .20, 1.10), (-.62, .34, 1.48), (-.32, .42, 1.76), (0, .44, 1.82)]), arch([(-1.02, .42, .98), (-.92, .84, 1.08), (-.52, 1.08, 1.38), (0, 1.14, 1.52)]), 10, .10, .09, 21, (0, .7, .8)); cut(m, flesh, 'body', fit=True)
    m = mantle(arch([(-.60, .84, .98), (-.52, .98, 1.26), (-.28, 1.04, 1.40), (0, 1.06, 1.44)]), arch([(-.80, .94, .84), (-.70, 1.28, .98), (-.40, 1.46, 1.20), (0, 1.52, 1.32)]), 10, .09, .08, 31, (0, 1.1, .8), phase=1); cut(m, flesh, ['body', 'neck1', 'neck2'], fit=True)
    # Breast: broad planes the colour of sand
    m = planes(hull(two([(.10, 1.80, .74), (.27, 1.62, .74), (.10, 1.70, .60), (.24, 1.44, .44), (.09, 1.48, .37), (.40, 1.30, .72), (.44, 1.04, .52), (.20, 1.06, .27), (.46, .78, .66), (.34, .74, .36), (.10, .70, .33)]), 0), .05, 4)
    cut(m, lambda v, n: mix(mix(SAND0, SAND1, smooth(-1, .25, n[:, 2] + .95 * n[:, 1])), SKIN1, smooth(.60, .84, v[:, 2] + .35 * np.abs(v[:, 0]) - .1 * v[:, 1]) * .8), ['body', 'neck1', 'neck2', 'head'], fit=True)

    # Legs: hewn blocks of knee and shin on the clay, and broad pale nails ---------------------------
    for n, (h, b, a, t) in legs.items():
        s = 1 if n == 'leg1' else .94; o = V(b[0] - .02, b[1], 0)
        for ang, z, w, h_, out, bone in ((56, .42, .36, .27, .325, n + '_l_b'), (-14, .45, .33, .24, .315, n + '_l_b'), (40, .80, .34, .22, .30, n + '_l_a'), (128, .42, .34, .26, .315, n + '_l_b'), (196, .44, .34, .25, .31, n + '_l_b')):   # knee below, thigh above
            d = rot('z', ang) @ V(0, 1, 0); e2 = V(-d[1], d[0], 0); q = o + d * out * s + V(0, 0, z)
            cut(hull([q + e2 * w * x + V(0, 0, h_ * y) + d * i for x, y, i in ((-.95, .5, -.06), (-.5, 1.0, -.07), (.45, 1.05, -.07), (.95, .4, -.06), (.8, -.75, -.03), (.1, -1.15, .02), (-.75, -.8, -.03), (-.12, .30, .062), (.30, .10, .058), (.05, -.62, .058), (-.62, .10, .02), (.72, -.1, .015))], 0), flesh, bone, mirror=True)
        f = V(a[0] - .01, a[1] + .06, 0)
        for i, (ang, w) in enumerate(((92, .20), (45, .215), (-2, .215), (-50, .20))):
            d = rot('z', ang) @ V(0, 1, 0); e2 = V(-d[1], d[0], 0); g = f + d * .295 * s
            m = hull([g + e2 * w * .70, g - e2 * w * .70, g + d * .13 + e2 * w * .36, g + d * .13 - e2 * w * .36, g + d * .08 + e2 * w * .56 + V(0, 0, .09), g + d * .08 - e2 * w * .56 + V(0, 0, .09), g + d * .135 + V(0, 0, .10), g + d * .045 + V(0, 0, .35), g - d * .08 + V(0, 0, .26)], 0)
            cut(m, grad('z', (0, '#b3906f'), (.12, SAND1), (.28, '#f3dfba')), n + '_l_c', mirror=True, kind='flint', tone=.05)

    # Shell: crown of great slabs with peaks, coils on both sides, a skirt ----------------
    def rockc(v, n):
        far = np.linalg.norm((v - C)[:, 1:], axis=1); return mix(lit2(TEAL0, TEAL1, TEAL2)(v, n), ROSE, smooth(1.04, 1.34, far) * .8 * smooth(1.9, 2.15, v[:, 2] + .7 * smooth(-1.1, -1.5, v[:, 1])))
    def stone_(m, **kw): kw.pop('vary', 0); cut(m, kw.pop('color', rockc), 'body', fit=kw.pop('fit', True), **kw)
    k.add(ball(C, (.68, .90, .92), 3), '#173332', 'carved', 'body', fit=True, smooth=True)
    r = np.random.default_rng(12)
    cuts = [-22, 26, 66, 100, 132, 164, 196, 226]; peak = [.05, .12, .36, .26, .40, .36, .30]
    for i in range(7):                                                       # along the ridge: each rises to a peak at its rear edge
        p0, p1, h = cuts[i] - 2, cuts[i + 1] + 3, peak[i]; tip = p1 - 6 if i > 2 else (p0 + p1) / 2 + 4
        pts = [on_shell(p, b, q) for p, q in ((p0, .04), (p1, .02)) for b in (-34, 34)] + [on_shell(p, b, -.12) for p in (p0, p1) for b in (-36, 36)] + [on_shell(p0 + 3, b, .07) for b in (-14, 12)] + [on_shell(tip, r.uniform(-5, 5), h), on_shell(tip - 9, -16, h * .60), on_shell(tip - 5, 17, h * .52), on_shell(tip + 5, 9, h * .72)] + [on_shell(p0 + (p1 - p0) * r.uniform(.2, .6), b, r.uniform(.08, .13)) for b in (-24, -8, 12, 26)]
        stone_(planes(hull(pts, 0), .09, i))
    cuts = [-28, 24, 70, 108, 146, 186, 224]
    for i in range(6):                                                       # beside it
        p0, p1 = cuts[i] - 2 + r.uniform(-3, 3), cuts[i + 1] + 3; t = r.uniform(.03, .07)
        pts = [on_shell(p, b, q) for p in (p0, p1) for b in (29, 66) for q in (-.12, t)] + [on_shell(p0 + (p1 - p0) * .62, 42, t + (.07 if i < 2 else .15)), on_shell(p0 + (p1 - p0) * .3, 50, t + .06), on_shell(p0 + (p1 - p0) * .25, 38, t + .05), on_shell(p0 + (p1 - p0) * .75, 57, t + .06)]
        stone_(planes(hull(pts, 0), .08, i + 20), mirror=True)
    step = lambda q: 36 if q < 330 else 42 if q < 620 else 52
    phi, i = -34.0, 0; r = np.random.default_rng(8)
    while phi < 850:                                                          # the coil: one hewn block after the other
        w = step(phi); pts = []; col = i
        for q, g in ((phi + .8, 1.03), (phi + w * .5, 1.035), (phi + w - .2, .985)):
            R = coil(q); a = math.radians(q); base = .60 + .21 * (1 - R / 1.12)
            for rad, out in ((.36, -.02), (.44, .17), (.62, .30), (.84, .25), (.99 if q > 0 else .93, .05), (.96, -.20), (.38, -.20)): z_ = rad * R * g * r.uniform(.985, 1.015); pts.append((-(base + out * R * g), C[1] + z_ * math.cos(a), C[2] - .02 + z_ * math.sin(a)))
        def bandc(v, n, phi=phi, j=i):
            far = np.linalg.norm((v - C)[:, 1:], axis=1) / coil(phi + w / 2); pink = np.clip(.12 + smooth(30, 120, phi) * .55 * smooth(.45, .95, far) + .55 * smooth(200, 420, phi), 0, .85); return mix(lit2(TEAL0, TEAL1, TEAL2)(v, n) * (1.0 + .10 * (j % 2)), ROSE, pink)
        stone_(planes(hull(pts, 0), .05, i, .03), color=bandc, fit=False, mirror=True); phi += w; i += 1
    q = np.linspace(-50, 640, 56); g = [V(-(.60 + .21 * (1 - coil(p) / 1.12) + coil(p) * .115 + .02), C[1] + .395 * coil(p) * math.cos(math.radians(p)), C[2] - .02 + .395 * coil(p) * math.sin(math.radians(p))) for p in q]
    k.add(tube(g, [.006 if i in (0, 55) else 0.026 * (.35 + .65 * coil(p) / 1.12) for i, p in enumerate(q)], 5, 60), mix(VOLT, '#c4f7ff', .15), 'glow', 'body', smooth=True, glow=1.0, mirror=True)
    stone_(rock((-.80, C[1], C[2] - .02), (.10, .12, .12), 4, 12, 0), color=ROSE, fit=False, mirror=True)
    # the skirt hangs from a thick collar over the shoulders and runs down to the tail
    upper = [(0, .06, 2.16), (-.38, .04, 2.08), (-.64, -.04, 1.76), (-.76, -.16, 1.40), (-.78, -.50, 1.08), (-.72, -.98, .98), (-.44, -1.40, .98), (0, -1.54, 1.0)]
    lower = [(0, .62, 1.80), (-.46, .58, 1.70), (-.84, .42, 1.40), (-1.02, .14, 1.06), (-1.08, -.32, .92), (-1.0, -.90, .84), (-.64, -1.46, .74), (0, -1.72, .72)]
    stone_(mantle(ring_of(upper), ring_of(lower), 16, .25, .13, 7, (0, -.4, 1.2), True, .055, .55, .80, lip=.9))
    # Lightning in the cracks -----------------------------------------------------
    k._bvh = None; keep = [p for p in k.parts if p['mesh'].v[:, 0].min() < -.5 and not p['fit'] and p['kind'] == 'carved' or p['mesh'].v[:, 0].max() > .5 and not p['fit'] and p['kind'] == 'carved']
    for p in keep: p['fit'] = True
    def lay(sx, q, w):
        P = [(p0 + (p1 - p0) * t, x0 + (x1 - x0) * t) for (p0, x0), (p1, x1) in zip(q[:-1], q[1:]) for t in (0, .25, .5, .75)] + [q[-1]]; out = []
        for p, x in P: a = math.radians(p); d = unit(V(sx * .75, math.cos(a), math.sin(a))); out.append(k.on_body(V(sx * x, C[1] + .55 * math.cos(a), C[2] + .55 * math.sin(a)) + d * 1.6, -d, .045)[0])
        out = np.array(out); out[1:-1] = (out[:-2] + 5 * out[1:-1] + out[2:]) / 7; k.add(M(*_polyline(out, w)), mix(VOLT, '#c4f7ff', .15), 'glow', 'body', smooth=True, glow=1.0)
    for sx in (-1, 1):
        lay(sx, [(-14, .66), (2, .54), (14, .66), (32, .48), (52, .44), (64, .30), (82, .32), (94, .20), (110, .22), (118, .10)], .023); lay(sx, [(32, .48), (29, .32), (37, .20)], .013); lay(sx, [(82, .32), (85, .14), (92, .05)], .013)
    for p in keep: p['fit'] = False
    k._bvh = None
    for i, (at, way, L, rad) in enumerate((((.60, .20, 1.62), (.10, .12, 1), .86, .18), ((.50, -.12, 1.84), (.06, .02, 1), .92, .175), ((.76, .00, 1.55), (.35, .1, 1), .48, .12),
                                           ((-.36, -1.40, .98), (-.42, -1, .62), .82, .18), ((-.46, -1.40, .86), (-.55, -1, .18), .56, .12), ((-.16, -1.50, 1.00), (-.05, -1, .9), .48, .10))):
        gemstone(k, at, way, L, rad, '#a44ee0', glow=.16, seed=i, pale='#e9b4fb', tip=.42)
    saddle(k)

def _polyline(pts, w):
    """Square wire with sharp corners."""
    v, f = [], []; pts = [V(p) for p in pts]
    for i, p in enumerate(pts):
        t = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]); a = unit(np.cross(t, V(0, 1, .01))); b = np.cross(t, a); q = w * (.45 if i in (0, len(pts) - 1) else 1)
        for x, y in ((1, 0), (0, 1), (-1, 0), (0, -1)): v.append(p + a * x * q + b * y * q)
    for i in range(len(pts) - 1):
        for s in range(4): a, b = i * 4 + s, i * 4 + (s + 1) % 4; f.append((a, b, b + 4, a + 4))
    f += [(3, 2, 1, 0), tuple(range(len(v) - 4, len(v)))]
    return v, f


def cloth(k, stations, start, end, count, lift, color):
    """Leather blanket over the shoulders, with its rim as a list of points: (points, rim)."""
    L = [k.loop(c, a, s, e, count, lift) for (c, a), s, e in zip(stations, start, end)]; n = len(L)
    P = np.array([p for p, o in L]); O = np.array([o for p, o in L])
    v = np.vstack([(P + O * .018).reshape(-1, 3), (P - O * .02).reshape(-1, 3)]); N = n * count; f = []
    for i in range(n - 1):
        for j in range(count - 1):
            a, b = i * count + j, (i + 1) * count + j; f += [(a, a + 1, b + 1, b), (N + a, N + b, N + b + 1, N + a + 1)]
    rim = list(range(count)) + [i * count + count - 1 for i in range(1, n)] + [(n - 1) * count + j for j in range(count - 2, -1, -1)] + [i * count for i in range(n - 2, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]): f.append((b, a, a + N, b + N))
    q = f[0]; nn = np.cross(v[q[1]] - v[q[0]], v[q[3]] - v[q[0]])
    if nn @ O[0][0] < 0: f = [x[::-1] for x in f]
    k.add(M(v, f), color, 'leather', 'body', smooth=50)
    return P, O, v[rim + rim[:1]]


def saddle(k):
    top = V(0, .52, 2.18); RED, BRASS = '#7a3a40', '#c39546'
    T = lambda x, y, z: top + V(x, y, z)
    k.sockets(top, T(-.225, .355, .205), T(-.47, .30, -.36), 'body', (0, 2.25, .92), 'head', (0, 1.62, 2.12))

    k.buckle = lambda at, out, up, size=.06, color=GOLD, bone='skin', emblem=False: small_buckle(k, at, out, up, size, color, bone)
    k.layer = 'saddle'
    P, O, rim = cloth(k, [((0, .30, 1.2), (0, 1, 0)), ((0, .52, 1.2), (0, 1, 0)), ((0, .76, 1.15), (0, 1, .1)), ((0, .98, 1.1), (0, 1, .2))], [22, 20, 24, 32], [158, 160, 156, 148], 25, .02, LEA)
    # platform
    def deck(z0, z1, g): return hull([T(x * g, y, z) for x, y in ((-.36, -.36), (.36, -.36), (-.40, .10), (.40, .10), (-.33, .48), (.33, .48), (-.15, .56), (.15, .56)) for z in (z0, z1)], .012)
    k.add(deck(-.15, -.07, 1), LEA2, 'leather', 'seat'); k.add(deck(-.24, -.15, .9), WOOD, 'wood', 'seat')
    k.seat(top, .62, .54, .54, color=RED, shell=LEA2, rim='#6b4338', rim_kind='leather', panel=RED, emblem=None, caps=None, lean=15)
    for q in ([(-.22, .20), (.22, .20)], [(-.21, .36), (.21, .36)], [(-.08, .03), (-.08, .48)], [(.08, .03), (.08, .48)]):              # quilting
        k.add(tube([rot('x', 15) @ V(x, .027, z) + T(0, -.304, .029) for x, z in q], .008, 4, 2), '#4f2429', 'leather', 'seat')
    k.add(hull([rot('x', 15) @ V(x, y, z) + T(0, -.304, .029) for x, z in ((-.25, -.10), (.25, -.10), (-.26, .25), (.26, .25), (-.15, .50), (.15, .50)) for y in (-.03, -.10)], .012), LEA2, 'leather', 'seat')
    # fleece around the back and the front of the cushion
    B = rot('x', 15); foot = T(0, -.304, .029); r = np.random.default_rng(2)
    arch = curve([B @ V(x, .015, z) + foot for x, z in ((-.27, -.02), (-.275, .27), (-.21, .48), (0, .585), (.21, .48), (.275, .27), (.27, -.02))], 27)
    k.add(join([chip(ball(p, V(.075, .075, .068) * r.uniform(.9, 1.15), 1), .008, i) for i, p in enumerate(arch)]), '#e8d8b8', 'fur', 'seat', smooth=True)
    front = curve([T(-.27, -.12, -.04), T(-.275, .16, -.03), T(-.20, .315, -.02), T(0, .335, -.02), T(.20, .315, -.02), T(.275, .16, -.03), T(.27, -.12, -.04)], 16)
    k.add(join([chip(ball(p, V(.066, .066, .046) * r.uniform(.9, 1.15), 1), .006, i) for i, p in enumerate(front)]), '#e8d8b8', 'fur', 'seat', smooth=True)
    for sx in (-1, 1):                                                          # bent grips, wrapped in leather
        q = [T(sx * .30, .50, -.10), T(sx * .33, .57, .02), T(sx * .32, .59, .15), T(sx * .28, .51, .215), T(sx * .235, .39, .215), T(sx * .22, .32, .20)]
        k.add(tube(q, .024, 7, 18), BRASS, 'metal', 'seat', smooth=True); w = curve(q, 41)[14:39]
        k.add(tube(w[::3], .036, 8, 10), LEA, 'leather', 'seat', smooth=True)
        for i in range(4, 24, 5): k.add(ring(w[i], w[min(i + 1, 24)] - w[i - 1], .036, .007, 8, 3), DARK, 'leather', 'seat', smooth=True)
        for i in (0, 24): k.add(ring(w[i], w[min(i + 1, 24)] - w[max(i - 1, 0)], .035, .012, 9, 4), GOLD, 'metal', 'seat', smooth=True)
    # belts: two around the belly, one around the chest
    k.girth((0, .28, .95), (0, 1, 0), 146, 394, .11, .012, 24, buckles=(196, 344), color=LEA)
    k.girth((0, -.10, .92), (0, 1, 0), 172, 368, .10, .012, 20, buckles=(), color=LEA2)
    P2, O2 = k.loop((0, .90, .98), (0, 1, .55), 150, 390, 26, .015); k.strap(P2, O2, .15, .024, LEA, bone='skin')
    for sx in (-1, 1):
        at = T(sx * .47, .30, -.135); k.strap([T(sx * .36, .20, -.12), at], V(0, 0, 1), .07, .014, LEA, bone='body')
        k.stirrup(at + V(0, 0, .0), .07, 'body', size=.095, width=.055, side=sx)

    k.layer = 'reinforced'
    k.add(tube(rim, .018, 4, len(rim)), GOLD, 'metal', 'body', smooth=True)
    band = [T(x, y, -.11) for x, y in ((-.37, -.36), (-.415, .10), (-.345, .49), (-.15, .575), (.15, .575), (.345, .49), (.415, .10), (.37, -.36))]
    k.add(tube(band, .046, 6, 26, 1.45), BRASS, 'metal', 'seat', smooth=True)
    for sx in (-1, 1):                                                          # arm rests of brass
        q = [T(sx * .345, .12, -.10), T(sx * .35, .15, .10), T(sx * .345, .10, .205), T(sx * .335, -.10, .215), T(sx * .30, -.34, .22)]
        for a, b in zip(q[:-1], q[1:]): k.add(hull([p + V(x, y, z) for p in (a, b) for x in (-.034, .034) for y in (-.026, .026) for z in (-.026, .026)], .008), BRASS, 'metal', 'seat')
        k.buckle(T(sx * .415, .05, -.11), (sx, 0, 0), (0, 0, 1), .050, GOLD, 'seat')
    for u in (222, 317): Q, W = k.loop((0, .90, .98), (0, 1, .55), u, u + 1, 3, .035); k.buckle(Q[1], W[1], np.cross(W[1], unit(V(0, 1, .55))), .095, GOLD, 'skin')
    Q, W = k.loop((0, .90, .98), (0, 1, .55), 200, 340, 22, .030)
    for s in (-1, 1): k.add(tube(Q + np.cross(np.gradient(Q, axis=0) / np.linalg.norm(np.gradient(Q, axis=0), axis=1)[:, None], W) * s * .075, .012, 4, 18), GOLD, 'metal', 'skin', smooth=True)

    k.layer = 'advanced'
    for sx in (-1, 1):
        k.gem(T(sx * .19, .60, -.10), (sx * .35, 1, 0), (0, 0, 1), .050, VOLT, 'seat')
        # insulators: stacked porcelain discs that carry copper from the shell to the ground straps
        at = T(sx * .36, -.42, -.10)
        for i, w in enumerate((.060, .046, .060, .046, .060)): k.add(tube([at + V(0, 0, i * .045), at + V(0, 0, i * .045 + .036)], w, 9, 2), '#efe6d8' if i % 2 == 0 else BRASS, 'bone' if i % 2 == 0 else 'metal', 'seat')
        k.add(ball(at + V(0, 0, .27), .045, 2), VOLT, 'glow', 'seat', glow=1.0)
        for j in range(3):
            q = [V(sx * x, y, z) for x, y, z in ((1.0, .36, 1.28 - j * .05), (1.07 + j * .01, .22, 1.11 - j * .035), (1.12 + j * .008, .02, 1.00 - j * .045), (1.16, -.26, .94 - j * .045))]
            k.add(tube(q, .026, 5, 8), COPPER, 'metal', 'body', smooth=True)
        k.add(tube([V(sx * 1.16, -.24, .895), V(sx * 1.14, -.55, .855), V(sx * 1.05, -.88, .81)], .078, 9, 7), LEA, 'leather', 'body', smooth=50)
        for p, d in ((V(sx * 1.16, -.26, .893), V(0, -1, -.1)), (V(sx * 1.14, -.55, .855), V(0, -1, -.1)), (V(sx * 1.05, -.88, .81), V(-sx * .2, -1, -.1))): k.add(ring(p, d, .078, .019, 8, 3), GOLD, 'metal', 'body', smooth=True)
        k.add(ball((sx * 1.045, -.90, .808), .055, 2), VOLT, 'glow', 'body', glow=.9)

    k.layer = 'armor'
    armor(k)

    k.layer = 'bags'
    for sx in (-1, 1):
        bedroll(k, V(sx * .62, .46, 1.80), V(sx * 1.03, .44, 1.72), .11, '#6f4a44')
        k.bag(V(sx * .88, .40, 1.40), (sx, .30, .15), (0, 0, 1), (.24, .24, .13), LEA2, 'body')

    k.layer = 'decor'
    for sx in (-1, 1):
        p, n = k.on_body((sx * 3, .80, 1.60), (-sx, 0, 0), .05); fr_out = V(sx, .15, .30); at = V(sx * max(abs(p[0]) + .02, .70), .78, 1.76)
        w, h = .17, .56; fr = frame(at, fr_out, (0, 0, 1))
        k.add(slab([(-w, 0), (-w, -h * .72), (0, -h), (w, -h * .72), (w, 0)], .012, .003).at(fr), GOLD, 'metal', 'body')
        k.add(slab([(-w * .82, -.02), (-w * .82, -h * .68), (0, -h * .9), (w * .82, -h * .68), (w * .82, -.02)], .020, .003).at(fr), '#74406f', 'cloth', 'body')
        k.add(slab([(x, y - h * .42) for x, y in bolt(.10)], .028, .003).at(fr), '#f0c860', 'metal', 'body', glow=.25)
        k.lantern(V(sx * 1.09, .43, 1.62), .095, VOLT, 'body', GOLD, .05)


def small_buckle(k, at, out, up, size, color, bone):
    fr = frame(at, out, up); h = size
    for x, y, w, l, z in ((-h, 0, .22, 1.2, .012), (h, 0, .22, 1.2, .012), (0, -h, 1.0, .22, .012), (0, h, 1.0, .22, .012), (0, 0, .10, 1.0, .024)):
        k.add(box((x, y, z), (w * h, l * h, .014), 0).at(fr), color, 'metal', bone)

def bedroll(k, a, b, radius, color):
    w = unit(b - a); k.add(tube([a, (a + b) / 2, b], radius, 10, 3), color, 'cloth', 'body', smooth=50)
    for t in (.22, .78): p = a + (b - a) * t; k.add(tube([p - w * .02, p + w * .02], radius * 1.08, 10, 2), LEA2, 'leather', 'body', smooth=50); k.add(box(p + V(0, .02, radius * 1.08), (.022, .03, .012), .004, segments=1), GOLD, 'metal', 'body')
    for q in (.74, .40): k.add(ring(b + w * .004, w, radius * q, radius * .10, 10, 3), lighter(color, .6), 'cloth', 'body')

def armor(k):
    def shield(p, d, up, q, bone):
        fr = frame(p, d, up); o = [(-.13, .10), (0, .15), (.13, .10), (.12, -.07), (0, -.17), (-.12, -.07)]
        k.add(slab([(x * q, y * q) for x, y in o], .022, .005).at(fr), GOLD, 'metal', bone)
        k.add(hull([(x * q * .82, y * q * .82, .02) for x, y in o] + [(x * q * .4, y * q * .4, .065) for x, y in o], .004).at(fr), '#776a93', 'metal', bone, smooth=False)
    for sx in (-1, 1):
        for b, y, z in (('leg1', .68, .47), ('leg2', -.63, .45)): d = unit(V(sx, .55, .12)); shield(V(sx * .81, y, z) + d * .43, d, (0, 0, 1), 1.0, b + ('_l_b' if sx < 0 else '_r_b'))
    for x, y, q in ((-.46, .92, .85), (.46, .92, .85), (0, .98, 1.10)):
        p, n = k.on_body((x, y, 3), (0, 0, -1), .022); shield(p, n, (0, -1, .3), q, ['neck1', 'neck2', 'body'])
