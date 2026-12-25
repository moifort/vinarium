# One bottle as layers the app can tint: python layers.py <spec> <out dir> <px per 300 mm> <samples> <contour>...
# A red, a green and a blue ray are three glasses at once: each channel is given its own absorption.
#   T1 light through: clear | glass at G1 | drink at L1      T2: glass at G2 | drink at L2 | both at 1
#   R0 what the outside alone mirrors, in colour             RI: what comes back from inside, clear | glass GR | drink LR
import sys, os, re, json, math, time
HERE = os.path.dirname(os.path.abspath(__file__)); src = open(HERE+'/bottle.py').read()
src = src.split('# ---------------------------------------------------------------- the studio')[0] + '# the studio' + src.split('# ---------------------------------------------------------------- the studio')[1].split('SHELL = {')[0]
src = src.replace("t.links.new(env.outputs[0], bg.inputs[0])", "GREY and t.links.new(env.outputs[0], (w_ := t.nodes.new('ShaderNodeRGBToBW')).inputs[0]); t.links.new(w_.outputs[0] if GREY else env.outputs[0], bg.inputs[0])")
src = src.replace("close(b['cap'], f, H, rn); return", "return")
GREY = False
exec(compile(src, 'bottle', 'exec'))
G1, G2, L1, L2, GR, LR = .05, .35, .004, .04, .06, .01
ABS = {'T1': ([0, G1, 0], [0, 0, L1]), 'T2': ([G2, 0, G1], [0, L2, L1]), 'R0': ([60]*3, [60]*3), 'RI': ([0, GR, 0], [0, 0, LR])}
contours = json.load(open(HERE+'/contours.json'))
SIDES = 0; plain_ring = ring
def ring(r, sec, seg=SEG):  # a facetted bottle: a polygon with its edges softened, round again at the neck
    if not SIDES: return plain_ring(r, sec, seg)
    a = np.linspace(0, 2*math.pi, seg, endpoint=False); k = float(ss(sec[0]*1.15, sec[1]*.9, r)); q = np.minimum(r*math.cos(math.pi/SIDES)/np.cos((a % (2*math.pi/SIDES))-math.pi/SIDES), r*.992); q = r*(1-k)+q*k
    return np.stack([q*np.cos(a), q*np.sin(a)], 1)
def paper(): n = N('paper'); return n.out(n('BsdfDiffuse', {'Color': (.8, .8, .8, 1)}).outputs[0])
def gilt(): n = N('gilt'); return n.out(n('BsdfPrincipled', {'Base Color': (1, 1, 1, 1), 'Metallic': 1., 'Roughness': .3}).outputs[0])
SHELL = {'L': paper, 'G': gilt}
def shoot(path, H, rm, spp, over=2):
    sc = bpy.context.scene; cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); bpy.context.collection.objects.link(co); sc.camera = co
    tall, wide = H+over+2, 2*rm+4; mid = (H+over-2)/2; dist = 1500; co.location = (0, -dist*U, mid*U); co.rotation_euler = (math.pi/2, 0, 0); cam.sensor_fit = 'VERTICAL'; cam.sensor_height = 24; cam.lens = 24*dist/tall; cam.clip_end = 1000
    sc.render.engine = 'CYCLES'; c = sc.cycles; p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'METAL'; p.get_devices()
    for d in p.devices: d.use = d.type == 'METAL'
    c.device = 'GPU'; c.samples = spp; c.use_adaptive_sampling = True; c.adaptive_threshold = .008; c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'; c.denoising_prefilter = 'ACCURATE'
    c.max_bounces = 24; c.transmission_bounces = 24; c.glossy_bounces = 12; c.transparent_max_bounces = 8; c.caustics_reflective = c.caustics_refractive = True; c.blur_glossy = .3; c.sample_clamp_indirect = 8
    s = PX/300; r = sc.render; r.resolution_y = round(tall*s); r.resolution_x = round(wide*s); r.film_transparent = True; r.image_settings.file_format = 'OPEN_EXR'; r.image_settings.color_mode = 'RGBA'; r.image_settings.color_depth = '16'; sc.view_settings.view_transform = 'Raw'; r.filepath = path
    bpy.ops.render.render(write_still=True); return tall, wide
if __name__ == '__main__':
    for name in NAMES:
        b = contours[name]; b['cap'] = {'kind': 'crown' if b.get('beer') else 'none'}; spec['shapes'][name] = {'H': b['H'], 'p': b['p']}; b['shape'] = name; SIDES = b.get('sides', 0); t0 = time.time()
        for k in os.environ.get('PASSES', 'T1,T2,R0,RI,L,G').split(','):
            f = f'{OUT}/{name}.{k}.exr'
            if os.path.exists(f): continue
            bpy.ops.wm.read_factory_settings(use_empty=True); GREY = k == 'RI'
            if k in ABS: b['glass'], b['liquid'] = ABS[k]
            H, rm, sec, _ = build(b, SHELL[k]() if k in SHELL else None); studio(H, 'T' if k[0] == 'T' else 'R')
            tall, wide = shoot(f, H, rm, SPP if k in ABS else SPP//4)
        json.dump({'H': H, 'tall': tall, 'wide': wide, 'rm': rm, 'level': b.get('level')}, open(f'{OUT}/{name}.json', 'w')); print('DONE', name, round(time.time()-t0), flush=True)
