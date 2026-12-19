# Corruption (腐化) levels 1-3 applied on top of a built chibi animal.
#   1 微妙: colour slightly greyed, eyes lose their highlights (dead stare), no blush, head tilts and stares
#   2 不對勁: greyer, a third eye on the forehead, a thin split mouth, head twitches
#   3 變異: grey-violet, glowing red pupils, wide toothy mouth, lumps and extra eyes on the body, constant jitter
#   4 恐怖: near-black violet, gaping jaw, bone spines down the back, drooping tendrils, eyes everywhere, attack lunge
import os, math, random
import bpy
from mathutils import Vector
from lib import *

GREY = (0.27, 0.25, 0.31)   # linear grey-violet the colours drift towards
FACTOR = [0.0, 0.22, 0.45, 0.7, 0.86]
KEEP = {'眼黑', '眼光'}


def level():
    return int(os.environ.get('CORR', '0'))


def _mix(c, f, dark=1.0):
    return tuple((c[i] * (1 - f) + GREY[i] * f) * dark for i in range(3))


def tint(lv):
    f = FACTOR[lv]
    dark = 1.0 - 0.08 * max(0, lv - 1) if lv < 4 else 0.24
    for m in list(bpy.data.materials):
        if m.name in KEEP or m.name.startswith('變異') or not m.use_nodes:
            continue
        b = m.node_tree.nodes.get('Principled BSDF')
        if not b:
            continue
        inp = b.inputs['Base Color']
        if inp.is_linked:  # textured (the cow): tint the image pixels instead
            img = inp.links[0].from_node.image
            px = list(img.pixels)
            for i in range(0, len(px), 4):
                lin = [((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92 for c in px[i:i + 3]]
                lin = _mix(lin, f, dark)
                px[i:i + 3] = [1.055 * c ** (1 / 2.4) - 0.055 if c > 0.0031308 else c * 12.92 for c in lin]
            img.pixels = px
            img.pack()
        else:
            c = inp.default_value
            inp.default_value = (*_mix(c, f, dark), 1)
            m.diffuse_color = inp.default_value


def strip_cute():
    for o in list(bpy.data.objects):
        if '光' in o.name or '腮紅' in o.name:
            bpy.data.objects.remove(o)


def _eye3(name, head, loc, r, red):
    """An extra eye drawn exactly like the animal's own: a glossy black dot (no highlight once corrupted),
    with the same glowing red pupil the real eyes get at level 3. Faces -Y."""
    blob(name, mat('眼黑', '#2a1f1c', 0.25), loc, (r, r * 0.5, r * 1.15), head, seg=20)
    if red:
        blob(name + '紅瞳', emissive('變異紅瞳', '#ff3b30', 2.5), (loc[0], loc[1] - r * 0.5, loc[2]), (r * 0.38, r * 0.2, r * 0.45), head, seg=12)


def _side_eye(name, parent, c, rad, az, el, r):
    n = Vector((math.cos(el) * math.sin(az), -math.cos(el) * math.cos(az), math.sin(el)))
    p = Vector(c) + Vector((n.x * rad[0], n.y * rad[1], n.z * rad[2])) * 0.97
    piv = pivot(name, p, parent)
    piv.rotation_euler = (-el, 0, az)
    _eye3('眼', piv, (0, 0, 0), r, True)
    return piv


def apply(lv, P, anims):
    """P: dict(head, eyes=[loc...], eye_r, third, mouth, mouth_w, body, body_c, body_r, s)."""
    if lv <= 0:
        return anims
    random.seed(11 + lv)
    s = P.get('s', 1.0)
    head, body = P['head'], P['body']
    tint(lv)
    strip_cute()
    dark = mat('變異嘴', '#3a2226', 0.6)
    if lv >= 2:
        _eye3('第三隻眼', head, P['third'], P['eye_r'] * (1.0 if lv == 2 else 1.25), lv >= 3)
    if lv == 2:
        mx, my, mz = P['mouth']
        blob('裂嘴', dark, (mx, my, mz), (P['mouth_w'] * 1.2, 0.025 * s, 0.02 * s), head, rot=(0, 0.15, 0), seg=16)
    if lv >= 3:
        mx, my, mz = P['mouth']
        w = P['mouth_w'] * 1.5
        h = 0.07 * s
        if lv >= 4:
            w, h = w * 1.35, h * 1.6
        blob('大嘴', mat('變異嘴裡', '#5a1f2a', 0.6), (mx, my, mz - h * 0.3), (w, 0.04 * s, h), head, seg=24)
        tooth = mat('變異牙', '#f3ece0', 0.5)
        n = 7
        for i in range(n):
            x = mx - w * 0.8 + 1.6 * w * i / (n - 1)
            k = 1 - abs(2 * i / (n - 1) - 1) ** 2
            cone(f'上牙{i}', tooth, (x, my - 0.035 * s, mz + h * 0.25 * (0.3 + 0.7 * k)), 0.016 * s, 0.0, 0.05 * s, head, rot=(math.pi, 0, 0), seg=8)
            if i % 2:
                cone(f'下牙{i}', tooth, (x, my - 0.035 * s, mz - h * 0.95 * (0.3 + 0.7 * k)), 0.014 * s, 0.0, 0.04 * s, head, seg=8)
        glow = emissive('變異紅瞳', '#ff3b30', 2.5)
        for i, e in enumerate(P['eyes']):
            blob(f'紅瞳{i}', glow, (e[0], e[1] - P['eye_r'] * 0.5, e[2]), (P['eye_r'] * 0.38, P['eye_r'] * 0.2, P['eye_r'] * 0.45), head, seg=12)
        lump = mat('變異肉瘤', '#8a5a78', 0.8)
        c, rad = P['body_c'], P['body_r']
        body.scale = (1.12, 1.0, 1.06)  # bloated
        for i, (az, el, r) in enumerate([(1.9, 0.5, 0.26), (-2.3, 0.3, 0.2), (2.9, 0.9, 0.17), (-1.4, -0.1, 0.15), (2.3, -0.2, 0.14), (-2.8, 0.8, 0.18)]):
            n = Vector((math.cos(el) * math.sin(az), -math.cos(el) * math.cos(az), math.sin(el)))
            p = Vector(c) + Vector((n.x * rad[0], n.y * rad[1], n.z * rad[2])) * 0.92
            blob(f'肉瘤{i}', lump, p, (r * s, r * s, r * 0.85 * s), body, seg=18)
        for i, (az, el) in enumerate([(1.7, 0.35), (-2.0, 0.6), (2.6, 0.15)]):
            _side_eye(f'身上的眼{i}', body, c, (rad[0] * 1.04, rad[1] * 1.04, rad[2] * 1.04), az, el, P['eye_r'] * 0.8)

    tendrils = []
    if lv >= 4:
        c, rad = P['body_c'], P['body_r']
        bone = mat('變異骨刺', '#e6dccb', 0.5)
        K = P.get('r4', 1.0)
        n = 6
        for i in range(n):
            y = -0.55 * rad[1] + 1.1 * rad[1] * i / (n - 1)
            z = c[2] + rad[2] * math.sqrt(max(0.0, 1 - (y / rad[1]) ** 2)) * 0.93
            hgt = (0.35 + 0.2 * math.sin(math.pi * i / (n - 1))) * rad[2] * K
            cone(f'骨刺{i}', bone, (c[0], c[1] + y, z - 0.05 * rad[2]), 0.1 * rad[2] * K, 0.0, hgt, body, rot=(0.35, 0, 0), seg=10)
        tm = mat('變異觸手', '#3a2236', 0.5)
        R = rad[2] * K
        for k, (sx, sy) in enumerate([(1, -0.3), (-1, -0.1), (1, 0.35), (-1, 0.45)]):
            base = (c[0] + sx * rad[0] * 0.85, c[1] + sy * rad[1], c[2] - rad[2] * 0.1)
            tp = pivot(f'觸手{k}', base, body)
            for j in range(7):
                t = j / 6
                blob(f'節{j}', tm, (sx * (0.1 + 0.25 * t) * R, 0, -(0.1 + 0.85 * t) * R), ((0.16 - 0.09 * t) * R,) * 3, tp, seg=12)
            tendrils.append((tp, k))
        hc = (0, P['third'][1], P['third'][2])
        for i, (dx, dz, r) in enumerate([(0.12, -0.02, 0.7), (-0.13, 0.03, 0.6), (0.06, 0.1, 0.5), (-0.05, -0.1, 0.45)]):
            _eye3(f'頭上的眼{i}', head, (hc[0] + dx * s, hc[1] + 0.02 * s, hc[2] + dz * s), P['eye_r'] * r, True)
        for i, (az, el) in enumerate([(1.2, -0.2), (-1.1, 0.0), (3.0, 0.4), (-2.6, -0.1)]):
            _side_eye(f'身上的眼b{i}', body, c, (rad[0] * 1.04, rad[1] * 1.04, rad[2] * 1.04), az, el, P['eye_r'] * 0.7)

    idle = anims['idle'][1]
    walk = anims['walk'][1]
    if lv == 1:
        idle[head] = lambda t: dict(rot=(0.04, 0.26 + 0.02 * sin(t), 0.0))
    elif lv == 2:
        def h2(t):
            j = 1.0 if 0.48 < t < 0.52 or 0.83 < t < 0.85 else 0.0
            return dict(rot=(0.05 + 0.2 * j, 0.32 + 0.3 * j, 0.25 * j))
        idle[head] = h2
        walk[head] = lambda t: dict(rot=(0.07 * sin(t, 2), 0.28, 0.05 * sin(t)))
    elif lv >= 4:
        idle[head] = lambda t: dict(rot=(0.12 * sin(t, 9) + 0.06 * sin(t, 17), 0.45 + 0.1 * sin(t, 13), 0.16 * sin(t, 6)))
        idle[body] = lambda t: dict(loc=(0, 0, 0.03 * sin(t, 2) * s), scale=(1 + 0.09 * sin(t, 2), 1 + 0.04 * sin(t, 3), 1 + 0.09 * sin(t, 2)))
        walk[head] = lambda t: dict(rot=(0.14 * sin(t, 2) + 0.06 * sin(t, 9), 0.42, 0.1 * sin(t, 7)))
        for tp, k in tendrils:
            idle[tp] = (lambda ph: lambda t: dict(rot=(0.25 * sin(t, 1, ph), 0.2 * sin(t, 2, ph), 0)))(k * 0.23)
            walk[tp] = (lambda ph: lambda t: dict(rot=(0.4 * sin(t, 2, ph), 0.15 * sin(t, 2, ph + 0.3), 0)))(k * 0.23)

        def lunge(t):
            # wind up, snap forward, recover
            if t < 0.3:
                k = -0.4 * math.sin(math.pi / 2 * t / 0.3)
            elif t < 0.45:
                k = -0.4 + 1.4 * (t - 0.3) / 0.15
            else:
                k = 1.0 - (t - 0.45) / 0.55
            return dict(loc=(0, -0.35 * s * max(0, k), 0.05 * s * max(0, k)), rot=(-0.15 * k, 0, 0))
        anims['attack'] = (36, {body: lunge, head: lambda t: dict(rot=(0.35 * math.sin(math.pi * min(1, t / 0.5)) - 0.1, 0.4, 0))})
    else:
        idle[head] = lambda t: dict(rot=(0.08 * sin(t, 7) + 0.05 * sin(t, 13), 0.4 + 0.08 * sin(t, 11), 0.12 * sin(t, 5)))
        idle[body] = lambda t: dict(loc=(0, 0, 0.02 * sin(t, 2) * s), scale=(1 + 0.06 * sin(t, 2), 1 + 0.03 * sin(t, 3), 1 + 0.06 * sin(t, 2)))
        walk[head] = lambda t: dict(rot=(0.1 * sin(t, 2) + 0.05 * sin(t, 9), 0.38, 0.08 * sin(t, 7)))
    return anims
