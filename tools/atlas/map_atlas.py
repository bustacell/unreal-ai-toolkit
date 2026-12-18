r"""Map atlas: top-down floor plans of Unreal maps, one sheet per level, as PNG and SVG, plus the data as JSON.

  python tools\atlas\map_atlas.py NyLeve DmDeck16 ... [--out output\atlas] [--width 4096] [--paths] [--jobs N]
  python tools\atlas\map_atlas.py --all [--prefix Dm]                  every map in Maps\ and its subfolders
  python tools\atlas\map_atlas.py SkyTown --levels -1215,-799         cut heights by hand
  python tools\atlas\map_atlas.py NyLeve --routes trails.json         routes to draw (JSON of point lists)

Per map: <out>\<map>\<map>.atlas.json (floors, items, spawns, teleporters, jump pads, lifts, bot paths, levels;
see atlas_read.py) and <map>[_L<n>].png/.svg (atlas_draw.py), and for maps with several levels <map>_all.png/.svg.
Only reads map files; maps that can't be read are listed at the end and skipped.
"""
import argparse
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import atlas_draw  # noqa: E402
import atlas_read  # noqa: E402
import unrpkg  # noqa: E402

DEFAULT_OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), 'output', 'atlas')


def safe(name):
    return ''.join('_' if c in '<>:"/\\|?*' else c for c in name)


def build(inst, name, out, width=4096, paths=False, routes=None, cuts=None, rotate=True):
    path = inst.find_map(name)
    atlas = atlas_read.read_map(path, cuts)
    for t in atlas['things']:  # "dig" -> "Dig": the next map's file name as it is spelled on disk
        if t.get('exitTo'):
            try:
                t['exitTo'] = os.path.splitext(os.path.basename(inst.find_map(t['exitTo'])))[0]
            except FileNotFoundError:
                t['exitMissing'] = True
    if not os.path.isfile(name):
        atlas['map'] = name[:-4] if name.lower().endswith('.unr') else name
    d = os.path.join(out, safe(atlas['map']))
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, safe(atlas['map']) + '.atlas.json'), 'w') as f:
        json.dump(atlas, f)
    n = len(atlas['levels'])
    for i in range(n):
        atlas_draw.draw_sheet(atlas, i, os.path.join(d, safe(atlas['map']) + (f'_L{i + 1}' if n > 1 else '')),
                              width, paths, routes, rotate)
    if n > 1:
        atlas_draw.draw_sheet(atlas, 0, os.path.join(d, safe(atlas['map']) + '_all'), width, paths, routes, rotate,
                              overview=True)
    return atlas, d


def _one(job):
    """Worker for --jobs: (root, name, out, width, paths, cuts, rotate) -> (name, summary or None, error)."""
    root, name, out, width, paths, cuts, rotate = job
    try:
        atlas, d = build(unrpkg.Install(root), name, out, width, paths, None, cuts, rotate)
        cats = {}
        for t in atlas['things']:
            cats[t['cat']] = cats.get(t['cat'], 0) + 1
        return name, (f"{atlas['map']}: {len(atlas['levels'])} level(s), "
                      + ', '.join(f'{v} {c}' for c, v in sorted(cats.items())) + f' -> {d}'), None
    except Exception as ex:
        return name, None, str(ex)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('maps', nargs='*')
    ap.add_argument('--all', action='store_true')
    ap.add_argument('--prefix', default='', help='with --all: only maps whose name starts with this (Dm, Sky)')
    ap.add_argument('--out', default=DEFAULT_OUT)
    ap.add_argument('--ut')
    ap.add_argument('--width', type=int, default=4096)
    ap.add_argument('--paths', action='store_true', help='draw the bots\' path network')
    ap.add_argument('--routes', help='match_trails.py JSON with real player routes (one map)')
    ap.add_argument('--levels', default='auto', help='auto, or cut heights z1,z2,... (one map)')
    ap.add_argument('--no-rotate', action='store_true')
    ap.add_argument('--jobs', type=int, default=1, help='maps drawn at the same time (separate processes)')
    a = ap.parse_args(argv)
    root = a.ut or unrpkg.game_root_default()
    inst = unrpkg.Install(root)
    names = list(a.maps)
    if a.all:
        for files in inst.files.values():
            for p, where in files:
                n = os.path.splitext(where.split(':', 1)[1] if ':' in where else os.path.basename(p))[0]
                if (where == 'Maps' or where.lower().endswith('.unr')) and n.lower().startswith(a.prefix.lower()):
                    names.append(n)
        names = sorted(set(names), key=str.lower)
    if not names:
        ap.error('name at least one map, or --all')
    routes = json.load(open(a.routes))['trails'] if a.routes else None
    cuts = None if a.levels == 'auto' else [float(z) for z in a.levels.split(',') if z.strip()]
    failed = []
    t0 = time.time()
    if a.jobs > 1 and not routes:
        from concurrent.futures import ProcessPoolExecutor
        jobs = [(root, n, a.out, a.width, a.paths, cuts, not a.no_rotate) for n in names]
        with ProcessPoolExecutor(a.jobs) as pool:
            for k, (name, summary, err) in enumerate(pool.map(_one, jobs), 1):
                if err:
                    failed.append((name, err))
                    print(f'[{k}/{len(names)}] {name}: skipped ({err})', flush=True)
                else:
                    print(f'[{k}/{len(names)}] {summary}', flush=True)
        names_done = names
    else:
        names_done = []
    for k, name in enumerate([n for n in names if n not in names_done], 1):
        try:
            atlas, d = build(inst, name, a.out, a.width, a.paths, routes, cuts, not a.no_rotate)
            cats = {}
            for t in atlas['things']:
                cats[t['cat']] = cats.get(t['cat'], 0) + 1
            print(f"[{k}/{len(names)}] {atlas['map']}: {len(atlas['levels'])} level(s), "
                  + ', '.join(f'{v} {c}' for c, v in sorted(cats.items())) + f" -> {d}", flush=True)
        except Exception as ex:
            failed.append((name, str(ex)))
            print(f'[{k}/{len(names)}] {name}: skipped ({ex})', flush=True)
    print(f'\n{len(names) - len(failed)} map(s) drawn in {time.time() - t0:.0f} s', end='')
    print(f', {len(failed)} skipped' if failed else '')
    for name, why in failed:
        print(f'  skipped {name}: {why}')
    return 1 if failed and len(failed) == len(names) else 0


if __name__ == '__main__':
    sys.exit(main())
