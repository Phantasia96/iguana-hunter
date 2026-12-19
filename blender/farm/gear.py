# Farm gear batch 1: buildings, hand tools, products & cellar items.
# usage: blender -b -P gear.py -- <out_dir> [name ...]
# Hand tools: origin = hand grip, shaft along +Z (Godot +Y), working face toward -Y (Godot +Z).
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from props import P


def G():
    c = P()
    c.update(
        iron=mat('鐵件', '#6a6460', 0.55), blade=mat('刀刃', '#b8bcc4', 0.45), stone=mat('石頭', '#a59a90', 0.9),
        stone_dk=mat('深石', '#857a72', 0.9), dark=mat('洞口暗', '#1d1512', 1.0), teal=mat('澆水壺綠', '#7cc4b4', 0.55),
        teal_dk=mat('澆水壺深綠', '#5ea596', 0.55), egg=mat('蛋殼', '#f7ead6', 0.6), wool=mat('羊毛', '#fbf6ee', 0.95),
        truffle=mat('松露', '#4b3427', 0.85), truffle_lt=mat('松露紋', '#6c4c3a', 0.85), burlap=mat('麻布', '#d6b98a', 0.95),
        burlap_dk=mat('麻布深', '#b8976a', 0.95), rope=mat('麻繩', '#a7834f', 0.95), paper=mat('紙', '#f6ecd6', 0.9),
        ink=mat('墨', '#5a463c', 0.8), leather=mat('皮革', '#8a5a3c', 0.7), leather_dk=mat('深皮革', '#6a412a', 0.7),
        gold=mat('燙金', '#e2c072', 0.5), purple=mat('紫標', '#8a63a8', 0.7), cork=mat('軟木塞', '#c89a68', 0.9),
        glass=mat('玻璃', '#dceef0', 0.15), cyan=emissive('淨化液', '#a8f0d0', 1.2), ooze=emissive('改良液', '#b05ad8', 1.5),
        pink=mat('腮紅粉', '#f4b6b0', 0.7), coin=mat('金幣', '#f2c94c', 0.45),
    )
    return c


# ---------- buildings ----------

def shipping_bin():
    c = G()
    root = pivot('ShippingBin', (0, 0, 0))
    W, D, H = 1.3, 0.85, 0.7
    rbox('箱身', c['wood'], (0, 0, H / 2 + 0.06), (W, D, H), root, bevel=0.06)
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        for y in (-D / 2 + 0.1, D / 2 - 0.1):
            rbox('箱腳', c['wood_dk'], (x, y, 0.04), (0.16, 0.16, 0.08), root, bevel=0.03)
    for z in (0.28, 0.56):
        rbox('板縫', c['wood_dk'], (0, -D / 2 - 0.005, z), (W - 0.12, 0.01, 0.02), root, bevel=0.005)
    for x in (-W / 2 + 0.04, W / 2 - 0.04):
        rbox('箱角', c['iron'], (x, -D / 2 + 0.02, H / 2 + 0.06), (0.08, 0.08, H + 0.02), root, bevel=0.03)
    rbox('箱內暗', c['dark'], (0, 0, H + 0.03), (W - 0.14, D - 0.14, 0.04), root, bevel=0.02)
    # lid hinged at the back edge
    hinge = pivot('Lid', (0, D / 2, H + 0.06), root)
    rbox('蓋', c['wood_lt'], (0, -D / 2 - 0.02, 0.07), (W + 0.08, D + 0.06, 0.12), hinge, bevel=0.05)
    rbox('蓋條', c['wood'], (0, -D / 2 - 0.02, 0.135), (W - 0.1, 0.12, 0.02), hinge, bevel=0.01)
    rbox('把手', c['iron'], (0, -D - 0.06, 0.06), (0.3, 0.05, 0.05), hinge, bevel=0.02)
    # coin plaque
    blob('金幣牌', c['coin'], (0, -D / 2 - 0.03, 0.42), (0.13, 0.02, 0.13), root)
    blob('金幣心', mat('金幣深', '#d8a93a', 0.45), (0, -D / 2 - 0.05, 0.42), (0.07, 0.01, 0.07), root, seg=16)
    bake({'open': (60, {hinge: lambda t: dict(rot=(-1.7 * math.sin(math.pi * t) ** 0.7, 0, 0))})})


