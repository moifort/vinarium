# the silhouettes only a scan names, without a measured model: the app's own outline, given a lip and set in millimetres
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
M = {'taperedRose': (56, 15, 7, 103, 183), 'prestige': (52, 13, 9, 70, 169), 'antique': (48, 12, 14, 82, 142), 'decanter': (96, 22, 8, 88, 194), 'bourbon': (92, 23, 8, 105, 183), 'malt': (53, 14, 19, 104, 151), 'tequila': (67, 15, 14, 119, 205), 'faceted': (69, 20, 22, 83, 117), 'stubby': (49, 15, 54, 91, 131), 'swingTop': (45, 16, 6, 122, 171), 'trappist': (50, 15, 13, 81, 157)}
IN = {'taperedRose': dict(punt=24, wall=2.8), 'prestige': dict(punt=26, wall=3.4), 'antique': dict(punt=16), 'decanter': dict(punt=6, base=9, wall=3.6), 'bourbon': dict(punt=0, base=9, corner=.3), 'malt': dict(punt=16, base=9), 'tequila': dict(punt=0, base=12), 'faceted': dict(punt=0, base=10, sides=10), 'stubby': dict(beer=1), 'swingTop': dict(punt=9), 'trappist': dict(beer=1)}
def side(k):
    r, n, top, a, b = M[k]; h = b-a; P = [(n, top)]
    def line(u, v): P.append((u, v))
    def curve(*q):
        (x0, y0), (x1, y1, x2, y2, x3, y3) = P[-1], q
        for i in range(1, 25): t = i/24; s = 1-t; P.append((s**3*x0+3*s*s*t*x1+3*s*t*t*x2+t**3*x3, s**3*y0+3*s*s*t*y1+3*s*t*t*y2+t**3*y3))
    m = n*1.46 if k == 'swingTop' else n
    if k == 'swingTop': line(n, top+18); curve(n, top+34, m, a-25, m, a)
    else: line(n, a)
    if k == 'trappist': mid = n+(r-n)*.33; curve(n, a+h*.24, mid, a+h*.23, mid, a+h*.51); curve(mid, a+h*.66, r, a+h*.66, r, b)
    elif k in ('decanter', 'bourbon'): curve(n, a+h*.12, r, a+h*.15, r, b)
    elif k == 'faceted': curve(n, a+h*.5, r, a+h*.35, r, b)
    elif k in ('prestige', 'tequila'): curve(n, a+h*(.68 if k == 'tequila' else .46), r, a+h*.73, r, b)
    else: curve(m, a+h*.35, r, a+h*.45, r, b)
    foot = r
    if k == 'decanter': curve(r, b+(294-b)*.43, r*.77, 273, r*.59, 290); line(r*.52, 296)
    elif k == 'swingTop': curve(r, b+23, r*.92, 255, r, 273); line(r, 290)
    elif k in ('antique', 'tequila', 'prestige', 'taperedRose'): foot = r*(.81 if k in ('antique', 'tequila') else .9); curve(r, b+24, foot, 256, foot, 277); line(foot, 290)
    else: line(foot, 290)
    if k != 'decanter': line(foot-.6, 293); line(foot-2.6, 296)
    return P, top, n
out = {}
for k in M:
    P, top, n = side(k); u = 14.6/n; H = (296-top)*u; Q = []
    for x, y in P:
        Y = (y-top)*u; X = x*u
        if Q and Y-Q[-1][0] < .8: continue
        Q.append([round(Y, 2), round(X, 2)])
    lip = 1.3; Q = [[0, 14.6+lip*.55], [1.2, 14.6+lip], [5.5, 14.6+lip], [7.4, 14.6+.25], [10, 14.6]]+[q for q in Q if q[0] > 13]
    if Q[-1][0] < H-.5: Q.append([round(H, 2), round(P[-1][0]*u, 2)])
    a, b = M[k][3:]; out[k] = {'H': Q[-1][0], 'p': Q, 'level': round((a-top+(12 if k in ('decanter', 'bourbon', 'taperedRose') else 0))*u, 1), 'unit': u, **IN[k]}
c = json.load(open(HERE+'/contours.json')); p = c['champagne']['p']
# the Champagne bottle once its foil is off: the lip starts under the cork, 20 mm down the dressed contour
bare = [[0, 13.6], [1.2, 14.4], [3.6, 14.6], [6.4, 14.5], [8.2, 13.4], [11, 13.3], [13, 14.2], [14.4, 14.6], [18, 14.6], [20, 14.0], [26, 14.1]]+[[y-20, x] for y, x in p if y > 52]
out['champagneBare'] = {'H': p[-1][0]-20, 'p': bare, 'level': 80, 'punt': 24, 'wall': 3.4}
c.update(out); json.dump(c, open(HERE+'/contours.json', 'w')); print({k: (v['H'], len(v['p']), v['level']) for k, v in out.items()})
