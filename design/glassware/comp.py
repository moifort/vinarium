# R (reflections, matter) + T (what comes through) + a label laid on with L, G, P -> a picture with its transparency
# python comp.py <render dir> <labels dir or -> <out dir> <names or all>
import sys, os, json, glob, math, numpy as np
import bpy
from PIL import Image

def exr(p):
    i = bpy.data.images.load(p); i.colorspace_settings.name = 'Non-Color'
    a = np.array(i.pixels[:], np.float32).reshape(i.size[1], i.size[0], 4)[::-1]
    bpy.data.images.remove(i); return a
knee = lambda v: np.where(v < .7, v, .7+.3*(1-np.exp(-(v-.7)/.3)))
enc = lambda c: np.where(c <= .0031308, c*12.92, 1.055*np.maximum(c, 1e-9)**(1/2.4)-.055)
dec = lambda c: np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)

def sample(tex, u, v):
    """bilinear, premultiplied; outside is nothing"""
    h, w = tex.shape[:2]; x = u*w-.5; y = v*h-.5; i = np.floor(x).astype(int); j = np.floor(y).astype(int); fx = (x-i)[..., None]; fy = (y-j)[..., None]; out = 0
    for a in (0, 1):
        for b in (0, 1):
            X, Y = i+a, j+b; ok = (X >= 0) & (Y >= 0) & (X < w) & (Y < h)
            out = out+np.where(ok[..., None], tex[np.clip(Y, 0, h-1), np.clip(X, 0, w-1)], 0)*(fx if a else 1-fx)*(fy if b else 1-fy)
    return out
def load(p, size):
    im = Image.open(p).convert('RGBA'); k = min(1, size/im.width)
    a = np.asarray(im, np.float32)/255; a = np.dstack([dec(a[..., :3])*a[..., 3:], a[..., 3:]])
    if k < 1:  # in linear light, or thin type turns grey
        W, H = round(im.width*k), round(im.height*k); a = np.dstack([np.asarray(Image.fromarray(a[..., c]).resize((W, H), Image.LANCZOS)) for c in range(4)])
    return np.clip(a, 0, 1)
def gauss2(a, r):
    n = int(r*3)+1; k = np.exp(-.5*(np.arange(-n, n+1)/r)**2); k /= k.sum(); p = np.pad(a, n, 'edge')
    p = np.apply_along_axis(lambda q: np.convolve(q, k, 'valid'), 0, p); return np.apply_along_axis(lambda q: np.convolve(q, k, 'valid'), 1, p)

