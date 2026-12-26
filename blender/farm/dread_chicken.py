"""《十萬隻雞》的雞：一體成形的身體、會動的骨架、有毛和光溜溜兩種、遠處雞群用的簡化版。

用法（Blender 5 或 pip install bpy）：
    blender -b -P blender/farm/dread_chicken.py -- godot/assets/farm/dread_chicken.glb
    python blender/farm/dread_chicken.py -- out.glb --preview /tmp/preview    # 順便算預覽圖

座標：x 右、y 前、z 上（公尺）。匯出後在 Godot 裡雞面向 -Z，腳底在 y = 0。

頂點資料（Godot 的 chicken.gdshader 會讀）：
    COLOR.a = 0  固定顏色（眼睛、嘴、雞冠、腳），rgb 就是顏色（線性）
    COLOR.a = 1  羽毛：r = 明暗，g = 主色到深色的比例，b = 頸羽色的比例
    UV2.x        這一片羽毛在拔毛進度多少時掉下來（0 到 1），光溜溜的部分是 2
    UV2.y        材質：0 羽毛、0.5 皮膚和雞冠、0.7 嘴、0.8 腳、1 眼睛
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

FPS = 30
TAU = math.tau


def srgb(*c):
    """0-1 的 sRGB 轉線性。"""
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)


COMB = srgb(0.86, 0.13, 0.12)
COMB_DARK = srgb(0.62, 0.05, 0.08)
FACE = srgb(0.88, 0.25, 0.2)
BEAK = srgb(0.98, 0.68, 0.16)
BEAK_TIP = srgb(0.8, 0.42, 0.08)
LEG = srgb(0.93, 0.5, 0.06)
LEG_DARK = srgb(0.62, 0.27, 0.04)
CLAW = srgb(0.36, 0.22, 0.14)
EYE = srgb(0.99, 0.98, 0.94)
PUPIL = srgb(0.03, 0.02, 0.03)
MOUTH = srgb(0.35, 0.03, 0.05)
TONGUE = srgb(0.93, 0.4, 0.42)
SKIN = srgb(0.98, 0.72, 0.62)
SKIN_RED = srgb(0.93, 0.5, 0.44)
SKIN_PALE = srgb(1.0, 0.85, 0.74)


def smooth(a, b, x):
    k = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def mix(a, b, k):
    return tuple(p + (q - p) * k for p, q in zip(a, b))


# ───────────────────────── 骨架

BONES = {  # 名字: (父骨, 頭, 尾)
    "root": (None, (0, 0, 0), (0, 0.1, 0)),
    "body": ("root", (0, -0.02, 0.30), (0, 0.06, 0.32)),
    "tail": ("body", (0, -0.17, 0.375), (0, -0.25, 0.44)),
    "neck": ("body", (0, 0.055, 0.40), (0, 0.085, 0.48)),
    "head": ("neck", (0, 0.088, 0.525), (0, 0.088, 0.62)),
    "jaw": ("head", (0, 0.135, 0.545), (0, 0.2, 0.53)),
    "comb": ("head", (0, 0.07, 0.635), (0, 0.05, 0.7)),
    "wattle": ("head", (0, 0.148, 0.527), (0, 0.15, 0.48)),
}
for _s, _n in ((-1, "L"), (1, "R")):
    BONES["eye_" + _n] = ("head", (_s * 0.050, 0.140, 0.590), (_s * 0.050, 0.18, 0.590))
    BONES["lid_" + _n] = ("head", (_s * 0.050, 0.140, 0.590), (_s * 0.050, 0.18, 0.600))
    BONES["wing_" + _n] = ("body", (_s * 0.125, 0.06, 0.375), (_s * 0.14, -0.02, 0.36))
    BONES["wing2_" + _n] = ("wing_" + _n, (_s * 0.15, -0.03, 0.35), (_s * 0.15, -0.1, 0.34))
    BONES["thigh_" + _n] = ("body", (_s * 0.072, -0.005, 0.20), (_s * 0.072, -0.035, 0.105))
    BONES["shin_" + _n] = ("thigh_" + _n, (_s * 0.072, -0.035, 0.105), (_s * 0.072, 0.0, 0.02))
    BONES["foot_" + _n] = ("shin_" + _n, (_s * 0.072, 0.0, 0.02), (_s * 0.072, 0.06, 0.01))
    BONES["toes_" + _n] = ("foot_" + _n, (_s * 0.072, 0.035, 0.01), (_s * 0.072, 0.08, 0.008))


# ───────────────────────── 零件收集

class Part:
    def __init__(self):
        self.v, self.f, self.c, self.uv, self.uv2, self.w = [], [], [], [], [], []

    def add(self, verts, faces, color, weights, uv=None, uv2=(2.0, 0.0)):
        """color / weights / uv2 可以是一個值，也可以每個頂點一個。"""
        base, n = len(self.v), len(verts)
        self.v += [tuple(map(float, p)) for p in verts]
        self.f += [tuple(base + i for i in f) for f in faces]
        self.c += list(color) if isinstance(color, list) else [color] * n
        self.w += list(weights) if isinstance(weights, list) else [weights] * n
        self.uv += list(uv) if uv is not None else [(p[0] * 3 + p[1] * 3, p[2] * 3) for p in verts]
        self.uv2 += list(uv2) if isinstance(uv2, list) else [uv2] * n


def grid_faces(rows, cols, closed=True, flip=False):
    out = []
    for i in range(rows - 1):
        for j in range(cols if closed else cols - 1):
            a, b = i * cols + j, i * cols + (j + 1) % cols
            q = (a, b, b + cols, a + cols)
            out.append(q[::-1] if flip else q)
    return out


def fixed(c):
    return (*c, 0.0)


# ───────────────────────── 身體：沿著一條彎曲的脊線放一圈一圈的截面，從尾巴一路連到頭頂

# (y, z, 朝向角度, 半寬, 背側高, 腹側高)
FEATHERED = np.array([
    (-0.245, 0.445, -42, 0.010, 0.010, 0.010),
    (-0.205, 0.408, -40, 0.050, 0.034, 0.052),
    (-0.145, 0.362, -28, 0.108, 0.060, 0.112),
    (-0.065, 0.322, -8, 0.152, 0.082, 0.160),
    (0.025, 0.312, 14, 0.170, 0.088, 0.172),
    (0.085, 0.350, 42, 0.156, 0.098, 0.150),
    (0.098, 0.410, 68, 0.122, 0.088, 0.112),
    (0.092, 0.468, 85, 0.092, 0.075, 0.083),
    (0.088, 0.515, 90, 0.077, 0.071, 0.071),
    (0.090, 0.568, 91, 0.093, 0.084, 0.077),
    (0.088, 0.612, 92, 0.086, 0.079, 0.069),
    (0.084, 0.644, 93, 0.056, 0.053, 0.047),
    (0.082, 0.659, 94, 0.008, 0.008, 0.008),
])
NAKED = np.array([
    (-0.232, 0.425, -45, 0.008, 0.008, 0.008),
    (-0.205, 0.402, -42, 0.028, 0.024, 0.026),
    (-0.170, 0.372, -36, 0.036, 0.026, 0.038),
    (-0.105, 0.325, -14, 0.108, 0.058, 0.108),
    (-0.020, 0.300, 6, 0.138, 0.074, 0.142),
    (0.055, 0.322, 34, 0.128, 0.076, 0.130),
    (0.082, 0.378, 66, 0.080, 0.056, 0.078),
    (0.080, 0.430, 86, 0.044, 0.040, 0.042),
    (0.082, 0.490, 90, 0.040, 0.038, 0.038),
    (0.087, 0.545, 91, 0.066, 0.060, 0.058),
    (0.088, 0.592, 92, 0.078, 0.071, 0.064),
    (0.084, 0.630, 93, 0.056, 0.052, 0.046),
    (0.082, 0.648, 94, 0.008, 0.008, 0.008),
])
LAST = len(FEATHERED) - 1


def station(table, t):
    """Catmull-Rom 內插截面。"""
    t = min(max(t, 0.0), LAST - 1e-6)
    i = int(t)
    f = t - i
    p = [table[min(max(i + k, 0), LAST)] for k in (-1, 0, 1, 2)]
    r = 0.5 * (2 * p[1] + (p[2] - p[0]) * f + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * f * f
               + (3 * p[1] - p[0] - 3 * p[2] + p[3]) * f ** 3)
    r[3:] = np.maximum(r[3:], 0.004)
    return r


def surf(table, t, u):
    """身體表面的點。u：0 是背中線，pi 是肚子和胸口中線，正的往右。"""
    y, z, ang, w, top, bot = station(table, t)
    a = math.radians(ang)
    cu, su = math.cos(u), math.sin(u)
    h = top + (bot - top) * float(smooth(0.35, -0.35, cu))
    vx = w * su
    vv = h * cu
    return np.array([vx, y - math.sin(a) * vv, z + math.cos(a) * vv])


def surf_normal(table, t, u):
    e = 0.03
    dt = surf(table, min(t + e, LAST), u) - surf(table, max(t - e, 0), u)
    du = surf(table, t, u + e) - surf(table, t, u - e)
    n = np.cross(du, dt)
    return n / (np.linalg.norm(n) + 1e-12)


def spine_weights(t):
    """沿著脊線的骨頭權重。"""
    tail = 1 - float(smooth(0.6, 2.2, t))
    neck = float(smooth(4.8, 7.0, t))
    head = float(smooth(7.4, 8.8, t))
    w = {"tail": tail, "body": (1 - tail) * (1 - neck), "neck": neck * (1 - head), "head": head}
    return {k: v for k, v in w.items() if v > 0.004}


def hackle(t):
    """頸羽顏色的比例：頭頸是頸羽色，到肩膀淡掉。"""
    return float(smooth(5.2, 6.6, t))


def body_tube(part, table, rows, cols, color_fn, uv2_fn, ts=None):
    ts = ts if ts is not None else np.linspace(0, LAST, rows)
    vs, cs, ws, uvs, uv2 = [], [], [], [], []
    for t in ts:
        for j in range(cols):
            u = TAU * j / cols
            vs.append(surf(table, t, u))
            cs.append(color_fn(t, u))
            ws.append(spine_weights(t))
            uvs.append((min(u, TAU - u) * 0.32, t * 0.16))
            uv2.append(uv2_fn(t, u))
    n = len(vs)
    faces = grid_faces(len(ts), cols, flip=True)
    vs += [surf(table, 0, 0) * 0.5 + surf(table, 0, math.pi) * 0.5,
           surf(table, LAST, 0) * 0.5 + surf(table, LAST, math.pi) * 0.5]
    for k, t in ((0, 0), (1, LAST)):
        cs.append(color_fn(t, 0))
        ws.append(spine_weights(t))
        uvs.append((0, t * 0.16))
        uv2.append(uv2_fn(t, 0))
    top = (len(ts) - 1) * cols
    for j in range(cols):
        k = (j + 1) % cols
        faces.append((n, j, k))
        faces.append((n + 1, top + k, top + j))
    part.add(vs, faces, cs, ws, uvs, uv2)


# ───────────────────────── 羽毛

def leaf(k, pointed):
    """羽毛在長度 k 的寬度比例（0 根部、1 尖端）。"""
    if pointed:
        return (0.62 + 0.38 * math.sin(min(k / 0.45, 1) * math.pi / 2)) * (1 - max(0, (k - 0.45) / 0.55) ** 1.5)
    return (0.6 + 0.4 * math.sin(min(k / 0.6, 1) * math.pi / 2)) * math.sqrt(max(0, 1 - max(0, (k - 0.6) / 0.4) ** 2.2))


def feather_strip(part, center, side, normal, width, lift, camber, color_fn, weight_fn, fall, pointed, seg):
    """一片羽毛：center(k) 是中線，side(k)、normal(k) 是方向。左右兩片面，中間有一條突起的羽軸。"""
    vs, cs, ws, uvs, faces = [], [], [], [], []
    for i in range(seg + 1):
        k = i / seg
        c, s, n = center(k), side(k), normal(k)
        w = width * leaf(k, pointed)
        if i == seg:
            pts = [(0.0, 0.0)]
        else:
            pts = [(-1.0, 0.0), (0.0, 1.0), (1.0, 0.0)]
        for a, m in pts:
            vs.append(c + s * (a * w) + n * (lift(k) + camber * m * (1 - 0.6 * k)))
            cs.append(color_fn(k, m))
            ws.append(weight_fn(k))
            uvs.append((0.5 + a * w * 4, k * 0.4 + fall))
    for i in range(seg):
        a = i * 3
        if i < seg - 1:
            faces += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]
        else:
            faces += [(a, a + 1, a + 3), (a + 1, a + 2, a + 3)]
    part.add(vs, faces, cs, ws, uvs, (fall, 0.0))


def body_feather(part, table, t0, u0, length, width, lift=0.012, pointed=False, seg=4, dark=0.0,
                 fall=0.5, side_twist=0.0, root=0.0, curl=1.6):
    """貼著身體長的羽毛：從 (t0, u0) 往尾巴方向鋪。"""
    ts = [t0]
    pts = [surf(table, t0, u0)]
    step = 0.05
    total = 0.0
    cum = [0.0]
    while total < length and ts[-1] > step:
        ts.append(ts[-1] - step)
        pts.append(surf(table, ts[-1], u0))
        total += np.linalg.norm(pts[-1] - pts[-2])
        cum.append(total)

    def at(k):
        return float(np.interp(k * length, cum, ts)), u0 + side_twist * k

    def center(k):
        return surf(table, *at(k))

    def side(k):
        t, u = at(k)
        d = surf(table, t, u + 0.05) - surf(table, t, u - 0.05)
        return d / (np.linalg.norm(d) + 1e-9)

    def color(k, m):
        t, _ = at(k)
        return (0.8 + 0.2 * k, dark, hackle(t0) * (1 - 0.15 * k), 1.0)

    feather_strip(part, center, side, lambda k: surf_normal(table, *at(k)), width,
                  lambda k: -0.004 + root + (lift + 0.004) * k ** curl, 0.0045, color,
                  lambda k: spine_weights(at(k)[0]), fall, pointed, seg)


def fall_of(rng, lo=0.05, hi=0.85):
    return rng.uniform(lo, hi)


def build_feathers(part, rng, hi=True):
    """有毛的外層。hi=False 是遠處雞群用的版本。"""
    cells = [(rng.uniform(0, LAST), rng.uniform(0, TAU), rng.random()) for _ in range(46)]

    def patch(t, u):
        # 羽毛一塊一塊掉：最近的一塊決定什麼時候掉；頭最後才掉
        best, val = 9e9, 0
        for ct, cu, cv in cells:
            du = abs((u - cu + math.pi) % TAU - math.pi)
            d = (t - ct) ** 2 + (du * 1.6) ** 2
            if d < best:
                best, val = d, cv
        return (0.06 + 0.74 * val if t < 7.2 else 0.84 + 0.14 * val, 0.0)

    def fall(t, u, lo=0.0):
        # 同一塊的大羽毛和底下的絨毛差不多時間掉，才看得到一塊一塊的皮膚
        return max(lo, min(0.95, patch(t - 0.6, u % TAU)[0] + rng.uniform(-0.05, 0.05)))

    def color(t, u):
        belly = float(smooth(-0.2, -1.0, math.cos(u))) * float(smooth(6, 4, t))
        return (0.93 - 0.1 * belly, 0.55 * float(smooth(1.9, 0.6, t)), hackle(t), 1.0)

    if hi:
        ts = np.concatenate([np.linspace(0, 2, 7)[:-1], np.linspace(2, 7, 15)[:-1], np.linspace(7, LAST, 13)])
        body_tube(part, FEATHERED, 0, 26, color, patch, ts)
    else:
        body_tube(part, FEATHERED, 0, 10, color, patch, np.array([0, 1.2, 2.6, 4, 5.2, 6.4, 7.6, 9, 10.3, LAST - .4]))

    seg = 4 if hi else 2
    if hi:
        # 胸口：三排圓圓的大羽毛
        for r, (t, n, ln, w) in enumerate([(5.7, 7, 0.085, 0.027), (5.0, 8, 0.095, 0.031), (4.2, 8, 0.095, 0.034),
                                          (3.4, 7, 0.09, 0.034)]):
            for j in range(n):
                u = math.pi + (j - (n - 1) / 2) * (2.35 / n) + rng.uniform(-0.04, 0.04)
                body_feather(part, FEATHERED, t + rng.uniform(-0.08, 0.08), u, ln, w, 0.013, False, seg, fall=fall(t, u))
        # 背和腰：往尾巴收的尖羽毛
        for t, n, ln in [(4.4, 5, 0.1), (3.2, 5, 0.1), (2.2, 5, 0.085)]:
            for j in range(n):
                u = (j - (n - 1) / 2) * 0.42 + rng.uniform(-0.05, 0.05)
                body_feather(part, FEATHERED, t, u, ln, 0.026, 0.012, True, seg, 0.25, fall(t, u))
        # 屁股：蓬蓬的絨毛
        for t, n, ln in [(2.7, 6, 0.08), (1.9, 5, 0.07)]:
            for j in range(n):
                u = math.pi + (j - (n - 1) / 2) * 0.5 + rng.uniform(-0.06, 0.06)
                body_feather(part, FEATHERED, t, u, ln, 0.03, 0.02, False, seg, 0.1, fall(t, u))
    # 頸羽：披在肩膀上的一圈尖羽毛，剪影最重要的地方
    rows = [(6.55, 13, 0.125, 0.026, 0.022), (7.3, 11, 0.105, 0.021, 0.014)] if hi else [(6.6, 7, 0.13, 0.046, 0.024)]
    for t, n, ln, w, lift in rows:
        for j in range(n):
            u = TAU * (j + (0.5 if t > 7 else 0)) / n
            body_feather(part, FEATHERED, t + rng.uniform(-0.1, 0.1), u, ln * rng.uniform(0.85, 1.15), w, lift,
                         True, seg, 0.0, fall_of(rng, 0.2, 0.9), root=0.003)
    # 頭後面翹起來的兩三撮
    if hi:
        for u, ln in [(-0.5, 0.05), (0.15, 0.065), (0.6, 0.045)]:
            body_feather(part, FEATHERED, 10.2, u, ln, 0.012, 0.03, True, 3, 0.0, 0.93, curl=1.2)

    # 尾巴：往上翹的一大把，外面深、裡面淺
    tails = [(j / 8 * 2 - 1, 1.0) for j in range(9)] + [(j / 5 * 2 - 1, 0.66) for j in range(6)] if hi else \
        [(j / 4 * 2 - 1, 1.0) for j in range(5)]
    for a, size in tails:
        spread = a * 0.62
        elev = math.radians(66 - 26 * abs(a) ** 1.3)
        ln = (0.185 - 0.045 * abs(a)) * size
        elev -= 0.32 * (1 - size)
        root = np.array([a * 0.026, -0.195, 0.405])
        d = np.array([math.sin(spread) * math.cos(elev) * 1.25, -math.cos(spread) * math.cos(elev), math.sin(elev)])
        d /= np.linalg.norm(d)
        # 羽毛面朝側面：公雞扇子的感覺
        sd = np.cross(d, np.array([math.copysign(1, a + 1e-6) * 0.55 + a, 0.25, 0.2]))
        sd /= np.linalg.norm(sd)
        nn = np.cross(sd, d)
        fl = fall_of(rng, 0.3, 0.8)

        def center(k, root=root, d=d, ln=ln):
            return root + d * (ln * k) + np.array([0, -0.055 * k ** 2.2, -0.03 * k ** 2.6])

        feather_strip(part, center, lambda k, sd=sd: sd, lambda k, nn=nn: nn, 0.031 if hi else 0.042,
                      lambda k: 0.0, 0.006, lambda k, m: (0.78 + 0.22 * k, 0.75 + 0.25 * k, 0, 1.0),
                      lambda k: {"tail": 1.0}, fl, False, 5 if hi else 2)
    if hi:
        for j in range(7):   # 尾巴根部蓋住接縫的小羽毛
            u = (j - 3) * 0.62
            body_feather(part, FEATHERED, 1.75, u, 0.085, 0.024, 0.024, True, 3, 0.55, fall(1.75, u))

    for s, nm in ((-1, "L"), (1, "R")):
        wing(part, rng, s, nm, hi)
        # 大腿：一團蓬毛，下緣一圈羽毛尖
        thigh(part, s, nm, 12 if hi else 5, 6 if hi else 3,
              [(0.225, 0.045), (0.2, 0.064), (0.16, 0.060), (0.125, 0.040), (0.103, 0.021)],
              lambda k: (0.92 - 0.16 * k, 0.12 * k, 0, 1.0), (fall_of(rng), 0.0))
        if hi:
            for j in range(8):
                a = TAU * j / 8
                o = np.array([math.cos(a), math.sin(a), 0])
                top = np.array([s * 0.074, -0.016, 0.158]) + o * 0.052
                end = np.array([s * 0.073, -0.032, 0.092]) + o * 0.033
                sd = np.array([-math.sin(a), math.cos(a), 0])
                feather_strip(part, lambda k: top + (end - top) * k + o * 0.010 * math.sin(k * math.pi), lambda k: sd,
                              lambda k: o, 0.023, lambda k: 0.0, 0.004,
                              lambda k, m: (0.86 + 0.1 * k, 0.15, 0, 1.0), lambda k: {"thigh_" + nm: 1.0},
                              fall_of(rng), False, 3)


def thigh(part, s, nm, cols, rows, prof, color, uv2):
    vs, cs, ws = [], [], []
    zs = np.array([p[0] for p in prof])[::-1]
    rs = np.array([p[1] for p in prof])[::-1]
    for i in range(rows):
        k = i / (rows - 1)
        z = prof[0][0] + (prof[-1][0] - prof[0][0]) * k
        r = float(np.interp(z, zs, rs))
        for j in range(cols):
            a = TAU * j / cols
            vs.append((s * 0.073 + math.cos(a) * r, -0.004 - 0.031 * k + math.sin(a) * r * 1.12, z))
            cs.append(color(k))
            b = max(0.0, 0.55 - 1.4 * k)
            ws.append({"thigh_" + nm: 1 - b, "body": b} if b else {"thigh_" + nm: 1.0})
    part.add(vs, grid_faces(rows, cols, flip=True), cs, ws, None, uv2)


def wing_point(s, p, q, out=0.0):
    """翅膀平面座標：p 往後、q 往下，貼著身體的弧度。"""
    y = 0.075 - p
    z = 0.385 - q
    ys, zs, ws, tops, bots = FEATHERED[1:6, 0], FEATHERED[1:6, 1], FEATHERED[1:6, 3], FEATHERED[1:6, 4], FEATHERED[1:6, 5]
    yy = max(y, -0.15)
    zc, w = np.interp(yy, ys, zs), np.interp(yy, ys, ws)
    dz = z - zc
    h = np.interp(yy, ys, tops if dz > 0 else bots)
    bulge = w * math.sqrt(max(0.30, 1 - min(1.0, abs(dz) / h) ** 2)) + 0.010
    bulge = max(bulge, 0.118 - 0.25 * max(0.0, p - 0.16))
    return np.array([s * (bulge + out), y, z])


def wing(part, rng, s, nm, hi):
    def weights(p):
        k = float(smooth(0.06, 0.12, p))
        return {"wing_" + nm: 1 - k, "wing2_" + nm: k} if 0 < k < 1 else {("wing2_" if k else "wing_") + nm: 1.0}

    # 底：扁扁的水滴
    cols, rows = (14, 5) if hi else (6, 3)
    vs, cs, ws = [], [], []
    for side in (1, -1):
        for i in range(rows):
            r = math.sin(i / (rows - 1) * math.pi / 2)
            for j in range(cols):
                a = TAU * j / cols
                p = 0.075 + math.cos(a) * r * 0.085
                q = 0.045 + math.sin(a) * r * (0.056 - 0.022 * math.cos(a))
                vs.append(wing_point(s, p, q, side * 0.022 * math.sqrt(max(0, 1 - r * r))))
                cs.append((0.95, 0.18, 0, 1.0))
                ws.append(weights(p))
    n = rows * cols
    f = grid_faces(rows, cols, flip=(s < 0))
    f += [tuple(n + i for i in q[::-1]) for q in f]
    part.add(vs, f, cs, ws, None, (fall_of(rng, 0.6, 0.85), 0.0))

    def wf(p0, q0, ang, ln, w, dark, out, seg, pointed=False, tip=0.25):
        d = (math.cos(ang), math.sin(ang))

        def center(k):
            bend = 0.10 * ln * k * k
            return wing_point(s, p0 + d[0] * ln * k, q0 + d[1] * ln * k - bend, out + 0.004 * k)

        def side(k):
            v = np.array([0, d[1], d[0]])
            return v if s > 0 else -v

        feather_strip(part, center, side, lambda k: np.array([s, 0, 0]), w, lambda k: 0.0, 0.005,
                      lambda k, m: (0.78 + 0.22 * k, min(1, dark + tip * k), 0, 1.0),
                      lambda k: weights(p0 + d[0] * ln * k * 0.6), fall_of(rng), pointed, seg)

    if hi:
        for i in range(6):     # 飛羽：最長、最深色，尖端從翅膀後面伸出來
            wf(0.075 + 0.004 * i, 0.088 - 0.0135 * i, math.radians(24 - 7.5 * i), 0.135 + 0.008 * i, 0.021, 0.62,
               0.004 + 0.0022 * i, 5)
        for i in range(6):     # 次級飛羽
            wf(0.035 + 0.009 * i, 0.088 - 0.012 * i, math.radians(38 - 7 * i), 0.09, 0.021, 0.34, 0.014 + 0.0015 * i, 4)
        for i in range(5):     # 覆羽
            wf(0.016 + 0.014 * i, 0.066 - 0.012 * i, math.radians(46 - 11 * i), 0.068, 0.021, 0.12, 0.021 + 0.001 * i, 4)
        for i in range(3):
            wf(0.0 + 0.012 * i, 0.038 - 0.012 * i, math.radians(40 - 14 * i), 0.055, 0.021, 0.0, 0.026, 3)
    else:
        for i in range(3):
            wf(0.07, 0.085 - 0.027 * i, math.radians(20 - 14 * i), 0.15, 0.036, 0.6, 0.006 + 0.004 * i, 2)
        for i in range(2):
            wf(0.02, 0.06 - 0.03 * i, math.radians(30 - 22 * i), 0.085, 0.038, 0.15, 0.024, 2)


# ───────────────────────── 光溜溜的身體

def build_naked(part, rng):
    def color(t, u):
        cu = math.cos(u)
        red = 0.55 * float(smooth(0.2, 1.0, cu)) * float(smooth(1, 3, t)) * float(smooth(6.5, 5, t))
        red += 0.5 * float(smooth(2.6, 1.2, t)) + 0.45 * float(smooth(6.4, 7.2, t) * smooth(9.4, 8.2, t))
        c = mix(SKIN, SKIN_RED, min(red, 1))
        c = mix(c, SKIN_PALE, 0.7 * float(smooth(-0.3, -1.0, cu)) * float(smooth(6, 4.5, t)))
        return fixed(c)

    ts = np.concatenate([np.linspace(0, 3, 10)[:-1], np.linspace(3, 6, 10)[:-1], np.linspace(6, LAST, 18)])
    start = len(part.v)
    body_tube(part, NAKED, 0, 26, color, lambda t, u: (2.0, 0.5), ts)
    # 脖子一圈一圈的皺皮
    for i, t in enumerate(np.repeat(ts, 26)):
        k = float(smooth(6.3, 7.0, t) * smooth(9.0, 8.2, t))
        if k > 0:
            v = Vector(part.v[start + i])
            c = Vector((0, station(NAKED, t)[0], station(NAKED, t)[1]))
            part.v[start + i] = tuple(c + (v - c) * (1 + 0.13 * k * math.sin(t * 15)))
    for s, nm in ((-1, "L"), (1, "R")):
        # 棒棒腿
        thigh(part, s, nm, 12, 7, [(0.235, 0.028), (0.205, 0.056), (0.17, 0.053), (0.135, 0.032), (0.103, 0.0165)],
              lambda k: fixed(mix(SKIN, SKIN_RED, 0.7 * k)), (2.0, 0.5))
        # 小雞翅：兩節，彎成一個 V
        joints = [(0.112, 0.045, 0.375, 0.026), (0.150, 0.010, 0.345, 0.030), (0.163, -0.030, 0.312, 0.021),
                  (0.168, -0.045, 0.300, 0.021), (0.170, -0.022, 0.296, 0.020), (0.165, 0.012, 0.300, 0.017),
                  (0.158, 0.038, 0.298, 0.011), (0.154, 0.052, 0.294, 0.003)]
        tube(part, [(s * a, b, c) for a, b, c, _ in joints], [j[3] for j in joints], 9,
             lambda k: fixed(mix(SKIN, SKIN_RED, 0.25 + 0.5 * k)),
             lambda k: {"wing_" + nm: 1.0} if k < 0.35 else {"wing2_" + nm: 1.0}, (2.0, 0.5), 2)
    # 倔強的最後幾根毛
    for (x, y, z), d, ln in [((0.0, 0.05, 0.645), (0.25, -0.35, 1), 0.075), ((0.012, 0.03, 0.638), (0.7, -0.6, 0.8), 0.05),
                             ((0.0, -0.2, 0.41), (-0.3, -0.7, 1), 0.06), ((-0.09, 0.02, 0.36), (-0.6, -0.4, 0.9), 0.04)]:
        root, d = np.array([x, y, z]), np.array(d) / np.linalg.norm(d)
        sd = np.cross(d, (0, 1, 0.2))
        sd /= np.linalg.norm(sd)
        bone = "head" if z > 0.5 else ("tail" if y < -0.1 else "body")
        base = len(part.uv2)
        feather_strip(part, lambda k: root + d * ln * k + np.array([0.02 * k * k, -0.012 * k * k, 0]), lambda k: sd,
                      lambda k: np.cross(sd, d), 0.008, lambda k: 0, 0.002, lambda k, m: (0.95, 0, 0, 1.0),
                      lambda k: {bone: 1.0}, 2.0, True, 4)
        for i in range(base, len(part.uv2)):
            part.uv2[i] = (2.0, 0.0)


def tube(part, pts, radii, cols, color, weight, uv2, sub=1, squash=1.0):
    """沿著折線的管子，兩頭封起來。"""
    pts = np.array(pts, float)
    radii = np.array(radii, float)
    n = len(pts)
    ks = np.linspace(0, n - 1, (n - 1) * sub + 1)
    p = np.stack([np.interp(ks, range(n), pts[:, i]) for i in range(3)], 1)
    if sub > 1:
        p[1:-1] = 0.25 * p[:-2] + 0.5 * p[1:-1] + 0.25 * p[2:]
    r = np.interp(ks, range(n), radii)
    vs, cs, ws = [], [], []
    ref = np.array([1.0, 0.0, 0.0])
    m = len(ks)
    for i in range(m):
        d = p[min(i + 1, m - 1)] - p[max(i - 1, 0)]
        d /= np.linalg.norm(d) + 1e-9
        a = ref - d * np.dot(ref, d)
        if np.linalg.norm(a) < 0.2:
            a = np.array([0, 1.0, 0]) - d * d[1]
        a /= np.linalg.norm(a)
        b = np.cross(d, a)
        for j in range(cols):
            q = TAU * j / cols
            vs.append(p[i] + (a * math.cos(q) + b * math.sin(q) * squash) * r[i])
            cs.append(color(i / (m - 1)))
            ws.append(weight(i / (m - 1)))
    f = grid_faces(m, cols)
    f += [tuple(range(cols))[::-1], tuple((m - 1) * cols + j for j in range(cols))]
    part.add(vs, f, cs, ws, None, uv2)


# ───────────────────────── 臉、雞冠、嘴、腳（有毛沒毛都一樣）

def ellipsoid(part, c, r, cols, rows, color, weight, uv2, rot=None, zmin=-1.0, zmax=1.0):
    vs, cs = [], []
    rot = rot or Matrix.Identity(3)
    for i in range(rows):
        k = zmin + (zmax - zmin) * i / (rows - 1)
        a = -math.pi / 2 + (k + 1) * math.pi / 2
        for j in range(cols):
            q = TAU * j / cols
            d = Vector((math.cos(a) * math.cos(q), math.cos(a) * math.sin(q), math.sin(a)))
            vs.append(Vector(c) + rot @ Vector((d.x * r[0], d.y * r[1], d.z * r[2])))
            cs.append(color(d) if callable(color) else color)
    part.add(vs, grid_faces(rows, cols), cs, weight, None, uv2)


def outline_mesh(part, outline, thick, plane, color, weight, uv2, rings=3):
    """把一個輪廓吹成有厚度的形狀（雞冠用）。plane(a, b, d) 轉成 3D。輪廓由外往中軸縮。"""
    pts = np.array(outline, float)
    n = len(pts)
    axis = np.array([pts[:, 0], np.full(n, pts[:, 1].min() + 0.3 * np.ptp(pts[:, 1]))]).T
    axis[:, 1] = np.minimum(axis[:, 1], pts[:, 1] * 0.55 + axis[:, 1] * 0.45)
    vs, cs, faces = [], [], []
    for sgn in (1, -1):
        for i in range(rings + 1):
            k = i / rings
            for j in range(n):
                q = pts[j] * (1 - k) + axis[j] * k
                vs.append(plane(q[0], q[1], sgn * thick * math.sqrt(1 - (1 - k) ** 2.4)))
                cs.append(color(1 - k))
    off = (rings + 1) * n
    f = grid_faces(rings + 1, n)
    faces = f + [tuple(off + i for i in q[::-1]) for q in f]
    part.add(vs, faces, cs, weight, None, uv2)


def comb_outline(hi):
    """五個尖的雞冠，前面小、中間最高、後面往後甩。"""
    tips = [(0.062, 0.030), (0.038, 0.056), (0.004, 0.066), (-0.034, 0.054), (-0.068, 0.030)]
    vall = [(0.050, 0.020), (0.022, 0.028), (-0.014, 0.030), (-0.046, 0.022)]
    out = [(0.066, -0.016), (0.075, 0.010)]
    for i, (a, b) in enumerate(tips):
        w = 0.0085
        lean = -0.004 * i
        if hi:
            out += [(a + w, b - 0.010), (a + w * 0.55 + lean, b - 0.002), (a + lean, b),
                    (a - w * 0.6 + lean, b - 0.003), (a - w, b - 0.012)]
        else:
            out += [(a + lean, b)]
        if i < 4:
            out.append(vall[i])
    out += [(-0.066, 0.004), (-0.050, -0.016)]
    return out


EYES = {"L": (-1, 0.0385), "R": (1, 0.0445)}   # 右眼比較大，看起來呆呆的


STARE = None      # 變異雞（dread_chicken_mutate.py）：瞳孔半徑。有值時兩眼一起正對前方、眼皮全開


def build_common(part, hi=True):
    skin2 = (2.0, 0.5)
    # 眼睛周圍的紅臉皮：貼著頭的表面，邊緣不整齊
    if hi:
        for s in (-1, 1):
            vs, cs, uvw = [], [], []
            rings, cols = 5, 20
            for i in range(rings):
                r = i / (rings - 1)
                for j in range(cols):
                    a = TAU * j / cols
                    jag = 1 + (0.09 if j % 2 else -0.05)
                    t = 9.45 + math.sin(a) * r * 1.02 * jag
                    u = math.pi - s * (0.74 + math.cos(a) * r * 0.66 * jag)
                    out = 0.0055 * math.cos(r * math.pi / 2) ** 0.5 - 0.0015 * r
                    vs.append(surf(FEATHERED, t, u) + surf_normal(FEATHERED, t, u) * out)
                    cs.append(fixed(mix(FACE, COMB_DARK, 0.35 * (1 - r))))
            part.add(vs, grid_faces(rings, cols, flip=(s > 0)), cs, {"head": 1.0}, None, skin2)
    for nm, (s, r) in EYES.items():
        c = BONES["eye_" + nm][1]
        head = {"head": 1.0}
        cols, rows = (18, 11) if hi else (7, 5)
        ellipsoid(part, c, (r, r, r), cols, rows, fixed(EYE), {"eye_" + nm: 1.0}, (2.0, 1.0))
        # 瞳孔：很小的一點，兩眼方向不一樣
        d = Vector((s * 0.24, 1.0, (0.16 if s < 0 else -0.06)) if STARE is None else (s * -0.10, 1.0, 0.0)).normalized()
        rot = d.to_track_quat("Z", "Y").to_matrix()
        pr = (STARE or 0.0125) if hi else 0.015
        ellipsoid(part, Vector(c) + d * (r - 0.0035), (pr, pr, 0.0055), 12 if hi else 5, 5 if hi else 3, fixed(PUPIL),
                  {"eye_" + nm: 1.0}, (2.0, 1.0), rot)
        if hi:
            g = (d + Vector((-0.12, 0, 0.16))).normalized()
            ellipsoid(part, Vector(c) + g * (r + 0.0012), (0.0035,) * 3, 6, 4, fixed((1, 1, 1)), {"eye_" + nm: 1.0},
                      (2.0, 1.0))
            # 上眼皮：半開，一臉沒睡醒；下眼皮是眼袋
            lid = Matrix.Rotation(0.60 if STARE is None else 1.05, 3, "X") @ Matrix.Rotation(s * (0.10 if s > 0 else 0.22), 3, "Y")
            ellipsoid(part, c, (r * 1.09,) * 3, 18, 6, fixed(mix(FACE, SKIN, 0.35)), {"lid_" + nm: 1.0}, skin2, lid,
                      0.14, 1.0)
            low = Matrix.Rotation(math.pi + 0.25, 3, "X")
            ellipsoid(part, c, (r * 1.07,) * 3, 18, 5, fixed(mix(FACE, SKIN, 0.2)), head, skin2, low, 0.42, 1.0)
    # 嘴：上嘴往下勾，下嘴會張開
    def beak(rows, cols, pts, bone, col0, col1):
        vs, cs = [], []
        for i in range(rows):
            k = i / (rows - 1)
            y, zt, zb, w = [np.interp(k, np.linspace(0, 1, len(pts)), [p[c] for p in pts]) for c in range(4)]
            for j in range(cols):
                a = TAU * j / cols
                zz = (zt + zb) / 2 + (zt - zb) / 2 * math.sin(a)
                vs.append((math.cos(a) * w, y, zz))
                cs.append(fixed(mix(col0, col1, float(smooth(0.35, 1.0, k)))))
        f = grid_faces(rows, cols, flip=True) + [tuple(range(cols)), tuple((rows - 1) * cols + j for j in range(cols))[::-1]]
        part.add(vs, f, cs, {bone: 1.0}, None, (2.0, 0.7))

    r_, c_ = (9, 14) if hi else (3, 5)
    beak(r_, c_, [(0.140, 0.578, 0.545, 0.031), (0.165, 0.576, 0.545, 0.028), (0.190, 0.569, 0.541, 0.021),
                  (0.211, 0.556, 0.532, 0.012), (0.221, 0.541, 0.523, 0.004)], "head", BEAK, BEAK_TIP)
    beak(r_, c_, [(0.135, 0.545, 0.523, 0.026), (0.160, 0.5445, 0.524, 0.023), (0.182, 0.542, 0.527, 0.016),
                  (0.200, 0.538, 0.530, 0.006)], "jaw", mix(BEAK, BEAK_TIP, 0.35), BEAK_TIP)
    if hi:
        for s in (-1, 1):
            ellipsoid(part, (s * 0.0155, 0.186, 0.5655), (0.003, 0.006, 0.0028), 6, 4, fixed(CLAW), {"head": 1.0}, (2.0, 0.5))
        ellipsoid(part, (0, 0.150, 0.545), (0.021, 0.034, 0.0045), 10, 5, fixed(MOUTH), {"head": 0.5, "jaw": 0.5}, skin2)
        ellipsoid(part, (0, 0.166, 0.5455), (0.0085, 0.024, 0.004), 8, 5, fixed(TONGUE), {"jaw": 1.0}, skin2)
    # 雞冠：往一邊歪
    def comb_plane(a, b, d):
        sag = 0.55 * max(0.0, b) ** 1.5 * 3.0
        return np.array([d + sag, 0.072 + a, 0.640 + b - 7.0 * max(0, abs(a) - 0.02) ** 2])

    outline_mesh(part, comb_outline(hi), 0.0115, comb_plane,
                 lambda k: fixed(mix(COMB_DARK, COMB, 0.35 + 0.65 * k)), {"comb": 0.8, "head": 0.2}, skin2, 3 if hi else 1)
    # 肉垂
    for s in (-1, 1):
        ellipsoid(part, (s * 0.0165, 0.170, 0.500), (0.0145, 0.0115, 0.034), 10 if hi else 5, 8 if hi else 4,
                  lambda d: fixed(mix(COMB, COMB_DARK, 0.5 - 0.5 * d.z)), {"wattle": 1.0}, skin2,
                  Matrix.Rotation(s * -0.12, 3, "Y"))
    for s, nm in ((-1, "L"), (1, "R")):
        leg(part, s, nm, hi)


def leg(part, s, nm, hi):
    x = s * 0.072
    sk = (2.0, 0.8)
    hock, ankle = np.array((x, -0.035, 0.105)), np.array((x, 0.0, 0.02))
    if hi:
        # 小腿：一節一節的鱗片
        n = 19
        pts = [hock + (ankle - hock) * (i / (n - 1)) for i in range(n)]
        rad = [0.0125 + 0.004 * math.exp(-((i / (n - 1)) / 0.12) ** 2) + 0.0035 * (i / (n - 1)) ** 3
               + (0.0013 if i % 2 else 0) for i in range(n)]
        tube(part, pts, rad, 9, lambda k: fixed(mix(LEG, LEG_DARK, 0.45 * (1 - k) ** 2)),
             lambda k: {"shin_" + nm: 1.0}, sk)
    else:
        tube(part, [hock + (0, 0.004, 0.02), ankle], [0.016, 0.016], 4, lambda k: fixed(LEG), lambda k: {"shin_" + nm: 1.0}, sk)
    for ang, ln in ((0.0, 0.078), (0.62, 0.066), (-0.62, 0.066), (math.pi, 0.036)):
        d = np.array([math.sin(ang), math.cos(ang), 0])
        base = np.array([x, 0.0, 0.0])
        if hi:
            prof = [(0.0, 0.021, 0.0135), (0.22, 0.017, 0.0115), (0.38, 0.0185, 0.0135), (0.52, 0.0135, 0.0105),
                    (0.68, 0.0155, 0.0125), (0.80, 0.0115, 0.009)]
            pts = [base + d * (ln * k) + (0, 0, z) for k, z, _ in prof]
            w = (lambda k: {"foot_" + nm: 1.0}) if ang > 3 else \
                (lambda k: {"foot_" + nm: 1.0} if k < 0.42 else {"toes_" + nm: 1.0})
            tube(part, pts, [p[2] for p in prof], 8, lambda k: fixed(mix(LEG, LEG_DARK, 0.25 * k)), w, sk, 1, 0.9)
            claw = [base + d * (ln * 0.78) + (0, 0, 0.013), base + d * (ln * 0.95) + (0, 0, 0.012),
                    base + d * (ln * 1.12) + (0, 0, 0.003)]
            tube(part, claw, [0.0075, 0.0058, 0.0008], 6, lambda k: fixed(CLAW), lambda k: w(1.0), sk)
        else:
            sd = np.array([d[1], -d[0], 0])
            a, b, c = base - sd * 0.014, base + sd * 0.014, base + d * ln
            part.add([a + (0, 0, 0.012), b + (0, 0, 0.012), c + (0, 0, 0.003), base + (0, 0, 0.026)],
                     [(0, 2, 3), (2, 1, 3)] , fixed(LEG), {"foot_" + nm: 1.0}, None, sk)


# ───────────────────────── 轉成 Blender 物件

def bake_ao(parts, name, strength):
    """用射線算角落的暗處，乘進頂點顏色。parts 裡第一個是要算的，其餘只當遮擋物。"""
    vs, fs = [], []
    for p in parts:
        b = len(vs)
        vs += [Vector(v) for v in p.v]
        fs += [tuple(b + i for i in f) for f in p.f]
    bvh = BVHTree.FromPolygons(vs, fs)
    part = parts[0]
    nrm = [Vector() for _ in part.v]
    for f in part.f:
        a, b, c = (Vector(part.v[f[0]]), Vector(part.v[f[1]]), Vector(part.v[f[2]]))
        n = (b - a).cross(c - a)
        for i in f:
            nrm[i] += n
    rng = random.Random(7)
    dirs = []
    while len(dirs) < 40:
        d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
        if 0.1 < d.length < 1:
            dirs.append(d.normalized())
    for i, v in enumerate(part.v):
        n = nrm[i].normalized() if nrm[i].length > 0 else Vector((0, 0, 1))
        hit = tot = 0.0
        o = Vector(v)
        # 羽毛是單片，兩面都看得到：取朝外的那面
        for d in dirs:
            k = d.dot(n)
            if k <= 0.05:
                continue
            tot += k
            h = bvh.ray_cast(o + n * 0.004 + d * 0.002, d, 0.16)
            if h[0] is not None:
                hit += k * (1 - h[3] / 0.16) ** 0.5
        ao = 1 - strength * (hit / tot if tot else 0)
        c = part.c[i]
        part.c[i] = (c[0] * ao, *c[1:]) if c[3] > 0.5 else (c[0] * ao, c[1] * ao, c[2] * ao, 0.0)


def to_object(part, name, arm, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(part.v, [], part.f)
    me.validate()
    me.shade_smooth()
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", np.array(part.c, np.float32).ravel())
    me.color_attributes.active_color = col
    idx = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", idx)
    for nm, data in (("UVMap", part.uv), ("Info", part.uv2)):
        a = np.array(data, np.float32)[idx]
        a[:, 1] = 1 - a[:, 1]          # glTF 的 V 是反的
        me.uv_layers.new(name=nm).data.foreach_set("uv", a.ravel())
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    groups = {}
    for i, w in enumerate(part.w):
        tot = sum(w.values())
        for b, v in w.items():
            groups.setdefault(b, []).append((i, v / tot))
    for b, items in groups.items():
        g = ob.vertex_groups.new(name=b)
        for i, v in items:
            g.add([i], v, "REPLACE")
    ob.parent = arm
    ob.modifiers.new("Armature", "ARMATURE").object = arm
    me.calc_loop_triangles()
    print("MESH %-10s verts %5d  tris %5d" % (name, len(me.vertices), len(me.loop_triangles)))
    return ob


def make_armature():
    ad = bpy.data.armatures.new("ChickenRig")
    arm = bpy.data.objects.new("ChickenRig", ad)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (parent, h, t) in BONES.items():
        b = ad.edit_bones.new(n)
        b.head, b.tail = h, t
        if parent:
            b.parent = ad.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


# ───────────────────────── 動作
# 每個動作是一個函式：時間 0 到 1 → {骨頭: (繞 x, 繞 y, 繞 z, 位移, 縮放)}，角度用模型的座標軸。
# 繞 x 正的是抬頭；繞 z 正的是往左轉。腳用反向運動學，給腳要踩的位置就好。

class Pose(dict):
    def rot(self, b, x=0.0, y=0.0, z=0.0):
        r = self.setdefault(b, [0.0, 0.0, 0.0, [0.0, 0.0, 0.0], [1.0, 1.0, 1.0]])
        r[0] += x
        r[1] += y
        r[2] += z

    def move(self, b, x=0.0, y=0.0, z=0.0):
        self.rot(b)
        for i, v in enumerate((x, y, z)):
            self[b][3][i] += v

    def scale(self, b, x=1.0, y=1.0, z=1.0):
        self.rot(b)
        for i, v in enumerate((x, y, z)):
            self[b][4][i] *= v

    def wings(self, up, yaw=0.0, fold2=0.0, asym=0.0, sweep=0.0):
        """up：0 收著、1 平舉、1.5 舉高。"""
        for s, n in ((-1, "L"), (1, "R")):
            u = up + asym * s
            self.rot("wing_" + n, sweep, -s * u * 1.45, s * (0.12 * min(1, abs(u) * 3) + yaw))
            self.rot("wing2_" + n, 0, s * fold2, s * 0.28 * max(0, min(1, u)))

    def legs(self, left, right):
        """left / right：(前後, 高, 腳掌角度)，相對站著的位置。"""
        bx = self.get("body")
        pitch = bx[0] if bx else 0.0
        off = bx[3] if bx else [0, 0, 0]
        piv = np.array(BONES["body"][1][1:])
        for n, (fy, fz, fp) in (("L", left), ("R", right)):
            h0, k0, a0 = [np.array(BONES[b + n][1][1:]) for b in ("thigh_", "shin_", "foot_")]
            c, s = math.cos(pitch), math.sin(pitch)
            d = h0 - piv
            hip = piv + np.array([c * d[0] - s * d[1], s * d[0] + c * d[1]]) + np.array(off[1:])
            tgt = a0 + np.array([fy, fz])
            l1, l2 = np.linalg.norm(k0 - h0), np.linalg.norm(a0 - k0)
            v = tgt - hip
            dist = min(max(np.linalg.norm(v), abs(l1 - l2) + 0.004), l1 + l2 - 0.0008)
            base = math.atan2(v[1], v[0])
            ca = (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)
            a1 = base - math.acos(max(-1, min(1, ca)))          # 膝蓋往後彎
            kn = hip + l1 * np.array([math.cos(a1), math.sin(a1)])
            end = hip + v / np.linalg.norm(v) * dist
            a2 = math.atan2(end[1] - kn[1], end[0] - kn[0])
            r1 = math.atan2(k0[1] - h0[1], k0[0] - h0[0])
            r2 = math.atan2(a0[1] - k0[1], a0[0] - k0[0])
            t1, t2 = a1 - r1, a2 - r2
            self.rot("thigh_" + n, t1 - pitch)
            self.rot("shin_" + n, t2 - t1)
            self.rot("foot_" + n, fp - t2)


def S(x):
    return math.sin(TAU * x)


def bump(x, a, b):
    """a 到 b 之間隆起一次。"""
    return math.sin((x - a) / (b - a) * math.pi) if a < x < b else 0.0


def step(x, a, b):
    return float(smooth(a, b, x))


def blink(p, x, *times):
    c = sum(bump(x, t, t + 0.04) for t in times)
    for n in "LR":
        p.rot("lid_" + n, -1.95 * c)


def look(p, x, z):
    p.rot("eye_L", x, 0, z)
    p.rot("eye_R", x, 0, z)


def a_idle(k):
    p = Pose()
    br = S(k * 3)
    p.move("body", 0, 0, -0.004 + 0.003 * br)
    p.scale("body", 1 + 0.012 * br, 1, 1 + 0.008 * br)
    # 雞的頭是一格一格轉的：停住，突然轉過去，再停住
    yaw = 0.55 * (step(k, 0.18, 0.21) - step(k, 0.42, 0.45)) - 0.7 * (step(k, 0.55, 0.58) - step(k, 0.86, 0.89))
    roll = 0.38 * (step(k, 0.66, 0.69) - step(k, 0.86, 0.89))
    p.rot("neck", 0.02 * br, 0, yaw * 0.35)
    p.rot("head", 0, roll, yaw * 0.65)
    look(p, 0.05 * S(k * 2), -0.25 * yaw)
    p.rot("comb", 0, 0.12 * S(k * 3 + 0.2) + 0.5 * (bump(k, 0.2, 0.26) - bump(k, 0.57, 0.63)))
    p.rot("wattle", 0, 0.3 * (bump(k, 0.2, 0.27) - bump(k, 0.57, 0.64)))
    p.rot("tail", 0.06 * br + 0.2 * bump(k, 0.47, 0.5) + 0.2 * bump(k, 0.5, 0.53))
    p.rot("jaw", -0.1 - 0.25 * bump(k, 0.3, 0.33) - 0.25 * bump(k, 0.35, 0.38))
    p.wings(0.03 + 0.02 * br)
    blink(p, k, 0.1, 0.5, 0.74, 0.8)
    p.legs((0, 0, 0), (0, 0, 0))
    return p


def a_peck(k):
    p = Pose()
    d = max(bump(k, 0.08, 0.34), bump(k, 0.36, 0.56), bump(k, 0.58, 0.9)) ** 0.7
    d = max(d, 0.55 * step(k, 0.1, 0.2) * (1 - step(k, 0.8, 0.95)))
    p.rot("body", -0.55 * d)
    p.move("body", 0, -0.012 * d, -0.022 * d)
    p.rot("neck", -0.95 * d)
    p.move("neck", 0, 0.015 * d, -0.012 * d)
    p.rot("head", 0.42 * d)
    p.rot("tail", 0.3 * d)
    p.rot("jaw", -0.3 * max(bump(k, 0.12, 0.2), bump(k, 0.38, 0.45), bump(k, 0.62, 0.7)))
    p.rot("comb", 0.25 * d)
    p.wings(0.04 + 0.05 * d)
    blink(p, k, 0.19, 0.44, 0.72)
    p.legs((0, 0, 0), (0, 0, 0))
    return p


def foot_cycle(k, stride, lift, duty=0.6):
    """腳著地時往後推，抬起來時往前跨。"""
    k %= 1.0
    if k < duty:
        return stride * (0.5 - k / duty), 0.0, 0.0
    q = (k - duty) / (1 - duty)
    e = q * q * (3 - 2 * q)
    return stride * (-0.5 + e), lift * math.sin(q * math.pi), -0.9 * math.sin(q * math.pi) + 0.25 * bump(q, 0.6, 1.0)


def a_walk(k):
    p = Pose()
    p.move("body", 0.010 * S(k), 0, -0.010 + 0.006 * S(k * 2 + 0.1))
    p.rot("body", 0.03 * S(k * 2), 0.13 * S(k), 0.06 * S(k + 0.2))
    # 走路時頭停在原地、身體往前，再突然往前伸
    h = (k * 2) % 1.0
    fwd = 0.5 - h / 0.7 if h < 0.7 else -0.5 + step(h, 0.7, 0.98)
    p.rot("neck", -0.30 * fwd, -0.07 * S(k), 0)
    p.move("neck", 0, 0.022 * fwd, 0)
    p.rot("head", 0.30 * fwd, -0.06 * S(k), 0)
    p.rot("comb", 0.22 * S(k * 2 + 0.35), 0.10 * S(k))
    p.rot("wattle", 0.35 * S(k * 2 + 0.4), 0.2 * S(k))
    p.rot("tail", 0.07 * S(k * 2), 0, 0.13 * S(k + 0.4))
    p.rot("jaw", -0.08)
    p.wings(0.05 + 0.03 * S(k * 2))
    p.legs(foot_cycle(k, 0.16, 0.05), foot_cycle(k + 0.5, 0.16, 0.05))
    return p


def a_run(k):
    """逃跑：脖子伸長、翅膀半開、嘴巴張開。"""
    p = Pose()
    p.move("body", 0.012 * S(k), 0, -0.004 + 0.016 * abs(S(k)))
    p.rot("body", -0.20 + 0.05 * S(k * 2), 0.20 * S(k), 0.10 * S(k))
    p.rot("neck", -0.30 + 0.10 * S(k * 2 + 0.2), -0.12 * S(k), 0)
    p.move("neck", 0, 0.018, 0.004)
    p.rot("head", 0.42 - 0.08 * S(k * 2), -0.08 * S(k), 0)
    p.rot("jaw", -0.55 - 0.12 * S(k * 2))
    for n in "LR":
        p.rot("lid_" + n, 0.38)
    look(p, 0.18 * S(k * 2 + 0.3), 0.18 * S(k))
    p.rot("comb", 0.38 + 0.25 * S(k * 2 + 0.3), 0.2 * S(k))
    p.rot("wattle", -0.7 + 0.4 * S(k * 2 + 0.3), 0.3 * S(k))
    p.rot("tail", 0.18 + 0.12 * S(k * 2))
    p.wings(0.62 + 0.32 * S(k * 2 + 0.1), 0.35, 0.0, 0.08 * S(k))
    p.legs(foot_cycle(k, 0.17, 0.062, 0.45), foot_cycle(k + 0.5, 0.17, 0.062, 0.45))
    return p


def a_panic(k):
    """被嚇到：蹲一下，整隻彈起來亂拍翅膀，再摔回地上。"""
    p = Pose()
    crouch = bump(k, 0.0, 0.16) + 0.8 * bump(k, 0.76, 0.95)
    air = math.sin(max(0, min(1, (k - 0.12) / 0.66)) * math.pi)
    z = 0.42 * air ** 0.9
    fl = step(k, 0.08, 0.16) * (1 - step(k, 0.8, 0.96))
    p.move("root", 0, 0, z)
    p.move("body", 0, 0, -0.045 * crouch)
    p.scale("body", 1 + 0.10 * crouch - 0.05 * air, 1, 1 - 0.10 * crouch + 0.07 * air)
    p.rot("body", 0.32 * air - 0.12 * crouch, 0.14 * S(k * 3) * fl, 0.2 * S(k * 2) * fl)
    p.rot("neck", 0.22 * fl - 0.25 * crouch, 0.15 * S(k * 4) * fl)
    p.rot("head", -0.15 * fl, 0.2 * S(k * 4 + 0.2) * fl, 0.35 * S(k * 3) * fl)
    p.rot("jaw", -0.15 - 0.62 * fl)
    for n in "LR":
        p.rot("lid_" + n, 0.48 * fl)
    look(p, 0.3 * S(k * 5) * fl, 0.3 * S(k * 4) * fl)
    p.rot("comb", -0.5 * bump(k, 0.1, 0.4) + 0.5 * bump(k, 0.45, 0.85), 0.35 * S(k * 5) * fl)
    p.rot("wattle", 0.8 * bump(k, 0.1, 0.4) - 0.9 * bump(k, 0.45, 0.8), 0.3 * S(k * 5) * fl)
    p.rot("tail", 0.35 * S(k * 5) * fl)
    p.wings((0.85 + 0.75 * S(k * 5.0 + 0.1)) * fl, 0.45 * fl, 0.4 * S(k * 5.0 - 0.1) * fl)
    kick = air ** 0.5
    if air > 0.02:
        p.legs((0.055 * S(k * 4) * kick, -0.012 + 0.045 * S(k * 4 + 0.25) * kick, -0.7 * kick),
               (-0.055 * S(k * 4) * kick, -0.012 - 0.045 * S(k * 4 + 0.25) * kick, -0.7 * kick))
    else:
        p.legs((0, 0, 0), (0, 0, 0))
    return p


def a_held(k):
    """被抓在手上：兩隻腳亂踢、翅膀撲一陣停一陣、頭到處看。"""
    p = Pose()
    burst = step(k, 0.02, 0.1) * (1 - step(k, 0.42, 0.52)) + step(k, 0.66, 0.72) * (1 - step(k, 0.9, 0.98))
    p.rot("body", 0.10 * S(k * 6) * burst, 0.10 * S(k * 8) * burst, 0.08 * S(k * 4) * burst)
    p.scale("body", 1 + 0.015 * S(k * 8), 1, 1 + 0.015 * S(k * 8))
    yaw = 0.65 * (step(k, 0.1, 0.13) - step(k, 0.3, 0.33)) - 0.6 * (step(k, 0.5, 0.53) - step(k, 0.8, 0.83))
    p.rot("neck", 0.12 * S(k * 6) * burst, 0, yaw * 0.4)
    p.rot("head", 0.16 * S(k * 8 + 0.2) * burst, 0.25 * (step(k, 0.55, 0.58) - step(k, 0.8, 0.83)), yaw * 0.7)
    p.rot("jaw", -0.12 - 0.5 * burst)
    look(p, 0.12 * S(k * 3), -0.3 * yaw)
    for n in "LR":
        p.rot("lid_" + n, 0.35 * burst)
    blink(p, k, 0.56, 0.62, 0.95)
    p.rot("comb", 0.1 * S(k * 6), 0.3 * S(k * 8 + 0.3) * burst)
    p.rot("wattle", 0.3 * S(k * 6 + 0.2), 0.3 * S(k * 8 + 0.3) * burst)
    p.rot("tail", 0.2 * S(k * 10) * burst)
    p.wings(0.06 + (0.55 + 0.45 * S(k * 10)) * burst, 0.3 * burst, 0.25 * S(k * 10 - 0.15) * burst)
    q = 0.35 + 0.65 * burst
    p.legs((0.075 * S(k * 6) * q, -0.004 + 0.035 * S(k * 6 + 0.25) * q, -0.55 + 0.5 * S(k * 6 + 0.1) * q),
           (-0.075 * S(k * 6) * q, -0.004 - 0.035 * S(k * 6 + 0.25) * q, -0.55 - 0.5 * S(k * 6 + 0.1) * q))
    return p


def a_pluck(k):
    """被拔一下：整隻縮扁、眼睛瞪大、嘴巴大張、翅膀和腳彈開。"""
    p = Pose()
    hit = step(k, 0.0, 0.14) * (1 - step(k, 0.3, 1.0))
    wob = hit * S(k * 3)
    p.scale("body", 1 + 0.16 * hit, 1 - 0.05 * hit, 1 - 0.17 * hit)
    p.rot("body", 0.15 * hit, 0.18 * wob)
    p.rot("neck", 0.25 * hit)
    p.scale("head", 1 / (1 + 0.16 * hit), 1, 1 / (1 - 0.17 * hit))
    p.rot("head", 0.25 * hit, 0.3 * wob)
    p.rot("jaw", -0.1 - 0.95 * hit)
    for n in "LR":
        p.rot("lid_" + n, 0.6 * hit)
        p.scale("eye_" + n, 1 + 0.32 * hit, 1 + 0.32 * hit, 1 + 0.32 * hit)
    p.rot("comb", -0.35 * hit, 0.5 * wob)
    p.rot("wattle", 0.6 * hit, 0.4 * wob)
    p.rot("tail", 0.5 * hit)
    p.wings(0.06 + 1.1 * hit, 0.4 * hit)
    p.legs((0.055 * hit, 0.02 * hit, -0.4 - 0.3 * hit), (0.02 * hit, 0.05 * hit, -0.4 - 0.5 * hit))
    return p


def a_shiver(k):
    """光溜溜地發抖：夾緊翅膀、縮脖子、膝蓋碰在一起，眼睛偷看兩邊。"""
    p = Pose()
    j = S(k * 24)
    p.move("body", 0.0028 * j, 0, -0.030)
    p.rot("body", 0.05, 0.022 * S(k * 24 + 0.2))
    p.rot("neck", -0.20, 0.03 * j)
    p.move("neck", 0, -0.008, -0.030)
    yaw = 0.5 * (step(k, 0.15, 0.18) - step(k, 0.4, 0.43)) - 0.5 * (step(k, 0.6, 0.63) - step(k, 0.88, 0.91))
    p.rot("head", 0.20, 0.03 * S(k * 24 + 0.4), yaw)
    look(p, 0.0, 0.5 * yaw)
    p.rot("jaw", -0.12 - 0.12 * S(k * 24))
    for n in "LR":
        p.rot("lid_" + n, 0.28)
    blink(p, k, 0.1, 0.5, 0.55)
    p.rot("comb", 0, 0.1 * S(k * 24 + 0.3))
    p.rot("wattle", 0, 0.18 * S(k * 24 + 0.3))
    p.rot("tail", -0.25 + 0.05 * j)
    for s, n in ((-1, "L"), (1, "R")):       # 兩隻小翅膀往前抱住胸口
        p.rot("wing_" + n, 0.12, s * 0.10, s * 0.42 + 0.03 * j)
    p.legs((0.012, 0, 0), (-0.010, 0, 0))
    for s, n in ((-1, "L"), (1, "R")):
        p.rot("thigh_" + n, 0, s * 0.16)
        p.rot("shin_" + n, 0, -s * 0.32)
        p.rot("foot_" + n, 0, s * 0.16)
    return p


def a_dangle(k):
    """拔光後拿在手上：垂頭喪氣，腳慢慢晃，偶爾抖一下。"""
    p = Pose()
    sh = S(k * 30) * (bump(k, 0.3, 0.5) + bump(k, 0.75, 0.9))
    p.move("body", 0.003 * sh)
    p.rot("body", 0.04 * S(k), 0.05 * S(k * 2) + 0.03 * sh)
    p.rot("neck", -0.25 + 0.05 * S(k * 2), 0.04 * sh)
    p.rot("head", 0.1 + 0.06 * S(k * 2 + 0.2), 0.12 * S(k), 0.35 * S(k))
    look(p, -0.15, 0.25 * S(k))
    p.rot("jaw", -0.15 - 0.1 * sh)
    blink(p, k, 0.12, 0.55, 0.93)
    p.rot("tail", -0.15 + 0.08 * sh)
    for s, n in ((-1, "L"), (1, "R")):
        p.rot("wing_" + n, 0.1, s * 0.08, s * 0.35 + 0.05 * sh)
    p.legs((0.03 * S(k * 2), -0.004 + 0.008 * S(k), -0.75), (-0.03 * S(k * 2 + 0.1), -0.004 - 0.008 * S(k), -0.8))
    return p


def a_stare(k):
    """盯著你看：身體完全不動，頭慢慢歪到不該歪的角度。"""
    p = Pose()
    e = step(k, 0.1, 0.75)
    p.rot("neck", 0.06 * e)
    p.rot("head", 0, 0.95 * e, 0)
    for n in "LR":
        p.rot("lid_" + n, 0.45 * step(k, 0.0, 0.15))
    p.rot("jaw", -0.35 * step(k, 0.6, 1.0))
    p.legs((0, 0, 0), (0, 0, 0))
    return p


ANIMS = [  # 名字、函式、秒數、循環
    ("idle", a_idle, 4.0, True), ("peck", a_peck, 1.6, True), ("walk", a_walk, 0.8, True),
    ("run", a_run, 0.42, True), ("panic", a_panic, 1.1, False), ("held", a_held, 2.0, True),
    ("pluck", a_pluck, 0.4, False), ("shiver", a_shiver, 2.4, True), ("dangle", a_dangle, 3.0, True),
    ("stare", a_stare, 2.0, False),
]


def euler_m(r):
    return Matrix.Rotation(r[2], 3, "Z") @ Matrix.Rotation(r[1], 3, "Y") @ Matrix.Rotation(r[0], 3, "X")


def apply_pose(arm, pose):
    for pb in arm.pose.bones:
        r = pose.get(pb.name)
        b = pb.bone.matrix_local.to_3x3()
        bi = b.inverted()
        pb.rotation_mode = "QUATERNION"
        if r is None:
            pb.matrix_basis = Matrix.Identity(4)
            continue
        pb.rotation_quaternion = (bi @ euler_m(r) @ b).to_quaternion()
        pb.location = bi @ Vector(r[3])
        # 縮放照模型軸給：找骨頭最接近的那一軸
        sc = [1.0, 1.0, 1.0]
        for i in range(3):
            ax = b.col[i]
            j = max(range(3), key=lambda q: abs(ax[q]))
            sc[i] = r[4][j]
        pb.scale = sc


def make_anims(arm):
    arm.animation_data_create()
    for name, fn, sec, loop in ANIMS:
        act = bpy.data.actions.new(name)
        arm.animation_data.action = act
        n = max(8, round(sec * FPS))
        prev = {}
        for f in range(n + 1):
            k = f / n
            apply_pose(arm, fn(0.0 if (loop and f == n) else k))
            for pb in arm.pose.bones:
                q = pb.rotation_quaternion
                if pb.name in prev and q.dot(prev[pb.name]) < 0:
                    pb.rotation_quaternion = -q
                prev[pb.name] = pb.rotation_quaternion.copy()
                pb.keyframe_insert("rotation_quaternion", frame=f)
                pb.keyframe_insert("location", frame=f)
                pb.keyframe_insert("scale", frame=f)
        tr = arm.animation_data.nla_tracks.new()
        tr.name = name
        st = tr.strips.new(name, 0, act)
        st.name = name
        tr.mute = True
        arm.animation_data.action = None
    apply_pose(arm, {})


# ───────────────────────── 主程式

def material():
    m = bpy.data.materials.new("Chicken")
    m.use_nodes = True
    m.use_backface_culling = False
    nt = m.node_tree
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Color"
    nt.links.new(vc.outputs[0], nt.nodes["Principled BSDF"].inputs["Base Color"])
    return m


def export(out):
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out, export_format="GLB", export_animation_mode="NLA_TRACKS", export_yup=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_normals=True, export_apply=False,
        export_materials="EXPORT", export_optimize_animation_size=True, export_frame_step=1)
    print("WROTE", out, os.path.getsize(out) // 1024, "KB")


def build(out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    rng = random.Random(11)
    feathers, common, naked, flock = Part(), Part(), Part(), Part()
    build_feathers(feathers, rng)
    build_common(common)
    build_naked(naked, rng)
    build_feathers(flock, random.Random(11), hi=False)
    build_common(flock, hi=False)
    bake_ao([feathers, common], "feathers", 0.5)
    bake_ao([naked, common], "naked", 0.55)
    bake_ao([common, feathers], "common", 0.35)
    bake_ao([flock], "flock", 0.55)
    arm = make_armature()
    mat = material()
    obs = {n: to_object(p, n, arm, mat) for n, p in
           (("Feathers", feathers), ("Common", common), ("Naked", naked), ("Flock", flock))}
    make_anims(arm)
    if out:
        export(out)
    return arm, obs


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    arm, obs = build(argv[0] if argv and not argv[0].startswith("--") else None)
    if "--preview" in argv:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import dread_chicken_preview
        dread_chicken_preview.run(sys.modules["__main__"], arm, obs, argv[argv.index("--preview") + 1:])
