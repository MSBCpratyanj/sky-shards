"""Clay and paint for creatures that shall look alive, on top of kit.py.

CLAY    c = Clay(.02); c.ball(...); c.limb(...); body = c.mesh(9000)
        Rounded shapes that flow into each other like clay: `soft` = how far (metres). Only the left half (x <= 0) is
        described, the right one is its mirror image. c.near(tag, v) = distance of points to all shapes with this tag,
        for colours that follow the anatomy.
PLUMES  plume(), petal(), slate(), plank(), moss(), bloom(): parts with a place on them (M.q), so that veins, strokes
        and grain can be painted along each single one.
PAINT   the surfaces in PAINT: soft scales, fur, plumes, leaves, stone and wood as a painter would do them.
        k.add(..., over=(color, field, soft)) lays a second colour with a sharp border over the first.
"""
from kit import *
import kit
try: import openvdb as vdb
except ImportError: import pyopenvdb as vdb


# ---------------------------------------------------------------- clay

class Clay:
    def __init__(s, voxel=.02): s.voxel, s.items = voxel, []

    def ball(s, at, size, soft=.08, turn=None, tag=None, cut=False):
        """Ellipsoid, size = half axes. cut = takes away instead."""
        size = V(size) if np.ndim(size) else V(size, size, size); R = np.eye(3) if turn is None else (rot(*turn) if isinstance(turn, tuple) else np.asarray(turn))
        at = V(at); big = size.max()
        def f(p):
            q = (p - at) @ R; a = np.linalg.norm(q / size, axis=-1); b = np.linalg.norm(q / size ** 2, axis=-1)
            return a * (a - 1) / np.maximum(b, 1e-6)
        s.items.append((f, at - big, at + big, soft, tag, cut)); return s

    def limb(s, points, radii, soft=.08, tag=None, flat=None, count=14, cut=False):
        """Rounded tube along a curve. radii one per point. flat = (direction, factor): thinner or thicker that way."""
        radii = [radii] * len(points) if np.ndim(radii) == 0 else radii
        c = curve([np.append(V(p), r) for p, r in zip(points, radii)], count); P, r = c[:, :3], np.maximum(c[:, 3], .002)
        up = None if flat is None else unit(flat[0]); big = r.max() * (max(1, flat[1]) if flat else 1)
        def f(p):
            best = np.full(p.shape[:-1], 1e3)
            for i in range(len(P) - 1):
                d = P[i + 1] - P[i]; t = np.clip((p - P[i]) @ d / max(d @ d, 1e-9), 0, 1); q = p - P[i] - t[..., None] * d
                if up is not None: q = q + ((q @ up) * (1 / flat[1] - 1))[..., None] * up
                best = np.minimum(best, np.linalg.norm(q, axis=-1) - (r[i] + (r[i + 1] - r[i]) * t))
            return best
        s.items.append((f, P.min(0) - big, P.max(0) + big, soft, tag, cut)); return s

    def floor(s, z=0.0, soft=.03):
        """Everything ends flat at this height: soles."""
        s.items.append((lambda p: p[..., 2] - z, V(-9, -9, z - 9), V(9, 9, z), soft, None, True)); return s

    @staticmethod
    def _fold(v): v = np.array(v, float); v[..., 0] = -np.abs(v[..., 0]); return v

    def near(s, tag, v):
        """Distance of points to the shapes with this tag (negative = inside)."""
        p = s._fold(v); return np.min([f(p) for f, _, _, _, t, _ in s.items if t == tag], axis=0)

    def mesh(s, tris=8000, relax=2):
        h = s.voxel; lo = np.min([i[1] for i in s.items if not i[5]], axis=0) - 4 * h; hi = np.max([i[2] for i in s.items if not i[5]], axis=0) + 4 * h
        nx = int(np.ceil(max(-lo[0], 6 * h) / h)); ny, nz = (int(np.ceil((hi[a] - lo[a]) / h)) + 1 for a in (1, 2))
        ax = (np.arange(nx + 1) - nx) * h; ay = lo[1] + np.arange(ny) * h; az = lo[2] + np.arange(nz) * h
        D = np.full((nx + 1, ny, nz), .5)
        for f, a, b, k, _, cut in s.items:
            g = k * 1.2 + 4 * h; i0, i1 = np.searchsorted(ax, [a[0] - g, b[0] + g]); j0, j1 = np.searchsorted(ay, [a[1] - g, b[1] + g]); l0, l1 = np.searchsorted(az, [a[2] - g, b[2] + g])
            if i1 <= i0: continue
            p = np.stack(np.meshgrid(ax[i0:i1], ay[j0:j1], az[l0:l1], indexing='ij'), -1); d = f(p); o = D[i0:i1, j0:j1, l0:l1]
            if cut: d = -d; m = np.maximum(o, d) + np.maximum(k - np.abs(o - d), 0) ** 2 / (4 * k)
            else: m = np.minimum(o, d) - np.maximum(k - np.abs(o - d), 0) ** 2 / (4 * k)
            D[i0:i1, j0:j1, l0:l1] = m
        full = np.concatenate([D, D[:-1][::-1]], 0); grid = vdb.FloatGrid(.5); grid.copyFromArray(full.astype(np.float32))
        pts, quads = grid.convertToQuads(0.0); v = np.asarray(pts, float) * h + V(-nx * h, lo[1], lo[2])
        m = M(v, np.asarray(quads)[:, ::-1])
        a, b, c = m.v[[q[0] for q in m.f]], m.v[[q[1] for q in m.f]], m.v[[q[2] for q in m.f]]
        if np.sum(a * np.cross(b, c)) < 0: m.f = [q[::-1] for q in m.f]
        me = kit._to_bl(m); ob = bpy.data.objects.new('clay', me); bpy.context.collection.objects.link(ob)
        if relax: r = ob.modifiers.new('s', 'SMOOTH'); r.factor = .5; r.iterations = relax
        d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = min(1, tris / (2 * len(m.f))); d.use_symmetry = True; d.symmetry_axis = 'X'
        out = kit._from_bl(bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))); bpy.data.objects.remove(ob)
        return out

def left_half(m):
    """What lies on the left side of something made with its mirror image, for parts that are added with mirror=True."""
    keep = np.nonzero(m.v[:, 0] < 0)[0]; new = -np.ones(len(m.v), int); new[keep] = np.arange(len(keep)); return M(m.v[keep], [[new[i] for i in q] for q in m.f if min(new[i] for i in q) >= 0])

