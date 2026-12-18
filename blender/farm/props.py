# Chibi farm scenery props. usage: blender -b -P props.py -- <out_dir> [name ...]
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from lib import *

# shared pastel palette
def P():
    return dict(
        red=mat('穀倉紅', '#d9584f'), white=mat('白漆', '#f6f1ea'), cream=mat('奶油白', '#f3e9d8'),
        roof=mat('屋頂藍灰', '#7f8fb0'), wood=mat('木頭', '#b77a4c'), wood_lt=mat('淺木', '#dcae78'),
        wood_dk=mat('深木', '#8a5634'), metal=mat('鐵', '#5b5552', 0.5), glass=mat('窗玻璃', '#fbf3df'),
        hay=mat('乾草', '#e8c768', 0.95), hay_dk=mat('乾草繩', '#c89f45', 0.95),
        leaf=mat('樹葉', '#86c46e', 0.9), leaf_dk=mat('深葉', '#6aaa58', 0.9), grass=mat('草', '#7fc463', 0.9),
        trunk=mat('樹幹', '#9a6a45'), petal=mat('花瓣', '#ffffff', 0.6), yellow=mat('花心', '#f6c443', 0.6),
        soil=mat('泥土', '#6b4a35', 0.95), roofred=mat('紅屋頂', '#d9584f'),
    )


def barn():
    c = P()
    root = pivot('Barn', (0, 0, 0))
    W, D, H = 2.0, 2.6, 2.6   # half width, half depth, wall height
    prof = [(-W, 0), (W, 0), (W, H), (1.25, 3.75), (0, 4.25), (-1.25, 3.75), (-W, H)]
    prism('牆', c['red'], prof, 2 * D, root)
    # roof slabs following the gambrel outline, with overhang
    pts = [(-W - 0.25, H - 0.3), (-1.3, 3.85), (0, 4.38), (1.3, 3.85), (W + 0.25, H - 0.3)]
    for i in range(4):
        a, b = Vector((pts[i][0], 0, pts[i][1])), Vector((pts[i + 1][0], 0, pts[i + 1][1]))
        n = Vector((-(b - a).z, 0, (b - a).x)).normalized() * 0.1
        beam(f'屋頂{i}', c['roof'], a + n, b + n, 2 * D + 0.5, 0.18, root, bevel=0.05)
    # white trim on the front and back
    for y, side in ((-D - 0.03, '前'), (D + 0.03, '後')):
        for x in (-W + 0.08, W - 0.08):
            rbox(f'{side}角柱', c['white'], (x, y, H / 2), (0.2, 0.08, H), root, bevel=0.03)
        rbox(f'{side}腰線', c['white'], (0, y, H - 0.05), (2 * W, 0.08, 0.16), root, bevel=0.03)
        gable = [(-W, H), (-1.25, 3.75), (0, 4.25), (1.25, 3.75), (W, H)]
        for i in range(4):
            beam(f'{side}山牆邊{i}', c['white'], (gable[i][0], y, gable[i][1] - 0.06), (gable[i + 1][0], y, gable[i + 1][1] - 0.06), 0.08, 0.16, root)
    # big X door
    y = -D - 0.06
    rbox('門板', c['red'], (0, y + 0.02, 1.0), (1.7, 0.06, 2.0), root, bevel=0.02)
    for x in (-0.85, 0.85):
        rbox('門框直', c['white'], (x, y, 1.03), (0.16, 0.1, 2.06), root, bevel=0.03)
    rbox('門框上', c['white'], (0, y, 2.0), (1.86, 0.1, 0.16), root, bevel=0.03)
    rbox('門框下', c['white'], (0, y, 0.08), (1.86, 0.1, 0.16), root, bevel=0.03)
    beam('門叉1', c['white'], (-0.8, y, 0.12), (0.8, y, 1.95), 0.1, 0.14, root)
    beam('門叉2', c['white'], (-0.8, y, 1.95), (0.8, y, 0.12), 0.1, 0.14, root)
    # gable window
    rbox('窗玻璃', c['glass'], (0, y + 0.02, 3.35), (0.8, 0.06, 0.7), root, bevel=0.02)
    for x in (-0.43, 0.43):
        rbox('窗框直', c['white'], (x, y, 3.35), (0.12, 0.1, 0.84), root, bevel=0.03)
    for z in (2.97, 3.73):
        rbox('窗框橫', c['white'], (0, y, z), (0.98, 0.1, 0.12), root, bevel=0.03)
    rbox('窗格直', c['white'], (0, y - 0.01, 3.35), (0.07, 0.08, 0.7), root, bevel=0.02)
    rbox('窗格橫', c['white'], (0, y - 0.01, 3.35), (0.8, 0.08, 0.07), root, bevel=0.02)
    # lantern
    rbox('燈架', c['metal'], (1.35, y - 0.12, 2.12), (0.06, 0.25, 0.06), root, bevel=0.02)
    lathe('燈罩', c['metal'], [(0.0, 2.2), (0.16, 2.2), (0.06, 2.32), (0.0, 2.34)], root, loc=(1.35, y - 0.25, 0))
    lathe('燈光', emissive('燈光', '#ffd27a', 3.0), [(0.1, 1.78), (0.12, 1.95), (0.1, 2.2)], root, loc=(1.35, y - 0.25, 0))
    lathe('燈底', c['metal'], [(0.0, 1.72), (0.13, 1.72), (0.13, 1.79), (0.0, 1.79)], root, loc=(1.35, y - 0.25, 0))
    # stone base strip
    rbox('牆腳', mat('牆腳', '#b9a99a'), (0, 0, 0.08), (2 * W + 0.08, 2 * D + 0.08, 0.16), root, bevel=0.04)


