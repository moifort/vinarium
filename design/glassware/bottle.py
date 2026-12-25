# Path-traced bottles (Blender Cycles). python bottle.py <spec.json> <out dir> <px tall> <samples> [names...]
# Units: 1 = 100 mm. The axis of the bottle is z, the foot stands at 0, the camera looks along +y.
import bpy, sys, json, math, os, shutil
import numpy as np
from mathutils import Vector
U = .01
spec = json.load(open(sys.argv[1])); OUT = sys.argv[2]; PX = int(sys.argv[3]); SPP = int(sys.argv[4]); NAMES = sys.argv[5:] or list(spec['b'])
PASSES = os.environ.get('PASSES', 'R,T').split(',')
os.makedirs(OUT, exist_ok=True)
lin = lambda h: [(c/12.92 if c <= .04045 else ((c+.055)/1.055)**2.4) for c in (int(h[i:i+2], 16)/255 for i in (1, 3, 5))]
ss = lambda a, b, v: (lambda t: t*t*(3-2*t))(np.clip((v-a)/(b-a), 0, 1))

def pchip(p):
    x = np.array([a for a, _ in p], float); y = np.array([b for _, b in p], float); h = np.diff(x); h[h == 0] = 1e-6; d = np.diff(y)/h
    m = np.zeros(len(x)); m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x)-1):
        m[i] = 0 if d[i-1]*d[i] <= 0 else 3*(h[i-1]+h[i])/((2*h[i]+h[i-1])/d[i-1]+(h[i]+2*h[i-1])/d[i])
    def f(q):
        q = np.asarray(q, float); i = np.clip(np.searchsorted(x, q, 'right')-1, 0, len(h)-1); t = np.clip((q-x[i])/h[i], 0, 1); t2, t3 = t*t, t*t*t
        return (2*t3-3*t2+1)*y[i]+(t3-2*t2+t)*h[i]*m[i]+(3*t2-2*t3)*y[i+1]+(t3-t2)*h[i]*m[i+1]
    return f
def gauss(a, s):
    n = int(s*3)+1; k = np.exp(-.5*(np.arange(-n, n+1)/s)**2); k /= k.sum(); return np.convolve(np.pad(a, n, 'edge'), k, 'valid')

# ---------------------------------------------------------------- meshes
SEG = 288
def ring(r, sec, seg=SEG):
    """cross-section at radius r: round, flask or square"""
    a = np.linspace(0, 2*math.pi, seg, endpoint=False); rn, rm, flat, corner = sec
    k = float(ss(rn*1.15, rm*.93, r)) if rm > rn else 0
    if corner < 1:
        q = r*(1-k*(1-corner)); s = r-q; per = 8*s+2*math.pi*q; pts = []
        for t in np.linspace(0, per, seg, endpoint=False):
            t = (t+s) % per
            for c in range(4):
                L = 2*s+math.pi/2*q
                if t < L or c == 3:
                    if t < 2*s: x, y = r, -s+t
                    else: b = (t-2*s)/max(q, 1e-9); x, y = s+q*math.cos(b), s+q*math.sin(b)
                    ca, sa = math.cos(c*math.pi/2), math.sin(c*math.pi/2); pts.append((x*ca-y*sa, x*sa+y*ca)); break
                t -= L
        return np.array(pts)
    d = rn+(r-rn)*flat if r > rn else r
    d = r*(1-k)+k*r*flat if flat < 1 else r
    return np.stack([r*np.cos(a), d*np.sin(a)], 1)
def lathe(name, prof, mat, sec=(1, 1, 1, 1), flip=False, wob=None):
    """prof: [(r, z)] in mm, from the top down on the outside: normals look outward"""
    V, F, n = [], [], len(prof)
    for r, z in prof:
        P = ring(max(r, 1e-4), sec)
        if wob is not None: P = P*(1+wob(np.arctan2(P[:, 1], P[:, 0]), z)[:, None])
        V.append(np.column_stack([P*U, np.full(len(P), z*U)]))
    V = np.concatenate(V); i = np.arange(n-1)[:, None]*SEG; j = np.arange(SEG)[None]; k = (j+1) % SEG
    q = np.stack([i+j, i+SEG+j, i+SEG+k, i+k], -1).reshape(-1, 4)
    if flip: q = q[:, ::-1]
    me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], q.tolist()); me.polygons.foreach_set('use_smooth', [True]*len(me.polygons)); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); o.data.materials.append(mat); return o

