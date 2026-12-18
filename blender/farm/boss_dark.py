# 母體 dark version: a sagging, glossy, asymmetric mass with grandma's still-gentle face on top.
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from grandma import grandma_head

reset()
random.seed(9)
FLESH = mat('母體肉', '#5a3646', 0.28)
FLESH2 = mat('母體肉皺', '#3a2230', 0.3)
VEIN = mat('血管', '#6e1f33', 0.35)
LUMP = mat('肉瘤', '#6b3346', 0.25)
SPOT = mat('牛斑', '#1f1418', 0.4)
WOOL = mat('髒羊毛', '#7d7279', 0.95)
COMB = mat('雞冠', '#6e2222', 0.4)
PIGP = mat('豬耳', '#7a4a55', 0.35)
HORN = mat('牛角', '#a79a82', 0.5)
MOUTH = mat('嘴裡', '#2a0a10', 0.4)
TOOTH = mat('牙', '#d8cfb8', 0.35)
DROOL = mat('口水', '#b98c97', 0.05)
SCL = mat('眼白', '#cfc59a', 0.3)
RED = emissive('紅瞳', '#ff2a1f', 9.0)
SLEEVE = mat('洋裝', '#4a3f62', 0.7)
ARM = mat('手臂', '#8c6f7a', 0.4)

R = 3.4
root = pivot('Mother', (0, 0, 0))
body = pivot('Body', (0, 0, 0), root)
CZ = R * 0.62


def sag(v):
    # wider and heavier at the bottom, lopsided, with lumpy noise
    x, y, z = v.x, v.y, v.z
    k = 1.25 if z < 0 else 1.0 - 0.18 * (z / R)
    x *= k * (1.08 if x > 0 else 0.95)
    y *= k
    if z < 0:
        z *= 0.55
    a = math.atan2(y, x)
    n = 1 + 0.06 * math.sin(3 * a + z * 1.3) + 0.04 * math.sin(5 * a - z * 2.1) + 0.03 * math.cos(7 * z)
    return Vector((x * n, y * n, z * n))


blob('身體', FLESH, (0, 0, CZ), (R, R * 0.92, R * 0.95), body, seg=64, squash=sag)
# skin rolls sagging over each other near the bottom
for i, (z, rr, sx) in enumerate([(0.55, 3.75, 1.0), (1.25, 3.55, 1.02), (2.0, 3.25, 0.98)]):
    torus(f'肉褶{i}', FLESH2 if i % 2 else FLESH, (0.15 * (i - 1), 0, z), rr, 0.38 - 0.05 * i, body, rot=(0.05 * (i - 1), 0.04, 0), scale=(sx, 0.92, 0.7))


def on_body(az, el, k=1.0):
    n = Vector((math.cos(el) * math.sin(az), -math.cos(el) * math.cos(az), math.sin(el)))
    p = Vector((0, 0, CZ)) + Vector((n.x * R * (1.1 if el < 0 else 1.0), n.y * R * 0.92, n.z * R * 0.9)) * k
    return p, n


def stuck(name, m, az, el, size, k=0.98, seg=20):
    p, n = on_body(az, el, k)
    piv = pivot(name, p, body)
    piv.rotation_euler = (-el + math.pi / 2, 0, az)
    blob('形', m, (0, 0, 0), size, piv, seg=seg)
    return piv


for i in range(14):  # veins crawling over the surface
    az, el = random.uniform(-3.1, 3.1), random.uniform(-0.1, 0.9)
    p = stuck(f'血管{i}', VEIN, az, el, (0.05, random.uniform(0.5, 1.1), 0.04), 0.995, seg=10)
    p.rotation_euler.z += random.uniform(-1, 1)
for i, (az, el, s) in enumerate([(1.2, 0.35, 0.9), (-1.6, 0.7, 0.7), (2.6, 0.15, 1.0), (-2.4, -0.05, 0.8), (0.9, 1.0, 0.5)]):
    stuck(f'牛斑{i}', SPOT, az, el, (s, s * 0.8, 0.06), 0.99, seg=24)