def silo():
    c = P()
    root = pivot('Silo', (0, 0, 0))
    lathe('筒身', c['cream'], [(0.0, 0), (0.95, 0), (0.95, 4.6), (0.0, 4.6)], root, seg=40)
    for z in (1.2, 2.4, 3.6):
        torus(f'鐵環{z}', mat('筒環', '#e0d3bd'), (0, 0, z), 0.96, 0.04, root)
    prof = [(1.0, 4.55)] + [(1.0 * math.cos(a), 4.55 + 0.95 * math.sin(a)) for a in [i * math.pi / 2 / 10 for i in range(1, 11)]]
    lathe('圓頂', c['roofred'], prof, root, seg=40)
    lathe('頂座', c['white'], [(0.0, 4.48), (1.05, 4.48), (1.05, 4.62), (0.0, 4.62)], root, seg=40)


def windmill():
    c = P()
    root = pivot('Windmill', (0, 0, 0))
    lathe('塔身', c['cream'], [(0, 0), (1.05, 0), (0.98, 1.0), (0.85, 2.2), (0.75, 3.0), (0, 3.0)], root, seg=36)
    lathe('塔基', mat('牆腳', '#b9a99a'), [(0, 0), (1.12, 0), (1.12, 0.2), (0, 0.2)], root, seg=36)
    prof = [(0.92, 2.95)] + [(0.92 * math.cos(a), 2.95 + 1.0 * math.sin(a)) for a in [i * math.pi / 2 / 10 for i in range(1, 11)]]
    lathe('屋頂', c['roofred'], prof, root, seg=36)
    lathe('簷', c['white'], [(0, 2.9), (0.95, 2.9), (0.95, 3.0), (0, 3.0)], root, seg=36)
    rbox('門', c['wood'], (0, -1.0, 0.5), (0.45, 0.12, 0.8), root, bevel=0.08)
    rbox('窗', c['wood_dk'], (0, -0.82, 1.9), (0.28, 0.1, 0.36), root, bevel=0.06)
    blades = pivot('Blades', (0, -1.02, 3.3), root)
    lathe('軸', c['wood_dk'], [(0, -0.02), (0.18, -0.02), (0.2, 0.15), (0.0, 0.2)], blades, rot=(math.pi / 2, 0, 0))
    for k in range(4):
        arm = pivot(f'Arm{k}', (0, -0.08, 0), blades)
        arm.rotation_euler = (0, k * math.pi / 2 + math.pi / 4, 0)
        rbox('桿', c['wood'], (0, 0, 1.0), (0.1, 0.08, 2.0), arm, bevel=0.03)
        rbox('帆', c['cream'], (0.27, 0.02, 1.25), (0.42, 0.03, 1.4), arm, bevel=0.02)
        for x in (0.06, 0.48):
            rbox('帆框直', c['wood_lt'], (x, -0.01, 1.25), (0.06, 0.05, 1.45), arm, bevel=0.02)
        for i in range(5):
            rbox('帆框橫', c['wood_lt'], (0.27, -0.01, 0.55 + i * 0.35), (0.46, 0.05, 0.05), arm, bevel=0.02)
        rbox('帆格直', c['wood_lt'], (0.27, -0.01, 1.25), (0.04, 0.045, 1.4), arm, bevel=0.015)
    bake({'spin': (120, {blades: lambda t: dict(rot=(0, -2 * math.pi * t, 0))})})


