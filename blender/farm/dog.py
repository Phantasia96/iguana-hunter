import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from quad import *

reset()
FUR = mat('毛色', '#d9a066')
WH = mat('白毛', '#fbf3e6')
EAR = mat('耳朵', '#a8683c')
NOSE = mat('鼻子', '#2a1f1c', 0.3)
TONG = mat('舌頭', '#ef7f8a')
COL = mat('項圈', '#3f8fd6', 0.5)
TAG = mat('牌子', '#f2c14e', 0.35)
BK = mat('眼黑', '#2a1f1c', 0.25)
HL = mat('眼光', '#ffffff', 0.2)
BL = mat('腮紅', '#f29a9a')

root = pivot('Dog', (0, 0, 0))
body = pivot('Body', (0, 0.08, 0.55), root)
blob('身體', FUR, (0, 0.04, 0), (0.36, 0.5, 0.34), body)
blob('肚子', WH, (0, -0.12, -0.06), (0.28, 0.34, 0.27), body)
torus('項圈', COL, (0, -0.33, 0.17), 0.26, 0.04, body, rot=(1.25, 0, 0))
blob('名牌', TAG, (0, -0.46, -0.1), (0.06, 0.02, 0.06), body, seg=12)

head = pivot('Head', (0, -0.38, 0.3), body)
blob('頭', FUR, (0, -0.04, 0.22), (0.46, 0.4, 0.42), head)
blob('嘴邊', WH, (0, -0.36, 0.08), (0.21, 0.14, 0.14), head)
blob('額頭白', WH, (0, -0.36, 0.33), (0.06, 0.04, 0.12), head, seg=12)
blob('鼻子', NOSE, (0, -0.5, 0.15), (0.07, 0.04, 0.05), head, seg=14)
blob('舌頭', TONG, (0.04, -0.46, -0.01), (0.05, 0.035, 0.06), head, rot=(0.3, 0, 0), seg=12)
for s in (1, -1):
    side = '左' if s > 0 else '右'
    eye('眼', side, (s * 0.17, -0.4, 0.3), 0.065, head, BK, HL)
    blob('腮紅' + side, BL, (s * 0.29, -0.33, 0.14), (0.07, 0.025, 0.045), head, rot=(0, 0, -s * 0.6), seg=12)
ears = []
for s, n in ((1, 'EarL'), (-1, 'EarR')):
    e = pivot(n, (s * 0.33, -0.02, 0.46), head)
    blob('耳朵', EAR, (s * 0.08, 0, -0.16), (0.1, 0.07, 0.22), e, rot=(0, -s * 0.45, 0))
    ears.append((e, s))

tail = pivot('Tail', (0, 0.48, 0.12), body)
capsule('尾巴', FUR, (0, 0.02, -0.02), 0.06, 0.22, tail, rot=(-0.55, 0, 0))
blob('尾巴尖', WH, (0, 0.2, 0.3), (0.065, 0.065, 0.08), tail, rot=(-0.55, 0, 0), seg=14)

legs = legs4(root, FUR, WH, 0.18, -0.2, 0.32, 0.42, 0.09, hoof_h=0.08, hoof_m_scale=1.15)
an = quad_anims(body, head, None, legs, ears, swing=0.6, step=0.05, walk_frames=22)
# happy wagging tail (side to side around the up axis)
an['idle'][1][tail] = lambda t: dict(rot=(0, 0, 0.45 * sin(t, 4)))
an['walk'][1][tail] = lambda t: dict(rot=(0, 0, 0.6 * sin(t, 3)))
an['idle'][1][head] = lambda t: dict(rot=(0.05 * sin(t, 1), 0.22 * max(0, sin(t, 1, 0.2)) ** 3, 0.08 * sin(t, 1, 0.3)))
bake(an)
export(sys.argv[-1])