def skin_of(k, mesh):
    """on_body, straps and moss now measure this mesh only. Returns what was measured before."""
    old = k._bvh; k._bvh = BVHTree.FromPolygons([tuple(p) for p in mesh.v], mesh.f); return old


# ---------------------------------------------------------------- single parts

_count = [0]
def _place(m, a, c, strength=1.0):
    _count[0] += 1
    m.q = np.stack([a, np.asarray(c) * .5 + .5, np.full(len(m.v), strength), np.full(len(m.v), (_count[0] * .61803) % 1)], 1); m.t = np.asarray(a, float); return m

SHAPES = {'plume': (.55, .84, .98, 1.0, .90, .62, .10), 'round': (.50, .82, .97, 1.0, .97, .80, .34), 'lance': (.42, .80, 1.0, .96, .76, .44, .04),
          'leaf': (.14, .70, .97, 1.0, .80, .46, .03), 'petal': (.24, .56, .86, 1.0, 1.0, .88, .50)}

def plume(at, way, up, length, width, shape='plume', puff=.16, curl=.15, rows=6, cols=4, lip=.05, ridge=0.0, twist=0, back=False):
    """One soft clump of plumage, petal or leaf: arched across (puff, + = bulges outwards), its tip bent inwards by curl.
    One layer; `lip` turns its border inwards so that it looks thick; back = closed from below, too."""
    w = unit(way); n = unit(V(up) - w * (V(up) @ w))
    if twist: n = rot(w, twist) @ n
    s = np.cross(w, n); prof = SHAPES.get(shape, shape); v, f, a_, c_ = [], [], [], []
    X = [-1.0] + list(np.linspace(-1, 1, cols + 1)) + [1.0] if lip else list(np.linspace(-1, 1, cols + 1))
    for i in range(rows + 1):
        t = i / rows; half = np.interp(t, np.linspace(0, 1, len(prof)), prof) * width * .5; e = math.sin(math.pi * min(t * .85 + .10, 1))
        mid = V(at) + w * length * t * (1 - .12 * abs(curl) * t) - n * curl * length * t * t
        for j, x in enumerate(X):
            under = lip and j in (0, len(X) - 1); q = mid + s * half * x * (.86 if under else 1) + n * (puff * width * (1 - abs(x) ** 2.2) * (.35 + .65 * e) + ridge * width * (1 - abs(x)))
            if under: q = q - n * lip * width * (.6 + .4 * e)
            v.append(q); a_.append(t); c_.append(x)
    n_ = len(X)
    for i in range(rows):
        for j in range(n_ - 1): a = i * n_ + j; f.append((a, a + n_, a + n_ + 1, a + 1))
    if lip:
        e = rows * n_; o = len(v)
        for j in range(n_): v.append(V(v[e + j]) - n * lip * width * .7 - w * length * .02); a_.append(1); c_.append(X[j])
        for j in range(n_ - 1): f.append((e + j, o + j, o + j + 1, e + j + 1))
    m = M(v, f); p = m.v[list(m.f[len(m.f) // 2])]
    if np.cross(p[1] - p[0], p[2] - p[0]) @ n < 0: m.f = [q[::-1] for q in m.f]
    _place(m, a_, c_)
    if back: b = M(m.v - n * width * .035, [q[::-1] for q in m.f]); b.t, b.q = m.t.copy(), m.q.copy(); m = m + b
    return m

def frond(at, way, up, length, width, droop=.3, teeth=3):
    """A flat feathery leaflet with a toothed border, of very few triangles."""
    w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n); pts = [(0, 0)]
    side = []
    for i in range(teeth):
        a = (i + .30) / (teeth + .55); half = (.62, 1.0, .74, .5)[i] if teeth > 2 else (.9, .8)[i]; side += [(a + .20, half), (a + .24, half * .34)]
    side = side[:-1]; ring = side + [(1.0, 0)] + [(a, -c) for a, c in side[::-1]]
    v = [V(at)] + [V(at) + w * length * a + s * c * width * .5 + n * (-droop * length * a * a - .10 * width * abs(c)) for a, c in ring]
    m = M(v, [(0, i, i + 1) for i in range(1, len(ring))]); p = m.v
    if np.cross(p[1] - p[0], p[2] - p[0]) @ n < 0: M_flip(m)
    return _place(m, [0] + [a for a, _ in ring], [0] + [c for _, c in ring])

def slate(at, out, down, size, thick=.12, seed=0, sides=11, point=.0, bevel=.024, dome=.05):
    """Heavy stone plate: broad and round below, thick lip, a few flat faces on top. size = half (across, down)."""
    r = np.random.default_rng(seed); p = []; lean = r.uniform(-.12, .12)
    for i in range(sides):
        a = 2 * math.pi * (i + r.uniform(-.16, .16)) / sides; c, q = math.cos(a), math.sin(a); w = 1 - .16 * max(-q, 0) ** 1.5 - point * max(q, 0) ** 3 * abs(c)
        x, y = math.copysign(abs(c) ** .78, c) * size[0] * w * r.uniform(.95, 1.04) + lean * q * size[0], math.copysign(abs(q) ** .82, q) * size[1] * r.uniform(.95, 1.04)
        p += [(x * .90, y * .90, -thick * .62), (x * 1.0, y * 1.0, -thick * .05), (x * .90, y * .90, thick * .42)]
    p += [(size[0] * x + size[0] * r.uniform(-.08, .08), size[1] * y, thick * (.42 + dome * 2.2 * z)) for x, y, z in ((-.42, -.30, .8), (.40, -.36, .8), (.0, .16, 1.0), (-.36, .42, .7), (.42, .40, .6))]
    m = hull(p, bevel); x, y, z = m.v.T; far = np.hypot(x / size[0], y / size[1]); m = m.at(frame(at, out, down))
    m.t = np.where(z < thick * .20, -1.0, smooth(.62, .88, far)); return m                       # -1 = the side, 0 = the middle of the top, 1 = its border

def plank(at, way, up, length, width, thick=.045, tip='point', seed=0, bow=.05, bevel=.007, taper=.88):
    """Shingle of split wood. tip = 'point', 'flat' (broken straight across) or 'slant'. M.q runs along the grain."""
    r = np.random.default_rng(seed); w = unit(way); n = unit(V(up) - w * (V(up) @ w)); s = np.cross(w, n); h = width / 2; L = length
    j = lambda q=.05: r.uniform(-q, q)
    ends = {'point': [(h * (.80 + j()), L * (.74 + j(.03))), (h * j(.16), L), (-h * (.80 + j()), L * (.74 + j(.03)))],
            'flat': [(h * (.96 + j(.03)), L * (.97 + j(.03))), (h * (.1 + j(.2)), L * (.985 + j(.015))), (-h * (.96 + j(.03)), L * (.96 + j(.04)))],
            'slant': [(h * (.95 + j(.03)), L * (.80 + j())), (h * (.55 + j()), L), (-h * (.55 + j()), L * (.985 + j(.015))), (-h * (.92 + j(.03)), L * (.84 + j()))]}[tip]
    ring = [(-h * taper * (1 + j(.04)), 0), (h * taper * (1 + j(.04)), 0), (h * (1 + j(.03)), L * .45)] + ends + [(-h * (1 + j(.03)), L * .45)]
    P = [(x, y, z) for x, y in ring for z in (0, thick)]
    def work(bm):
        r_ = bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.dissolve_limit(bm, angle_limit=.05, verts=bm.verts, edges=bm.edges)
        if bevel: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=.5, affect='EDGES', clamp_overlap=True)
        for y in (.33, .66): bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=(0, L * y, 0), plane_no=(0, 1, 0))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = kit._bm(M(P, []), work); a, c = np.clip(m.v[:, 1] / L, 0, 1), np.clip(m.v[:, 0] / h, -1, 1)
    z = m.v[:, 2] + bow * width * (1 - c ** 2) - bow * L * a * a
    m.v = V(at) + np.outer(m.v[:, 0], s) + np.outer(m.v[:, 1], w) + np.outer(z, n); _place(m, a * max(L / width, 1) / 2.5, c)
    return m if _outward(m) else M_flip(m)