def fence():
    c = P()
    # one section = left post + rails up to the next section's post (sections tile every 2 m)
    root = pivot('Fence', (0, 0, 0))
    rbox('柱', c['white'], (-1.0, 0, 0.55), (0.2, 0.2, 1.1), root, bevel=0.06)
    for z in (0.45, 0.85):
        rbox('橫木', c['white'], (0, 0, z), (1.98, 0.1, 0.17), root, bevel=0.04)


def fence_post():
    c = P()
    root = pivot('FencePost', (0, 0, 0))
    rbox('柱', c['white'], (0, 0, 0.55), (0.2, 0.2, 1.1), root, bevel=0.06)


def fence_gate():
    c = P()
    root = pivot('FenceGate', (0, 0, 0))
    rbox('柱', c['white'], (-1.0, 0, 0.6), (0.22, 0.22, 1.2), root, bevel=0.06)
    door = pivot('Gate', (-0.88, 0, 0), root)
    for z in (0.2, 0.95):
        rbox('橫木', c['white'], (0.86, 0, z), (1.66, 0.09, 0.15), door, bevel=0.04)
    for x in (0.1, 1.6):
        rbox('直木', c['white'], (x, 0, 0.58), (0.14, 0.09, 0.9), door, bevel=0.04)
    beam('斜木1', c['white'], (0.15, 0, 0.25), (1.6, 0, 0.9), 0.08, 0.12, door)
    beam('斜木2', c['white'], (0.15, 0, 0.9), (1.6, 0, 0.25), 0.08, 0.12, door)
    bake({'open': (60, {door: lambda t: dict(rot=(0, 0, -1.4 * math.sin(math.pi * t)))})})


def _bale(parent, c, loc, rz=0.0, name='乾草捆'):
    p = pivot(name, loc, parent)
    p.rotation_euler = (0, 0, rz)
    rbox('草', c['hay'], (0, 0, 0.32), (1.1, 0.68, 0.64), p, bevel=0.12, segs=4)
    for x in (-0.28, 0.28):
        rbox('繩', c['hay_dk'], (x, 0, 0.32), (0.06, 0.7, 0.66), p, bevel=0.03)


def haybale():
    c = P()
    root = pivot('HayBale', (0, 0, 0))
    _bale(root, c, (0, 0, 0))


def haystack():
    c = P()
    root = pivot('HayStack', (0, 0, 0))
    _bale(root, c, (-0.58, 0, 0), 0.03, '乾草捆1')
    _bale(root, c, (0.58, 0.02, 0), -0.04, '乾草捆2')
    _bale(root, c, (-0.25, 0.05, 0.64), 0.06, '乾草捆3')


def sign():
    c = P()
    root = pivot('Sign', (0, 0, 0))
    rbox('柱', c['wood'], (0, 0.08, 0.7), (0.18, 0.16, 1.4), root, bevel=0.04)
    rbox('柱頂', c['wood'], (0, 0.08, 1.58), (0.2, 0.18, 0.12), root, bevel=0.04)
    for i, z in enumerate((0.75, 1.05, 1.35)):
        rbox(f'木板{i}', c['wood_lt'] if i % 2 else c['wood'], (0.02 * (i - 1), -0.02, z), (1.3, 0.1, 0.28), root, rot=(0, 0.02 * (i - 1), 0), bevel=0.05)
    # cow face icon
    ic = mat('圖示白', '#fbf3e6')
    y = -0.08
    blob('牛臉', ic, (0, y, 1.08), (0.22, 0.02, 0.2), root)
    for s in (1, -1):
        blob('牛耳', ic, (s * 0.27, y, 1.17), (0.09, 0.02, 0.05), root, rot=(0, s * 0.3, 0), seg=14)
        blob('牛角', ic, (s * 0.12, y, 1.3), (0.035, 0.02, 0.06), root, seg=12)
        blob('牛眼', c['wood_dk'], (s * 0.08, y - 0.02, 1.12), (0.025, 0.01, 0.03), root, seg=10)
        blob('牛鼻孔', c['wood_dk'], (s * 0.05, y - 0.03, 0.97), (0.015, 0.01, 0.015), root, seg=8)
    blob('牛鼻', mat('圖示粉', '#f4c9c2'), (0, y - 0.015, 0.97), (0.13, 0.015, 0.07), root)


