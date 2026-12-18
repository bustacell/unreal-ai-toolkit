r"""Campaign world map: every single-player level of Unreal and Return to Na Pali as a small floor-plan tile, in the
order the level exits lead from one map to the next, as PNG and SVG plus the chain as JSON.

  python tools\atlas\campaign.py [--atlas output\atlas] [--out output\campaign]

Reads the <map>.atlas.json files that map_atlas.py wrote. A level exit is a Teleporter whose URL names another map
("Dig#EnterDig?peer"); atlas_read.py stores it as exitTo. A campaign starts at a map no other map leads to and that
has an exit itself (deathmatch maps have neither). Each campaign is walked depth first from its start, so side branches
(a map with two exits) follow their parent; every exit link is drawn, also those that jump back.

Writes  <out>\campaigns.json  [{name, start, maps: [{map, title, exits: [map], monsters, items}], links: [[a, b]]}]
        <out>\<Campaign>.png / .svg  one sheet per campaign
"""
import argparse
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import atlas_draw  # noqa: E402

REPO = os.path.dirname(os.path.dirname(HERE))
INK, EDGE, GRID = atlas_draw.INK, atlas_draw.EDGE, (30, 42, 62)
EXIT_COL, START_COL = (255, 214, 90), (120, 255, 170)
# a campaign is named after its first map; the two stock ones get their game's name
NAMES = {'vortex2': 'Unreal', 'upack': 'Return to Na Pali', 'intro1': 'Return to Na Pali',
         'crashsite': 'Return to Na Pali'}


def load(atlas_dir):
    maps = {}
    for d in sorted(os.listdir(atlas_dir)):
        p = os.path.join(atlas_dir, d, d + '.atlas.json')
        if os.path.isfile(p):
            a = json.load(open(p, encoding='utf-8'))
            maps[a['map'].lower()] = a
    return maps


def exits_of(a):
    out = []
    for t in a['things']:
        x = t.get('exitTo')
        if x and x.lower() not in [o.lower() for o in out] and x.lower() != a['map'].lower():
            out.append(x)
    return out


def campaigns(maps):
    links = {k: [x.lower() for x in exits_of(a) if x.lower() in maps] for k, a in maps.items()}
    incoming = {x for v in links.values() for x in v}
    starts = sorted((k for k, v in links.items() if v and k not in incoming), key=lambda k: NAMES.get(k, 'zz' + k))
    seen, out = set(), []
    for s in starts:
        order = []
        stack = [s]
        while stack:  # depth first, first exit first
            k = stack.pop()
            if k in seen:
                continue
            seen.add(k)
            order.append(k)
            stack.extend(reversed(links[k]))
        if len(order) < 2:  # an intermission map whose only exit leads into a campaign already drawn
            continue
        name = NAMES.get(s, maps[s]['map'])
        if any(c['name'] == name for c in out):
            name = f"{name} ({maps[s]['map']})"
        # a link into a map another campaign already took (a shared hub such as the mothership) is not drawn here
        out.append(dict(name=name, start=maps[s]['map'], order=order,
                        links=[[a, b] for a in order for b in links[a] if b in order]))
    return out


def tile_paths(a, size):
    """Floor polygons of a map scaled into a size x size tile: [(points, t 0..1 height)]."""
    floors = a['floors']
    if not floors:
        return []
    x0, y0, z0, x1, y1, z1 = a['bounds']
    span = max(x1 - x0, y1 - y0, 1.0)
    s = size / span
    ox = (size - (x1 - x0) * s) / 2
    oy = (size - (y1 - y0) * s) / 2
    out = []
    for f in sorted(floors, key=lambda f: f['z']):
        pts = [(ox + (p[0] - x0) * s, oy + (p[1] - y0) * s) for p in f['v']]
        out.append((pts, (f['z'] - z0) / max(z1 - z0, 1.0)))
    return out


