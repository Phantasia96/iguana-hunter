# Purified grandma for the warm ending: frail, tired but lucid. Loose grey hair, cracked glasses, shawl, cane.
# Animations: idle (slow breathing, faint tremble), walk (slow, leaning on the cane), sit (final scene pose).
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from grandma import grandma_head, palette


def build():
    reset()
    DRESS = mat('洋裝', '#a7a0b8')
    APRON = mat('圍裙', '#ece4d6')
    SHOE = mat('鞋子', '#6b4a3a')
    SHAWL = mat('披肩', '#9cb59a', 0.95)
    SHAWL2 = mat('披肩邊', '#829c80', 0.95)
    WOOD = mat('拐杖', '#8a5a3c', 0.7)
    root = pivot('GrandmaFrail', (0, 0, 0))
    legs = []
    for sd, n in ((1, 'LegL'), (-1, 'LegR')):
        lg = pivot(n, (sd * 0.13, 0, 0.32), root)
        capsule('腿', mat('襪子', '#e4dcd4'), (0, 0, -0.26), 0.07, 0.14, lg)
        blob('鞋', SHOE, (0, -0.04, -0.27), (0.1, 0.14, 0.07), lg, seg=16)
        legs.append(lg)
    body = pivot('Body', (0, 0, 0.28), root)
    body.rotation_euler = (0.16, 0, 0)   # hunched forward
    lathe('裙', DRESS, [(0, 0), (0.42, 0), (0.44, 0.06), (0.4, 0.3), (0.32, 0.6), (0.27, 0.75), (0, 0.78)], body, seg=32)
    blob('圍裙', APRON, (0, -0.3, 0.3), (0.3, 0.12, 0.32), body, seg=24, squash=lambda v: Vector((v.x * (1 + 0.15 * (-v.z / 0.32)), v.y, v.z)))
    rbox('補丁', mat('補丁', '#c9b79a'), (-0.1, -0.41, 0.18), (0.1, 0.03, 0.09), body, rot=(0, 0.3, 0), bevel=0.015)
    # knitted shawl over the shoulders
    blob('披肩', SHAWL, (0, 0.02, 0.66), (0.36, 0.33, 0.17), body, seg=28,
         squash=lambda v: Vector((v.x, v.y, v.z if v.z > -0.05 else -0.05 + (v.z + 0.05) * 1.6)))
    torus('披肩邊', SHAWL2, (0, 0.02, 0.56), 0.33, 0.035, body, scale=(1, 0.95, 1))
    blob('披肩結', SHAWL2, (0, -0.33, 0.62), (0.07, 0.05, 0.06), body, seg=14)
    for sd in (1, -1):
        blob('披肩垂', SHAWL, (sd * 0.07, -0.34, 0.5), (0.05, 0.03, 0.1), body, rot=(0, sd * 0.25, 0), seg=12)
    arms = []
    for sd, n in ((1, 'ArmL'), (-1, 'ArmR')):
        a = pivot(n, (sd * 0.27, 0, 0.66), body)
        capsule('袖子', DRESS, (0, 0, -0.36), 0.09, 0.2, a, rot=(0, -sd * 0.6, 0))
        blob('手', palette()['skin'], (sd * 0.21, -0.02, -0.3), (0.08, 0.08, 0.08), a, seg=14)
        arms.append(a)
    # cane held in the right hand (own node so the sit scene can hide it)
    cane = pivot('Cane', (-0.21, -0.06, -0.3), arms[1])
    capsule('杖身', WOOD, (0, 0, -0.62), 0.025, 0.62, cane, seg=12)
    p = pivot('杖頭', (0, 0, 0.04), cane)
    torus('杖彎', WOOD, (0, -0.05, 0), 0.05, 0.025, p, rot=(0, math.pi / 2, 0))
    rbox('杖腳', mat('杖腳', '#3e3632'), (0, 0, -0.62), (0.06, 0.06, 0.04), cane, bevel=0.015)

    head = grandma_head(body, (0, 0, 0.72))
    head.rotation_euler = (0.12, 0, 0)
    # make the face frail: no bun / hairband, tired half-open eyes, cracked lens
    for o in list(bpy.data.objects):
        if o.name.split('.')[0] in ('髮髻', '髮帶', '眼左', '眼右', '眼遮左', '眼遮右', '微笑', '微笑遮'):
            bpy.data.objects.remove(o)
    skin = bpy.data.materials['外婆皮膚']
    b = skin.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (0.78, 0.62, 0.56, 1)
    hair = bpy.data.materials['白髮']
    hair.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.6, 0.58, 0.58, 1)
    BK = mat('眼黑', '#2a1f1c', 0.25)
    HL = mat('眼光', '#ffffff', 0.2)
    lid = mat('眼皮', '#d9b6a6', 0.8)
    for sd in (1, -1):
        side = '左' if sd > 0 else '右'
        eye('眼', side, (sd * 0.18, -0.44, 0.42), 0.055, head, BK, HL)
        blob('眼皮' + side, lid, (sd * 0.18, -0.445, 0.455), (0.075, 0.035, 0.04), head, rot=(0, 0, -sd * 0.15), seg=14)
        blob('眼袋' + side, mat('眼袋', '#cfa596', 0.8), (sd * 0.18, -0.445, 0.36), (0.06, 0.02, 0.014), head, seg=10)
    # small relieved smile
    torus('微笑', palette()['dark'], (0, -0.45, 0.27), 0.04, 0.009, head, rot=(math.pi / 2, 0, 0))
    blob('微笑遮', bpy.data.materials['外婆皮膚'], (0, -0.455, 0.295), (0.055, 0.02, 0.028), head, seg=12)
    # crack across the left lens
    crack = mat('裂痕', '#6a6a72', 0.3)
    for i, (dx, dz, a) in enumerate([(0.0, 0.0, 0.7), (0.035, 0.04, -0.3), (-0.03, -0.03, 1.6)]):
        rbox(f'鏡片裂痕{i}', crack, (0.18 + dx, -0.475, 0.44 + dz), (0.08, 0.004, 0.006), head, rot=(0, a, 0), bevel=0.001)
    # loose hair: the bun is undone, hair falls down the back and past the ears
    hs = []
    back = pivot('散髮', (0, 0.12, 0.6), head)
    blob('後髮', hair, (0, 0.08, -0.25), (0.46, 0.3, 0.5), back, seg=28,
         squash=lambda v: Vector((v.x * (1 + 0.15 * max(0, -v.z) / 0.5), v.y, v.z)))
    hs.append(back)
    for i, (x, L, rz) in enumerate([(0.42, 0.42, 0.12), (-0.43, 0.46, -0.1), (0.36, 0.3, 0.25), (-0.35, 0.34, -0.22)]):
        p = pivot(f'鬢散髮{i}', (x, -0.05 if abs(rz) < 0.2 else 0.05, 0.42), head)
        p.rotation_euler = (0, rz, 0)
        capsule('髮束', hair, (0, 0, -L), 0.07, L * 0.75, p, seg=14, rz=0.06)
        hs.append(p)
    blob('亂髮', hair, (0.12, -0.25, 0.85), (0.12, 0.05, 0.05), head, rot=(0.4, 0, 0.5), seg=12)
    an = {
        'idle': (96, {
            body: lambda t: dict(scale=(1 + 0.02 * sin(t, 2), 1, 1 + 0.02 * sin(t, 2))),
            head: lambda t: dict(rot=(0.04 * sin(t) + 0.006 * sin(t, 23), 0.05 * sin(t, 1, 0.3), 0.004 * sin(t, 29))),
            arms[0]: lambda t: dict(rot=(0.04 * sin(t, 2), 0, 0.01 * sin(t, 19))),
            arms[1]: lambda t: dict(rot=(0.012 * sin(t, 17), 0, 0)),
            cane: lambda t: dict(),
        }),
        'walk': (56, {
            body: lambda t: dict(loc=(0, 0, 0.02 * abs(sin(t))), rot=(0, 0.05 * sin(t), 0)),
            head: lambda t: dict(rot=(0.03 * sin(t, 2), 0, 0.04 * sin(t))),
            legs[0]: lambda t: dict(rot=(0.3 * sin(t), 0, 0)),
            legs[1]: lambda t: dict(rot=(-0.3 * sin(t), 0, 0)),
            arms[0]: lambda t: dict(rot=(-0.15 * sin(t), 0, 0)),
            arms[1]: lambda t: dict(rot=(-0.25 + 0.25 * sin(t), 0, 0)),
            cane: lambda t: dict(rot=(0.25 - 0.25 * sin(t), 0, 0)),
        }),
        'sit': (96, {
            body: lambda t: dict(loc=(0, 0.05, -0.26), rot=(-0.12, 0, 0), scale=(1 + 0.02 * sin(t, 2), 1, 1 + 0.02 * sin(t, 2))),
            legs[0]: lambda t: dict(loc=(0, -0.28, -0.2), rot=(-1.45, 0, 0)),
            legs[1]: lambda t: dict(loc=(0, -0.28, -0.2), rot=(-1.45, 0, 0)),
            arms[0]: lambda t: dict(rot=(-0.6, 0, 0.35)),
            arms[1]: lambda t: dict(rot=(-0.6, 0, -0.35)),
            head: lambda t: dict(rot=(-0.05 + 0.03 * sin(t), 0.12 * sin(t, 1, 0.2), 0.05)),
            cane: lambda t: dict(loc=(0, 0, 0.3), rot=(0.1, 0, 0)),
        }),
    }
    for i, p in enumerate(hs):
        an['idle'][1][p] = (lambda ph: lambda t: dict(rot=(0.03 * sin(t, 1, ph), 0, 0)))(i * 0.15)
    bake(an)


if __name__ == '__main__':
    build()
    export(sys.argv[-1])
