# 母體 (final boss): grandma, swallowed by her own improvement recipe and fused with every farm animal.
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from lib import *

reset()
random.seed(4)
SKIN = mat('母體皮膚', '#c9a2ae', 0.85)
SKIN2 = mat('母體深皮', '#a87a8c', 0.85)
SPOT = mat('牛斑', '#5a4248')
WOOL = mat('羊毛', '#e8dfe0', 0.95)
COMB = mat('雞冠', '#c9504a')
PIGP = mat('豬耳', '#e2a0a8')
HORN = mat('牛角', '#e8dcc0')
BK = mat('眼黑', '#2a1f1c', 0.25)
HL = mat('眼光', '#ffffff', 0.2)
BLUSH = mat('腮紅', '#ec8f9c')
MOUTH = mat('嘴裡', '#4a1820', 0.6)
TOOTH = mat('牙', '#f3ece0', 0.5)
SCL = mat('眼白', '#efe6e2', 0.4)
RED = emissive('紅瞳', '#ff3b30', 3.0)

R = 2.2
root = pivot('Mother', (0, 0, 0))
body = pivot('Body', (0, 0, 0.2), root)
flat = lambda v: Vector((v.x, v.y, v.z * (0.82 if v.z < 0 else 1.0)))
blob('身體', SKIN, (0, 0, R * 0.9), (R, R * 0.95, R * 0.95), body, seg=48, squash=flat)


def on_body(az, el, k=1.0):
    n = Vector((math.cos(el) * math.sin(az), -math.cos(el) * math.cos(az), math.sin(el)))
    return Vector((0, 0, R * 0.9)) + Vector((n.x * R, n.y * R * 0.95, n.z * R * 0.95)) * k, n


def stuck(name, m, az, el, size, k=0.98, parent=None, seg=20):
    p, n = on_body(az, el, k)
    piv = pivot(name, p, parent or body)
    piv.rotation_euler = (-el + math.pi / 2, 0, az)   # local +Z points out of the body
    blob('形', m, (0, 0, 0), size, piv, seg=seg)
    return piv


# cow patches, wool tufts, chicken comb, pig ears, one horn: the animals it swallowed
for i, (az, el, s) in enumerate([(1.2, 0.3, 0.6), (-1.6, 0.7, 0.5), (2.6, 0.1, 0.7), (-2.4, -0.1, 0.55), (0.9, 1.0, 0.35)]):
    stuck(f'牛斑{i}', SPOT, az, el, (s, s * 0.8, 0.05), 0.985, seg=24)
for i, (az, el) in enumerate([(-0.9, 0.95), (-0.6, 1.1), (-1.2, 1.1), (-0.85, 1.3), (-1.3, 0.8)]):
    stuck(f'羊毛{i}', WOOL, az, el, (0.4, 0.4, 0.32), 0.96)
for i, (az, el) in enumerate([(0.35, 1.25), (0.2, 1.33), (0.5, 1.15)]):
    stuck(f'雞冠{i}', COMB, az, el, (0.18, 0.22, 0.3), 0.99)
for s in (1, -1):
    e = stuck('豬耳' + ('左' if s > 0 else '右'), PIGP, s * 0.75, 0.95, (0.35, 0.12, 0.42), 1.02)
horn = pivot('牛角', on_body(1.15, 1.05, 0.97)[0], body)
horn.rotation_euler = (0, 0.6, 0.3)
cone('角', HORN, (0, 0, 0), 0.16, 0.03, 0.55, horn, seg=14)

# the swallowed grandma: her head grows out of the top, still wearing her glasses
from grandma import grandma_head
gh = grandma_head(body, (0, -1.2, 2.75), 1.9, evil=True)
blob('外婆的嘴', MOUTH, (0, -0.43, 0.2), (0.2, 0.05, 0.07), gh, seg=20)
for i in range(7):
    x = -0.16 + 0.32 * i / 6
    cone(f'外婆的牙{i}', TOOTH, (x, -0.46, 0.25), 0.018, 0.0, 0.05, gh, rot=(math.pi, 0, 0), seg=8)
_eye_s = mat('眼白', '#efe6e2', 0.4)
blob('額頭眼', _eye_s, (0, -0.42, 0.68), (0.09, 0.05, 0.1), gh, seg=16)
blob('額頭眼瞳', RED, (0, -0.465, 0.68), (0.035, 0.02, 0.045), gh, seg=10)

# the mass's own mouth across the belly
face = pivot('Face', (0, -R * 0.93, R * 0.75), body)
mouth = pivot('Mouth', (0, 0.0, -0.45), face)
blob('嘴', MOUTH, (0, 0, 0), (0.95, 0.12, 0.32), mouth, seg=32, squash=lambda v: Vector((v.x, v.y, v.z + 0.15 * (v.x / 0.95) ** 2)))
for i in range(11):
    x = -0.82 + 1.64 * i / 10
    zt = 0.16 + 0.15 * (x / 0.95) ** 2
    cone(f'上牙{i}', TOOTH, (x, -0.1, zt + 0.02), 0.06, 0.0, 0.16, mouth, rot=(math.pi, 0, 0), seg=8)
    if i % 2 == 0 and 0 < i < 10:
        cone(f'下牙{i}', TOOTH, (x, -0.1, -0.28 + 0.1 * (x / 0.95) ** 2), 0.055, 0.0, 0.14, mouth, seg=8)