def lay(rgb, alpha, P, L, G, H, lab, tex, foil, px, sheen):
    """paper and gold leaf wrapped on the glass, lit by the light the ray tracer measured there"""
    P = P.copy(); hh, ww = P.shape[:2]
    for _ in range(3):  # the rim of the glass: pixels half covered take the place of their neighbour
        for d in (1, -1):
            q = np.roll(P, d, 1); w = (P[..., 3] < .5) & (q[..., 3] > .5) & (L[..., 3] > 0); P[w] = q[w]
    X, Y, Z = P[..., 0]*1000, P[..., 1]*1000, P[..., 2]*1000; on = P[..., 3] > .5; y = H-Z
    if lab.get('flatmm'): u = X/lab['flatmm']+.5
    else: u = np.degrees(np.arctan2(X, -Y))/(2*lab['half'])+.5
    v = (y-lab['y0'])/(lab['y1']-lab['y0']); u = np.where(on, u, -9)
    if not lab.get('flatmm'): u = np.where(Y < 2, u, -9)
    t = sample(tex, u, v); t = t*np.clip(L[..., 3:], 0, 1); a = t[..., 3]; fo = sample(foil, u, v)*np.clip(L[..., 3:], 0, 1) if foil is not None else t*0; g = fo[..., 3]
    # the shade the paper casts on the glass around it
    d = max(1, .45*px); sh = np.roll(gauss2(a, .55*px), (round(d*1.2), round(d*.6)), (0, 1)); rgb = rgb*(1-.55*np.clip(sh-a, 0, 1))[..., None]
    rs = np.random.RandomState(5); hh, ww = a.shape
    fib = gauss2(rs.randn(hh, ww), max(.6, .22*px)); fib /= fib.std()+1e-6; fib2 = gauss2(rs.randn(hh, ww), 1.4*px); fib2 /= fib2.std()+1e-6
    E = L[..., :3]/np.maximum(L[..., 3:], .05); E = E*(.98/max(.2, np.percentile(E.max(-1)[a > .5], 80))); c = t[..., :3]/np.maximum(a, 1e-4)[..., None]
    m = E.mean(-1, keepdims=True); E = (m+(E-m)*.6)*np.maximum(m, 1e-3)**-.28  # a room lights the far side too: the paper stays paper
    # the cut of the paper, and gold pressed into it, catch the light from the left
    ga = np.roll(a, (1, 1), (0, 1)); cut = a-ga; gg = gauss2(g, .16*px); gy, gx = np.gradient(gg); em = np.clip((gx*.8+gy)*px*.9, -1, 1)
    E = np.where(E < .8, E, .8+.35*(1-np.exp(-(E-.8)/.35))); p = c*E*(1+.018*fib+.012*fib2+.22*np.clip(cut, -1, 1)-.16*em*(1-g))[..., None]+G[..., :3]*sheen
    # leaf: what the metal mirrors, jittered by the grain under it and tilted on its edges
    ty, tx = np.mgrid[0:hh, 0:ww]; k = np.clip(fib*.5+em*4, -6, 6)*px*.35; jx = np.clip((tx+k).round().astype(int), 0, ww-1); M = G[..., :3].mean(-1); Mj = np.take_along_axis(gauss2(M, .9*px), jx, 1)
    gold = np.sqrt(fo[..., :3]/np.maximum(g, 1e-3)[..., None])*np.array([1.1, 1.02, .92])*(Mj*.95+.17+em*.30).clip(.03, 3)[..., None]
    w = a*(1-g); paper = gauss2(c.mean(-1)*w, 1.6*px)/np.maximum(gauss2(w, 1.6*px), 1e-3)  # the paper around the leaf, not the leaf
    light = np.clip((paper-.35)/.3, 0, 1)[..., None]; near = gauss2(E.mean(-1)*a, px)/np.maximum(gauss2(a, px), 1e-3); gold = np.minimum(gold, gold*(1-light)+(near[..., None]*np.array([.56, .37, .13])+.012)*light)  # on white paper leaf stays darker than the paper, or thin type goes
    q = p*(1-g)[..., None]+gold*g[..., None]
    return rgb*(1-a)[..., None]+q*a[..., None], alpha*(1-a)+a

def comp(D, n, labels=None, see=.97, back=.95, tag=''):
    R, T = exr(f'{D}/{n}.R.exr'), exr(f'{D}/{n}.T.exr'); J = json.load(open(f'{D}/{n}.json')); a = np.clip(R[..., 3], 0, 1); t = np.clip(T[..., :3], 0, 1.05)
    q = np.clip((t.min(-1)-.4)/.46, 0, 1); m = q*q*(3-2*q); alpha = a*(1-see*m); rgb = R[..., :3]+t*back*(1-see*m)[..., None]  # premultiplied
    if labels:
        L, G, P = (exr(f'{D}/{n}.{k}.exr') for k in 'LGP'); px = R.shape[0]/J['tall']
        for lab, key in ((J['neck'], n+'.neck'), (J['label'], n+tag)):
            f = f'{labels}/{key}.png'
            if not lab or not os.path.exists(f): continue
            wide = lab.get('flatmm') or 2*math.radians(lab.get('half', 180))*J['wide']/2; size = round(wide*px*1.35); fo = f'{labels}/{key}.foil.png'
            lab = {**lab, 'half': lab.get('half', 180)}
            rgb, alpha = lay(rgb, alpha, P, L, G, J['H'], lab, load(f, size), load(fo, size) if os.path.exists(fo) else None, px, .012)
    rgb = np.where(alpha[..., None] > 1e-4, rgb/np.maximum(alpha, 1e-4)[..., None], 0)
    return Image.fromarray((np.dstack([enc(knee(np.clip(rgb, 0, 50))), alpha]).clip(0, 1)*255+.5).astype(np.uint8), 'RGBA')

if __name__ == '__main__':
    D, lb, O = sys.argv[1:4]; names = sys.argv[4:]; os.makedirs(O, exist_ok=True)
    if names == ['all']: names = sorted(os.path.basename(f)[:-6] for f in glob.glob(D+'/*.T.exr'))
    for n in names:
        b, _, tag = n.partition('+'); comp(D, b, None if lb == '-' else lb, tag='+'+tag if tag else '').save(f'{O}/{n}.png')
