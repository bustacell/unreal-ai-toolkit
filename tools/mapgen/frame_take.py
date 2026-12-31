# Unreal 227 only. See docs/FRAME-TAKES.md.
"""Write a DDFrame shot list without changing game settings or launching the game."""

import argparse
import json
from pathlib import Path


def number(x, low=-1e6, high=1e6, integer=False):
    if type(x) not in ((int,) if integer else (int, float)) or not low <= x <= high:
        raise ValueError(f'Invalid number {x!r}, expected {low} to {high}')
    return x


def vector(v):
    if not isinstance(v, list) or len(v) != 3:
        raise ValueError('Need [x,y,z]')
    return '(X=%.6f,Y=%.6f,Z=%.6f)' % tuple(number(x) for x in v)


def build(plan, stride=1):
    shots, lamps, tests = plan['shots'], plan.get('lights', []), plan.get('tests', [])
    if not 1 <= len(shots) <= 128 or max(len(lamps), len(tests)) > 32:
        raise ValueError('Use 1 to 128 shots, up to 32 lights and up to 32 traces')
    number(stride, 1, 100000, True)
    lines = [
        '[DDFrame.FrameEye]',
        f'Count={len(shots)}',
        f'Stride={stride}',
        f'LampCount={len(lamps)}',
        f'TestCount={len(tests)}',
    ]
    frames = 0

    def put(i, **fields):
        lines.extend(f'{k}[{i}]={v}' for k, v in fields.items())

    for i, shot in enumerate(shots):
        eye, look = shot['eye'], shot['look']
        end, aim = shot.get('end', eye), shot.get('aim', look)
        if eye == look or end == aim:
            raise ValueError('Camera needs a direction')
        fov = number(shot.get('fov', 90), 1, 170)
        n = number(shot['frames'], 1, 100000, True)
        frames += len(range(0, n, stride))
        put(
            i,
            P=vector(eye),
            Q=vector(end),
            A=vector(look),
            B=vector(aim),
            F=fov,
            G=number(shot.get('end_fov', fov), 1, 170),
            N=n,
            Arc=number(shot.get('arc', 0)),
            Runner=int('run' in shot),
        )
        if 'run' in shot:
            start, finish = shot['run']
            put(i, StartRun=vector(start), EndRun=vector(finish))
    for i, light in enumerate(lamps):
        put(
            i,
            LampPos=vector(light['at']),
            **{key: number(light[key.lower()], 0, 255, True) for key in ('Hue', 'Sat', 'Radius', 'Bright')},
        )
    for i, test in enumerate(tests):
        put(i, TestFrom=vector(test['from']), TestTo=vector(test['to']))
    return '\n'.join(lines) + '\n', frames


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('plan', type=Path)
    parser.add_argument('output', type=Path, help='New DDFrame.ini')
    parser.add_argument('--stride', type=int, default=1, help='Capture every Nth frame for a proof')
    args = parser.parse_args()
    if args.output.name.lower() != 'ddframe.ini':
        parser.error('Output filename must be DDFrame.ini')
    try:
        text, count = build(json.loads(args.plan.read_text(encoding='utf-8-sig')), args.stride)
    except (ValueError, TypeError, KeyError) as exc:
        parser.error(str(exc))
    with args.output.open('x', encoding='ascii') as f:
        f.write(text)
    print(f'Expect {count} screenshots')