def _outward(m):
    c = m.v.mean(0); return sum((m.v[q[0]] - c) @ np.cross(m.v[q[1]] - m.v[q[0]], m.v[q[2]] - m.v[q[0]]) for q in m.f) > 0
def M_flip(m): m.f = [q[::-1] for q in m.f]; return m


def moss(k, start, way, size, colors=('#1f6b60', '#3f9a7c', '#9fd59a'), bone='body', count=60, hang=.8, seed=0, tuft=.12, squash=(1, 1), thick=.05, strands=0, group=None, jump=.09):
    """Mat of moss that lies on what is there: a soft cushion that follows the body, under lobed tufts laid like thatch
    from the rim to the middle, darker below and light at their tips. strands = long ones that hang from its lower rim."""
    r = np.random.default_rng(seed + 31); p0, n0 = k.on_body(start, way); fr = frame(p0, n0, (0, .25, 1)); down = V(0, 0, -1)
    def lay(x, y, lift=0):
        q = p0 + fr[:3, 0] * x * squash[0] * size + fr[:3, 1] * y * squash[1] * size
        hit, n, _, _ = k._fit().ray_cast(Vector(tuple(q + n0 * .5)), Vector(tuple(-n0)), 1.0)
        if hit is None: hit, n, _, _ = k._fit().find_nearest(Vector(tuple(q)))
        n = V(tuple(n)); n = n if n @ n0 > 0 else -n; hit = V(tuple(hit)); over = (hit - p0) @ n0
        if over > jump: hit, n = hit - n0 * (over - jump * .3), n0                 # never jumps onto what stands out in front
        return hit + unit(n + n0) * lift, unit(n + n0 * .8)
    v, f = [], []; rings, seg = 4, 12; edge = 1 + .16 * np.sin(np.arange(seg) * 2.4 + seed) + r.uniform(-.08, .08, seg)
    for i in range(rings + 1):
        for j in range(seg):
            a = 2 * math.pi * j / seg; q = i / rings; at, n = lay(math.cos(a) * q * edge[j] * .92, math.sin(a) * q * edge[j] * .92, thick * (1 - q ** 3) * 1.3 - .012 * (q == 1)); v.append(at)
    for i in range(rings):
        for j in range(seg): a, b = i * seg + j, i * seg + (j + 1) % seg; f.append((a, a + seg, b + seg, b))
    m = M(v, f); p = m.v[list(m.f[seg])]
    if np.cross(p[1] - p[0], p[2] - p[0]) @ n0 < 0: M_flip(m)
    k.add(m, mix(colors[0], colors[1], .35), 'moss2', bone, smooth=True, group=group)
    ms, cs, ns = [], [], []
    order = sorted(range(count), key=lambda i: -((i + .5) / count))
    for i in order:
        q = math.sqrt((i + .5) / count); a = i * 2.39996 + r.uniform(-.25, .25); j = edge[int(a / (2 * math.pi) * seg) % seg]
        at, n = lay(math.cos(a) * q * j, math.sin(a) * q * j, thick * 1.25 * (1 - q ** 2.5) + .012)
        side = fr[:3, 0] * math.cos(a) + fr[:3, 1] * math.sin(a); w = side * (.25 + .75 * q) + down * hang * (.35 + .65 * q) + V(*r.uniform(-.22, .22, 3)); w = w - n * (w @ n); w = unit(w) + n * (.42 - .30 * q)
        L = tuft * r.uniform(.8, 1.35) * (.85 + .4 * q); pale = np.clip(.25 + .55 * (n @ unit(V(-.3 * np.sign(at[0] or 1) * -1, .3, 1))) + r.uniform(-.22, .3), 0, 1)
        m = frond(at - unit(w) * L * .25, rot(unit(n), r.uniform(-22, 22)) @ unit(w), n, L, L * r.uniform(.50, .68), .34)
        ms.append(m); cs.append(mix(mix(colors[0], colors[1], np.clip(.10 + m.t * .95, 0, 1)), colors[2], np.clip(m.t * 1.25 - .25, 0, 1) * pale)); ns.append(np.tile(unit(n + side * .45 * q + V(0, 0, .35)), (len(m.v), 1)) + r.normal(0, .05, 3))
    for i in range(strands):
        x = (i + .5) / strands * 2 - 1 + r.uniform(-.1, .1); at, n = lay(x * .75, -.92 * math.sqrt(max(1 - (x * .75) ** 2, .1)), .03); L = tuft * r.uniform(1.4, 3.4); out = unit(n * V(1, 1, 0) + V(0, 0, .01))
        for s_ in range(4):
            z = s_ / 4; b = at + down * L * z + out * (.022 - .004 * s_)
            for d in (r.uniform(-14, 14),):
                m = frond(b, rot(out, d) @ down + out * .10, out, L * .42 * (1 - .25 * z), L * .22 * (1 - .45 * z) + .02, .1); ms.append(m)
                cs.append(mix(mix(colors[0], colors[1], np.clip(.2 + z * .5 + m.t * .4, 0, 1)), colors[2], np.clip(m.t * .8 + z * .3 - .35, 0, 1))); ns.append(np.tile(unit(out + V(0, 0, .3)), (len(m.v), 1)))
    ms = join(ms); ms.n = np.vstack(ns); ms.n /= np.linalg.norm(ms.n, axis=1)[:, None]
    k.add(ms, np.vstack(cs), 'frond', bone, smooth=50, group=group)
    return p0, n0