def trough():
    c = G()
    root = pivot('Trough', (0, 0, 0))
    L, Wd = 1.7, 0.55
    for x in (-L / 2 + 0.15, L / 2 - 0.15):
        for s in (1, -1):
            beam('腳', c['wood_dk'], (x, s * 0.12, 0.0), (x, s * 0.2, 0.32), 0.09, 0.09, root)
    rbox('槽底', c['wood'], (0, 0, 0.32), (L, Wd * 0.7, 0.08), root, bevel=0.03)
    for s in (1, -1):
        p = pivot('側板', (0, s * Wd * 0.38, 0.45), root)
        p.rotation_euler = (s * 0.35, 0, 0)
        rbox('板', c['wood'], (0, 0, 0), (L, 0.07, 0.3), p, bevel=0.03)
    for x in (-L / 2, L / 2):
        rbox('端板', c['wood_lt'], (x, 0, 0.45), (0.08, Wd + 0.06, 0.32), root, bevel=0.03)
    # feed heap inside (separate object so the game can hide it when empty)
    feed = pivot('Feed', (0, 0, 0.5), root)
    random.seed(4)
    for i in range(9):
        x = -0.6 + 0.15 * i
        blob(f'飼料{i}', c['hay'] if i % 2 else c['hay_dk'], (x, random.uniform(-0.04, 0.04), 0.02), (0.14, 0.13, 0.07), feed, seg=14)


def coop():
    c = G()
    root = pivot('Coop', (0, 0, 0))
    W, D, H, Z0 = 1.6, 1.3, 1.05, 0.45
    for x in (-W / 2 + 0.12, W / 2 - 0.12):
        for y in (-D / 2 + 0.12, D / 2 - 0.12):
            rbox('高腳', c['wood_dk'], (x, y, Z0 / 2), (0.14, 0.14, Z0), root, bevel=0.04)
    rbox('地板', c['wood'], (0, 0, Z0 + 0.04), (W + 0.06, D + 0.06, 0.08), root, bevel=0.03)
    prof = [(-W / 2, 0), (W / 2, 0), (W / 2, H), (0, H + 0.6), (-W / 2, H)]
    o = prism('牆', c['cream'], prof, D, root, loc=(0, 0, Z0 + 0.08))
    for x in (-W / 2 + 0.03, W / 2 - 0.03):
        for y in (-D / 2 - 0.02, D / 2 + 0.02):
            rbox('角柱', c['wood_lt'], (x, y, Z0 + 0.08 + H / 2), (0.12, 0.08, H), root, bevel=0.03)
    # roof
    zt = Z0 + 0.08
    for s in (1, -1):
        a = (s * (W / 2 + 0.22), 0, zt + H - 0.16)
        b = (0, 0, zt + H + 0.66)
        beam('屋頂', c['roofred'], a, b, D + 0.4, 0.14, root, bevel=0.05)
    rbox('屋脊', mat('屋脊', '#b8463f'), (0, 0, zt + H + 0.68), (0.16, D + 0.44, 0.12), root, bevel=0.05)
    y = -D / 2 - 0.03
    # arched door hole
    blob('門洞', c['dark'], (-0.25, y + 0.02, zt + 0.32), (0.22, 0.03, 0.3), root, seg=24)
    rbox('門洞底', c['dark'], (-0.25, y + 0.02, zt + 0.14), (0.44, 0.04, 0.28), root, bevel=0.02)
    torus('門框', c['wood_lt'], (-0.25, y, zt + 0.4), 0.22, 0.035, root, rot=(math.pi / 2, 0, 0), scale=(1, 1.25, 1))
    # round window
    blob('圓窗', c['glass'], (0.4, y + 0.01, zt + 0.65), (0.15, 0.03, 0.15), root, seg=20)
    torus('窗框', c['wood_lt'], (0.4, y - 0.01, zt + 0.65), 0.16, 0.035, root, rot=(math.pi / 2, 0, 0))
    # gable heart
    blob('愛心L', c['pink'], (-0.05, y - 0.005, zt + H + 0.25), (0.07, 0.02, 0.07), root, seg=14)
    blob('愛心R', c['pink'], (0.05, y - 0.005, zt + H + 0.25), (0.07, 0.02, 0.07), root, seg=14)
    blob('愛心尖', c['pink'], (0, y - 0.005, zt + H + 0.19), (0.065, 0.02, 0.065), root, rot=(0, math.pi / 4, 0), seg=4)
    # ramp with slats
    ra, rb = Vector((-0.25, y - 0.95, 0.05)), Vector((-0.25, y - 0.05, zt))
    p = pivot('坡道', (ra + rb) / 2, root)
    p.rotation_euler = (math.atan2(rb.z - ra.z, rb.y - ra.y), 0, 0)
    L = (rb - ra).length
    rbox('坡板', c['wood'], (0, 0, 0), (0.42, L, 0.05), p, bevel=0.02)
    for i in range(5):
        rbox(f'踏條{i}', c['wood_dk'], (0, -L / 2 + 0.12 + i * (L - 0.24) / 4, 0.04), (0.4, 0.04, 0.03), p, bevel=0.01)
    # nesting box on the side
    rbox('產蛋箱', c['wood'], (W / 2 + 0.22, 0, zt + 0.3), (0.42, 0.8, 0.5), root, bevel=0.04)
    beam('產蛋箱蓋', c['roofred'], (W / 2 + 0.47, 0, zt + 0.5), (W / 2 - 0.02, 0, zt + 0.66), 0.9, 0.07, root, bevel=0.03)
    blob('稻草', c['hay'], (W / 2 + 0.25, -0.41, zt + 0.15), (0.16, 0.03, 0.06), root, seg=12)