# ---------------------------------------------------------------- materials
class N:
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree; s.t.nodes.clear()
    def __call__(s, kind, inp={}, **a):
        n = s.t.nodes.new('ShaderNode'+kind)
        for k, v in a.items(): setattr(n, k, v)
        for k, v in inp.items():
            i = n.inputs[k]
            if isinstance(v, bpy.types.NodeSocket): s.t.links.new(v, i)
            else: i.default_value = v
        return n
    def out(s, x): o = s('OutputMaterial'); s.t.links.new(x, o.inputs[0]); return s.m
def noise_bump(n, scale, dist, stretch=(1, 1, 1), detail=2, strength=1, normal=None):
    c = n('TexCoord').outputs['Object']; m = n('Mapping', {'Vector': c, 'Scale': stretch}).outputs[0]
    f = n('TexNoise', {'Vector': m, 'Scale': scale, 'Detail': detail}).outputs[0]
    d = {'Height': f, 'Distance': dist, 'Strength': strength}
    if normal: d['Normal'] = normal
    return n('Bump', d).outputs[0]
def absorb(n, sig):
    """what is left of the light after the way it just made in a body that absorbs `sig` per mm"""
    L = n('LightPath').outputs['Ray Length']; c = []
    for s in sig:
        a = n('Math', {0: L, 1: -s/U}, operation='MULTIPLY').outputs[0]; c.append(n('Math', {0: a}, operation='EXPONENT').outputs[0])
    return n('CombineColor', {0: c[0], 1: c[1], 2: c[2]}).outputs[0]
def face(name, ior, front, back, hand=None):
    """an interface between two bodies: ior seen from the front, absorption of the body in front of it and behind it"""
    n = N(name); W = (1, 1, 1, 1); g = n('NewGeometry').outputs['Backfacing']
    cf = absorb(n, front) if front else W; cb = absorb(n, back) if back else W
    mixn = n('Mix', {'Factor': g}, data_type='RGBA'); A = [i for i in mixn.inputs if i.type == 'RGBA']
    for i, v in zip(A, (cf, cb)):
        if isinstance(v, tuple): i.default_value = v
        else: n.t.links.new(v, i)
    col = [o for o in mixn.outputs if o.type == 'RGBA'][0]; d = {'Color': col, 'Roughness': 0, 'IOR': ior}
    if hand: d['Normal'] = hand(n)
    return n.out(n('BsdfGlass', d).outputs[0])
def metal(name, col, m=.6, rough=.28, crumple=1, band=None, H=0):
    """a foil capsule: lacquered tin, pressed on the neck by hand"""
    n = N(name); c = (*lin(col), 1); base = c
    if band:
        z = n('SeparateXYZ', {0: n('TexCoord').outputs['Object']}).outputs[2]; lo, hi = (H-band[0])*U, (H-band[1])*U
        a = n('Math', {0: z, 1: lo}, operation='GREATER_THAN').outputs[0]; b = n('Math', {0: z, 1: hi}, operation='LESS_THAN').outputs[0]; k = n('Math', {0: a, 1: b}, operation='MULTIPLY').outputs[0]
        x = n('Mix', {'Factor': k}, data_type='RGBA'); A = [i for i in x.inputs if i.type == 'RGBA']; A[0].default_value = c; A[1].default_value = (*lin(band[2]), 1); base = [o for o in x.outputs if o.type == 'RGBA'][0]
    b1 = noise_bump(n, 5, .0035*crumple, (1, 1, .28), 3); b2 = noise_bump(n, 26, .0006*crumple, (1, 1, .5), 2, normal=b1); b3 = noise_bump(n, 900, .00006, detail=0, normal=b2)
    return n.out(n('BsdfPrincipled', {'Base Color': base, 'Metallic': m, 'Roughness': rough, 'Coat Weight': .35, 'Coat Roughness': .12, 'Normal': b3}).outputs[0])