def fin(front, back, nu=30, nv=6, camber=.05, wave=.0):
    """A wing or fin between its front and its back edge (curves from root to tip); M.q: along to the tip, across from the front
    (0) to the back (1). Returns the mesh and the Wing (see below) for edges and veins."""
    W = Wing(front, back, nu, nv, camber); m = W.mesh(); u, v = W.uv.T
    if wave: m.v[:, 2] += wave * np.sin(u * 17 + v * 2) * v * np.sin(math.pi * u)
    return _place(m, u, v * 2 - 1), W

def bloom(k, at, way, stem, size, color='#f0808f', bone='body', heart='#f5b25c', petals=5, seed=0, face=None, leaves=1, green=('#2c6a4c', '#5fa96a'), bow=(0, 0, 0), group=None):
    """Flower with thick round petals, a bent stem and small leaves. face = where it looks to."""
    r = np.random.default_rng(seed + 5); at, w = V(at), unit(way); top = at + w * stem; f_ = unit(V(w) + V(0, 0, .5) if face is None else face); c = curve([at - w * .03, at + w * stem * .5 + V(bow) + r.uniform(-.02, .02, 3), top], 6)
    k.add(tube(c, [size * .10] * 5 + [size * .075], 5, 6), green[0], 'leaf2', bone, smooth=True, group=group)
    for i in range(leaves):
        a = r.uniform(0, 6.28); o = V(math.cos(a), math.sin(a), .55); m = plume(c[1 + i % 2], o, V(-math.cos(a), -math.sin(a), 1.2), size * r.uniform(1.0, 1.35), size * .5, 'leaf', .1, .3, 4, 2, 0); k.add(m, mix(green[0], green[1], m.t), 'leaf2', bone, smooth=50, group=group)
    fr = frame(top, f_, (.3, .2, 1)); ms = []; off = r.uniform(0, 70)
    for i in range(petals):
        d = rot('z', 360 / petals * i + off + r.uniform(-5, 5)) @ V(0, 1, .22); ms.append(plume(unit(d) * size * .10, d, (0, 0, 1), size * r.uniform(.94, 1.06), size * .88, 'petal', -.08, .05, 4, 4, .10))
    m = join(ms).at(fr); k.add(m, mix(kit._lighter(color, .80), kit._lighter(color, 1.14), np.clip(m.t * 1.4, 0, 1)), 'petal2', bone, smooth=60, group=group)
    k.add(ball((0, 0, size * .12), (size * .20, size * .20, size * .13), 1).at(fr), heart, 'petal2', bone, smooth=True, group=group)

def gemstone(k, at, way, length, radius, color='#58dfe6', bone='body', glow=.13, seed=0, pale='#c9fbf7', sides=6, tip=.30, group=None):
    """Clear crystal with bevelled edges that catch the light."""
    r = np.random.default_rng(seed + 9); w = unit(way); p = []
    for i in range(sides):
        a = 2 * math.pi * (i + r.uniform(-.13, .13)) / sides; q = r.uniform(.9, 1.08); zt = 1 - tip * r.uniform(.8, 1.15)
        for rad, z in ((.80, 0), (1.0, .35), (1.0 * r.uniform(.93, 1.0), zt)): p.append((math.cos(a) * q * rad * radius, math.sin(a) * q * rad * radius, z * length))
    p.append((radius * r.uniform(-.12, .12), radius * r.uniform(-.12, .12), length)); m = hull(p, min(radius * .10, .013)); t = np.clip(m.v[:, 2] / length, 0, 1); m = m.at(frame(at, w, (.3, 1, .2)))
    k.add(m, mix(mix(kit._lighter(color, .55), color, np.clip(t * 1.8, 0, 1)), pale, smooth(.55, 1.0, t) * .5), 'gem', bone, smooth=False, glow=glow * (.55 + .45 * t), group=group)

def eye2(k, at, out, size, lid='#5d5068', bone='eye_l', dark='#0d0c12', bulge=.74, brow=0.0, rim=1.16):
    """Large dark glossy eye that sits in the head: a thin lid around it and one soft spot of light."""
    o = unit(out); fr = frame(at, o, (0, 0, 1)); kw = dict(mirror=True)
    k.add(ring((0, 0, -size * .02), (0, 0, 1), size * 1.0, size * .15, 18, 5).at(fr), lid, 'hide', bone, smooth=True, **kw)
    k.add(orb((0, 0, 0), (size, size, size * bulge), 18, 11).at(fr), lambda v, n: mix(dark, '#3a4258', smooth(.1, -.95, ((v - V(at)) @ fr[:3, 1]) / size) * .55), 'eye', bone, **kw)
    d = unit(V(-.34, .42, .86)); q = V(d[0] * size, d[1] * size, d[2] * size * bulge)
    k.add(ball((0, 0, 0), (size * .17, size * .17, size * .05), 1).at(frame((0, 0, 0), d / V(1, 1, bulge), (0, 1, 0))).move(q * .985).at(fr), '#f6fbff', 'eye', bone, glow=.55, **kw)
    d = unit(V(.40, -.50, .80)); q = V(d[0] * size, d[1] * size, d[2] * size * bulge)
    k.add(ball((0, 0, 0), (size * .15, size * .08, size * .03), 1).at(frame((0, 0, 0), d / V(1, 1, bulge), (0, 1, 0))).move(q * .985).at(fr), '#5a6a8c', 'eye', bone, glow=.12, **kw)

def line(k, points, radius=.007, color='#4c3b4e', bone='head', sink=.35, rings=30, ends=.35):
    """Drawn line on the body (a mouth): points = rays (start, way)."""
    q = [k.on_body(a, b) for a, b in points]; n = len(q); r = [radius * (ends + (1 - ends) * math.sin(math.pi * (i + .6) / (n + .2))) for i in range(n)]
    k.add(tube([a - b * radius * sink for a, b in q], r, 5, rings), color, 'hide', bone, smooth=True)


# ---------------------------------------------------------------- pads, armour, locks (saddles of the friendly creatures)