def cellar_door():
    c = G()
    root = pivot('CellarDoor', (0, 0, 0))
    W, L = 1.5, 1.3
    slope = 0.42
    # stone surround sitting on the ground
    for s in (1, -1):
        rbox('石框側', c['stone'], (s * (W / 2 + 0.12), 0, 0.2), (0.26, L + 0.25, 0.4), root, bevel=0.07)
    rbox('石框後', c['stone_dk'], (0, L / 2 + 0.06, 0.5), (W + 0.5, 0.26, 0.6), root, bevel=0.07)
    rbox('石框前', c['stone'], (0, -L / 2 - 0.12, 0.06), (W + 0.5, 0.22, 0.16), root, bevel=0.06)
    frame = pivot('Frame', (0, 0, 0.36), root)
    frame.rotation_euler = (slope, 0, 0)
    rbox('洞口', c['dark'], (0, 0, -0.06), (W, L, 0.06), frame, bevel=0.01)
    leaves = []
    for s, nm in ((-1, 'DoorL'), (1, 'DoorR')):
        h = pivot(nm, (s * W / 2, 0, 0), frame)
        for i in range(3):
            rbox(f'門板{i}', c['wood_dk'] if i % 2 else c['wood'], (-s * (W / 4), -L / 3 + i * L / 3, 0), (W / 2 - 0.03, L / 3 - 0.02, 0.07), h, bevel=0.025)
        for y in (-L / 3, L / 3):
            rbox('鐵帶', c['iron'], (-s * (W / 4 - 0.04), y, 0.045), (W / 2 - 0.12, 0.08, 0.03), h, bevel=0.012)
        rbox('門環座', c['iron'], (-s * (W / 2 - 0.12), 0, 0.05), (0.08, 0.08, 0.03), h, bevel=0.01)
        torus('門環', c['iron'], (-s * (W / 2 - 0.12), -0.07, 0.07), 0.06, 0.013, h)
        leaves.append((h, s))
    # padlock: own pivot so the game can remove it when the cellar unlocks
    lock = pivot('Lock', (0, -0.05, 0.1), frame)
    torus('鎖環', c['iron'], (0, 0, 0.09), 0.05, 0.014, lock, rot=(math.pi / 2, 0, 0))
    rbox('鎖身', mat('鎖', '#7a6a50', 0.5), (0, 0, 0.0), (0.12, 0.05, 0.11), lock, bevel=0.03)
    bake({'open': (60, {h: (lambda s: lambda t: dict(rot=(0, -s * 1.9 * math.sin(math.pi * t) ** 0.7, 0)))(s) for h, s in leaves})})


# ---------- hand tools ----------