def wood(name, col):
    n = N(name); c = n('TexCoord').outputs['Object']; m = n('Mapping', {'Vector': c, 'Scale': (9, 9, .9), 'Rotation': (0, .06, 0)}).outputs[0]
    f = n('TexNoise', {'Vector': m, 'Scale': 6, 'Detail': 8, 'Roughness': .62, 'Distortion': .6}).outputs[0]; r = n('ValToRGB', {0: f}); e = r.color_ramp.elements; L = np.array(lin(col))
    e[0].position = .32; e[0].color = (*(L*.38), 1); e[1].position = .68; e[1].color = (*np.minimum(1, L*1.45), 1)
    return n.out(n('BsdfPrincipled', {'Base Color': r.outputs[0], 'Roughness': .46, 'Normal': n('Bump', {'Height': f, 'Distance': .003, 'Strength': .6}).outputs[0]}).outputs[0])
def cork(name):
    n = N(name); c = n('TexCoord').outputs['Object']; f = n('TexNoise', {'Vector': c, 'Scale': 22, 'Detail': 6, 'Roughness': .7}).outputs[0]
    v = n('TexVoronoi', {'Vector': n('Mapping', {'Vector': c, 'Scale': (1, 1, 2.2)}).outputs[0], 'Scale': 34}).outputs[0]; r = n('ValToRGB', {0: f}); e = r.color_ramp.elements
    e[0].position = .3; e[0].color = (*lin('#8d6238'), 1); e[1].position = .62; e[1].color = (*lin('#dcb483'), 1)
    p = n('ValToRGB', {0: v}); q = p.color_ramp.elements; q[0].position = .10; q[0].color = (.25, .25, .25, 1); q[1].position = .22; q[1].color = (1, 1, 1, 1)
    x = n('Mix', {'Factor': 1.}, data_type='RGBA', blend_type='MULTIPLY'); A = [i for i in x.inputs if i.type == 'RGBA']; n.t.links.new(r.outputs[0], A[0]); n.t.links.new(p.outputs[0], A[1])
    return n.out(n('BsdfPrincipled', {'Base Color': [o for o in x.outputs if o.type == 'RGBA'][0], 'Roughness': .8, 'Normal': n('Bump', {'Height': p.outputs[0], 'Distance': .004}).outputs[0]}).outputs[0])