def barrel():
    c = P()
    root = pivot('Barrel', (0, 0, 0))
    prof = [(0, 0), (0.38, 0)] + [(0.38 + 0.08 * math.sin(math.pi * i / 10), 1.0 * i / 10) for i in range(11)] + [(0, 1.0)]
    lathe('桶身', c['wood'], prof, root, seg=28)
    for z in (0.15, 0.5, 0.85):
        torus(f'鐵箍{z}', c['metal'], (0, 0, z), 0.385 + 0.08 * math.sin(math.pi * z), 0.016, root)
    lathe('桶蓋', c['wood_lt'], [(0, 0.99), (0.36, 0.99), (0.36, 1.01), (0, 1.01)], root, seg=28)


def crate():
    c = P()
    root = pivot('Crate', (0, 0, 0))
    S = 0.9
    rbox('箱', c['wood_lt'], (0, 0, S / 2), (S, S, S), root, bevel=0.04)
    t = 0.1
    for y in (-S / 2 - 0.01, S / 2 + 0.01):
        for x in (-S / 2 + t / 2, S / 2 - t / 2):
            rbox('框直', c['wood'], (x, y, S / 2), (t, 0.04, S), root, bevel=0.02)
        for z in (t / 2, S - t / 2):
            rbox('框橫', c['wood'], (0, y, z), (S, 0.04, t), root, bevel=0.02)
        beam('斜', c['wood'], (-S / 2 + t, y, t), (S / 2 - t, y, S - t), 0.04, 0.09, root)
    for x in (-S / 2 - 0.01, S / 2 + 0.01):
        for yy in (-S / 2 + t / 2 + 0.03, S / 2 - t / 2 - 0.03):
            rbox('側框直', c['wood'], (x, yy, S / 2), (0.04, t, S - 0.06), root, bevel=0.02)
        for z in (t / 2 + 0.01, S - t / 2 - 0.01):
            rbox('側框橫', c['wood'], (x, 0, z), (0.04, S - 0.08, t), root, bevel=0.02)
        for yy in (-S / 2, S / 2):
            for z in (0.0, S):
                rbox('鐵角', c['metal'], (x * 1.0, yy, z + (0.05 if z == 0 else -0.05)), (0.14, 0.14, 0.12), root, bevel=0.03)
        p = pivot('側斜', (x, 0, S / 2), root)
        p.rotation_euler = (math.atan2(S - 2 * t, S - 2 * t), 0, 0)
        rbox('斜', c['wood'], (0, 0, 0), (0.04, (S - 2 * t) * 1.41, 0.09), p, bevel=0.02)


def _daisy(parent, c, loc, h=0.35, s=1.0, rz=0.0, name='雛菊'):
    p = pivot(name, loc, parent)
    p.rotation_euler = (0, 0, rz)
    p.scale = (s, s, s)
    capsule('莖', c['grass'], (0, 0, 0), 0.015, h, p, seg=8)
    head = pivot('花', (0, 0, h + 0.02), p)
    head.rotation_euler = (0.5, 0, 0)
    blob('花心', c['yellow'], (0, 0, 0.01), (0.04, 0.04, 0.025), head, seg=12)
    for i in range(8):
        a = 2 * math.pi * i / 8
        blob(f'瓣{i}', c['petal'], (0.065 * math.cos(a), 0.065 * math.sin(a), 0), (0.045, 0.022, 0.012), head, rot=(0, 0, a), seg=10)
    for sd in (1, -1):
        blob('葉', c['grass'], (sd * 0.05, 0, 0.06), (0.07, 0.02, 0.025), p, rot=(0, -sd * 0.6, 0), seg=10)
    return p


def daisy():
    c = P()
    root = pivot('Daisy', (0, 0, 0))
    root.scale = (1.6, 1.6, 1.6)
    _daisy(root, c, (0, 0, 0), 0.32)
    _daisy(root, c, (0.12, 0.06, 0), 0.24, 0.9, 1.5, '雛菊2')
    _daisy(root, c, (-0.1, 0.08, 0), 0.2, 0.85, 3.0, '雛菊3')


