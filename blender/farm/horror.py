# Horror grandma head and clawed hands for the dark Mother boss.
import math, random
from mathutils import Vector
from lib import *


def _aim(obj, d):
    obj.rotation_euler = Vector(d).normalized().to_track_quat('Z', 'Y').to_euler()


def horror_head(parent, loc, s=2.1, seed=3):
    random.seed(seed)
    SKIN = mat('外婆死皮', '#8a6c76', 0.45)
    WR = mat('皺紋', '#5a3c47', 0.5)
    HOLE = mat('眼窩', '#1a0d12', 0.6)
    HAIR = mat('亂髮', '#b3abb2', 0.9)
    HAIR2 = mat('亂髮暗', '#8a8189', 0.9)
    FRAME = mat('眼鏡框', '#4a3428', 0.4)
    LENS = emissive('裂鏡片', '#f2d79a', 1.6)
    CRACK = mat('裂痕', '#2a1a14', 0.4)
    RED = emissive('紅瞳', '#ff2a1f', 9.0)
    MOUTH = mat('嘴裡', '#2a0a10', 0.4)
    GUM = mat('牙齦', '#6a2030', 0.35)
    TOOTH = mat('牙', '#d8cfb8', 0.35)
    FANG = mat('劍牙', '#e6dcc4', 0.3)
    DROOL = mat('口水', '#b98c97', 0.05)

    head = pivot('Head', loc, parent)
    head.scale = (s, s, s)
    # gaunt skull: narrower cheeks, long jaw hanging open
    blob('頭', SKIN, (0, 0, 0.52), (0.46, 0.43, 0.46), head, seg=40,
         squash=lambda v: Vector((v.x * (1 - 0.18 * max(0, -v.z) / 0.46), v.y, v.z * (1.25 if v.z < 0 else 1.0))))
    # sunken sockets behind cracked glowing glasses
    for sd in (1, -1):
        side = '左' if sd > 0 else '右'
        blob('眼窩' + side, HOLE, (sd * 0.17, -0.37, 0.58), (0.12, 0.07, 0.1), head, seg=18)
        blob('眼珠' + side, RED, (sd * 0.17 + sd * 0.02, -0.43, 0.57), (0.025, 0.015, 0.03), head, seg=10)
        torus('鏡框' + side, FRAME, (sd * 0.18, -0.47, 0.58), 0.12, 0.018, head, rot=(math.pi / 2, 0, 0))
        blob('鏡片' + side, LENS, (sd * 0.18, -0.462, 0.58), (0.11, 0.006, 0.11), head, seg=22)
        ix, iz = sd * 0.18 + random.uniform(-0.05, 0.05), 0.58 + random.uniform(-0.04, 0.05)  # impact point
        for k in range(7):  # spider-web cracks
            a = 2 * math.pi * k / 7 + random.uniform(-0.3, 0.3)
            L = random.uniform(0.05, 0.12)
            rbox(f'裂痕{side}{k}', CRACK, (ix + math.cos(a) * L / 2, -0.468, iz + math.sin(a) * L / 2), (L, 0.004, 0.0045), head,
                 rot=(0, -a, 0), bevel=0.0015)
        blob('紅點' + side, RED, (sd * 0.17, -0.47, 0.57), (0.022, 0.006, 0.026), head, seg=10)
    rbox('鼻梁', FRAME, (0, -0.49, 0.6), (0.11, 0.02, 0.025), head, bevel=0.008)
    # hooked nose
    cone('鼻子', SKIN, (0, -0.47, 0.5), 0.06, 0.012, 0.16, head, rot=(math.radians(145), 0, 0), seg=12)
    # wrinkles across forehead, under the eyes and around the mouth
    for i, (x, z, w, r) in enumerate([(0, 0.8, 0.2, 0), (0, 0.75, 0.24, 0), (-0.05, 0.7, 0.18, 0.1),
                                      (0.2, 0.45, 0.1, 0.5), (-0.2, 0.45, 0.1, -0.5), (0.27, 0.28, 0.12, 1.1), (-0.27, 0.28, 0.12, -1.1),
                                      (0.14, 0.42, 0.07, 0.3), (-0.14, 0.42, 0.07, -0.3)]):
        y = -0.43 * math.sqrt(max(0.05, 1 - (x / 0.46) ** 2 - ((z - 0.52) / 0.55) ** 2)) - 0.005
        blob(f'皺紋{i}', WR, (x, y, z), (w, 0.012, 0.01), head, rot=(0, r, 0), seg=10)
    # screaming mouth with gums, rows of teeth and two sabre fangs
    blob('嘴唇', SKIN, (0, -0.4, 0.2), (0.2, 0.07, 0.26), head, seg=24)
    blob('嘴', MOUTH, (0, -0.445, 0.2), (0.16, 0.05, 0.22), head, seg=24)
    blob('上牙齦', GUM, (0, -0.45, 0.38), (0.15, 0.04, 0.04), head, seg=16)
    blob('下牙齦', GUM, (0, -0.45, 0.02), (0.13, 0.04, 0.035), head, seg=16)
    for i in range(7):
        x = -0.12 + 0.24 * i / 6
        cone(f'上牙{i}', TOOTH, (x, -0.47, 0.38), 0.018, 0.0, 0.06 + 0.02 * (i % 2), head, rot=(math.pi, 0, 0), seg=8)
        cone(f'下牙{i}', TOOTH, (x * 0.9, -0.47, 0.03), 0.016, 0.0, 0.05 + 0.02 * ((i + 1) % 2), head, seg=8)
    for sd in (1, -1):
        f = pivot('劍牙' + ('左' if sd > 0 else '右'), (sd * 0.11, -0.47, 0.4), head)
        f.rotation_euler = (math.pi - 0.15, 0, sd * 0.12)
        cone('牙', FANG, (0, 0, 0), 0.032, 0.0, 0.42, f, seg=10)
    for i, x in enumerate((-0.07, 0.05, 0.12)):
        capsule(f'口水{i}', DROOL, (x, -0.48, -0.25 - 0.05 * i), 0.008, 0.3 + 0.08 * i, head, seg=6)
    # wild hair: long tapered strands bursting from the scalp, drooping, some hanging over the face
    blob('亂髮底', HAIR2, (0, 0.06, 0.62), (0.5, 0.47, 0.42), head, seg=24,
         squash=lambda v: Vector((v.x, v.y, v.z if v.y > -0.15 or v.z > 0.2 else 0.2 + (v.z - 0.2) * 0.2)))
    for i in range(170):
        th = random.uniform(-math.pi, math.pi)
        el = random.uniform(0.15, 1.45)
        n = Vector((math.cos(el) * math.sin(th), math.cos(el) * math.cos(th), math.sin(el)))
        if n.y < -0.55 and n.z < 0.75:
            continue  # leave the face open
        root = Vector((0, 0, 0.52)) + Vector((n.x * 0.45, n.y * 0.42, n.z * 0.45)) * 0.95
        st = pivot(f'頭髮{i}', root, head)
        d = n * random.uniform(0.25, 0.55) + Vector((random.uniform(-0.25, 0.25), random.uniform(0.0, 0.35), -1.0))
        _aim(st, d)
        L = random.uniform(0.6, 1.5)
        r = random.uniform(0.025, 0.05)
        bend = random.uniform(-0.25, 0.25)
        blob('髮', HAIR if i % 3 else HAIR2, (0, 0, L / 2), (r, r * 0.7, L / 2), st, seg=6,
             squash=lambda v, L=L, b=bend: Vector((v.x * (1 - 0.8 * (v.z / L + 0.5)) + b * L * (v.z / L + 0.5) ** 2, v.y * (1 - 0.8 * (v.z / L + 0.5)), v.z)))
    for sd in (1, -1):  # strands falling over the face edges
        for k in range(4):
            st = pivot(f'垂髮{sd}{k}', (sd * (0.28 + 0.04 * k), -0.3, 0.85), head)
            _aim(st, (sd * 0.15 * k, -0.25, -1))
            L = 0.9 + 0.15 * k
            blob('髮', HAIR2 if k % 2 else HAIR, (0, 0, L / 2), (0.025, 0.018, L / 2), st, seg=6)
    return head


def claw_hand(parent, loc, rot, skin):
    NAIL = mat('黑爪', '#17100f', 0.2)
    KNUCK = mat('指節', '#7a5e68', 0.45)
    hand = pivot('手', loc, parent)
    hand.rotation_euler = rot
    blob('手掌', skin, (0, 0, 0.1), (0.26, 0.11, 0.24), hand, seg=16)
    for f in range(5):
        x = -0.2 + 0.1 * f if f < 4 else 0.3
        a = (f - 1.5) * 0.18 if f < 4 else 0.9
        fp = pivot(f'手指{f}', (x, 0, 0.22 if f < 4 else 0.05), hand)
        fp.rotation_euler = (0.25, a, 0)
        capsule('指', skin, (0, 0, 0), 0.04, 0.3, fp, seg=8)
        blob('指節', KNUCK, (0, -0.01, 0.2), (0.05, 0.05, 0.05), fp, seg=8)
        nail = pivot('爪', (0, 0, 0.36), fp)
        nail.rotation_euler = (0.5, 0, 0)
        cone('爪', NAIL, (0, 0, 0), 0.04, 0.0, 0.32, nail, seg=8)
    return hand