# ---------------------------------------------------------------- the bottle
def build(b, shell=None):
    S = spec['shapes'][b['shape']]; H = S['H']; f = pchip(S['p']); wall = b.get('wall') or 3.2; punt = b.get('punt'); punt = 22 if punt is None else punt; base = b.get('base') or 5; level = b.get('level', 60)
    beer = b['cap']['kind'] == 'crown'
    if beer: punt = 7
    flat, corner = b.get('flat') or 1, b.get('corner') or 1; y = np.arange(0, H+.01, .25); r = f(y); rm = r.max(); rn = float(r[(y > 20) & (y < 40)].min()); sec = (rn, rm, flat, corner); rc = r[-1]
    sq = corner < 1 or flat < 1
    # outside: lip, body, heel, then the push-up
    lip = [(rn*.62, H-1.2), (rn*.66, H-.35), (rn*.74, H)] ; lip = [(9.6, H-1.4), (9.9, H-.5), (10.6, H-.05)]
    outer = [(R, H-Y) for R, Y in zip(gauss(r, 1.6), y)]; outer = [p for p in outer if p[1] > .9]
    rt = rc*.985; heel = [(rc*1.0, .35), (rt, .08), (rt-1.2, 0), (rt-2.6, .25)]
    rp = rt-3.4; up = max(punt, 1.8); t = np.linspace(0, 1, 60); dome = [(rp*math.cos(a*math.pi/2)**(.8 if punt > 14 else .6), .6+up*(math.sin(a*math.pi/2)**(1.25 if punt > 14 else 1))) for a in t]
    out = lip+outer+heel+dome
    # inside: the bore, the body at `wall` from the outside, a thick heel, the floor over the push-up
    bore = 9.3 if rn > 12 else rn-3.2; w = wall*(1.25 if sq else 1); env = np.array([min(r[max(0, i-22):i+23]) for i in range(len(r))]); ye = max(48, y[np.argmax(r > rn*1.3)]-2)
    k = ss(min(22, ye-26), ye, y); ri = gauss((1-k)*bore+k*np.maximum(env-w, bore), 9); ri = np.minimum(ri, np.maximum(r-1.6, bore*.98))
    fl = base+.8; rb = ri[y < H-fl-9][-1]; ins = [(R, H-Y) for R, Y in zip(ri, y) if H-Y > fl+9]
    curve = [(rb-(1-math.cos(a))*9*1.0, fl+9*(1-math.sin(a))) for a in np.linspace(0, math.pi/2, 24)][1:]
    q = rb-9; floor = [(q*math.cos(a*math.pi/2)**.8, fl+(up+.4)*(math.sin(a*math.pi/2)**1.35)) for a in t]
    inner = [(9.6, H-1.4)]+ins+curve+floor
    inner = [p for i, p in enumerate(inner) if i == 0 or p != inner[i-1]]
    zl = H-level; above = [p for p in inner if p[1] > zl+1.6]; below = [p for p in inner if p[1] <= zl+1.6]; rl = below[0][0]; below = [(rl, zl+1.6)]+below[1:]; above = above+[(rl, zl+1.6)]
    if shell: lathe('shell', [(R+.12, Z) for R, Z in outer], shell, sec); return H, rm, sec, f
    g, l = b['glass'], b['liquid']
    hand = lambda n: noise_bump(n, 2.2, .0042, (1, 1, .45), 2, normal=noise_bump(n, 9, .00035, (1, 1, .6), 1))
    soft = lambda n: noise_bump(n, 2.6, .010, (1, 1, .5), 2)
    objs = [lathe('glass', out, face('glass', 1.52, None, g, hand), sec), lathe('neck', above, face('air', 1.52, None, g, soft), sec, flip=True), lathe('wet', below, face('wet', 1.52/1.36, l, g, soft), sec, flip=True)]
    d = np.linspace(0, 1, 40); objs.append(lathe('level', [(rl*(1-k)+.0, zl+1.6*math.exp(-k*rl/1.1)) for k in d][::-1], face('level', 1.36, None, l), sec))
    close(b['cap'], f, H, rn); return H, rm, sec, f
