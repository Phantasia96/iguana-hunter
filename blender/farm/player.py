# Chibi player (主角): neutral, swappable hair style + recolourable hair / shirt / overalls.
#   blender -b -P blender/farm/player.py -- godot/assets/farm/farm_player.glb
# Hair styles are sibling nodes under Head named Hair_<Style>; the game shows one at a time.
# Materials named Hair / Shirt / Overalls / Shoes are recoloured in Godot (player_look.gd).
# Animations: idle, walk, run (loops), interact, use_tool (one-shots that end at rest pose).
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from mathutils import Vector


def build():
    reset()
    SKIN = mat('Skin', '#f6d2bd', 0.75)
    HAIR = mat('Hair', '#7a5440', 0.9)
    SHIRT = mat('Shirt', '#f2e6c9', 0.85)
    OVER = mat('Overalls', '#8fb1d9', 0.85)
    SHOE = mat('Shoes', '#8a5f48', 0.7)
    BTN = mat('鈕扣', '#f3d27a', 0.5)
    BK = mat('眼黑', '#2a1f1c', 0.25)
    HL = mat('眼光', '#ffffff', 0.2)
    BLUSH = mat('腮紅', '#f4a3a8')
    MOUTH = mat('嘴', '#8a4a44', 0.6)

    root = pivot('Player', (0, 0, 0))

    # ---- legs (pivot at hip) ----
    legs = []
    for sd, n in ((1, 'LegL'), (-1, 'LegR')):
        lg = pivot(n, (sd * 0.12, 0, 0.3), root)
        capsule('褲管', OVER, (0, 0, -0.24), 0.085, 0.1, lg)
        blob('鞋', SHOE, (0, -0.04, -0.25), (0.1, 0.14, 0.075), lg, seg=18,
             squash=lambda v: Vector((v.x, v.y, max(v.z, -0.045))))
        legs.append(lg)

    # ---- body ----
    body = pivot('Body', (0, 0, 0.26), root)
    blob('上衣', SHIRT, (0, 0, 0.27), (0.25, 0.21, 0.25), body, seg=28)
    lathe('吊帶褲', OVER, [(0, -0.02), (0.25, -0.02), (0.28, 0.04), (0.28, 0.14), (0.255, 0.22), (0, 0.22)], body, seg=32)
    rbox('胸兜', OVER, (0, -0.19, 0.27), (0.24, 0.05, 0.2), body, bevel=0.03)
    for sd in (1, -1):
        rbox('吊帶', OVER, (sd * 0.1, 0.0, 0.38), (0.06, 0.42, 0.04), body, bevel=0.015)
        blob('鈕扣', BTN, (sd * 0.08, -0.22, 0.34), (0.025, 0.012, 0.025), body, seg=10)
    rbox('口袋', mat('口袋', '#7a9cc4', 0.85), (0, -0.22, 0.25), (0.1, 0.02, 0.07), body, bevel=0.015)

    # ---- arms (pivot at shoulder) ----
    arms = []
    for sd, n in ((1, 'ArmL'), (-1, 'ArmR')):
        a = pivot(n, (sd * 0.25, 0, 0.42), body)
        capsule('袖子', SHIRT, (sd * 0.03, 0, -0.27), 0.075, 0.12, a, rot=(0, -sd * 0.25, 0))
        blob('手', SKIN, (sd * 0.1, -0.01, -0.3), (0.075, 0.075, 0.075), a, seg=14)
        arms.append(a)
    # Tools held in the right hand attach here (Godot: Player/Body/ArmR/ToolSocket).
    pivot('ToolSocket', (-0.1, -0.03, -0.32), arms[1])

    # ---- head ----
    head = pivot('Head', (0, 0, 0.48), body)
    blob('臉', SKIN, (0, 0, 0.42), (0.47, 0.43, 0.43), head, seg=36)
    for sd in (1, -1):
        side = '左' if sd > 0 else '右'
        eye('眼', side, (sd * 0.17, -0.4, 0.39), 0.075, head, BK, HL)
        blob('腮紅' + side, BLUSH, (sd * 0.29, -0.35, 0.29), (0.08, 0.03, 0.05), head, rot=(0, 0, -sd * 0.5), seg=12)
        blob('耳' + side, SKIN, (sd * 0.45, 0.02, 0.38), (0.05, 0.07, 0.08), head, seg=12)
    torus('微笑', MOUTH, (0, -0.415, 0.27), 0.04, 0.01, head, rot=(math.pi / 2, 0, 0))
    blob('微笑遮', SKIN, (0, -0.425, 0.295), (0.055, 0.02, 0.03), head, seg=12)

    def cap(parent, back_low=0.0):
        # Hair cap over top and back; the front is squashed up into a hairline above the eyes.
        def sq(v):
            z = v.z
            if v.y < -0.05 and z < 0.13:
                z = 0.13 + (z - 0.13) * 0.2
            if v.y >= -0.05 and z < -0.2 + back_low:
                z = -0.2 + back_low + (z + 0.2 - back_low) * 0.4
            return Vector((v.x, v.y, z))
        blob('頭髮', HAIR, (0, 0.04, 0.49), (0.5, 0.47, 0.43), parent, seg=36, squash=sq)

    def fringe(parent, n=3, drop=0.0):
        for i in range(n):
            x = (i - (n - 1) / 2) * 0.2
            blob('瀏海', HAIR, (x, -0.36, 0.6 - drop - 0.02 * abs(x) * 5), (0.15, 0.09, 0.1), parent,
                 rot=(0.3, 0, -x * 0.8), seg=16)

    # Short: cap, fringe, a curly tuft on top
    short = pivot('Hair_Short', (0, 0, 0), head)
    cap(short, 0.06)
    fringe(short)
    blob('後髮', HAIR, (0, 0.2, 0.32), (0.4, 0.26, 0.22), short, seg=24)
    blob('呆毛', HAIR, (0.04, 0.0, 0.95), (0.05, 0.04, 0.1), short, rot=(0, 0.5, 0), seg=14)

    # Bob: cap, fringe, rounded sides down to the cheeks
    bob = pivot('Hair_Bob', (0, 0, 0), head)
    cap(bob)
    fringe(bob, 4, 0.02)
    for sd in (1, -1):
        blob('側髮', HAIR, (sd * 0.42, 0.04, 0.3), (0.13, 0.3, 0.27), bob, seg=20)
    blob('後髮', HAIR, (0, 0.2, 0.28), (0.44, 0.28, 0.28), bob, seg=24)

    # Ponytail: cap, side-swept fringe, tie and tail
    pony = pivot('Hair_Ponytail', (0, 0, 0), head)
    cap(pony, 0.05)
    blob('瀏海', HAIR, (0.1, -0.35, 0.6), (0.26, 0.1, 0.1), pony, rot=(0.3, 0, -0.25), seg=18)
    blob('瀏海', HAIR, (-0.24, -0.33, 0.58), (0.12, 0.09, 0.1), pony, rot=(0.3, 0, 0.4), seg=14)
    torus('髮圈', mat('髮圈', '#e8798a', 0.6), (0, 0.47, 0.62), 0.07, 0.03, pony, rot=(math.pi / 2 + 0.5, 0, 0))
    tail = pivot('Ponytail', (0, 0.5, 0.62), pony)
    blob('馬尾', HAIR, (0, 0.08, -0.17), (0.12, 0.11, 0.24), tail, rot=(-0.35, 0, 0), seg=20)
    blob('馬尾尖', HAIR, (0, 0.16, -0.36), (0.07, 0.07, 0.1), tail, seg=14)

    # Buns: cap, fringe, two round buns
    buns = pivot('Hair_Buns', (0, 0, 0), head)
    cap(buns, 0.08)
    fringe(buns)
    for sd in (1, -1):
        blob('包包頭', HAIR, (sd * 0.33, 0.12, 0.8), (0.15, 0.15, 0.15), buns, seg=20)

    # ---- animation ----
    def ease(x):
        return 0.5 - 0.5 * math.cos(math.pi * max(0.0, min(1.0, x)))

    def env(t, a, b):  # 0 -> 1 between a..b, back to 0 at the end
        if t < a:
            return ease(t / a)
        if t > b:
            return ease((1 - t) / (1 - b))
        return 1.0

    def chop(t):  # right arm: wind up over the head, strike down, recover
        if t < 0.4:
            return -2.6 * ease(t / 0.4)
        if t < 0.55:
            return -2.6 + 1.9 * ease((t - 0.4) / 0.15)
        return -0.7 * (1 - ease((t - 0.55) / 0.45))

    an = {
        'idle': (72, {
            body: lambda t: dict(scale=(1 + 0.015 * sin(t, 2), 1, 1 + 0.02 * sin(t, 2))),
            head: lambda t: dict(rot=(0.04 * sin(t), 0, 0.06 * sin(t, 1, 0.3))),
            arms[0]: lambda t: dict(rot=(0.04 * sin(t, 2), 0, 0)),
            arms[1]: lambda t: dict(rot=(-0.04 * sin(t, 2), 0, 0)),
            tail: lambda t: dict(rot=(0.05 * sin(t), 0, 0.05 * sin(t, 1, 0.25))),
        }),
        'walk': (24, {
            body: lambda t: dict(loc=(0, 0, 0.035 * abs(sin(t))), rot=(0.04, 0.07 * sin(t), 0)),
            head: lambda t: dict(rot=(0.03 * sin(t, 2), 0, 0.05 * sin(t))),
            legs[0]: lambda t: dict(rot=(0.55 * sin(t), 0, 0)),
            legs[1]: lambda t: dict(rot=(-0.55 * sin(t), 0, 0)),
            arms[0]: lambda t: dict(rot=(-0.5 * sin(t), 0, 0)),
            arms[1]: lambda t: dict(rot=(0.5 * sin(t), 0, 0)),
            tail: lambda t: dict(rot=(0.1 * sin(t, 2), 0, 0.15 * sin(t))),
        }),
        'run': (16, {
            body: lambda t: dict(loc=(0, 0, 0.06 * abs(sin(t))), rot=(0.18, 0.1 * sin(t), 0)),
            head: lambda t: dict(rot=(-0.1 + 0.04 * sin(t, 2), 0, 0.04 * sin(t))),
            legs[0]: lambda t: dict(rot=(0.9 * sin(t), 0, 0)),
            legs[1]: lambda t: dict(rot=(-0.9 * sin(t), 0, 0)),
            arms[0]: lambda t: dict(rot=(-0.9 * sin(t), 0, 0.15)),
            arms[1]: lambda t: dict(rot=(0.9 * sin(t), 0, -0.15)),
            tail: lambda t: dict(rot=(0.25 + 0.15 * sin(t, 2), 0, 0.2 * sin(t))),
        }),
        # reach forward with both hands (pet, pick up, feed)
        'interact': (24, {
            body: lambda t: dict(rot=(0.3 * env(t, 0.35, 0.65), 0, 0)),
            head: lambda t: dict(rot=(0.15 * env(t, 0.35, 0.65), 0, 0)),
            arms[0]: lambda t: dict(rot=(-1.1 * env(t, 0.35, 0.65), 0, -0.2 * env(t, 0.35, 0.65))),
            arms[1]: lambda t: dict(rot=(-1.1 * env(t, 0.35, 0.65), 0, 0.2 * env(t, 0.35, 0.65))),
        }),
        # swing whatever is in the right hand (hoe, watering can, weapon)
        'use_tool': (20, {
            body: lambda t: dict(rot=(0.25 * max(0.0, -chop(t) - 1.0) / 1.6 * (1 if t > 0.4 else -0.5), 0, 0)),
            arms[1]: lambda t: dict(rot=(chop(t), 0, 0)),
            arms[0]: lambda t: dict(rot=(0.4 * chop(t) / 2.6, 0, 0)),
        }),
    }
    bake(an)


if __name__ == '__main__':
    build()
    export(sys.argv[-1])