def trunk(k, mesh):
    """Straps, on_body and drape now measure this mesh instead of all parts with fit=True."""
    k._bvh = BVHTree.FromPolygons([tuple(p) for p in mesh.v], mesh.f)

def drape(k, spot, nu=14, nv=10, lift=.010, thick=.022, soft=2):
    """Pad that lies on the body. spot(u, v) for u, v in 0..1 -> (start, way) of a ray to the body.
    Returns the mesh, its border (points, outward normals) and the function at(u, v) -> (point, normal)."""
    P, N = np.zeros((nv + 1, nu + 1, 3)), np.zeros((nv + 1, nu + 1, 3))
    for j in range(nv + 1):
        for i in range(nu + 1):
            s, w = spot(i / nu, j / nv)
            P[j, i], N[j, i] = k.on_body(s, w)
    for _ in range(soft):
        for A in (P, N):
            B = A.copy(); B[1:-1] += A[:-2] + A[2:]; B[1:-1] /= 3; A[:] = B
            B = A.copy(); B[:, 1:-1] += A[:, :-2] + A[:, 2:]; B[:, 1:-1] /= 3; A[:] = B
    N /= np.linalg.norm(N, axis=2)[:, :, None]
    P = P + N * lift
    n = nu + 1; cnt = n * (nv + 1); top = P + N * thick
    v = np.vstack([top.reshape(-1, 3), (P - N * .01).reshape(-1, 3)]); f = []
    for j in range(nv):
        for i in range(nu):
            a = j * n + i; f += [(a, a + 1, a + n + 1, a + n), (cnt + a, cnt + a + n, cnt + a + n + 1, cnt + a + 1)]
    rim = [(0, i) for i in range(nu)] + [(j, nu) for j in range(nv)] + [(nv, i) for i in range(nu, 0, -1)] + [(j, 0) for j in range(nv, 0, -1)]
    q = [j * n + i for j, i in rim]
    for a, b in zip(q, q[1:] + q[:1]): f.append((a, cnt + a, cnt + b, b))
    m = M(v, f)
    # faces must look outwards
    a, b, c = (m.v[i] for i in m.f[0][:3])
    if np.cross(b - a, c - a) @ N[0, 0] < 0: m.f = [x[::-1] for x in m.f]
    def at(u, w):
        x, y = min(u * nu, nu - 1e-6), min(w * nv, nv - 1e-6); i, j = int(x), int(y); x -= i; y -= j
        mixed = lambda A: (A[j, i] * (1 - x) + A[j, i + 1] * x) * (1 - y) + (A[j + 1, i] * (1 - x) + A[j + 1, i + 1] * x) * y
        return mixed(top), unit(mixed(N))
    return m, np.array([top[j, i] for j, i in rim]), np.array([N[j, i] for j, i in rim]), at

def trim(k, border, outs, radius=.012, color=GOLD, kind='metal', bone='skin', drop=.35, sides=5):
    """Round edge along the border of a drape."""
    p = border - outs * radius * drop
    k.add(tube(np.vstack([p, p[:1]]), radius, sides, len(p) + 1, cap=False), color, kind, bone, smooth=True)

class Wing:
    """Surface between a front and a back edge; u runs from the root to the tip, v from front to back."""
    def __init__(s, front, back, nu=26, nv=8, camber=.05):
        s.F, s.B, s.nu, s.nv, s.camber = curve(front, 101), curve(back, 101), nu, nv, camber
    def __call__(s, u, v):
        pick = lambda C: V([np.interp(u * 100, np.arange(101), C[:, i]) for i in range(3)])
        f, b = pick(s.F), pick(s.B)
        return f + (b - f) * v + V(0, 0, s.camber * 4 * v * (1 - v) * math.sin(math.pi * min(max(u, 0), 1)))
    def mesh(s):
        v = [s(i / s.nu, j / s.nv) for i in range(s.nu + 1) for j in range(s.nv + 1)]; n = s.nv + 1
        m = M(v, [(i * n + j, i * n + n + j, i * n + n + j + 1, i * n + j + 1) for i in range(s.nu) for j in range(s.nv)])
        s.uv = np.array([(i / s.nu, j / s.nv) for i in range(s.nu + 1) for j in range(s.nv + 1)])
        return m
    def vein(s, uv, r0, r1, rings=8, sides=4, flat=.6):
        c = curve([V(*q) for q in uv], rings)
        return tube([s(*q) for q in c], list(np.linspace(r0, r1, rings)), sides, rings, flat, cap=False)