def close(c, f, H, rn):
    k = c['kind']; Z = lambda y: H-y
    if k == 'foil':
        h = c['h']; y = np.arange(0, h, .25); r = gauss(f(np.maximum(y, .8)), 1.4)+.3
        dents = sum((.38*np.exp(-((y-q)/.55)**2)) for q in c.get('rings', [])); r = r-dents+.18*np.exp(-((y-h+.5)/.35)**2)
        top = [(1e-3, Z(-.55)), (r[0]-3.2, Z(-.55)), (r[0]-1.5, Z(-.5)), (r[0]-.6, Z(-.25)), (r[0]-.12, Z(.25))]
        cr = c.get('crumple', .6); rs = np.random.RandomState(3); ph = rs.rand(12)*6.28
        def wob(a, z):  # the folds of a pressed foil, longer than wide
            v = sum(np.sin(a*n+ph[n % 12]+z*.045*((n % 3)-1)) for n in (5, 7, 11, 16))/4; return .0045*cr*v*float(ss(3, 18, Z(z)))
        m = metal('foil', c['col'], c.get('metal', .45), (c.get('rough') or 13)/46, cr, c.get('band') and [h-(h-c['band'][0]), h-(h-c['band'][1]), c['band'][2]], H)
        if c.get('band'): m = metal('foil', c['col'], c.get('metal', .45), .28, cr, [h-c['band'][1], h-c['band'][0], c['band'][2]], H)
        return lathe('foil', top+[(R, Z(Y)) for R, Y in zip(r, y)]+[(r[-1]-.25, Z(h+.02)), (r[-1]-.6, Z(h-.3))], m, (rn, rn*9, 1, 1), wob=wob)
    if k == 'crown':
        n = float(f(3)); prof = pchip([[-3.4, .02], [-3.35, n*.5], [-3.0, n*.82], [-2.1, n+.1], [-.4, n+.75], [2.2, n+1.3], [3.3, n+1.75]]); y = np.concatenate([np.linspace(-3.4, -3.3, 10), np.linspace(-3.3, 3.3, 90)])
        wob = lambda a, z: .036*float(ss(-1.6, 2.6, Z(z)))*(np.abs(np.cos(a*10.5))**.75-.45)
        return lathe('crown', [(float(prof(Y)), Z(Y)) for Y in y]+[(n+1.3, Z(3.2))], metal('crown', c['col'], .85, .2, .12), (rn, rn*9, 1, 1), wob=wob)
    if k == 'cap':
        z, n = c['h'], float(f(3)); w = c.get('wide') or .9; y = np.arange(-1.5, z, .2); r = np.where(y < -.6, n+w-.9+.9*np.sqrt(np.maximum(0, 1-(1-(y+1.5)/.9)**2)), np.maximum(n, f(np.maximum(y, 0)))+w); r = gauss(r, 1.2)
        for q in c.get('rings') or [z-4]: r = r-.4*np.exp(-((y-q)/.35)**2)
        return lathe('cap', [(1e-3, Z(-1.55))]+[(R, Z(Y)) for R, Y in zip(r, y)]+[(r[-1]-.8, Z(z))], metal('cap', c['col'], c.get('metal', .35), .2, .05, c.get('band') and [z-c['band'][1]-.0, z-c['band'][0], c['band'][2]], H), (rn, rn*9, 1, 1))
    if k == 'stopper':
        n = float(f(2)); w = n+c.get('wide', 3.2); h = c.get('h', 15); lathe('plug', [(1e-3, Z(-1.6)), (9.15, Z(-1.6)), (9.2, Z(0)), (9.1, Z(19)), (8.6, Z(20.2)), (1e-3, Z(20.3))], cork('plug'), (rn, rn*9, 1, 1))
        e = np.linspace(0, math.pi/2, 10); p = [(1e-3, Z(-h-1.6))]+[(w-1.8+1.8*math.sin(a), Z(-h-1.6+1.8*(1-math.cos(a)))) for a in e]+[(w, Z(-3)), (w-.25, Z(-2)), (w-1, Z(-1.62)), (1e-3, Z(-1.6))]
        return lathe('stopper', p, wood('stopper', c['col']), (rn, rn*9, 1, 1))
    if k == 'cage':
        n = float(f(3)); m = cork('cork'); lathe('cork', [(1e-3, Z(-19)), (n-2.6, Z(-19)), (n-.8, Z(-18.2)), (n+1.2, Z(-14)), (n+1.6, Z(-9)), (n-.4, Z(-3.2)), (n-3.4, Z(-.3)), (9.2, Z(.2)), (9.1, Z(24)), (1e-3, Z(24.2))], m, (rn, rn*9, 1, 1))
        lathe('plate', [(1e-3, Z(-20.6)), (n-5.5, Z(-20.6)), (n-3.8, Z(-20.2)), (n-1.6, Z(-19.6)), (n-1, Z(-18.8)), (n-1.3, Z(-18.7))], metal('plate', c['col'], .8, .2, .1), (rn, rn*9, 1, 1)); w = metal('wire', '#b9a271', 1, .25, 0)
        def wire(pts, t=.5, closed=False):
            cu = bpy.data.curves.new('wire', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = t*U; cu.bevel_resolution = 5; s = cu.splines.new('POLY'); s.points.add(len(pts)-1); s.use_cyclic_u = closed
            for q, p in zip(s.points, pts): q.co = (p[0]*U, p[1]*U, p[2]*U, 1)
            o = bpy.data.objects.new('wire', cu); bpy.context.collection.objects.link(o); cu.materials.append(w)
        rr = pchip([[-19, n-.6], [-15, n+1.9], [-9, n+2.4], [-3, n+1.0], [0, n+.6], [4, n+2.6], [9, n+1.4]])
        for a in (.62, 2.2, 3.76, 5.33):
            for tw in (0, 1): wire([((float(rr(Y))+.35*math.cos(Y*1.6+tw*math.pi))*math.cos(a+.035*math.sin(Y*1.6+tw*math.pi)), (float(rr(Y))+.35*math.cos(Y*1.6+tw*math.pi))*math.sin(a+.035*math.sin(Y*1.6+tw*math.pi)), Z(Y)) for Y in np.linspace(-18.8, 8.6, 90)], .38)
        for Y, R in ((9, n+1.3), (-18.9, n-1.0)): wire([(R*math.cos(a), R*math.sin(a), Z(Y)+.25*math.sin(3*a)) for a in np.linspace(0, 2*math.pi, 120, endpoint=False)], .45, True)
        wire([(1.7*math.cos(a)+3, -n-2.4-.5*math.sin(a), Z(12)+3.2*math.sin(a)) for a in np.linspace(0, 2*math.pi, 60, endpoint=False)], .42, True)

# ---------------------------------------------------------------- the studio
def area(name, az, el, dist, w, h, power, at, falloff=None, col=(1, 1, 1)):
    """a softbox seen from the bottle at azimuth az (0 = the camera, 90 = right), brighter in its middle"""
    a, e = math.radians(az), math.radians(el); p = at+Vector((math.sin(a)*math.cos(e), -math.cos(a)*math.cos(e), math.sin(e)))*dist
    me = bpy.data.meshes.new(name); me.from_pydata([(-w/2, -h/2, 0), (w/2, -h/2, 0), (w/2, h/2, 0), (-w/2, h/2, 0)], [], [(0, 1, 2, 3)]); uv = me.uv_layers.new(); [setattr(uv.data[i], 'uv', c) for i, c in enumerate([(0, 0), (1, 0), (1, 1), (0, 1)])]
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); o.location = p; o.rotation_euler = (at-p).to_track_quat('Z', 'Y').to_euler(); o.visible_camera = False
    n = N(name); s = n('SeparateXYZ', {0: n('UVMap').outputs[0]}); fx, fy = falloff or (.12, .1)
    def edge(v, f, lo=0.):
        a = n('MapRange', {0: v, 1: 0., 2: f, 3: lo, 4: 1.}, interpolation_type='SMOOTHSTEP').outputs[0]; b = n('MapRange', {0: v, 1: 1., 2: 1-f, 3: lo, 4: 1.}, interpolation_type='SMOOTHSTEP').outputs[0]; return n('Math', {0: a, 1: b}, operation='MULTIPLY').outputs[0]
    k = n('Math', {0: edge(s.outputs[0], fx), 1: edge(s.outputs[1], fy)}, operation='MULTIPLY').outputs[0]
    front = n('Math', {0: 1., 1: n('NewGeometry').outputs['Backfacing']}, operation='SUBTRACT').outputs[0]
    st = n('Math', {0: n('Math', {0: k, 1: power}, operation='MULTIPLY').outputs[0], 1: front}, operation='MULTIPLY').outputs[0]
    o.data.materials.append(n.out(n('Emission', {'Color': (*col, 1), 'Strength': st}).outputs[0])); return o
