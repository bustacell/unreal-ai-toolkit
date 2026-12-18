"""A small single-player level for Unreal, written as code: an entry chamber, a torch-lit Nali shrine hall with two
galleries, a dais and pillars, and an exit chamber whose teleporter leads to the next map. Monsters guard the hall,
items are spread along the way, and extra player starts make it playable as deathmatch / coop too.

  python tools\\mapgen\\nali_shrine.py output\\mapgen\\AIShrine.t3d [--next NyLeve] [--title "..."] [--author "..."]
  .\\tools\\mapgen\\Build-Map.ps1 -T3D output\\mapgen\\AIShrine.t3d -Map AIShrine -TexturePackages Ancient

Uses only stock textures from Ancient.utx. Units: Unreal units (uu), floor of the hall at Z = 0.
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from t3d import Map, Tex  # noqa: E402

FLOOR, WALL, TRIM, CEIL = 'floor2', 'brixg', 'trim2a', 'aceilin1'
PILLAR, DAIS, TREAD, RISER = 'column3', 'az-floor', 'floor2b', 'trim1a'
HALL = 1024          # half size of the shrine hall
HALL_H = 768
GAL_Y = 704          # galleries: solid ledges along both long walls, 256 high
GAL_Z = 256


def build(next_map, title, author):
    m = Map(title, author, ideal='1-8')
    room = {'top': CEIL, 'bottom': FLOOR, 'all': WALL}

    # ---- carve the rooms (subtract) ------------------------------------------------------------------------
    m.box('CSG_Subtract', (-2600, -256, 0), (-2088, 256, 320), room)        # entry chamber
    m.box('CSG_Subtract', (-2096, -128, 0), (-HALL + 8, 128, 256), room)    # west corridor
    m.box('CSG_Subtract', (-HALL, -HALL, 0), (HALL, HALL, HALL_H), room)    # shrine hall
    m.box('CSG_Subtract', (HALL - 8, -128, 0), (2096, 128, 256), room)      # east corridor
    m.box('CSG_Subtract', (2088, -256, 0), (2600, 256, 320), room)          # exit chamber

    # ---- galleries, stairs, dais, pillars (add) ------------------------------------------------------------
    for s in (1, -1):
        y0, y1 = (GAL_Y, HALL) if s > 0 else (-HALL, -GAL_Y)
        m.box('CSG_Add', (-HALL, y0, 0), (HALL, y1, GAL_Z), {'top': FLOOR, 'all': Tex(TRIM, vtop=GAL_Z)})
        # 16 steps of 16 uu from the dais edge up to the gallery
        m.stairs((0, s * (GAL_Y - 512)), '+y' if s > 0 else '-y', 16, 16, 32, 256, TREAD, RISER)
    m.box('CSG_Add', (-256, -192, 0), (256, 192, 24), {'top': DAIS, 'all': RISER})
    for x in (-640, 640):
        for y in (-448, 448):
            m.prism('CSG_Add', (x, y), 72, 0, HALL_H, 8, Tex(PILLAR, fit=256))

    # ---- lights: warm torch light in the hall, cooler in the chambers -------------------------------------
    for x in (-640, 640):
        for y in (-448, 448):
            m.light((x, y, 520), bright=150, hue=24, sat=96, radius=40, effect='LE_FireWaver')
    for x in (-768, 0, 768):
        for s in (1, -1):  # torches on the back walls of the galleries
            m.actor('Sconce', (x, s * (HALL - 20), GAL_Z + 150), (0, 16384 * (-s), 0))
            m.light((x, s * (HALL - 90), GAL_Z + 180), bright=130, hue=24, sat=110, radius=26, effect='LE_FireWaver')
    m.light((0, 0, 600), bright=110, hue=150, sat=180, radius=48)           # pale light over the dais
    for x in (-2344, -1560, 1560, 2344):
        m.light((x, 0, 220), bright=140, hue=160 if x < 0 else 30, sat=140, radius=26)

    # ---- player: single-player start, extra starts for coop / deathmatch ---------------------------------
    m.actor('PlayerStart', (-2470, 0, 40), (0, 0, 0))
    for loc, yaw in (((-800, -560, 40), 0), ((800, 560, 40), 32768), ((-800, 860, GAL_Z + 40), 0),
                     ((800, -860, GAL_Z + 40), 32768)):
        m.actor('PlayerStart', loc, (0, yaw, 0), bSinglePlayerStart='False')

    # ---- items ------------------------------------------------------------------------------------------
    m.actor('ASMD', (0, 0, 64))
    for loc in ((-200, 0, 48), (200, 0, 48)):
        m.actor('ASMDAmmo', loc)
    m.actor('Health', (-2500, 160, 32))
    m.actor('Bandages', (-1500, 64, 24))
    m.actor('Health', (-900, 900, GAL_Z + 32))
    m.actor('Health', (900, -900, GAL_Z + 32))
    m.actor('Armor', (0, 880, GAL_Z + 32))
    m.actor('Stinger', (0, -880, GAL_Z + 32))
    m.actor('StingerAmmo', (160, -880, GAL_Z + 32))
    m.actor('SuperHealth', (2250, 180, 48))

    # ---- creatures --------------------------------------------------------------------------------------
    m.actor('Nali', (-2400, -160, 48), (0, 0, 0))                           # a friendly greeter
    m.actor('Pupae', (-1400, 40, 32), (0, 32768, 0))
    m.actor('Krall', (-500, -860, GAL_Z + 48), (0, 0, 0))
    m.actor('Krall', (500, -860, GAL_Z + 48), (0, 32768, 0))
    m.actor('SkaarjWarrior', (0, 860, GAL_Z + 56), (0, 49152, 0))
    m.actor('LesserBrute', (1400, 0, 64), (0, 32768, 0))

    # ---- exit: a teleporter to the next map ------------------------------------------------------------------
    m.actor('Teleporter', (2520, 0, 64), URL=f'"{next_map}#"' if next_map else '""', bEnabled='True')

    # ---- bot / monster paths ----------------------------------------------------------------------------
    for x in (-2400, -1800, -1300):
        m.actor('PathNode', (x, 0, 40))
    for x in (-800, 800):
        for y in (-560, 560):
            m.actor('PathNode', (x, y, 40))
    for x in (-800, 0, 800):
        for y in (-860, 860):
            m.actor('PathNode', (x, y, GAL_Z + 40))
    for s in (1, -1):  # up each stair: 40 above the tread under the node (step k tops at 16 k)
        for y in (300, 448, 560):
            step = (y - (GAL_Y - 512)) // 32 + 1
            m.actor('PathNode', (0, s * y, 16 * step + 40))
    for x in (1300, 1800, 2300):
        m.actor('PathNode', (x, 0, 40))
    return m


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('out')
    ap.add_argument('--next', default='NyLeve', help='map the exit teleporter leads to ("" = none)')
    ap.add_argument('--title', default='Shrine of the Machine')
    ap.add_argument('--author', default=os.environ.get('MAPGEN_AUTHOR', 'Unreal AI Toolkit mapgen'))
    a = ap.parse_args(argv)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    nb, na = build(a.next, a.title, a.author).write(a.out)
    print(f'wrote {a.out}: {nb} brushes, {na} actors')


if __name__ == '__main__':
    main()
