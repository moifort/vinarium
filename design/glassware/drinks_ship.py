# the drinks that are not wine, photographed with their label but not its words: python drinks_ship.py render|write <renders> <labels> <out> <names or all>
#   render: <out>/full/<name>.png     write: <out>/bottle-<name>.webp in the 160 x 300 drawing at 3 pixels a unit, and <out>/drinks.json
import sys, os, json, math, re
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
mode, D, lb, O = sys.argv[1:5]; spec = json.load(open(HERE+'/spec.json'))['b']; spec['beer-other'] = {**spec['beer-blonde']}
ALL = [k for k in spec if re.match(r'beer|spirit|sake|cider|other', k)]; names = ALL if sys.argv[5] == 'all' else sys.argv[5:]; os.makedirs(O+'/full', exist_ok=True)
MODEL = {'biere75': 'largeBeer', 'fortysix': 'whisky', 'cognacaise': 'cognac', 'distiler': 'rum', 'botanic': 'gin', 'qbic': 'square', 'ariane2': 'vodka', 'dojo': 'liqueur', 'millesime': 'digestif', 'bourgogne': 'burgundy'}
if mode == 'render':
    from comp import comp
    for n in names: comp(D, n, lb).save(f'{O}/full/{n}.png'); print(n, flush=True)
else:
    from PIL import Image
    FACE = {('Rockwell', 700): 'Rockwell-Bold', ('Hoefler Text', 700): 'HoeflerText-Black', ('Hoefler Text', 900): 'HoeflerText-Black', ('Futura', 500): 'Futura-Medium', ('Snell Roundhand', 700): 'SnellRoundhand-Bold', ('Baskerville', 600): 'Baskerville-SemiBold', ('Copperplate', 700): 'Copperplate-Bold', ('Academy Engraved LET', 700): 'AcademyEngravedLetPlain', ('Didot', 400): 'Didot', ('Didot', 700): 'Didot-Bold', ('Bodoni 72', 700): 'BodoniSvtyTwoITCTT-Bold', ('Avenir Next Condensed', 800): 'AvenirNextCondensed-Heavy'}
    W = json.load(open(lb+'/words.json')); C = json.load(open(HERE+'/contours.json')); old = json.load(open(HERE+'/../../ios/Vinarium/Resources/BeverageArtwork/beverage-artwork.json'))['bottles']; out = {}; total = 0; rd = lambda v: round(v, 4)
    def word(w):
        f = w['font'].split(',')[0].strip('"'); r = {'font': FACE[f, w['weight']], 'ink': w['ink'], 'size': rd(w['size']), 'tracking': w['tracking'], 'gilt': w['gilt']}
        if w['role'] == 'name': r.update({'from': rd(w['from']), 'to': rd(w['to']), 'width': rd(w['width']), 'capitals': w['capitals'], 'leading': w['leading']})
        else: r['y'] = rd(w['y'])
        return r
    for n in ALL:
        J = json.load(open(f'{D}/{n}.json')); b = spec[n]; u = b['size']/J['H']; im = Image.open(f'{O}/full/{n}.png'); px = im.height/J['tall']; k = 3*u/px
        im = im.resize((round(im.width*k), round(im.height*k)), Image.LANCZOS); A = Image.new('RGBA', (480, 900)); A.paste(im, ((480-im.width)//2, round(296*3-(J['H']+J['over'])*u*3))); p = f'{O}/bottle-{n}.webp'; A.save(p, quality=82, alpha_quality=90, method=6, exact=False); total += os.path.getsize(p)
        l = J['label']; m = MODEL.get(b['shape'], b['shape']); P = C[m]['p']; R = max(x for _, x in P); r = lambda y: next(x0+(x1-x0)*(y-y0)/(y1-y0) for (y0, x0), (y1, x1) in zip(P, P[1:]) if y0 <= y <= y1)
        at = r((l['y0']+l['y1'])/2); flat = l.get('flatmm') or 0; reach = math.radians(l['half']); w = {x['role']: word(x) for x in W[n]}; top = 296-b['size']
        out[n] = {**{q: old[n][q] for q in ('swatch',) if q in old[n]}, 'file': f'bottle-{n}', 'model': m, 'top': top, 'glassWidth': rd(2*R*u), 'paper': {'top': rd(top+l['y0']*u), 'height': rd((l['y1']-l['y0'])*u), 'width': rd(flat*u if flat else 2*at*u*math.sin(reach)), **({} if flat else {'radius': rd(at*u), 'reach': rd(reach)})}, 'name': w['name'], 'kind': w['kind']}
    json.dump(out, open(O+'/drinks.json', 'w'), indent=1); print(len(out), total//1024, 'KB'); print(json.dumps(out['beer-blonde']))
