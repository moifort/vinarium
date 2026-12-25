# what closes a bottle, apart from it: python closures.py foil|sprite <out dir> <px per 300 mm> <samples> <names...>
# The light a foil sends back is a straight line in its colour, so black (0) and white (1) give every colour in between.
import sys; ARG = sys.argv[1:]; sys.argv = ['layers.py', __import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/spec.json', ARG[1], ARG[2], ARG[3]]+ARG[4:]
import os; HERE = os.path.dirname(os.path.abspath(__file__)); exec(compile(open(HERE+'/layers.py').read().split("if __name__ == '__main__'")[0], 'layers', 'exec'))
def white(name, m, rough=.28, crumple=1, rgb=(0, 1, 1), coat=.35):
    n = N(name); b1 = noise_bump(n, 5, .0035*crumple, (1, 1, .28), 3); b2 = noise_bump(n, 26, .0006*crumple, (1, 1, .5), 2, normal=b1); b3 = noise_bump(n, 900, .00006, detail=0, normal=b2)
    return n.out(n('BsdfPrincipled', {'Base Color': (*rgb, 1), 'Metallic': m, 'Roughness': rough, 'Coat Weight': coat, 'Coat Roughness': .12, 'Normal': b3}).outputs[0])
def crop(rm, H, top, bottom, over):
    r = bpy.context.scene.render; tall = H+over+2; r.use_border = r.use_crop_to_border = True; r.border_min_x, r.border_max_x = 0, 1; r.border_max_y = 1; r.border_min_y = 1-(over+bottom)/tall
def foil(f, H, rn, h, rings, cr, mat):
    y = np.arange(0, h, .25); r = gauss(f(np.maximum(y, .8)), 1.4)+.3; r = r-sum((.38*np.exp(-((y-q)/.55)**2)) for q in rings)
    Z = lambda q: H-q; top = [(1e-3, Z(-.55)), (r[0]-3.2, Z(-.55)), (r[0]-1.5, Z(-.5)), (r[0]-.6, Z(-.25)), (r[0]-.12, Z(.25))]; rs = np.random.RandomState(3); ph = rs.rand(12)*6.28
    def wob(a, z): v = sum(np.sin(a*n+ph[n % 12]+z*.045*((n % 3)-1)) for n in (5, 7, 11, 16))/4; return .0045*cr*v*float(ss(3, 18, Z(z)))
    lathe('foil', top+[(R, Z(Y)) for R, Y in zip(r, y)], mat, (rn, rn*99, 1, 1), wob=wob)
if ARG[0] == 'foil':
    GREY = True
    for name in NAMES:
        b = contours[name]; t0 = time.time(); H = b['H']; f = pchip(b['p']); y = np.arange(0, H+.01, .25); r = f(y); rm = r.max(); rn = float(r[(y > 20) & (y < 40)].min())
        sparkling = name in ('champagne', 'prestige'); a = y[np.argmax(r > rn*1.6)]; h = 150 if sparkling else min(a, 110)
        rings = [19, 34] if name == 'champagne' else [13] if name in ('whisky', 'cognac', 'basquaise', 'rum', 'gin', 'square', 'vodka', 'liqueur', 'digestif', 'sake', 'decanter', 'bourbon', 'malt', 'tequila', 'faceted') else [15.5]
        for m in (0, 1):
            bpy.ops.wm.read_factory_settings(use_empty=True); foil(f, H, rn, h, rings, 1 if sparkling else .6, white('foil', float(m))); studio(H, 'R'); crop(rm, H, 0, h, 2); shoot(f'{OUT}/{name}.F{m}.exr', H, rm, SPP)
        json.dump({'h': float(h), 'over': 2, 'rm': float(rm)}, open(f'{OUT}/{name}.foil.json', 'w')); print('FOIL', name, round(time.time()-t0), round(float(h)), flush=True)
else:
    H, n = 300, 14.75; Z = lambda y: H-y; SEC = (n, n*99, 1, 1)
    def wire(pts, mat, t=.5, closed=False):
        cu = bpy.data.curves.new('wire', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = t*U; cu.bevel_resolution = 5; s = cu.splines.new('POLY'); s.points.add(len(pts)-1); s.use_cyclic_u = closed
        for q, p in zip(s.points, pts): q.co = (p[0]*U, p[1]*U, p[2]*U, 1)
        o = bpy.data.objects.new('wire', cu); bpy.context.collection.objects.link(o); cu.materials.append(mat)
    def knob(w, h, mat, foot=-1.6):
        e = np.linspace(0, math.pi/2, 10); lathe('stopper', [(1e-3, Z(foot-h))]+[(w-1.8+1.8*math.sin(a), Z(foot-h+1.8*(1-math.cos(a)))) for a in e]+[(w, Z(foot-1.4)), (w-.25, Z(foot-.4)), (w-1, Z(foot-.02)), (1e-3, Z(foot))], mat, SEC)
    def grain(c):  # wood, whose veins follow the colour asked for
        q = N('wood'); x = q('TexCoord').outputs['Object']; m = q('Mapping', {'Vector': x, 'Scale': (9, 9, .9), 'Rotation': (0, .06, 0)}).outputs[0]; f = q('TexNoise', {'Vector': m, 'Scale': 6, 'Detail': 8, 'Roughness': .62, 'Distortion': .6}).outputs[0]; r = q('ValToRGB', {0: f}); e = r.color_ramp.elements
        e[0].position = .32; e[0].color = (.38*c, .38*c, .38*c, 1); e[1].position = .68; e[1].color = (1.45*c, 1.45*c, 1.45*c, 1); return q.out(q('BsdfPrincipled', {'Base Color': r.outputs[0], 'Roughness': .46, 'Normal': q('Bump', {'Height': f, 'Distance': .003, 'Strength': .6}).outputs[0]}).outputs[0])
    def bark(c):  # cork: the same, with its lenticels
        q = N('cork'); x = q('TexCoord').outputs['Object']; f = q('TexNoise', {'Vector': x, 'Scale': 22, 'Detail': 6, 'Roughness': .7}).outputs[0]; v = q('TexVoronoi', {'Vector': q('Mapping', {'Vector': x, 'Scale': (1, 1, 2.2)}).outputs[0], 'Scale': 34}).outputs[0]
        r = q('ValToRGB', {0: f}); e = r.color_ramp.elements; e[0].position = .3; e[0].color = (.55*c, .55*c, .55*c, 1); e[1].position = .62; e[1].color = (1.35*c, 1.35*c, 1.35*c, 1); p = q('ValToRGB', {0: v}); g = p.color_ramp.elements; g[0].position = .10; g[0].color = (.25, .25, .25, 1); g[1].position = .22; g[1].color = (1, 1, 1, 1)
        X = q('Mix', {'Factor': 1.}, data_type='RGBA', blend_type='MULTIPLY'); A = [i for i in X.inputs if i.type == 'RGBA']; q.t.links.new(r.outputs[0], A[0]); q.t.links.new(p.outputs[0], A[1])
        return q.out(q('BsdfPrincipled', {'Base Color': [o for o in X.outputs if o.type == 'RGBA'][0], 'Roughness': .8, 'Normal': q('Bump', {'Height': p.outputs[0], 'Distance': .004}).outputs[0]}).outputs[0])
    def crown(c):
        prof = pchip([[-3.4, .02], [-3.35, n*.5], [-3.0, n*.82], [-2.1, n+.1], [-.4, n+.75], [2.2, n+1.3], [3.3, n+1.75]]); y = np.concatenate([np.linspace(-3.4, -3.3, 10), np.linspace(-3.3, 3.3, 90)])
        lathe('crown', [(float(prof(Y)), Z(Y)) for Y in y]+[(n+1.3, Z(3.2))], white('crown', .85, .2, .12, (c, c, c)), SEC, wob=lambda a, z: .036*float(ss(-1.6, 2.6, Z(z)))*(np.abs(np.cos(a*10.5))**.75-.45))
    def screw(c):  # a long cap: smooth, its thread hidden, the tamper ring parted at the bottom
        y = np.arange(-1.5, 60, .1); r = np.where(y < -.6, n+.4+.9*np.sqrt(np.maximum(0, 1-(1-(y+1.5)/.9)**2)), n+1.3); r = gauss(r, 2)
        for q in (13.2, 14.6, 16, 56.4): r = r-.42*np.exp(-((y-q)/.3)**2)
        lathe('cap', [(1e-3, Z(-1.55))]+[(R, Z(Y)) for R, Y in zip(r, y)]+[(r[-1]-.8, Z(60))], white('cap', .35, .2, .05, (c, c, c)), SEC, wob=lambda a, z: (.0045*np.cos(a*60) if 1.5 < Z(z) < 11.5 else 0*a))
    def wood(c): knob(n+3.2, 15, grain(c))
    def cork_(c): knob(n+.2, 10, bark(c), .2)
    def plug(c): lathe('plug', [(1e-3, Z(-.2)), (14.1, Z(-.1)), (14.1, Z(19)), (13.4, Z(20.2)), (1e-3, Z(20.3))], bark(c), SEC)
    def cage(c):
        lathe('cork', [(1e-3, Z(-19)), (n-2.6, Z(-19)), (n-.8, Z(-18.2)), (n+1.2, Z(-14)), (n+1.6, Z(-9)), (n-.4, Z(-3.2)), (n-3.4, Z(-.3)), (9.2, Z(.2)), (1e-3, Z(.3))], cork('cork'), SEC)
        lathe('plate', [(1e-3, Z(-20.6)), (n-5.5, Z(-20.6)), (n-3.8, Z(-20.2)), (n-1.6, Z(-19.6)), (n-1, Z(-18.8)), (n-1.3, Z(-18.7))], white('plate', .8, .2, .1, (c, c, c)), SEC); w = metal('wire', '#b9a271', 1, .25, 0)
        rr = pchip([[-19, n-.6], [-15, n+1.9], [-9, n+2.4], [-3, n+1.0], [0, n+.6], [4, n+1.6], [9, n+1.4]])
        for a in (.62, 2.2, 3.76, 5.33):
            for tw in (0, 1): wire([((float(rr(Y))+.35*math.cos(Y*1.6+tw*math.pi))*math.cos(a+.035*math.sin(Y*1.6+tw*math.pi)), (float(rr(Y))+.35*math.cos(Y*1.6+tw*math.pi))*math.sin(a+.035*math.sin(Y*1.6+tw*math.pi)), Z(Y)) for Y in np.linspace(-18.8, 8.6, 90)], w, .38)
        for Y, R in ((9, n+1.3), (-18.9, n-1.0)): wire([(R*math.cos(a), R*math.sin(a), Z(Y)+.25*math.sin(3*a)) for a in np.linspace(0, 2*math.pi, 120, endpoint=False)], w, .45, True)
        wire([(1.7*math.cos(a)+3, -n-2.4-.5*math.sin(a), Z(12)+3.2*math.sin(a)) for a in np.linspace(0, 2*math.pi, 60, endpoint=False)], w, .42, True)
    def swing(c):  # a porcelain head on its rubber, held by a sprung wire
        lathe('head', [(1e-3, Z(-13.4))]+[(4+(n-5.2)*math.sin(a)**.8, Z(-13.4+4.6*(1-math.cos(a)))) for a in np.linspace(.05, math.pi/2, 14)]+[(n-.6, Z(-7)), (n-.4, Z(-3.4)), (n-1.4, Z(-2.2)), (1e-3, Z(-2.2))], white('head', 0., .12, .05, (c, c, c), .8), SEC)
        q = N('rubber'); lathe('ring', [(1e-3, Z(-2.6)), (n-.8, Z(-2.5)), (n+.2, Z(-1.7)), (n+.3, Z(-.6)), (n-.4, Z(.3)), (1e-3, Z(.4))], q.out(q('BsdfPrincipled', {'Base Color': (*lin('#9c2a1e'), 1), 'Roughness': .55}).outputs[0]), SEC); w = metal('wire', '#b4b6ba', 1, .22, 0)
        for s in (-1, 1):
            wire([(s*p[0], p[1], Z(p[2])) for p in [(0, -n*.2, -16.2), (n*.42, -n*.2, -16.0), (n*.86, -n*.1, -13.2), (n+1.6, 0, -8.6), (n+2.6, 0, -2), (n+2.7, 0, 5), (n+2.2, 0, 12), (n+1.6, 0, 16.6)]], w, .85)
            wire([(s*(n+2.6+1.7*math.cos(a)), 1.2*math.sin(a), Z(4+2.4*math.sin(a))) for a in np.linspace(0, 2*math.pi, 40, endpoint=False)], w, .6, True); wire([(s*(n+2.4), -.6, Z(4)), (s*(n+1.8), -n*.62, Z(11)), (s*(n*.72), -n*.98, Z(17)), (0, -n-2.0, Z(18.6))], w, .7)
        for Y in (16.2, 17.6): wire([((n+1.3)*math.cos(a), (n+1.3)*math.sin(a), Z(Y)) for a in np.linspace(0, 2*math.pi, 120, endpoint=False)], w, .6, True)
    def stopper(c):  # the stopper of a decanter: a facetted head over a collar
        global ring; plain = ring; F = 10
        def cut(r, sec, seg=SEG): a = np.linspace(0, 2*math.pi, seg, endpoint=False); q = np.minimum(r*math.cos(math.pi/F)/np.cos((a % (2*math.pi/F))-math.pi/F), r*.985); return np.stack([q*np.cos(a), q*np.sin(a)], 1)
        ring = cut; lathe('head', [(1e-3, Z(-34)), (8, Z(-34)), (11, Z(-33)), (20.8, Z(-22)), (21, Z(-20)), (13, Z(-7)), (12.2, Z(-5)), (1e-3, Z(-5))], white('head', .5, .16, .05, (c, c, c), .8), SEC); ring = plain
        lathe('collar', [(1e-3, Z(-6)), (n+1.2, Z(-6)), (n+2.8, Z(-5)), (n+3.2, Z(-3)), (n+2.6, Z(-.6)), (n+1.2, Z(.2)), (1e-3, Z(.2))], white('collar', .7, .2, .05, (c, c, c), .5), SEC)
    MAKE = {'crown': (crown, 6, 6, 18), 'screw': (screw, 4, 62, 18), 'wood': (wood, 20, 2, 20), 'cork': (cork_, 13, 2, 18), 'plug': (plug, 2, 22, 18), 'cage': (cage, 23, 20, 20), 'swing': (swing, 19, 22, 22), 'stopper': (stopper, 37, 3, 24)}
    for name in NAMES:
        mk, over, bottom, half = MAKE[name]; t0 = time.time()
        for c in (0, 1): bpy.ops.wm.read_factory_settings(use_empty=True); mk(float(c)); studio(H, 'R'); crop(half, H, 0, bottom, over); shoot(f'{OUT}/_{name}.{c}.exr', H, half, SPP, over)
        json.dump({'over': over, 'bottom': bottom, 'half': half, 'n': n}, open(f'{OUT}/_{name}.json', 'w')); print('SPRITE', name, round(time.time()-t0), flush=True)
