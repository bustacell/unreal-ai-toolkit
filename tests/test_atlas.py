"""Tests for the atlas (atlas_read.py, campaign.py) on made-up maps; no game files needed.

    python -m unittest discover -s tests -v
"""
import os
import sys
import unittest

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
