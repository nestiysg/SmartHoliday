"""Makes assets/data/world.json, the countries for the travel globe, from the website's map.

    python3 tools/make_world.py ../WebSite/assets/data/countries-110m.json

The website's globe (assets/js/travel-map.js) draws Natural Earth's 1:110m countries (public
domain) from a TopoJSON file. This decodes it into plain rings of [longitude, latitude]
(rounded to 0.01 degrees), one entry per country with the same names the website matches trip
countries against, Antarctica left out as on the website.
"""
import json
import sys
from pathlib import Path

topo = json.loads(Path(sys.argv[1]).read_text())
sx, sy = topo['transform']['scale']
tx, ty = topo['transform']['translate']

arcs = []
for arc in topo['arcs']:
    x = y = 0
    pts = []
    for dx, dy in arc:
        x += dx
        y += dy
        pts.append((round(x * sx + tx, 2), round(y * sy + ty, 2)))
    arcs.append(pts)


def ring(indexes):
    out = []
    for i in indexes:
        pts = arcs[i] if i >= 0 else arcs[~i][::-1]
        out.extend(pts if not out else pts[1:])
    return out


countries = []
for g in topo['objects']['countries']['geometries']:
    name = g.get('properties', {}).get('name', '')
    if name == 'Antarctica' or g['type'] not in ('Polygon', 'MultiPolygon'):
        continue
    polys = [g['arcs']] if g['type'] == 'Polygon' else g['arcs']
    rings = [ring(r) for p in polys for r in p]
    countries.append({'n': name, 'r': [[c for pt in r for c in pt] for r in rings]})

out = Path(__file__).resolve().parent.parent / 'assets' / 'data' / 'world.json'
out.write_text(json.dumps({'source': 'Natural Earth 1:110m (public domain), via the Nestiy website', 'countries': countries}, separators=(',', ':')))
print(len(countries), 'countries ->', out, out.stat().st_size // 1024, 'KB')