def hoe():
    c = G()
    root = pivot('Hoe', (0, 0, 0))
    capsule('柄', c['wood'], (0, 0, -0.25), 0.03, 0.95, root, seg=14)
    capsule('柄尾', c['wood_dk'], (0, 0, -0.27), 0.036, 0.04, root, seg=14)
    lathe('鐵箍', c['iron'], [(0.0, 0.0), (0.042, 0.0), (0.042, 0.09), (0.0, 0.09)], root, loc=(0, 0, 0.66), seg=18)
    # neck bends forward, blade hangs down in front of the shaft (classic garden hoe)
    beam('頸', c['iron'], (0, 0, 0.7), (0, 0, 0.84), 0.055, 0.055, root)
    p = pivot('鋤頸', (0, 0, 0.82), root)
    p.rotation_euler = (math.pi / 2, 0, 0)
    capsule('彎頸', c['iron'], (0, 0, 0), 0.025, 0.1, p, seg=12)
    rbox('鋤片', c['blade'], (0, -0.17, 0.72), (0.26, 0.035, 0.2), root, rot=(-0.25, 0, 0), bevel=0.03)
    rbox('鋤片背', c['iron'], (0, -0.165, 0.81), (0.2, 0.05, 0.05), root, rot=(-0.25, 0, 0), bevel=0.02)


def watering_can():
    c = G()
    root = pivot('WateringCan', (0, 0, 0))
    # body hangs below the top handle (origin at the handle)
    base = -0.42
    lathe('壺身', c['teal'], [(0, base), (0.15, base), (0.17, base + 0.03), (0.18, base + 0.2), (0.16, base + 0.3), (0.0, base + 0.32)], root, seg=28)
    torus('壺帶', c['teal_dk'], (0, 0, base + 0.1), 0.178, 0.014, root)
    lathe('壺口', c['teal_dk'], [(0.0, base + 0.3), (0.08, base + 0.3), (0.08, base + 0.36), (0.0, base + 0.36)], root, loc=(0, 0.04, 0), seg=20)
    # top handle arc from back to front
    p = pivot('提把', (0, 0.02, base + 0.29), root)
    torus('把手', c['teal_dk'], (0, 0, 0), 0.24, 0.022, p, rot=(0, math.pi / 2, 0), scale=(1, 0.75, 1.15))
    # spout to the front
    a, b = Vector((0, -0.12, base + 0.06)), Vector((0, -0.4, base + 0.32))
    sp = pivot('壺嘴', (a + b) / 2, root)
    sp.rotation_euler = (math.atan2(b.y - a.y, b.z - a.z) * -1, 0, 0)
    sp.rotation_euler = ((b - a).to_track_quat('Z', 'Y').to_euler())
    cone('嘴管', c['teal'], (0, 0, -(b - a).length / 2), 0.04, 0.025, (b - a).length, sp, seg=14)
    lathe('蓮蓬', c['teal_dk'], [(0.0, 0.0), (0.035, 0.0), (0.07, 0.06), (0.0, 0.065)], sp, loc=(0, 0, (b - a).length / 2 - 0.01), seg=18)
    blob('蓮蓬面', mat('蓮蓬孔', '#cfe9e3', 0.5), (0, 0, (b - a).length / 2 + 0.055), (0.062, 0.062, 0.012), sp, seg=16)
    # cut-out handle trimmed: hide the torus part inside the body by squashing it is fine for chibi look
    blob('小花', c['petal'], (0.16, -0.08, base + 0.17), (0.04, 0.02, 0.04), root, rot=(0, 0, 0.6), seg=12)
    blob('花心', c['yellow'], (0.17, -0.1, base + 0.17), (0.018, 0.01, 0.018), root, rot=(0, 0, 0.6), seg=10)


def seeds_pouch():
    """種子袋：手握在束口，袋子垂在手下方。"""
    c = G()
    root = pivot('SeedPouch', (0, 0, 0))
    lathe('袋', c['burlap'], [(0, -0.26), (0.08, -0.25), (0.11, -0.18), (0.1, -0.09), (0.045, -0.03), (0.03, 0.0), (0, 0.0)], root, seg=20)
    torus('束口', c['rope'], (0, 0, -0.035), 0.045, 0.012, root)
    for s in (1, -1):
        blob('袋口', c['burlap_dk'], (s * 0.025, 0, 0.02), (0.035, 0.03, 0.035), root, rot=(0, s * 0.5, 0), seg=10)
    blob('標籤', c['paper'], (0, -0.105, -0.15), (0.05, 0.012, 0.04), root, seg=12)
    blob('芽', c['leaf'], (-0.01, -0.115, -0.145), (0.012, 0.005, 0.02), root, rot=(0, 0.6, 0), seg=8)
    blob('芽2', c['leaf'], (0.012, -0.115, -0.145), (0.012, 0.005, 0.02), root, rot=(0, -0.6, 0), seg=8)


