# the app's measured contours, with the inside of each bottle: level of the drink, push-up, thickness of the foot
import re, json, os
HERE = os.path.dirname(os.path.abspath(__file__)); SW = HERE+'/../../ios/Vinarium/Shared/Components/BottleContour.swift'
s = open(SW).read(); s = s[s.index('private static let measured'):]
out = {}
for m in re.finditer(r'\.(\w+): contour\(\[(.*?)\]\)', s, re.S):
    p = [[float(a), float(b)] for a, b in re.findall(r'\(([\d.]+), ([\d.]+)\)', m[2])]; out[m[1]] = {'H': p[-1][0], 'p': p}
IN = {'bordeaux': dict(level=62, punt=24, wall=3.4), 'burgundy': dict(level=62, punt=24, wall=3.4), 'provence': dict(level=73, punt=24, wall=2.8), 'champagne': dict(level=124, punt=24, wall=3.4), 'flute': dict(level=70, punt=16, wall=3.4),
 'clavelin': dict(level=66, punt=22), 'port': dict(level=78, punt=18), 'longneck': dict(level=46, beer=1), 'ale': dict(level=44, beer=1), 'steinie': dict(level=30, beer=1), 'largeBeer': dict(level=70), 'whisky': dict(level=72, punt=16, base=9), 'cognac': dict(level=78, punt=20, base=7),
 'basquaise': dict(level=76, punt=0, base=7, flat=.5), 'rum': dict(level=66, punt=12, base=11), 'gin': dict(level=54, punt=16, base=8), 'square': dict(level=62, punt=0, base=15, corner=.2), 'vodka': dict(level=80, punt=0, base=11), 'liqueur': dict(level=72, punt=0, base=9), 'digestif': dict(level=78, punt=20, base=7), 'sake': dict(level=42, punt=8, base=6)}
assert set(IN) == set(out), set(IN) ^ set(out)
for k, v in IN.items(): out[k].update(v)
json.dump(out, open(HERE+'/contours.json', 'w')); print({k: v['H'] for k, v in out.items()})