def grass():
    c = P()
    root = pivot('Grass', (0, 0, 0))
    random.seed(3)
    for i in range(7):
        a = 2 * math.pi * i / 7 + random.uniform(-0.3, 0.3)
        h = random.uniform(0.18, 0.32)
        p = pivot(f'葉{i}', (0.04 * math.cos(a), 0.04 * math.sin(a), 0), root)
        p.rotation_euler = (0, 0, a)
        blob('葉片', c['grass'] if i % 2 else c['leaf_dk'], (0.03, 0, h * 0.5), (0.035, 0.012, h * 0.55), p, rot=(0, 0.35, 0), seg=10,
             squash=lambda v: Vector((v.x * (1 - max(0, v.z) / 0.2 * 0.5), v.y, v.z)))


def tree():
    c = P()
    root = pivot('Tree', (0, 0, 0))
    lathe('樹幹', c['trunk'], [(0, 0), (0.32, 0), (0.22, 0.3), (0.2, 1.2), (0.16, 1.9), (0, 1.9)], root, seg=16)
    top = pivot('Canopy', (0, 0, 2.2), root)
    for i, (x, y, z, r) in enumerate([(0, 0, 0.3, 1.0), (0.7, 0.1, -0.1, 0.72), (-0.7, -0.1, -0.05, 0.75), (0.1, -0.65, -0.1, 0.7),
                                      (-0.1, 0.65, 0.0, 0.7), (0.35, 0.3, 0.8, 0.6), (-0.4, -0.25, 0.75, 0.55)]):
        blob(f'樹冠{i}', c['leaf'] if i % 3 else c['leaf_dk'], (x, y, z), (r, r, r * 0.92), top, seg=24)
    bake({'sway': (90, {top: lambda t: dict(rot=(0.02 * sin(t), 0.025 * sin(t, 1, 0.25), 0))})})


def bush():
    c = P()
    root = pivot('Bush', (0, 0, 0))
    for i, (x, y, z, r) in enumerate([(0, 0, 0.35, 0.48), (0.42, 0.05, 0.25, 0.36), (-0.42, 0.0, 0.25, 0.38), (0.1, -0.3, 0.22, 0.32), (0.15, 0.3, 0.55, 0.3)]):
        blob(f'葉叢{i}', c['leaf'] if i % 2 == 0 else c['leaf_dk'], (x, y, z), (r, r, r * 0.9), root, seg=22)
    for i, (x, y, z) in enumerate([(0.1, -0.45, 0.42), (-0.35, -0.33, 0.35), (0.45, -0.25, 0.42), (-0.05, -0.2, 0.75)]):
        h = pivot(f'小花{i}', (x, y, z), root)
        h.rotation_euler = (1.2, 0, 0)
        blob('花心', c['yellow'], (0, 0, 0.01), (0.035, 0.035, 0.02), h, seg=10)
        for k in range(6):
            a = 2 * math.pi * k / 6
            blob(f'瓣{k}', c['petal'], (0.05 * math.cos(a), 0.05 * math.sin(a), 0), (0.035, 0.018, 0.01), h, rot=(0, 0, a), seg=8)


def planter():
    c = P()
    root = pivot('Planter', (0, 0, 0))
    rbox('花箱', c['wood'], (0, 0, 0.2), (1.0, 0.42, 0.4), root, bevel=0.05)
    for z in (0.12, 0.28):
        rbox('板線', c['wood_dk'], (0, -0.215, z), (0.96, 0.01, 0.015), root, bevel=0.004)
    rbox('土', c['soil'], (0, 0, 0.39), (0.88, 0.32, 0.04), root, bevel=0.015)
    for i, (x, y) in enumerate([(-0.3, -0.05), (-0.1, 0.06), (0.1, -0.06), (0.3, 0.05)]):
        blob(f'葉叢{i}', c['leaf'], (x, y, 0.45), (0.14, 0.12, 0.1), root, seg=14)
    for i, (x, y, h) in enumerate([(-0.32, -0.04, 0.2), (-0.12, 0.04, 0.26), (0.08, -0.05, 0.22), (0.3, 0.03, 0.18), (0.2, -0.08, 0.14)]):
        _daisy(root, c, (x, y, 0.4), h, 0.9, i * 1.3, f'雛菊{i}')


MODELS = dict(barn=barn, silo=silo, windmill=windmill, fence=fence, fence_post=fence_post, fence_gate=fence_gate, haybale=haybale, haystack=haystack,
              sign=sign, barrel=barrel, crate=crate, daisy=daisy, grass=grass, tree=tree, bush=bush, planter=planter)

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    out = args[0]
    names = args[1:] or list(MODELS)
    for n in names:
        reset()
        MODELS[n]()
        export(os.path.join(out, f'farm_{n}.glb'))
        print('BUILT', n)