for i, (az, el) in enumerate([(-0.9, 0.9), (-0.6, 1.05), (-1.2, 1.05), (-0.85, 1.25), (-1.3, 0.75), (-1.0, 0.6)]):
    stuck(f'髒羊毛{i}', WOOL, az, el, (0.55, 0.55, 0.42), 0.95)
for i, (az, el) in enumerate([(0.55, 1.15), (0.42, 1.25), (0.68, 1.05)]):
    stuck(f'雞冠{i}', COMB, az, el, (0.25, 0.3, 0.42), 0.99)
for s in (1, -1):
    stuck('豬耳' + ('左' if s > 0 else '右'), PIGP, s * 1.1, 0.8, (0.5, 0.16, 0.6), 1.0)
for i, (az, el, r) in enumerate([(1.7, 0.55, 0.45), (-2.0, 0.25, 0.55), (2.3, -0.05, 0.4), (-1.3, 0.95, 0.35), (2.9, 0.7, 0.5)]):
    stuck(f'肉瘤{i}', LUMP, az, el, (r, r, r * 0.8), 0.9)
for i, (az, el) in enumerate([(1.35, 0.95), (-0.35, 1.2)]):
    p, n = on_body(az, el, 0.96)
    h = pivot(f'牛角{i}', p, body)
    h.rotation_euler = (-el + math.pi / 2 + 0.3, 0.2, az)
    cone('角', HORN, (0, 0, 0), 0.25, 0.04, 0.9, h, seg=14)

# grandma's head on top, tilted, still smiling gently, glasses burning red, black tears
gh = grandma_head(body, (0.35, -1.55, CZ + R * 0.62), 2.1, evil=False)
gh.rotation_euler = (0.15, 0.38, 0.1)
bpy.data.materials['鏡片'].node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (1, 0.1, 0.06, 1)
emissive('鏡片', '#ff2a1f', 5.0)
TEAR = mat('黑淚', '#120a0e', 0.1)
for sd in (1, -1):
    for j in range(3):
        blob(f'黑淚{sd}{j}', TEAR, (sd * 0.2 + 0.01 * j, -0.47 + 0.01 * j, 0.3 - 0.09 * j), (0.03 - 0.004 * j, 0.015, 0.06), gh, seg=10)

# the mass's own mouth: wide, deep, dripping
face = pivot('Face', (0, -R * 1.02, CZ - 0.5), body)
mouth = pivot('Mouth', (0, 0, 0), face)
blob('嘴', MOUTH, (0, 0, 0), (1.9, 0.3, 0.55), mouth, seg=40, squash=lambda v: Vector((v.x, v.y, v.z + 0.22 * (v.x / 1.9) ** 2 - 0.08 * math.sin(v.x * 3))))
for i in range(17):
    x = -1.7 + 3.4 * i / 16
    zt = 0.38 + 0.2 * (x / 1.9) ** 2 - 0.08 * math.sin(x * 3)
    L = random.uniform(0.18, 0.34)
    cone(f'上牙{i}', TOOTH, (x, -0.22, zt + 0.02), 0.07, 0.0, L, mouth, rot=(math.pi + random.uniform(-0.15, 0.15), 0, random.uniform(-0.2, 0.2)), seg=8)
    if i % 2 and 1 < i < 15:
        cone(f'下牙{i}', TOOTH, (x, -0.22, -0.48 + 0.15 * (x / 1.9) ** 2), 0.065, 0.0, L * 0.8, mouth, rot=(random.uniform(-0.15, 0.15), 0, 0), seg=8)
    if i % 4 == 1:
        capsule(f'口水{i}', DROOL, (x + 0.05, -0.25, zt - 0.75), 0.025, 0.55, mouth, seg=8)

# many mismatched eyes
eyes = []
for i in range(22):
    az, el = random.uniform(-2.9, 2.9), random.uniform(-0.05, 1.05)
    if abs(az) < 0.55 and el < 0.25:
        continue  # keep the mouth clear
    r = random.uniform(0.12, 0.34)
    p, n = on_body(az, el, 0.985)
    piv = pivot(f'Eye{i}', p, body)
    piv.rotation_euler = (-el, 0, az)
    blob('眼白', SCL, (0, 0, 0), (r, r * 0.5, r * 1.0), piv, seg=16)
    blob('瞳', RED, (random.uniform(-0.3, 0.3) * r, -r * 0.42, random.uniform(-0.2, 0.2) * r), (r * 0.33, r * 0.2, r * 0.45), piv, seg=10)
    eyes.append(piv)

