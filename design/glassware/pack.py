# the layers of each contour, squeezed for the app: python pack.py <layers dir> <out dir> <quality> <contours...>
# One grey sheet per bottle. Each layer has its own scale; brightness is kept as a square root, the way an eye reads it.
import sys, os, json, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from PIL import Image
from comp import exr
from remix import layers, G1, G2, L1, L2, GR, LR
#      name   scale  how much it shrinks
SHEET = [('a', 1, 1), ('t0', 1.05, 1), ('r0', 4, 1), ('g1', 60, 2), ('g2', 30, 2), ('l1', 260, 2), ('l2', 130, 2), ('ri', 4, 2), ('rg', 100, 2), ('rl', 480, 2), ('cr', 2, 4), ('cb', 2, 4), ('L', 1.2, 4), ('G', 8, 2)]
def shrink(v, k): h, w = v.shape; return np.asarray(Image.fromarray(v.astype(np.float32)).resize((-(-w//k), -(-h//k)), Image.BOX)) if k > 1 else v
def sheet(D, n):
    Y = layers(D, n); m = Y['a'] > .02; r = Y['r0']; g = r.mean(-1); L = exr(f'{D}/{n}.L.exr')[..., :3].mean(-1); G = exr(f'{D}/{n}.G.exr')[..., :3].mean(-1)
    P = dict(a=Y['a'], t0=Y['t0'], r0=g, cr=r[..., 0]/np.maximum(g, 1e-4), cb=r[..., 2]/np.maximum(g, 1e-4), L=L, G=G, **{k: Y[k] for k in ('g1', 'g2', 'l1', 'l2', 'ri', 'rg', 'rl')})
    # where no light passes at all the length of its way means nothing: it takes its neighbours'
    dark = Y['t0'] < 3e-3
    for k in ('g1', 'g2', 'l1', 'l2'): P[k] = np.where(dark, 0, P[k])
    out = []
    for k, s, z in SHEET:
        v = np.clip(P[k]/s, 0, 1)**.5 if k != 'a' else P[k]; out.append((shrink(v, z)*255+.5).clip(0, 255).astype(np.uint8))
    return out
def pack(tiles):
    """side by side: the full layers, then the halves two by two, then the quarters"""
    H, W = tiles[0].shape; hw, qw, qh = tiles[3].shape[1], tiles[10].shape[1], tiles[10].shape[0]; hh = tiles[3].shape[0]
    x = [0, W, 2*W]; pos = [(0, 0), (W, 0), (2*W, 0)]; halves = [i for i, s in enumerate(SHEET) if s[2] == 2]; quarters = [i for i, s in enumerate(SHEET) if s[2] == 4]; at = {}
    for j, i in enumerate(halves): at[i] = (3*W+(j//2)*hw, (j % 2)*hh)
    qx = 3*W+((len(halves)+1)//2)*hw
    for j, i in enumerate(quarters): at[i] = (qx, j*qh)
    for j in range(3): at[j] = pos[j]
    A = np.zeros((max(H, 2*hh, 3*qh), qx+qw), np.uint8)
    for i, t in enumerate(tiles): X, Y = at[i]; A[Y:Y+t.shape[0], X:X+t.shape[1]] = t
    return A, at
def unpack(A, at, tiles):
    P = {}
    for i, (k, s, z) in enumerate(SHEET):
        X, Y = at[i]; h, w = tiles[i].shape; v = A[Y:Y+h, X:X+w].astype(np.float32)/255; H, W = tiles[0].shape
        if z > 1: v = np.asarray(Image.fromarray(v).resize((w*z, h*z), Image.BILINEAR))[:H, :W]
        P[k] = v if k == 'a' else v*v*s
    P['r0'] = np.dstack([P['r0']*P['cr'], P['r0']*np.maximum(0, 3-P['cr']-P['cb']), P['r0']*P['cb']]); return P
if __name__ == '__main__':
    D, O, q = sys.argv[1], sys.argv[2], int(sys.argv[3]); os.makedirs(O, exist_ok=True); total = 0
    for n in sys.argv[4:]:
        t = sheet(D, n); A, at = pack(t); p = f'{O}/{n}.webp'; Image.fromarray(A).save(p, quality=q, method=6); total += os.path.getsize(p); print(n, A.shape, os.path.getsize(p)//1024, 'KB', at)
    print('total', total//1024)