# grandma's arms reaching out of the sides, sleeves and all
SLEEVE = mat('洋裝', '#7f7098')
ARMSKIN = mat('外婆皮膚', '#b99aa6', 0.8)
garms = []
for i, (az, el) in enumerate([(1.25, 0.15), (-1.25, 0.15), (1.9, -0.25), (-1.9, -0.25)]):
    p, n = on_body(az, el, 0.9)
    a = pivot(f'GArm{i}', p, body)
    a.rotation_euler = (-el + math.pi / 2 + 0.5, 0, az)
    capsule('袖子', SLEEVE, (0, 0, 0), 0.22, 0.8, a, seg=16)
    capsule('手臂', ARMSKIN, (0, 0, 1.0), 0.15, 0.5, a, seg=14)
    blob('手', ARMSKIN, (0, 0, 1.85), (0.22, 0.12, 0.22), a, seg=16)
    for f in range(4):
        capsule(f'手指{f}', ARMSKIN, (-0.15 + 0.1 * f, 0, 1.92), 0.04, 0.16, a, seg=8)
    garms.append(a)

# many little wrong eyes all over
eyes = []
for i, (az, el, r) in enumerate([(0.9, 0.5, 0.16), (-0.95, 0.3, 0.2), (1.5, 0.75, 0.13), (-1.7, 0.2, 0.17), (2.2, 0.4, 0.15),
                                  (-2.1, 0.75, 0.12), (0.45, 0.8, 0.11), (-0.3, 0.75, 0.13), (2.9, 0.6, 0.18), (-2.9, 0.3, 0.16),
                                  (1.8, -0.05, 0.12), (-1.2, -0.05, 0.1)]):
    p, n = on_body(az, el, 0.99)
    piv = pivot(f'Eye{i}', p, body)
    piv.rotation_euler = (-el, 0, az)
    r *= 1.9
    blob('眼白', SCL, (0, 0, 0), (r, r * 0.5, r * 1.05), piv, seg=16)
    blob('瞳', RED, (0, -r * 0.42, 0), (r * 0.35, r * 0.2, r * 0.45), piv, seg=10)
    eyes.append(piv)

# feeding roots spreading over the cellar floor
roots = []
for k in range(7):
    a = 2 * math.pi * k / 7 + 0.3
    p = pivot(f'Root{k}', (R * 0.6 * math.sin(a), -R * 0.6 * math.cos(a), 0.3), root)
    p.rotation_euler = (0, 0, a)
    prev = p
    for j in range(6):
        r = 0.42 * (1 - j / 7)
        seg = pivot(f'Root{k}_{j}', (0, -0.42 if j else 0, -0.04 if j else 0), prev)
        blob('根', SKIN2 if j % 2 else SKIN, (0, -0.22, 0), (r, 0.3, r * 0.8), seg, seg=14)
        prev = seg
    roots.append(p)

blink_eyes = eyes
anims = {
    'idle': (90, {
        body: lambda t: dict(scale=(1 + 0.035 * sin(t), 1 + 0.035 * sin(t), 1 - 0.03 * sin(t))),
        gh: lambda t: dict(rot=(0.06 * sin(t, 1), 0.3 + 0.05 * sin(t, 3), 0.15 * sin(t, 1, 0.4))),
        **{a: (lambda ph: lambda t: dict(rot=(0.15 * sin(t, 1, ph), 0.1 * sin(t, 2, ph), 0)))(i * 0.25) for i, a in enumerate(garms)},
        mouth: lambda t: dict(scale=(1, 1, 1 + 0.25 * max(0, sin(t, 2)))),
        **{e: (lambda ph: lambda t: dict(rot=(0.15 * sin(t, 2, ph), 0, 0.25 * sin(t, 1, ph))))(i * 0.17) for i, e in enumerate(eyes)},
        **{r: (lambda ph: lambda t: dict(rot=(0.04 * sin(t, 1, ph), 0, 0.12 * sin(t, 1, ph))))(i * 0.13) for i, r in enumerate(roots)},
    }),
    'attack': (48, {
        body: lambda t: dict(loc=(0, -0.9 * max(0, sin(t * 0.5)) ** 3, 0.25 * max(0, sin(t * 0.5))),
                             scale=(1 + 0.12 * max(0, sin(t * 0.5)), 1, 1 + 0.1 * max(0, sin(t * 0.5)))),
        mouth: lambda t: dict(scale=(1.1, 1, 1 + 1.6 * max(0, sin(t * 0.5)) ** 2)),
        gh: lambda t: dict(rot=(-0.25 * max(0, sin(t * 0.5)), 0, 0)),
        **{a: (lambda t: dict(rot=(-0.6 * max(0, sin(t * 0.5)), 0, 0))) for a in garms},
        **{r: (lambda ph: lambda t: dict(rot=(-0.35 * max(0, sin(t * 0.5)), 0, 0.1 * sin(t, 2, ph))))(i * 0.13) for i, r in enumerate(roots)},
    }),
}
bake(anims)
export(sys.argv[-1])