def studio(H, kind):
    at = Vector((0, 0, H*U*.5)); sc = bpy.context.scene; w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; t = w.node_tree; t.nodes.clear(); o = t.nodes.new('ShaderNodeOutputWorld'); bg = t.nodes.new('ShaderNodeBackground'); t.links.new(bg.outputs[0], o.inputs[0])
    if kind == 'T':  # only what comes through: the lit paper behind the bottle
        bg.inputs[1].default_value = 0; area('back', 180, 6, 9, 15, 12.5, 1.12, at, (.44, .42)); return
    env = t.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load(os.path.join(bpy.utils.resource_path('LOCAL'), 'datafiles/studiolights/world/interior.exr')); mp = t.nodes.new('ShaderNodeMapping'); tc = t.nodes.new('ShaderNodeTexCoord'); mp.inputs['Rotation'].default_value[2] = math.radians(float(os.environ.get('ENVROT', 200)))
    t.links.new(tc.outputs['Generated'], mp.inputs[0]); t.links.new(mp.outputs[0], env.inputs[0]); t.links.new(env.outputs[0], bg.inputs[0]); lp = t.nodes.new('ShaderNodeLightPath'); mr = t.nodes.new('ShaderNodeMapRange'); e = float(os.environ.get('ENV', .16)); mr.inputs[3].default_value = e; mr.inputs[4].default_value = e*.12  # the room is mirrored, hardly seen through
    t.links.new(lp.outputs['Is Transmission Ray'], mr.inputs[0]); t.links.new(mr.outputs[0], bg.inputs[1])
    area('key', -62, 8, 7, 3.0, 9.5, 11, at, (.45, .16)); area('rim', 78, 4, 7, 1.7, 9, 9, at, (.4, .16)); area('fill', 22, 30, 11, 4, 4, 1.0, at, (.5, .5)); area('top', 0, 82, 8, 6, 5, 1.6, at, (.4, .4))