# six long grandma arms clawing at the floor
garms = []
for i, a in enumerate([0.75, -0.75, 1.45, -1.45, 2.25, -2.3]):
    d = 0.7 + 0.06 * (i // 2)
    p, n = on_body(a, 0.35, 0.92)
    arm = pivot(f'GArm{i}', p, body)
    arm.rotation_euler = (math.pi / 2 + d, 0, a)
    capsule('袖子', SLEEVE, (0, 0, 0), 0.3, 1.4, arm, seg=16)
    torus('袖口', mat('袖口', '#6b5c82', 0.7), (0, 0, 1.95), 0.27, 0.07, arm)
    capsule('前臂', ARM, (0, 0, 1.85), 0.18, 1.0, arm, seg=14)
    hand = pivot('手', (0, 0, 3.15), arm)
    hand.rotation_euler = (-d + 0.25, 0, 0)
    blob('手掌', ARM, (0, 0, 0.1), (0.3, 0.12, 0.26), hand, seg=16)
    for f in range(4):
        capsule(f'手指{f}', ARM, (-0.21 + 0.14 * f, 0, 0.25), 0.055, 0.32, hand, rot=(0, (f - 1.5) * 0.15, 0), seg=8)
    garms.append(arm)

# thick roots across the cellar floor
roots = []
for k in range(9):
    a = 2 * math.pi * k / 9 + 0.2
    p = pivot(f'Root{k}', (R * 0.95 * math.sin(a), -R * 0.95 * math.cos(a), 0.3), root)
    p.rotation_euler = (0, 0, a)
    prev = p
    for j in range(8):
        r = 0.5 * (1 - j / 9)
        seg = pivot(f'Root{k}_{j}', (0, -0.55 if j else 0, -0.03 if j else 0), prev)
        seg.rotation_euler = (0, 0, random.uniform(-0.25, 0.25))
        blob('根', FLESH2 if j % 2 else FLESH, (0, -0.28, 0), (r, 0.4, r * 0.75), seg, seg=14)
        prev = seg
    roots.append(p)

anims = {
    'idle': (120, {
        body: lambda t: dict(scale=(1 + 0.03 * sin(t), 1 + 0.03 * sin(t, 1, 0.1), 1 - 0.025 * sin(t))),
        gh: lambda t: dict(rot=(0.05 * sin(t), 0.08 * sin(t, 1, 0.3), 0.12 * sin(t, 1, 0.6))),
        mouth: lambda t: dict(scale=(1, 1, 1 + 0.2 * max(0, sin(t, 2)))),
        **{e: (lambda ph: lambda t: dict(rot=(0.2 * sin(t, 2, ph), 0, 0.3 * sin(t, 1, ph))))(i * 0.13) for i, e in enumerate(eyes)},
        **{a: (lambda ph: lambda t: dict(rot=(0.06 * sin(t, 1, ph), 0.05 * sin(t, 2, ph), 0)))(i * 0.2) for i, a in enumerate(garms)},
        **{r: (lambda ph: lambda t: dict(rot=(0.03 * sin(t, 1, ph), 0, 0.08 * sin(t, 1, ph))))(i * 0.11) for i, r in enumerate(roots)},
    }),
    'attack': (54, {
        body: lambda t: dict(loc=(0, -1.2 * max(0, sin(t * 0.5)) ** 3, 0.3 * max(0, sin(t * 0.5))),
                             scale=(1 + 0.1 * max(0, sin(t * 0.5)), 1, 1 + 0.12 * max(0, sin(t * 0.5)))),
        mouth: lambda t: dict(scale=(1.15, 1, 1 + 1.4 * max(0, sin(t * 0.5)) ** 2)),
        gh: lambda t: dict(rot=(-0.3 * max(0, sin(t * 0.5)), 0, 0)),
        **{a: (lambda t: dict(rot=(-0.5 * max(0, sin(t * 0.5)), 0, 0))) for a in garms},
    }),
}
bake(anims)
export(sys.argv[-1])