def feed_bucket():
    """飼料桶：手握在提把，桶子垂在手下方。"""
    c = G()
    root = pivot('FeedBucket', (0, 0, 0))
    top = -0.18
    lathe('桶', c['wood_lt'], [(0, top - 0.24), (0.12, top - 0.24), (0.15, top), (0.135, top), (0.11, top - 0.22), (0, top - 0.22)], root, seg=24, cap=False)
    lathe('桶底', c['wood_lt'], [(0, top - 0.24), (0.12, top - 0.24), (0.12, top - 0.23), (0, top - 0.23)], root, seg=24)
    for z in (top - 0.05, top - 0.19):
        torus('桶箍', c['iron'], (0, 0, z), 0.145 - 0.12 * (top - z) / 0.24 + 0.0, 0.01, root)
    torus('提把', c['iron'], (0, 0, top), 0.15, 0.01, root, rot=(math.pi / 2, 0, 0), scale=(1, 1.2, 1))
    blob('握把', c['wood_dk'], (0, 0, 0.0), (0.05, 0.02, 0.02), root, seg=10)
    random.seed(9)
    for i in range(7):
        a = i * 0.9
        blob(f'飼料{i}', c['hay'] if i % 2 else c['yellow'], (0.06 * math.cos(a), 0.06 * math.sin(a), top - 0.03), (0.06, 0.06, 0.035), root, seg=10)


# ---------- products & items ----------

def egg():
    c = G()
    root = pivot('Egg', (0, 0, 0))
    blob('蛋', c['egg'], (0, 0, 0.075), (0.06, 0.06, 0.075), root, seg=24,
         squash=lambda v: Vector((v.x * (1 - 0.18 * max(0, v.z) / 0.075), v.y * (1 - 0.18 * max(0, v.z) / 0.075), v.z)))


def wool():
    c = G()
    root = pivot('Wool', (0, 0, 0))
    random.seed(7)
    pts = [(0, 0, 0.12, 0.12)] + [(0.11 * math.cos(a), 0.11 * math.sin(a), 0.09 + random.uniform(-0.02, 0.03), 0.08) for a in [i * 2 * math.pi / 7 for i in range(7)]] + [(0.02, 0.01, 0.2, 0.08)]
    for i, (x, y, z, r) in enumerate(pts):
        blob(f'毛{i}', c['wool'], (x, y, z), (r, r, r * 0.9), root, seg=16)


def truffle():
    c = G()
    root = pivot('Truffle', (0, 0, 0))
    random.seed(11)
    def bump(v):
        n = 1 + 0.08 * math.sin(v.x * 60) * math.sin(v.y * 55) * math.sin(v.z * 50)
        return v * n
    blob('松露', c['truffle'], (0, 0, 0.07), (0.085, 0.075, 0.07), root, seg=32, squash=bump)
    for i in range(10):
        a, e = random.uniform(0, 6.28), random.uniform(-0.6, 1.0)
        blob(f'疙瘩{i}', c['truffle_lt'], (0.08 * math.cos(a) * math.cos(e), 0.07 * math.sin(a) * math.cos(e), 0.07 + 0.065 * math.sin(e)), (0.018,) * 3, root, seg=8)


def _sack(root, c, label_m, h=0.55):
    prof = [(0, 0), (0.2, 0), (0.25, 0.06), (0.26, h * 0.5), (0.22, h * 0.82), (0.1, h * 0.92), (0.07, h), (0, h)]
    lathe('袋身', c['burlap'], prof, root, seg=24)
    torus('綁繩', c['rope'], (0, 0, h * 0.9), 0.1, 0.02, root)
    for s in (1, -1):
        blob('袋口', c['burlap_dk'], (s * 0.05, 0, h + 0.04), (0.07, 0.05, 0.06), root, rot=(0, s * 0.5, 0), seg=12)
    blob('標籤', label_m, (0, -0.25, h * 0.45), (0.15, 0.025, 0.12), root, seg=20)


