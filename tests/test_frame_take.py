import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools' / 'mapgen'))
from frame_take import build


class FrameTake(unittest.TestCase):
    def setUp(self):
        self.shot = dict(eye=[10, 20, 30], look=[0, 0, 0], frames=5)

    def test_stride_restarts_each_shot(self):
        text, count = build(
            dict(
                shots=[self.shot, dict(self.shot, run=[[1, 2, 3], [4, 5, 6]])],
                lights=[dict(at=[1, 2, 3], hue=128, sat=32, radius=30, bright=77)],
                tests=[{'from': [1, 1, 1], 'to': [0, 0, 0]}],
            ),
            2,
        )
        self.assertEqual(count, 6)
        for setting in [
            'Runner[0]=0',
            'Runner[1]=1',
            'Bright[0]=77',
            'TestCount=1',
            'Q[1]=(X=10.000000,Y=20.000000,Z=30.000000)',
        ]:
            self.assertIn(setting, text)

    def test_bounds(self):
        for plan in [
            dict(shots=[]),
            dict(shots=[self.shot] * 129),
            dict(shots=[self.shot], tests=[{}] * 33),
            dict(shots=[dict(self.shot, frames=1.5)]),
            dict(shots=[dict(self.shot, arc=float('nan'))]),
        ]:
            with self.assertRaises(ValueError):
                build(plan)
