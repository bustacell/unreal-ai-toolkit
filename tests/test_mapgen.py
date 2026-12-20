"""Tests for the level generator (t3d.py, nali_shrine.py, map_check.py, zfight.py); no game files needed.

    python -m unittest discover -s tests -v
"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'tools', 'mapgen'))
import map_check  # noqa: E402
import nali_shrine  # noqa: E402
import t3d  # noqa: E402
import zfight  # noqa: E402


def check(m):
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, 'a.t3d')
        m.write(p)
        return map_check.check_t3d(p), map_check.parse_t3d(p)


def room():
    m = t3d.Map('Room', 'test')
    m.box('CSG_Subtract', (-512, -512, 0), (512, 512, 256), 'stone')
    m.actor('PlayerStart', (-300, 0, 40))
    return m


class Shrine(unittest.TestCase):
    def test_the_example_level_is_sound(self):
        rep, (_, actors) = check(nali_shrine.build('NyLeve', 'T', 'A'))
        self.assertEqual([i for i in rep.items if i['level'] != 'NOTE'], [])
        exits = [a for a in actors if a['cls'] == 'Teleporter']
        self.assertEqual([a['props']['URL'] for a in exits], ['"NyLeve#"'])
        single = [a for a in actors if a['cls'] == 'PlayerStart' and a['props'].get('bSinglePlayerStart') != 'False']
        self.assertEqual(len(single), 1)


class Check(unittest.TestCase):
    def levels(self, m):
        return {i['check']: i['level'] for i in check(m)[0].items}

    def test_a_node_in_a_wall_is_found(self):
        m = room()
        m.box('CSG_Add', (0, 0, 0), (128, 128, 128), 'stone')
        m.actor('PathNode', (64, 64, 40))
        self.assertIn('bot path', self.levels(m))

    def test_a_ledge_needs_a_way_up(self):
        for stairs in (False, True):
            m = room()
            m.box('CSG_Add', (256, -512, 0), (512, 512, 96), 'stone')
            m.actor('PathNode', (400, 0, 136))
            if stairs:
                m.stairs((64, 0), '+x', 6, 16, 32, 256, 'stone', 'stone')
            self.assertEqual('route' in self.levels(m), not stairs)


class ZFighting(unittest.TestCase):
    def test_surfaces_in_one_plane_fight(self):
        def face(z, name):
            return dict(v=[[0, 0, z], [100, 0, z], [100, 100, z], [0, 100, z]], n=(0, 0, 1), two=False, opaque=True, name=name)
        for gap, n in ((0.0, 1), (0.5, 1), (2.0, 0)):
            self.assertEqual(len(zfight.find([face(0, 'a'), face(gap, 'b')], 0.9, 1.0)), n)


if __name__ == '__main__':
    unittest.main()