def draw(camp, maps, out_base, cols=6, tile=300):
    order = camp['order']
    gap_x, gap_y, head = 120, 150, 260
    rows = math.ceil(len(order) / cols)
    W = 120 * 2 + cols * tile + (cols - 1) * gap_x
    H = head + rows * (tile + 70) + (rows - 1) * (gap_y - 70) + 140
    sheet = atlas_draw.Sheet(W, H, INK)
    pos = {}
    for i, k in enumerate(order):
        r, c = divmod(i, cols)
        if r % 2:
            c = cols - 1 - c  # snake: every second row runs right to left
        x = 120 + c * (tile + gap_x)
        y = head + r * (tile + gap_y)
        pos[k] = (x, y)

    sheet.text((120, 70), 'UNREAL MAP ATLAS', 26, (140, 160, 190), 'lt', 'normal', 1.0, 0.35)
    sheet.text((120, 112), camp['name'].upper(), 84, EDGE, 'lt', 'bold')
    sheet.text((120, 210), f"CAMPAIGN WORLD MAP  ·  {len(order)} LEVELS IN EXIT ORDER", 26, (226, 190, 120),
               'lt', 'normal', 1.0, 0.25)

    # links first (under the tiles): straight for the next tile, curved for jumps
    nxt = {order[i]: order[i + 1] for i in range(len(order) - 1)}
    for a, b in camp['links']:
        (ax, ay), (bx, by) = pos[a], pos[b]
        ca = (ax + tile / 2, ay + tile / 2)
        cb = (bx + tile / 2, by + tile / 2)
        if nxt.get(a) == b and ax == bx:
            # row turn: run around the outside of the column so the line misses the labels
            side = ax + tile + 60 if ax > W / 2 else ax - 60
            edge = ax + tile + 10 if ax > W / 2 else ax - 10
            sheet.line([(edge, ca[1]), (side, ca[1]), (side, cb[1]), (edge, cb[1])], EXIT_COL, 5, 0.85)
        elif nxt.get(a) == b:
            sheet.line([ca, cb], EXIT_COL, 5, 0.85)
        else:
            mx, my = (ca[0] + cb[0]) / 2, (ca[1] + cb[1]) / 2
            dx, dy = cb[0] - ca[0], cb[1] - ca[1]
            ln = math.hypot(dx, dy) or 1
            bend = min(260, 0.25 * ln)
            ctrl = (mx - dy / ln * bend, my + dx / ln * bend)
            pts = [((1 - t) ** 2 * ca[0] + 2 * (1 - t) * t * ctrl[0] + t * t * cb[0],
                    (1 - t) ** 2 * ca[1] + 2 * (1 - t) * t * ctrl[1] + t * t * cb[1]) for t in
                   [i / 24 for i in range(25)]]
            sheet.line(pts, EXIT_COL, 3, 0.55, dash=(14, 10))

    for i, k in enumerate(order):
        a = maps[k]
        x, y = pos[k]
        sheet.poly([(x - 10, y - 10), (x + tile + 10, y - 10), (x + tile + 10, y + tile + 10), (x - 10, y + tile + 10)],
                   (14, 21, 34), (60, 78, 104), 2, 1.0)
        for pts, t in tile_paths(a, tile):
            sheet.poly([(x + px, y + py) for px, py in pts], atlas_draw.height_color(t), None, 0, 0.95)
        mons = sum(1 for t in a['things'] if t['cat'] == 'monster')
        title = (a.get('info') or {}).get('Title') or ''
        col = START_COL if i == 0 else EDGE
        sheet.text((x, y + tile + 22), f"{i + 1:02d}  {a['map'].upper()}", 24, col, 'lt', 'bold')
        sub = title.upper() if title and title.lower() != a['map'].lower() else ''
        if len(sub) > 24:
            sub = sub[:23].rstrip() + '…'
        sheet.text((x, y + tile + 54), sub, 17, (150, 168, 196), 'lt', 'normal', 1.0, 0.15)
        sheet.text((x, y + tile + 80), f'{mons} MONSTERS', 17, (226, 190, 120), 'lt', 'normal', 1.0, 0.15)

    os.makedirs(os.path.dirname(os.path.abspath(out_base)), exist_ok=True)
    sheet.svg(out_base + '.svg')
    sheet.png(out_base + '.png')


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--atlas', default=os.path.join(REPO, 'output', 'atlas'))
    ap.add_argument('--out', default=os.path.join(REPO, 'output', 'campaign'))
    ap.add_argument('--cols', type=int, default=6)
    a = ap.parse_args(argv)
    maps = load(a.atlas)
    camps = campaigns(maps)
    data = []
    for c in camps:
        safe = ''.join(ch if ch.isalnum() else '_' for ch in c['name']).strip('_')
        draw(c, maps, os.path.join(a.out, safe), a.cols)
        data.append(dict(name=c['name'], start=c['start'], sheet=safe,
                         maps=[dict(map=maps[k]['map'], title=(maps[k].get('info') or {}).get('Title', ''),
                                    exits=exits_of(maps[k]),
                                    monsters=sum(1 for t in maps[k]['things'] if t['cat'] == 'monster'),
                                    items=sum(1 for t in maps[k]['things']
                                              if t['cat'] in ('weapon', 'ammo', 'health', 'armor', 'powerup')))
                               for k in c['order']],
                         links=[[maps[x]['map'], maps[y]['map']] for x, y in c['links']]))
        print(f"{c['name']}: {len(c['order'])} maps from {c['start']} -> {a.out}\\{safe}.png")
    json.dump(data, open(os.path.join(a.out, 'campaigns.json'), 'w', encoding='utf-8'), indent=1)
    left = [m['map'] for k, m in maps.items() if not any(k in c['order'] for c in camps)]
    print(f'not in a campaign ({len(left)}): ' + ', '.join(sorted(left, key=str.lower)))


if __name__ == '__main__':
    main()
