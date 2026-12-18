import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from quad import *

reset()
PK = mat('豬粉', '#f3a2ad')
PK2 = mat('鼻子粉', '#e8838f')
DK = mat('鼻孔', '#b5606c')
HOOF = mat('蹄', '#9c5a52')
BK = mat('眼黑', '#2a1f1c', 0.25)
HL = mat('眼光', '#ffffff', 0.2)
BL = mat('腮紅', '#f08a96')

root = pivot('Pig', (0, 0, 0))
body = pivot('Body', (0, 0.05, 0.6), root)
blob('身體', PK, (0, 0.05, 0), (0.5, 0.6, 0.44), body)

head = pivot('Head', (0, -0.42, 0.22), body)
blob('頭', PK, (0, -0.08, 0.2), (0.52, 0.46, 0.47), head)
blob('鼻子', PK2, (0, -0.52, 0.1), (0.2, 0.09, 0.15), head, seg=24)
for s in (1, -1):
    blob('鼻孔' + ('左' if s > 0 else '右'), DK, (s * 0.075, -0.6, 0.1), (0.035, 0.02, 0.055), head, seg=12)
    eye('眼', '左' if s > 0 else '右', (s * 0.2, -0.49, 0.33), 0.065, head, BK, HL)
    blob('腮紅' + ('左' if s > 0 else '右'), BL, (s * 0.31, -0.45, 0.13), (0.085, 0.03, 0.055), head, rot=(0, 0, -s * 0.6), seg=14)
ears = []
for s, n in ((1, 'EarL'), (-1, 'EarR')):
    e = pivot(n, (s * 0.3, -0.12, 0.58), head)
    blob('耳朵', PK, (s * 0.08, -0.06, 0.02), (0.15, 0.05, 0.17), e, rot=(-0.9, s * 0.45, 0), squash=lambda v: Vector((v.x * (1 - 0.6 * max(0, v.z) / 0.17), v.y, v.z)))
    blob('耳內', PK2, (s * 0.08, -0.1, 0.0), (0.09, 0.02, 0.11), e, rot=(-0.9, s * 0.45, 0))
    ears.append((e, s))

tail = pivot('Tail', (0, 0.63, 0.12), body)
for i in range(14):
    a = i / 13 * 1.6 * 2 * math.pi
    rr = 0.07
    blob(f'尾巴{i}', PK, (rr * math.cos(a), 0.03 + i * 0.006, 0.05 + rr * math.sin(a)), (0.03,) * 3, tail, seg=10)

legs = legs4(root, PK, HOOF, 0.25, -0.22, 0.32, 0.45, 0.11)
import corrupt
an = quad_anims(body, head, tail, legs, ears, tail_axis=1, swing=0.55, step=0.04)
an = corrupt.apply(corrupt.level(), dict(head=head, eyes=[(0.2, -0.49, 0.33), (-0.2, -0.49, 0.33)], eye_r=0.065,
                   third=(0, -0.45, 0.52), mouth=(0, -0.47, -0.07), mouth_w=0.13, body=body,
                   body_c=(0, 0.05, 0), body_r=(0.5, 0.6, 0.44), s=1.0), an)
bake(an)
export(sys.argv[-1])