def paper():
    n = N('paper'); return n.out(n('BsdfDiffuse', {'Color': (.8, .8, .8, 1)}).outputs[0])
def gilt():
    n = N('gilt'); return n.out(n('BsdfPrincipled', {'Base Color': (1, 1, 1, 1), 'Metallic': 1., 'Roughness': .3}).outputs[0])
def place():
    n = N('place'); return n.out(n('Emission', {'Color': n('VectorMath', {0: n('TexCoord').outputs['Object'], 1: (.1, .1, .1)}, operation='MULTIPLY').outputs[0], 'Strength': 1.}).outputs[0])
SHELL = {'L': paper, 'G': gilt, 'P': place}  # what a label needs: the light on paper, on gold leaf, and where each pixel lies
def render(name, b):
    for k in PASSES:
        key = f"{OUT}/_{b['shape']}-{b['cap']['kind'] in ('stopper', 'cage')}-{b.get('flat') or 1}-{b.get('corner') or 1}.{k}.exr"
        if k in SHELL and os.path.exists(key): shutil.copy(key, f'{OUT}/{name}.{k}.exr'); continue
        bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; H, rm, sec, f = build(b, SHELL[k]() if k in SHELL else None); over = 22 if b['cap']['kind'] in ('stopper', 'cage') else 5; studio(H, k) if k != 'P' else None
        cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); bpy.context.collection.objects.link(co); sc.camera = co
        tall, wide = H+over+6, 2*rm+8; mid = (H+over-6)/2; dist = 1500; co.location = (0, -dist*U, mid*U); co.rotation_euler = (math.pi/2, 0, 0); cam.sensor_fit = 'VERTICAL'; cam.sensor_height = 24; cam.lens = 24*dist/tall; cam.clip_end = 1000
        sc.render.engine = 'CYCLES'; c = sc.cycles; p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'METAL'; p.get_devices()
        for d in p.devices: d.use = d.type == 'METAL'
        c.device = 'GPU'; c.samples = SPP; c.use_adaptive_sampling = True; c.adaptive_threshold = .008; c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'; c.denoising_prefilter = 'ACCURATE'
        c.max_bounces = 24; c.transmission_bounces = 24; c.glossy_bounces = 12; c.transparent_max_bounces = 8; c.caustics_reflective = c.caustics_refractive = True; c.blur_glossy = .3; c.sample_clamp_indirect = 8
        if k in 'LG': c.samples = max(32, SPP//4)
        if k == 'P': c.samples = 1; c.use_adaptive_sampling = c.use_denoising = False; sc.render.filter_size = .01
        s = PX/300; r = sc.render; r.resolution_y = round(tall*s); r.resolution_x = round(wide*s); r.film_transparent = True; r.image_settings.file_format = 'OPEN_EXR'; r.image_settings.color_mode = 'RGBA'; r.image_settings.color_depth = '32' if k == 'P' else '16'; sc.view_settings.view_transform = 'Raw'; r.filepath = f'{OUT}/{name}.{k}.exr'
        bpy.ops.render.render(write_still=True)
        if k in SHELL: shutil.copy(r.filepath, key)
    H = spec['shapes'][b['shape']]['H']; rm = pchip(spec['shapes'][b['shape']]['p'])(np.arange(0, H, .25)).max(); over = 22 if b['cap']['kind'] in ('stopper', 'cage') else 5
    json.dump({'H': H, 'over': over, 'tall': H+over+6, 'wide': 2*rm+8, 'label': b['label'], 'neck': b.get('neck')}, open(f'{OUT}/{name}.json', 'w'))
for q in NAMES: render(q, spec['b'][q]); print('DONE', q, flush=True)
