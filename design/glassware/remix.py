# the picture of a bottle from its layers, as the app will do it; compared with the full render
import sys, os, json, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from comp import exr, knee, enc
from PIL import Image
G1, G2, L1, L2, GR, LR = .05, .35, .004, .04, .06, .01
e = 1e-4
def layers(D, n):
    T1, T2, R0, RI = (exr(f'{D}/{n}.{k}.exr') for k in ('T1', 'T2', 'R0', 'RI')); lg = lambda a, b: np.maximum(0, -np.log(np.maximum(a, e)/np.maximum(b, e)))
    t0 = np.maximum(T1[..., 0], e); r0 = R0[..., :3]; ri = np.maximum(RI[..., :3]-r0.mean(-1, keepdims=True)*1.0, 0)
    return dict(a=np.clip(R0[..., 3], 0, 1), t0=t0, g1=lg(T1[..., 1], t0)/G1, l1=lg(T1[..., 2], t0)/L1, g2=lg(T2[..., 0], t0)/G2, l2=lg(T2[..., 1], t0)/L2, r0=r0, ri=ri[..., 0], rg=lg(ri[..., 1], ri[..., 0])/GR, rl=lg(ri[..., 2], ri[..., 0])/LR)
def body(sig, d1, d2, s1, s2):
    """light left after a body that absorbs sig: paths are not all as long, so the length seen shrinks as the body darkens"""
    k = np.clip(np.log(max(sig, 1e-6)/s1)/np.log(s2/s1), -.5, 1.4); return np.exp(-sig*np.maximum(0, d1+(d2-d1)*k))
def mix(Y, g, l, see=.97, back=.95):
    T = np.dstack([Y['t0']*body(g[c], Y['g1'], Y['g2'], G1, G2)*body(l[c], Y['l1'], Y['l2'], L1, L2) for c in range(3)])
    R = np.dstack([Y['r0'][..., c]+Y['ri']*np.exp(-g[c]*Y['rg']-l[c]*Y['rl']) for c in range(3)])
    t = np.clip(T, 0, 1.05); q = np.clip((t.min(-1)-.4)/.46, 0, 1); m = q*q*(3-2*q); alpha = Y['a']*(1-see*m); return R+t*back*(1-see*m)[..., None], alpha, T, R
def png(rgb, alpha): rgb = np.where(alpha[..., None] > 1e-4, rgb/np.maximum(alpha, 1e-4)[..., None], 0); return Image.fromarray((np.dstack([enc(knee(np.clip(rgb, 0, 50))), alpha]).clip(0, 1)*255+.5).astype(np.uint8), 'RGBA')
if __name__ == '__main__':
    D, H, O = sys.argv[1:4]; spec = json.load(open(HERE+'/spec.json'))['b']
    for pair in sys.argv[4:]:
        c, n = pair.split('='); Y = layers(D, c); b = spec[n]; rgb, al, T, R = mix(Y, b['glass'], b['liquid'])
        r, t = exr(f'{H}/{n}.R.exr'), exr(f'{H}/{n}.T.exr'); tt = np.clip(t[..., :3], 0, 1.05); q = np.clip((tt.min(-1)-.4)/.46, 0, 1); m = q*q*(3-2*q); a = np.clip(r[..., 3], 0, 1)*(1-.97*m)
        A = png(rgb, al); B = png(r[..., :3]+tt*.95*(1-.97*m)[..., None], a); k = 900/max(A.height, B.height); w = Image.new('RGB', (A.width+B.width+60, max(A.height, B.height)+20), '#f3f1ee'); w.paste(B, (20, 0), B); w.paste(A, (B.width+40, w.height-A.height-20), A); w.save(f'{O}/{n}.png')
        for nm, X, Z in (('T', T, t), ('R', R, r)): print(n, nm, 'mean', X.mean((0, 1)).round(4)*1, 'ref', Z[..., :3].mean((0, 1)).round(4))
