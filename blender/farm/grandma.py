# Chibi grandma (外婆). Also provides grandma_head() reused by the Mother boss.
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from lib import *


def palette(evil=False):
    if evil:
        return dict(skin=mat('外婆皮膚', '#b99aa6', 0.8), hair=mat('白髮', '#cfc8cc', 0.95), frame=mat('眼鏡框', '#6b5040', 0.4),
                    lens=emissive('紅鏡片', '#ff3b30', 3.0), blush=mat('腮紅', '#c9707f'), dark=mat('嘴裡', '#4a1820', 0.6))
    return dict(skin=mat('外婆皮膚', '#f6d5c3', 0.75), hair=mat('白髮', '#d8d2cd', 0.95), frame=mat('眼鏡框', '#9a6b4a', 0.4),
                lens=mat('鏡片', '#ffffff', 0.1), blush=mat('腮紅', '#f2a0a6'), dark=mat('嘴', '#7a4040', 0.6))


def grandma_head(parent, loc, s=1.0, evil=False):
    """Head centred so its base sits at loc. Faces -Y. Returns the head pivot."""
    c = palette(evil)
    BK = mat('眼黑', '#2a1f1c', 0.25)
    HL = mat('眼光', '#ffffff', 0.2)
    head = pivot('Head', loc, parent)
    head.scale = (s, s, s)
    blob('臉', c['skin'], (0, 0, 0.45), (0.5, 0.46, 0.46), head, seg=36)
    # hair: a cap over the top and back, side puffs and a bun
    blob('頭髮', c['hair'], (0, 0.07, 0.56), (0.53, 0.47, 0.43), head, seg=32,
         squash=lambda v: Vector((v.x, v.y, v.z if v.y > -0.1 or v.z > 0.18 else 0.18 + (v.z - 0.18) * 0.2)))
    for sd in (1, -1):
        blob('鬢髮', c['hair'], (sd * 0.44, 0.02, 0.4), (0.13, 0.17, 0.2), head, seg=18)
    blob('髮髻', c['hair'], (0, 0.12, 1.0), (0.22, 0.22, 0.2), head, seg=24)
    torus('髮帶', mat('髮帶', '#b98ac2' if not evil else '#6d4a70'), (0, 0.12, 0.86), 0.16, 0.035, head)
    # face
    for sd in (1, -1):
        side = '左' if sd > 0 else '右'
        if evil:
            eye('眼', side, (sd * 0.18, -0.44, 0.45), 0.065, head, BK, HL)
        else:  # gentle closed smiling eyes
            torus('眼' + side, BK, (sd * 0.18, -0.44, 0.43), 0.055, 0.014, head, rot=(math.pi / 2, 0, 0), scale=(1, 1, 1))
            blob('眼遮' + side, c['skin'], (sd * 0.18, -0.455, 0.405), (0.08, 0.02, 0.04), head, seg=12)
        torus('鏡框' + side, c['frame'], (sd * 0.18, -0.47, 0.44), 0.11, 0.015, head, rot=(math.pi / 2, 0, 0))
        blob('鏡片' + side, c['lens'], (sd * 0.18, -0.465, 0.44), (0.1, 0.008, 0.1), head, seg=20)
        blob('腮紅' + side, c['blush'], (sd * 0.3, -0.39, 0.3), (0.08, 0.03, 0.05), head, rot=(0, 0, -sd * 0.5), seg=12)
    rbox('鼻梁', c['frame'], (0, -0.485, 0.46), (0.1, 0.02, 0.025), head, bevel=0.008)
    blob('鼻子', c['skin'], (0, -0.47, 0.34), (0.05, 0.04, 0.04), head, seg=12)
    if not evil:
        torus('微笑', c['dark'], (0, -0.45, 0.27), 0.05, 0.011, head, rot=(math.pi / 2, 0, 0))
        blob('微笑遮', c['skin'], (0, -0.455, 0.3), (0.07, 0.02, 0.035), head, seg=12)
    return head


def build():
    reset()
    DRESS = mat('洋裝', '#a99bc9')
    APRON = mat('圍裙', '#f6eedd')
    SHOE = mat('鞋子', '#6b4a3a')
    SKIN = palette()['skin']
    root = pivot('Grandma', (0, 0, 0))
    legs = []
    for sd, n in ((1, 'LegL'), (-1, 'LegR')):
        lg = pivot(n, (sd * 0.13, 0, 0.32), root)
        capsule('腿', mat('襪子', '#ece4dc'), (0, 0, -0.26), 0.07, 0.14, lg)
        blob('鞋', SHOE, (0, -0.04, -0.27), (0.1, 0.14, 0.07), lg, seg=16)
        legs.append(lg)
    body = pivot('Body', (0, 0, 0.28), root)
    lathe('裙', DRESS, [(0, 0), (0.42, 0), (0.44, 0.06), (0.4, 0.3), (0.32, 0.6), (0.27, 0.75), (0, 0.78)], body, seg=32)
    blob('圍裙', APRON, (0, -0.3, 0.3), (0.3, 0.12, 0.32), body, seg=24, squash=lambda v: Vector((v.x * (1 + 0.15 * (-v.z / 0.32)), v.y, v.z)))
    rbox('口袋', mat('口袋', '#e9ddc6'), (0.12, -0.41, 0.3), (0.14, 0.03, 0.11), body, bevel=0.02)
    torus('領子', APRON, (0, 0, 0.74), 0.2, 0.05, body)
    arms = []
    for sd, n in ((1, 'ArmL'), (-1, 'ArmR')):
        a = pivot(n, (sd * 0.27, 0, 0.66), body)
        capsule('袖子', DRESS, (0, 0, -0.36), 0.09, 0.2, a, rot=(0, -sd * 0.6, 0))
        blob('手', SKIN, (sd * 0.21, -0.02, -0.3), (0.08, 0.08, 0.08), a, seg=14)
        arms.append(a)
    head = grandma_head(body, (0, 0, 0.72))
    an = {
        'idle': (72, {
            body: lambda t: dict(scale=(1 + 0.015 * sin(t, 2), 1, 1 + 0.015 * sin(t, 2))),
            head: lambda t: dict(rot=(0.05 * sin(t), 0.06 * sin(t, 1, 0.3), 0.1 * sin(t, 1, 0.6))),
            arms[0]: lambda t: dict(rot=(0.05 * sin(t, 2), 0, 0)),
            arms[1]: lambda t: dict(rot=(-0.05 * sin(t, 2), 0, 0)),
        }),
        'walk': (32, {
            body: lambda t: dict(loc=(0, 0, 0.03 * abs(sin(t))), rot=(0, 0.06 * sin(t), 0)),
            head: lambda t: dict(rot=(0.04 * sin(t, 2), 0, 0.05 * sin(t))),
            legs[0]: lambda t: dict(rot=(0.5 * sin(t), 0, 0)),
            legs[1]: lambda t: dict(rot=(-0.5 * sin(t), 0, 0)),
            arms[0]: lambda t: dict(rot=(-0.4 * sin(t), 0, 0)),
            arms[1]: lambda t: dict(rot=(0.4 * sin(t), 0, 0)),
        }),
    }
    bake(an)


if __name__ == '__main__':
    build()
    export(sys.argv[-1])
