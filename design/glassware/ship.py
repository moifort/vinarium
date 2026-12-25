# everything the app needs to photograph a bottle: python ship.py <layers dir> <out dir> <quality>
#   glass-<contour>.webp  one grey sheet: the layers of the glass (pack.py), then the foil of its neck as two metals (B0 D0 B1 D1, alpha F)
#   glass-closures.webp   what stands on a neck, painted black and white (the colours in between are a straight line), with its alpha
#   glassware.json    where each layer sits, and the measures of the glass in millimetres
import sys, os, json, re, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from PIL import Image
from comp import exr
from pack import sheet, pack, SHEET
D, O, q = sys.argv[1], sys.argv[2], int(sys.argv[3]); os.makedirs(O, exist_ok=True)
C = json.load(open(HERE+'/contours.json')); S = 3.0
SW = open(HERE+'/../../ios/Vinarium/Shared/Components/BottleContour.swift').read()
neck = {k: float(v) for k, v in re.findall(r'case \.(\w+): ([\d.]+)\n', SW.split('var neck: CGFloat {')[1].split('\n    }\n')[0]+'\n')}
sho = {k: [float(a), float(b)] for k, a, b in re.findall(r'case \.(\w+): \(([\d.]+), ([\d.]+)\)', SW.split('var shoulder:')[1].split('\n    }\n')[0])}
M = eval(re.search(r'^M = (.*)$', open(HERE+'/outlines.py').read(), re.M).group(1))
def measures(n):
    c = C[n]; r = max(x for _, x in c['p'])
    if n in M: R, k, top, a, b = M[n]; u = c['unit']; return dict(height=round((296-top)*u, 2), radius=round(R*u, 2), neck=14.6, shoulder=[round((a-top)*u, 2), round((b-top)*u, 2)])
    if n == 'champagneBare': return dict(height=c['H'], radius=r, neck=neck['champagne'], shoulder=[v-20 for v in sho['champagne']])
    return dict(height=c['H'], radius=r, neck=neck[n], shoulder=sho[n])
FS = dict(b0=1, d0=1.5, b1=1, d1=7)
def u8(v): return (v*255+.5).clip(0, 255).astype(np.uint8)
def foil(n):
    f0, f1 = (exr(f'{D}/{n}.F{m}.exr') for m in (0, 1)); a = np.clip(f0[..., 3], 0, 1); w = a.shape[1]; col = np.nonzero(a.max(0) > .01)[0]; k = max(1, min(col[0], w-1-col[-1])-1); T = {}
    for m, f in ((0, f0), (1, f1)): T[f'b{m}'] = f[..., 0]; T[f'd{m}'] = np.maximum(0, f[..., 1]-f[..., 0])
    mx = {q: float(np.percentile(v, 99.99)) for q, v in T.items()}
    return [(q, u8(np.clip(v/FS[q], 0, 1)**.5)[:, k:w-k]) for q, v in T.items()]+[('f', u8(a)[:, k:w-k])], k, mx
total = 0; out = {}
for n in C:
    if not os.path.exists(f'{D}/{n}.json'): print('missing', n); continue
    J = json.load(open(f'{D}/{n}.json')); t = sheet(D, n); A, at = pack(t); rects = {SHEET[i][0]: [int(v) for v in (*at[i], t[i].shape[1], t[i].shape[0])] for i in range(len(SHEET))}; e = dict(**measures(n), half=J['rm']+2, tiles=rects)
    if os.path.exists(f'{D}/{n}.foil.json'):
        fo, k, mx = foil(n); h = max(A.shape[0], fo[0][1].shape[0]*2); x = A.shape[1]; fw, fh = fo[0][1].shape[1], fo[0][1].shape[0]; B = np.zeros((A.shape[0], x+3*fw), np.uint8); B[:, :x] = A
        for i, (name, v) in enumerate(fo): X, Y = x+(i//2)*fw, (i % 2)*fh; B[Y:Y+fh, X:X+fw] = v; rects[name] = [X, Y, fw, fh]
        e['foil'] = json.load(open(f'{D}/{n}.foil.json'))['h']; A = B; print(n, 'foil max', {a: round(b, 1) for a, b in mx.items()})
    Image.fromarray(A).save(f'{O}/glass-{n}.webp', quality=q, method=6); s = os.path.getsize(f'{O}/glass-{n}.webp'); total += s; out[n] = e; print(n, A.shape, s//1024, 'KB')
# the closures, side by side: painted black, painted white, alpha
P = {}; tiles = []; x = 0; R = 10/3
for n in ('crown', 'screw', 'wood', 'cork', 'plug', 'cage', 'swing', 'stopper'):
    J = json.load(open(f'{D}/_{n}.json')); a, b = (exr(f'{D}/_{n}.{c}.exr') for c in (0, 1)); al = np.clip(a[..., 3], 0, 1); h, w = al.shape; en = lambda v: u8(np.clip(v[..., :3]/6, 0, 1)**.5)
    tiles.append((x, np.concatenate([en(a), en(np.maximum(0, b-a)), np.repeat(u8(al)[..., None], 3, 2)], 0))); P[n] = dict(rect=[x, 0, w, h], over=J['over'], bottom=J['bottom'], half=J['half']); x += w
H = max(t.shape[0] for _, t in tiles); A = np.zeros((H, x, 3), np.uint8)
for X, t in tiles: A[:t.shape[0], X:X+t.shape[1]] = t
Image.fromarray(A).save(f'{O}/glass-closures.webp', quality=88, method=6); total += os.path.getsize(f'{O}/glass-closures.webp')
json.dump({'density': S, 'scales': {**{k: s for k, s, _ in SHEET}, **FS}, 'bottles': out, 'closures': P, 'closureDensity': R, 'closureNeck': 14.75}, open(f'{O}/glassware.json', 'w'), separators=(',', ':'), sort_keys=True)
print('total', total//1024, 'KB', len(out))
