import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from quad import *

reset()
random.seed(7)
WOOL = mat('羊毛', '#fbf7ee', 0.95)
FACE = mat('臉', '#5e4a43')
EARIN = mat('耳內', '#e8a3a6')
HOOF = mat('蹄', '#2e2421')
BK = mat('眼黑', '#1b1412', 0.25)
HL = mat('眼光', '#ffffff', 0.2)
BL = mat('腮紅', '#e98b93')

root = pivot('Sheep', (0, 0, 0))
body = pivot('Body', (0, 0.05, 0.7), root)
# fluffy body: a core plus puffs on a jittered ellipsoid shell
blob('羊毛核心', WOOL, (0, 0.05, 0.02), (0.5, 0.58, 0.44), body)
k = 0
for i in range(7):
    lat = -0.35 + i * 0.22
    n = int(5 + 7 * math.cos(lat))
    for j in range(n):
        lon = 2 * math.pi * (j + 0.5 * (i % 2)) / n
        x = 0.5 * math.cos(lat) * math.cos(lon)
        y = 0.05 + 0.58 * math.cos(lat) * math.sin(lon)
        z = 0.02 + 0.44 * math.sin(lat)
        r = 0.15 + random.uniform(-0.02, 0.03)
        blob(f'毛球{k}', WOOL, (x * 0.93, y * 0.95, z * 0.93), (r, r, r * 0.9), body, seg=14)
        k += 1

head = pivot('Head', (0, -0.55, 0.3), body)
head.scale = (1.3, 1.3, 1.3)
blob('臉', FACE, (0, -0.1, 0.1), (0.33, 0.3, 0.38), head)
blob('嘴巴', FACE, (0, -0.28, -0.04), (0.22, 0.14, 0.15), head)
for i, (x, z, r) in enumerate([(0, 0.48, 0.15), (-0.15, 0.42, 0.13), (0.15, 0.42, 0.13), (-0.08, 0.38, 0.12), (0.08, 0.38, 0.12), (0, 0.38, 0.12)]):
    blob(f'瀏海{i}', WOOL, (x, -0.12 + (0.0 if i else 0.05), z), (r, r, r * 0.85), head, seg=14)
for s in (1, -1):
    side = '左' if s > 0 else '右'
    eye('眼', side, (s * 0.14, -0.37, 0.16), 0.06, head, BK, HL)
    blob('腮紅' + side, BL, (s * 0.21, -0.33, 0.0), (0.06, 0.025, 0.04), head, rot=(0, 0, -s * 0.5), seg=12)
blob('鼻', BK, (0, -0.41, -0.02), (0.04, 0.02, 0.025), head, seg=10)
ears = []
for s, n in ((1, 'EarL'), (-1, 'EarR')):
    e = pivot(n, (s * 0.3, -0.08, 0.22), head)
    blob('耳朵', FACE, (s * 0.12, 0, 0), (0.15, 0.06, 0.08), e, rot=(0, -s * 0.35, 0))
    blob('耳內', EARIN, (s * 0.13, -0.035, 0.0), (0.1, 0.03, 0.05), e, rot=(0, -s * 0.35, 0))
    ears.append((e, s))

tail = pivot('Tail', (0, 0.62, 0.12), body)
blob('尾巴', WOOL, (0, 0.04, 0), (0.12, 0.1, 0.12), tail, seg=14)

legs = legs4(root, FACE, HOOF, 0.23, -0.22, 0.32, 0.5, 0.085, hoof_h=0.06)
import corrupt
an = quad_anims(body, head, tail, legs, ears, tail_axis=1, swing=0.5, step=0.04)
an = corrupt.apply(corrupt.level(), dict(head=head, eyes=[(0.14, -0.37, 0.16), (-0.14, -0.37, 0.16)], eye_r=0.06,
                   third=(0, -0.375, 0.27), mouth=(0, -0.41, -0.1), mouth_w=0.1, body=body,
                   body_c=(0, 0.05, 0.02), body_r=(0.62, 0.7, 0.56), s=1.0), an)
bake(an)
export(sys.argv[-1])
