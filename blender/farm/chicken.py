import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from lib import *

reset()
W = mat('羽毛白', '#f7f1e6')
RED = mat('雞冠紅', '#e0453a')
Y = mat('嘴黃', '#f2b33d')
O = mat('腳橘', '#ee9a3a')
BK = mat('眼黑', '#2a1f1c', 0.25)
HL = mat('眼光', '#ffffff', 0.2)
PK = mat('腮紅', '#f4a3a8')

root = pivot('Chicken', (0, 0, 0))
body = pivot('Body', (0, 0, 0.42), root)
blob('身體', W, (0, 0.05, 0.22), (0.46, 0.5, 0.42), body)
blob('胸毛', W, (0, -0.22, 0.2), (0.36, 0.3, 0.34), body)

head = pivot('Head', (0, -0.1, 0.5), body)
blob('頭', W, (0, 0, 0.28), (0.4, 0.37, 0.38), head)
blob('雞冠1', RED, (0, -0.06, 0.66), (0.07, 0.09, 0.1), head)
blob('雞冠2', RED, (0, 0.07, 0.68), (0.07, 0.09, 0.11), head)
blob('雞冠3', RED, (0, 0.19, 0.62), (0.06, 0.08, 0.09), head)
cone('嘴', Y, (0, -0.33, 0.24), 0.1, 0.0, 0.17, head, rot=(math.radians(90), 0, 0))
blob('肉垂', RED, (0, -0.32, 0.12), (0.05, 0.04, 0.07), head)
for s in (-1, 1):
    eye('眼', '左' if s > 0 else '右', (s * 0.17, -0.31, 0.32), 0.06, head, BK, HL)
    blob('腮紅' + ('左' if s > 0 else '右'), PK, (s * 0.26, -0.27, 0.2), (0.07, 0.02, 0.045), head, rot=(0, 0, s * 0.5), seg=14)

wings = []
for s, n in ((1, 'WingL'), (-1, 'WingR')):
    w = pivot(n, (s * 0.42, 0.02, 0.36), body)
    blob('翅膀', W, (s * 0.06, 0.04, -0.1), (0.1, 0.27, 0.2), w, rot=(0.35, 0, 0))
    wings.append((w, s))

tail = pivot('Tail', (0, 0.42, 0.3), body)
for i, (y, z, rx) in enumerate([(0.08, 0.12, -0.6), (0.0, 0.2, -0.25), (-0.08, 0.06, -0.9)]):
    blob(f'尾羽{i}', W, (0, y + 0.06, z), (0.11, 0.09, 0.2), tail, rot=(rx, 0, 0))

legs = []
for s, n in ((1, 'LegL'), (-1, 'LegR')):
    lg = pivot(n, (s * 0.17, 0.02, 0.32), root)
    capsule('腿', O, (0, 0, -0.32), 0.035, 0.22, lg)
    for k, a in enumerate((-0.5, 0, 0.5)):
        capsule(f'腳趾{k}', O, (0, 0, -0.3), 0.03, 0.08, lg, rot=(math.radians(90) - 0.05, 0, a))
    legs.append((lg, s))

anims = {
    'idle': (60, {
        body: lambda t: dict(loc=(0, 0, 0.012 * sin(t, 2)), scale=(1 + 0.02 * sin(t, 2), 1, 1 - 0.015 * sin(t, 2))),
        head: lambda t: dict(rot=(0.35 * max(0, sin(t, 1, 0.1)) ** 6, 0, 0.18 * sin(t, 1, 0.6))),
        tail: lambda t: dict(rot=(0, 0.2 * sin(t, 3), 0)),
        wings[0][0]: lambda t: dict(rot=(0, -0.08 * sin(t, 2), 0)),
        wings[1][0]: lambda t: dict(rot=(0, 0.08 * sin(t, 2), 0)),
    }),
    'walk': (24, {
        body: lambda t: dict(loc=(0, 0, 0.04 * abs(sin(t))), rot=(0, 0.08 * sin(t), 0)),
        head: lambda t: dict(loc=(0, -0.05 * sin(t, 2), 0), rot=(0.12 * sin(t, 2), 0, 0)),
        tail: lambda t: dict(rot=(0, 0.15 * sin(t), 0)),
        wings[0][0]: lambda t: dict(rot=(0, -0.35 - 0.25 * sin(t, 2), 0)),
        wings[1][0]: lambda t: dict(rot=(0, 0.35 + 0.25 * sin(t, 2), 0)),
        legs[0][0]: lambda t: dict(rot=(0.55 * sin(t), 0, 0)),
        legs[1][0]: lambda t: dict(rot=(-0.55 * sin(t), 0, 0)),
    }),
}
import corrupt
anims = corrupt.apply(corrupt.level(), dict(head=head, eyes=[(0.17, -0.31, 0.32), (-0.17, -0.31, 0.32)], eye_r=0.06,
                      third=(0, -0.33, 0.47), mouth=(0, -0.35, 0.13), mouth_w=0.12, body=body,
                      body_c=(0, 0.05, 0.22), body_r=(0.46, 0.5, 0.42), s=0.8), anims)
bake(anims)
export(sys.argv[-1])