def feed_bag():
    c = G()
    root = pivot('FeedBag', (0, 0, 0))
    _sack(root, c, c['paper'])
    # little chicken icon
    blob('雞頭', c['ink'], (0, -0.275, 0.27), (0.04, 0.01, 0.04), root, seg=12)
    blob('雞身', c['ink'], (0.02, -0.275, 0.22), (0.06, 0.01, 0.045), root, seg=12)


def feed_mystery():
    """外婆的改良飼料：外表跟普通飼料袋很像，只多了紫色標籤和一點滲出來的光。"""
    c = G()
    root = pivot('MysteryFeed', (0, 0, 0))
    _sack(root, c, c['purple'])
    blob('配方標記', c['gold'], (0, -0.28, 0.25), (0.045, 0.01, 0.045), root, seg=14)
    for i, (x, z) in enumerate([(0.12, 0.1), (-0.15, 0.18), (0.2, 0.32)]):
        blob(f'滲漏{i}', c['ooze'], (x, -0.22 if x < 0.18 else -0.16, z), (0.035, 0.02, 0.05), root, seg=10)
    blob('袋口光', c['ooze'], (0, 0, 0.6), (0.05, 0.05, 0.02), root, seg=12)


def purifier():
    c = G()
    root = pivot('Purifier', (0, 0, 0))
    lathe('瓶身', c['cyan'], [(0, 0), (0.08, 0), (0.095, 0.03), (0.095, 0.14), (0.05, 0.2), (0.0, 0.2)], root, seg=24)
    lathe('瓶頸', c['glass'], [(0.0, 0.19), (0.035, 0.19), (0.035, 0.26), (0.045, 0.27), (0.0, 0.27)], root, seg=18)
    lathe('軟木塞', c['cork'], [(0.0, 0.265), (0.03, 0.265), (0.034, 0.31), (0.0, 0.31)], root, seg=14)
    blob('標籤', c['paper'], (0, -0.09, 0.09), (0.06, 0.012, 0.045), root, seg=16)
    # bell-flower mark
    blob('鈴花', c['petal'], (0, -0.102, 0.09), (0.018, 0.006, 0.022), root, seg=10)
    torus('繩', c['rope'], (0, 0, 0.215), 0.04, 0.008, root)


def notebook():
    c = G()
    root = pivot('Notebook', (0, 0, 0))
    rbox('封面', c['leather'], (0, 0, 0.03), (0.3, 0.4, 0.06), root, bevel=0.015)
    rbox('紙頁', c['paper'], (0.008, 0, 0.03), (0.285, 0.385, 0.045), root, bevel=0.008)
    rbox('書背', c['leather_dk'], (-0.15, 0, 0.03), (0.03, 0.41, 0.065), root, bevel=0.012)
    rbox('綁帶', c['leather_dk'], (0.06, 0, 0.03), (0.03, 0.41, 0.066), root, bevel=0.01)
    rbox('書籤', c['purple'], (0.08, 0.22, 0.03), (0.02, 0.06, 0.005), root, rot=(0.3, 0, 0), bevel=0.002)
    for i, y in enumerate((0.11, 0.07)):
        rbox(f'燙金線{i}', c['gold'], (-0.02, y, 0.061), (0.14, 0.012, 0.004), root, bevel=0.002)
    # pressed bell-flower on the cover
    blob('壓花', c['cream'], (-0.02, -0.05, 0.062), (0.03, 0.04, 0.004), root, seg=12)
    rbox('莖', c['leaf_dk'], (-0.02, -0.11, 0.062), (0.008, 0.08, 0.003), root, bevel=0.001)
    blob('污漬', mat('污漬', '#5b3a2a', 0.8), (0.07, -0.13, 0.061), (0.03, 0.025, 0.003), root, seg=10)


MODELS = dict(shipping_bin=shipping_bin, trough=trough, coop=coop, cellar_door=cellar_door,
              tool_hoe=hoe, tool_watering_can=watering_can, tool_seeds=seeds_pouch, tool_feed=feed_bucket,
              item_egg=egg, item_wool=wool, item_truffle=truffle, item_feed=feed_bag, item_feed_mystery=feed_mystery,
              item_purifier=purifier, item_notebook=notebook)

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    out = args[0]
    for n in (args[1:] or list(MODELS)):
        reset()
        MODELS[n]()
        export(os.path.join(out, f'farm_{n}.glb'))
        print('BUILT', n)