def around(y, z, reach=3):
    """Ray that comes from the angle a (0 right, 90 up, 180 left) to the axis x = 0, z."""
    def ray(a, yy=None, zz=None):
        d = V(math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        return V(0, y if yy is None else yy, z if zz is None else zz) + d * reach, -d
    return ray

def inflate(m, by):
    """The mesh made fatter by `by` metres: straps then lie on top of fur and plates."""
    me = bpy.data.meshes.new('i'); me.from_pydata([tuple(p) for p in m.v], [], m.f); me.update()
    n = np.empty(len(me.vertices) * 3); me.vertex_normals.foreach_get('vector', n); bpy.data.meshes.remove(me)
    return M(m.v + n.reshape(-1, 3) * by, m.f)

LOCK = (.62, .86, .98, 1.0, .86, .50, .06)      # a lock of fur or a broad feather: wide foot, blunt point

def lock(k, at, way, up, length, width, colors, bone, kind='feather', curl=.12, dome=-.22, thick=.030, rows=4, jitter=0, shape=LOCK, twist=0, start=.0, **kw):
    """One thick lock of fur, broad feather or shingle; colors = foot, tip."""
    w = unit(way); n = unit(V(up) - w * (V(up) @ w))
    if twist: n = rot(w, twist) @ n
    m = leaf(V(at) - w * length * start, w, n, length, width, curl, dome, thick, rows, shape)
    k.add(m, mix(colors[0], colors[1], np.clip(m.t * 1.15 - .1 + jitter, 0, 1)), kind, bone, smooth=kw.pop('smooth', 55), **kw)
    return m

def orb(at, size, sides=9, rings=7, turn=None):
    """Cheap ellipsoid for berries, toes and lamps (kit's ball has 320 triangles). size = half axes."""
    z = [math.cos(math.pi * i / (rings - 1)) for i in range(rings)]
    m = tube([(0, 0, q) for q in z], [max(math.sqrt(max(1 - q * q, 0)), .02) for q in z], sides, rings)
    v = np.repeat(np.array(z), sides); r = np.sqrt(np.maximum(1 - v * v, .0004)); now = np.hypot(m.v[:, 0], m.v[:, 1])
    m.v[:, :2] *= (r / np.maximum(now, 1e-6))[:, None]; m.v[:, 2] = v
    m = m.scale(*(V(size) if np.ndim(size) else (size,) * 3))
    if turn is not None: m = m.turn(*turn)
    return m.move(at)

def hug(k, m, at, out, lift=.004, reach=.6):
    """Presses a flat leaf made in the plane at `at` across `out` onto the body: it follows every curve."""
    n = unit(out); at = V(at); h = (m.v - at) @ n; base = m.v - h[:, None] * n; o = m.copy()
    for i, b in enumerate(base):
        hit, q, _, _ = k._fit().ray_cast(Vector(tuple(b + n * reach)), Vector(tuple(-n)))
        if hit is None or (V(tuple(hit)) - b) @ n < -.30: hit, q, _, _ = k._fit().find_nearest(Vector(tuple(b)))
        o.v[i] = V(tuple(hit)) + n * (h[i] + lift)
    return o

def plates(k, cells, color='#8c7f98', nu=5, nv=4, lift=.02, thick=.018, bone='skin', edge=GOLD, radius=.010):
    """Armour plates lying on the body. Each cell is a ray function (u, v) -> (start, way)."""
    for i, c in enumerate(cells):
        m, B, O, _ = drape(k, c, nu, nv, lift + .008 * (i % 2), thick, 1)
        k.add(m, color, 'metal', bone, smooth=50); trim(k, B, O, radius, edge, bone=bone)


# ---------------------------------------------------------------- paint

BASE = dict(cell=.2, line=0, thin=.045, lip=0, tone=0, warm=.0, fade=0, relief=0, facet=0, mottle=.10, big=2.2, stroke=0, stretch=(1, 1, .2), fine=26, vein=0, veins=6, slope=1.3, tint=(1.45, 1.4, 1.4), rim=0, grain=0,
            edge=.35, width=.012, rough=.75, metal=0, sky=.14, bump=.002, ao=1, jag=0, wob=0, spec=.4)
PAINT = {
    'hide':   dict(cell=.165, line=.25, thin=.032, lip=.13, tone=.05, warm=.05, fade=.70, relief=.0012, facet=.045, mottle=.13, stroke=.04, stretch=(1, 1, 1), fine=60, edge=.15, rough=.74, sky=.18, bump=.0003),
    'smooth': dict(cell=.30, line=.10, lip=.04, tone=.035, warm=.05, fade=.75, relief=.001, facet=.030, mottle=.12, stroke=.05, stretch=(1, 1, 1), fine=55, edge=.12, rough=.70, sky=.18, bump=.0003),
    'leafscale': dict(cell=.115, line=.26, lip=.24, tone=.08, warm=.07, fade=.15, relief=.0045, facet=.12, mottle=.10, stroke=.06, stretch=(1, 1, 1), fine=60, edge=.15, rough=.76, sky=.16, jag=.045),
    'coat':   dict(mottle=.12, warm=.05, tone=.0, stroke=.20, stretch=(1, .55, .22), fine=46, bump=.0045, edge=.10, rough=.94, sky=.18, wob=.05),
    'velvet': dict(mottle=.10, warm=.05, stroke=.13, stretch=(1, .5, .4), fine=60, bump=.0016, edge=.10, rough=.90, sky=.16, wob=.018),
    'plume':  dict(mottle=.08, warm=.05, grain=.13, vein=.20, veins=0, tint=(.80, .76, .80), rim=.34, edge=.12, rough=.90, sky=.12, bump=.0015),
    'quill':  dict(mottle=.08, warm=.05, grain=.13, vein=.42, veins=0, tint=(1.28, 1.24, 1.20), rim=.30, edge=.12, rough=.84, sky=.12, bump=.001),
    'leaf2':  dict(mottle=.10, warm=.06, vein=.50, veins=5, tint=(1.45, 1.40, 1.25), rim=.42, edge=.22, width=.006, rough=.62, sky=.12, bump=.0008),
    'petal2': dict(mottle=.08, warm=.05, vein=.16, veins=0, tint=(.80, .70, .76), rim=.42, edge=.25, width=.006, rough=.66, sky=.10, bump=.0005),
    'frond':  dict(ao=.55, mottle=.14, warm=.08, vein=.22, veins=0, tint=(1.3, 1.3, 1.2), rim=.12, edge=0, rough=.92, sky=.10, bump=.001),
    'moss2':  dict(cell=.05, line=.30, tone=.16, thin=.2, relief=.008, facet=.2, mottle=.25, big=6, stroke=.2, stretch=(1, 1, 1), fine=60, edge=0, rough=.97, sky=.12),
    'slate':  dict(cell=.36, line=.16, thin=.014, lip=.10, tone=.05, warm=.06, fade=.70, relief=.0016, facet=.050, mottle=.17, big=3, stroke=.09, stretch=(1, 1, 1), fine=30, edge=1.0, width=.022, rough=.84, sky=.30, bump=.0012),
    'timber': dict(mottle=.14, warm=.07, grain=.42, edge=.80, width=.010, rough=.82, sky=.16, bump=.0045),
    'gem':    dict(cell=.16, tone=.16, facet=.10, mottle=.20, big=4, line=-.22, thin=.03, fade=.5, edge=1.3, width=.012, rough=.14, sky=.05, bump=0, ao=.35),
    'honey':  dict(cell=.17, line=-.30, thin=.030, lip=.0, tone=.12, facet=.05, mottle=.14, edge=.0, rough=.10, sky=.0, bump=0, ao=.25),
    'fin':    dict(mottle=.08, warm=.05, vein=.46, veins=7, slope=1.1, tint=(1.35, 1.28, 1.28), rim=.45, edge=0, rough=.55, sky=.05, bump=.0006, ao=.3),
    'horn2':  dict(cell=.4, tone=.03, mottle=.16, big=7, stroke=.10, stretch=(1, 1, 1), fine=30, edge=.45, width=.010, rough=.44, sky=.20, bump=.001),
    'coral2': dict(cell=.12, line=.10, lip=.10, tone=.05, fade=.4, relief=.002, facet=.05, mottle=.14, big=7, stroke=.12, stretch=(1, 1, 1), fine=42, edge=.40, width=.012, rough=.72, sky=.20),
}

def _painted(kind):
    o = dict(BASE); o.update(PAINT[kind])
    def make(name):
        mat = bpy.data.materials.new(name); mat.use_nodes = True; t = mat.node_tree; t.nodes.clear(); N = kit._Nodes(t)
        def attr(n): a = t.nodes.new('ShaderNodeAttribute'); a.attribute_name = n; return a.outputs
        col, glow = attr('Col')['Color'], attr('Col')['Alpha']; pos = N('TexCoord', out='Object')
        ramp = lambda x, a, b, lo=0.0, hi=1.0: N('MapRange', x, a, b, lo, hi, interpolation_type='SMOOTHSTEP')
        times = lambda x, a: N.m('MULTIPLY', x, a); plus = lambda x, a: N.m('ADD', x, a); around1 = lambda x, a: plus(1 - a, times(x, 2 * a))  # noise 0..1 -> 1 +- a
        cell = o['cell']; wob = N('TexNoise', pos, Scale=1.1 / cell, Detail=1.0, out='Color')
        warped = N.v('ADD', pos, N.v('MULTIPLY', N.v('SUBTRACT', wob, (.5, .5, .5)), (cell * .40,) * 3))
        vor = N('TexVoronoi', warped, Scale=1 / cell, Randomness=.85).node; rnd = N('SeparateColor', vor.outputs['Color']).node.outputs
        edge_d = N('TexVoronoi', warped, Scale=1 / cell, Randomness=.85, feature='DISTANCE_TO_EDGE')
        mottle = N('TexNoise', pos, Scale=float(o['big']), Detail=3.0, Roughness=.6, out=0)
        tex = N.v('MULTIPLY', pos, o['stretch']); fine = ramp(N('TexNoise', tex, Scale=float(o['fine']), Detail=2.0, Roughness=.65, out=0), .30, .70)
        L = N('SeparateColor', attr('Leaf')['Color']).node.outputs; chance = attr('Leaf')['Alpha']; along_, across, strong = L[0], N.m('ABSOLUTE', N.m('SUBTRACT', times(L[1], 2.0), 1.0)), L[2]
        # the second colour, with a sharp border
        c2, m2 = attr('Col2'), N.m('SUBTRACT', attr('Mask')['Fac'], 10.0)
        if o['jag']: m2 = plus(m2, times(N.m('SUBTRACT', rnd[1], .5), 2 * o['jag']))
        if o['wob']: m2 = plus(m2, times(N.m('SUBTRACT', N('TexNoise', tex, Scale=o['fine'] * .30, Detail=2.0, out=0), .5), 2 * o['wob']))
        soft = N.m('MAXIMUM', c2['Alpha'], .001); col = N.lerp(col, c2['Color'], ramp(N.m('DIVIDE', m2, soft), -1.0, 1.0))
        # broad brush: light and dark, warm and cool
        k = around1(mottle, o['mottle']); k = N.m('MULTIPLY', k, around1(rnd[0], o['tone'])) if o['tone'] else k
        if o['stroke']: k = N.m('MULTIPLY', k, around1(fine, o['stroke']))
        h = times(fine, o['bump'])
        if o['line'] or o['lip'] or o['relief']:
            shown = plus(1 - o['fade'], times(ramp(N('TexNoise', pos, Scale=.55 / cell, Detail=1.0, out=0), .40, .58), o['fade'])) if o['fade'] else 1.0
            inside = ramp(edge_d, 0.0, o['thin']); crease = times(N.m('SUBTRACT', 1.0, inside), shown)
            k = N.m('MULTIPLY', k, N.m('SUBTRACT', 1.0, times(crease, o['line'])))
            if o['lip']: k = N.m('MULTIPLY', k, plus(1.0, times(times(N.m('MULTIPLY', inside, ramp(edge_d, o['thin'], o['thin'] * 3.5, 1.0, 0.0)), shown), o['lip'])))
            h = N.m('SUBTRACT', h, times(crease, o['relief']))
        if o['facet']:
            slope = N.v('DOT_PRODUCT', N.v('SUBTRACT', warped, vor.outputs['Position']), N.v('SUBTRACT', vor.outputs['Color'], (.5, .5, .5)), out='Value'); h = plus(h, times(slope, o['facet']))
        if o['grain']: # runs along each part
            at = N('CombineXYZ', times(along_, 2.2), times(L[1], 6.5 if o['grain'] > .4 else 11.0), times(chance, 40.0)); g = N('TexNoise', at, Scale=1.6, Detail=5.0, Roughness=.62, Distortion=.35, out=0); g2 = ramp(g, .32, .68)
            k = N.m('MULTIPLY', k, plus(1.0, times(N.m('MULTIPLY', N.m('SUBTRACT', g2, .55), strong), 1.1 * o['grain']))); h = plus(h, times(N.m('MULTIPLY', g2, strong), o['bump'] * 1.6))
            if o['grain'] > .4: crack = ramp(N.m('ABSOLUTE', N.m('SUBTRACT', N('TexNoise', at, Scale=.55, Detail=3.0, Distortion=.6, out=0), .5)), .0, .022); k = N.m('MULTIPLY', k, plus(.62, times(crack, .38))); h = plus(h, times(crack, .004))
        col = N.tint(col, k)
        if o['warm']:
            w = N.m('SUBTRACT', N('TexNoise', N.v('ADD', pos, (7.3, 3.1, 5.7)), Scale=o['big'] * 1.7, Detail=2.0, out=0), .5); a = o['warm'] * 3.2; col = N.v('MULTIPLY', col, N('CombineXYZ', plus(1.0, times(w, a)), 1.0, plus(1.0, times(w, -a))))
        if o['vein']:
            v = ramp(across, 0.0, .085, 1.0, 0.0); v = N.m('MULTIPLY', v, ramp(along_, .72, 1.0, 1.0, .25))
            if o['veins']:
                q = N.m('SUBTRACT', times(along_, float(o['veins'])), times(N.m('POWER', N.m('MAXIMUM', across, .001), 1.25), o['slope'])); q = N.m('ABSOLUTE', N.m('SUBTRACT', N.m('FRACT', plus(q, 8.0)), .5))
                v = N.m('MAXIMUM', v, times(N.m('MULTIPLY', ramp(q, 0.0, .085, 1.0, 0.0), ramp(across, .55, .98, 1.0, 0.0)), .75))
            v = N.m('MULTIPLY', v, strong); col = N.lerp(col, N.v('MULTIPLY', col, o['tint']), times(v, o['vein'] * 1.6)); h = N.m('SUBTRACT', h, times(v, .0012))
        if o['rim']:
            r = N.m('MULTIPLY', N.m('MAXIMUM', ramp(across, .78, .98), ramp(along_, .90, 1.0)), strong); col = N.lerp(col, N.v('ADD', N.v('MULTIPLY', col, (1.32, 1.27, 1.24)), (.035, .028, .028)), times(r, o['rim'] * 1.5))
        geo = N('NewGeometry').node; ao = N('AmbientOcclusion', samples=8, Distance=.40, out='AO')
        if o.get('lay'): ao = N.m('MAXIMUM', ao, times(ramp(ao, .02, .14, 1.0, 0.0), o['lay'])) # skin under a lock keeps its colour: it shows when a limb moves
        if o['ao']:
            open_ = plus(1 - o['ao'], times(N('MapRange', ao, .15, .92, 0.0, 1.0), o['ao'])); col = N.lerp(N.v('MULTIPLY', col, (.50, .42, .55)), col, open_)
        if o['sky']: # light from above, a cool shade below
            z = N('SeparateXYZ', geo.outputs['Normal'], out=2); s_ = plus(.5, times(z, .5)); col = N.v('MULTIPLY', col, N('CombineXYZ', plus(1 - o['sky'], times(s_, o['sky'] * 1.75)), plus(1 - o['sky'] * 1.1, times(s_, o['sky'] * 1.75)), plus(1 - o['sky'] * .8, times(s_, o['sky'] * 1.25))))
        if o['edge']:
            bev = N('Bevel', o['width'], samples=6); turned = N.m('SUBTRACT', 1.0, N.v('DOT_PRODUCT', bev, geo.outputs['Normal'], out='Value'))
            e = N.m('MULTIPLY', N.m('MULTIPLY', turned, 5.0, clamp=True), times(N('MapRange', ao, .35, .8, 0.0, 1.0), o['edge'])); col = N.lerp(col, N.v('ADD', N.v('MULTIPLY', col, (1.55, 1.42, 1.40)), (.05, .035, .035)), e)
        bump = N('Bump', Strength=1.0, Distance=1.0, Height=h); rough = plus(o['rough'] - .06, times(mottle, .12))
        orm = N('CombineXYZ', N.m('MAXIMUM', ao, 1 - o['ao']) if o['ao'] < 1 else ao, rough, o['metal'])
        emit = t.nodes.new('ShaderNodeEmission'); emit.name = 'OUT_EMIT'; bsdf = t.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.name = 'OUT_BSDF'; J = bsdf.inputs
        for a, b in ((bump, 'Normal'), (col, 'Base Color'), (rough, 'Roughness'), (col, 'Emission Color'), (times(glow, 1.6), 'Emission Strength')): t.links.new(a, J[b])
        J['Metallic'].default_value = o['metal']; J['Specular IOR Level'].default_value = o['spec']
        end = t.nodes.new('ShaderNodeOutputMaterial'); end.name = 'OUT'; t.links.new(bsdf.outputs[0], end.inputs[0])
        for tag, sock in (('albedo', col), ('orm', orm), ('glow', N('CombineXYZ', glow, glow, glow))): r = t.nodes.new('NodeReroute'); r.name = 'PASS_' + tag; t.links.new(sock, r.inputs[0])
        t.nodes.new('ShaderNodeTexImage').name = 'TARGET'
        return mat
    return make
for _k in PAINT: kit.PAINTED[_k] = _painted(_k)


# ---------------------------------------------------------------- pictures like those of the field guide

def portrait(path, k, objects, shown, angle=0, samples=20):
    """The creature as in the field guide: k.guide = dict(turn, high, at (middle of the picture), wide (metres), lens)."""
    g = dict(size=(720, 598), turn=40, high=9, at=(0, 0, 1), wide=3.6, lens=85); g.update(getattr(k, 'guide', {}))
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = samples; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.cycles.diffuse_bounces = 2; sc.view_settings.view_transform = 'Standard'
    if 'GuideCam' not in bpy.data.objects:
        cam = bpy.data.objects.new('GuideCam', bpy.data.cameras.new('g')); sc.collection.objects.link(cam)
        for name, energy, size_, colr in (('GuideSun', 2.7, .12, (1, .93, .82)), ('GuideRim', 1.3, .3, (1, .86, .80))):
            l = bpy.data.objects.new(name, bpy.data.lights.new(name, 'SUN')); sc.collection.objects.link(l); l.data.energy, l.data.angle, l.data.color = energy, size_, colr
        w = bpy.data.worlds.new('g'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.60, .66, .62, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 1.05; bpy.data.worlds['g'].name = 'Guide'
        bpy.ops.mesh.primitive_circle_add(vertices=48, radius=1, fill_type='NGON'); f = bpy.context.object; f.name = 'GuideFloor'; m = bpy.data.materials.new('gf'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (.05, .20, .14, 1); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 1; f.data.materials.append(m)
    sc.world = bpy.data.worlds['Guide']; cam = sc.camera = bpy.data.objects['GuideCam']; cam.data.lens = g['lens']; sc.render.film_transparent = True
    sign = -1 if k.view == 'left' else 1; a = math.radians(g['turn'] + angle); e = math.radians(g['high']); d = V(sign * math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)); far = g['wide'] * g['lens'] / 36
    cam.location = tuple(V(g['at']) + d * far); cam.rotation_euler = Vector(tuple(-d)).to_track_quat('-Z', 'Y').to_euler()
    left = np.cross(V(0, 0, 1), d); bpy.data.objects['GuideSun'].rotation_euler = Vector(tuple(-unit(d * .95 - left * .70 + V(0, 0, .95)))).to_track_quat('-Z', 'Y').to_euler(); bpy.data.objects['GuideRim'].rotation_euler = Vector(tuple(-unit(-d * .9 + left * .5 + V(0, 0, .8)))).to_track_quat('-Z', 'Y').to_euler()
    f = bpy.data.objects['GuideFloor']; f.scale = (g['wide'] * .42,) * 3; f.location = (0, 0, g.get('floor', 0)); f.hide_render = False
    for n in ('ShotFloor', 'Sun'):
        if n in bpy.data.objects: bpy.data.objects[n].hide_render = True
    for name, ob in objects.items():
        ob.hide_render = name not in shown
        if name.startswith('membrane'): # as see-through as in the game (solid in rig.gd)
            for m in ob.data.materials: m.node_tree.nodes['OUT_BSDF'].inputs['Alpha'].default_value = .34 if 'clear' in name else .74
    big = float(os.environ.get('GUIDE_SCALE', 1)); sc.render.resolution_x, sc.render.resolution_y = (round(x * big) for x in g['size']); sc.render.filepath = path; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; bpy.ops.render.render(write_still=True)
    for ob in objects.values(): ob.hide_render = False
