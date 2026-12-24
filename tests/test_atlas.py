"""Tests for the atlas (atlas_read.py, campaign.py) on made-up maps; no game files needed.

    python -m unittest discover -s tests -v
"""
import json
import os
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'tools', 'atlas'))
import atlas_read  # noqa: E402
import campaign  # noqa: E402


def square(x0, y0, x1, y1, z=0.0):
    return dict(v=[[x0, y0, z], [x1, y0, z], [x1, y1, z], [x0, y1, z]], z=z)


def maps(**exits):
    return {k.lower(): dict(map=k, things=[dict(exitTo=x) for x in v]) for k, v in exits.items()}


class Reader(unittest.TestCase):
    def test_exit_map(self):
        for url, want in (('Dig#EnterDig?peer', 'Dig'), ('Chizra.unr#in', 'Chizra'), ('SameMapTag', None),
                          ('#tag', None), ('', None), (None, None)):
            self.assertEqual(atlas_read.exit_map(url), want)

    def test_stacked_floors_are_two_levels(self):
        stacked = [square(0, 0, 1000, 1000), square(0, 0, 1000, 1000, 512)]
        beside = [square(0, 0, 1000, 1000), square(1000, 0, 2000, 1000, 512)]
        self.assertEqual(len(atlas_read.split_levels(stacked)), 2)
        self.assertEqual(len(atlas_read.split_levels(beside)), 1)
        self.assertEqual(len(atlas_read.split_levels(beside, cuts=[256])), 2)

    def test_floor_nobody_plays_on_is_dropped(self):
        room, sky = square(0, 0, 500, 500), square(5000, 5000, 5500, 5500)
        self.assertEqual(atlas_read.playable_floors([room, sky], [(250, 250, 50)]), [room])


class Deleted(unittest.TestCase):
    """What a mapper deleted can still be in the file, marked bDeleteMe. The game never shows it."""

    def test_deleted_things_stay_deleted(self):
        import ut_map
        rows = [('Model0', 'Model', {}), ('Start0', 'PlayerStart', {}), ('Start1', 'PlayerStart', dict(bDeleteMe=True)),
                ('Start2', 'PlayerStart', dict(bDeleteMe=False)), ('Lift1', 'Mover', dict(bDeleteMe=True))]
        props = [dict(p, Location=[250, 250, 50]) for _, _, p in rows]
        pkg = mock.Mock(data=b'', exports=[dict(name=n, cls=c, size=1, off=i, flags=0)
                                           for i, (n, c, _) in enumerate(rows)])
        pkg.class_name = lambda e: e['cls']
        floor = ([(0, 0, 0), (500, 0, 0), (500, 500, 0), (0, 500, 0)], (0, 0, 1), 0, None)
        with mock.patch.multiple(atlas_read, model_polys=lambda *a: [floor], read_level_specs=lambda p: [],
                                 actor_props=lambda p, e: (props[e['off']], 0)), \
                mock.patch.multiple(atlas_read.unrpkg, open_package=lambda p: pkg, read_imports=lambda p: []):
            got = atlas_read.read_map('DM-Test.unr')
        self.assertEqual([t['name'] for t in got['things']], ['Start0', 'Start2'])
        self.assertEqual((sorted(got['nav']['points']), got['movers']), (['Start0', 'Start2'], []))

        out = os.path.join(self.dir(), 'map.json')
        with mock.patch.multiple(ut_map, Package=lambda p: pkg, load_full_imports=lambda p: None,
                                 read_model=lambda p, e: ([], [], [], [], []),
                                 read_props=lambda p, r: dict(props[r.p])), \
                mock.patch.object(sys, 'argv', ['ut_map.py', 'DM-Test.unr', out]), mock.patch('builtins.print'):
            ut_map.main()
        with open(out) as f:
            self.assertEqual([a['name'] for a in json.load(f)['actors']], ['Start0', 'Start2'])

    def dir(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        return d.name


class Campaign(unittest.TestCase):
    def test_order_follows_the_exits(self):
        c = campaign.campaigns(maps(First=['Second'], Second=['Side', 'Third', 'First2'], Side=['Second'],
                                    Third=[], Arena=[]))
        self.assertEqual(len(c), 1)
        self.assertEqual((c[0]['name'], c[0]['order']), ('First', ['first', 'second', 'side', 'third']))
        self.assertIn(['side', 'second'], c[0]['links'])

    def test_the_stock_campaign_has_its_name(self):
        self.assertEqual(campaign.campaigns(maps(Vortex2=['NyLeve'], NyLeve=[]))[0]['name'], 'Unreal')

    def test_an_exit_to_itself_does_not_count(self):
        self.assertEqual(campaign.exits_of(maps(A=['a', 'B', 'b'])['a']), ['B'])


if __name__ == '__main__':
    unittest.main()
