# Farm gear batch 2: pens & sheds, workshop, market stall, cellar lab, processed goods, automation.
# usage: blender -b -P gear2.py -- <out_dir> [name ...]
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from gear import G


def C2():
    c = G()
    c.update(mud=mat('泥巴', '#7a5640', 0.35), mud_dk=mat('泥巴深', '#654532', 0.4), straw_mat=mat('稻草墊', '#e8cf7a', 0.95),
             stripe=mat('條紋紅', '#e8706a', 0.7), stripe_w=mat('條紋白', '#fbf3e6', 0.7), cheese=mat('起司', '#f6cf5a', 0.6),
             cheese_rind=mat('起司皮', '#e9b440', 0.6), milk=mat('牛奶', '#fdfbf6', 0.4), cap=mat('瓶蓋藍', '#6fa3d8', 0.5),
             yarn=mat('毛線粉', '#f2a7b8', 0.9), yarn_dk=mat('毛線深粉', '#d9899c', 0.9), brick=mat('紅磚', '#c9785e', 0.9),
             apple=mat('蘋果紅', '#e05a4f', 0.6), cauldron=mat('鍋鐵', '#3d3a3f', 0.5), green=emissive('綠液', '#8ff0a0', 1.2),
             water=emissive('水', '#a8dcf5', 0.6), lab_wood=mat('舊木', '#6e4a32', 0.85), jar=mat('罐子', '#c9d6c8', 0.3))
    return c


def _pen(root, c, w, d, post_m, rail_m, gap=1.2, h=0.8):
    """Rectangular enclosure centred at origin, opening of width gap in the front (-Y) side."""
    seen = set()

    def run(a, b, skip_mid=False):
        a, b = Vector(a), Vector(b)
        L = (b - a).length
        n = max(1, round(L / 1.2))
        for i in range(n + 1):
            p = a + (b - a) * i / n
            k = (round(p.x, 2), round(p.y, 2))
            if k in seen:
                continue
            seen.add(k)
            rbox('柱', post_m, (p.x, p.y, h / 2), (0.16, 0.16, h), root, bevel=0.05)
        ang = math.atan2(b.y - a.y, b.x - a.x)
        for z in (h * 0.4, h * 0.8):
            rbox('橫木', rail_m, ((a + b) / 2 + Vector((0, 0, z))), (L, 0.08, 0.13), root, rot=(0, 0, ang), bevel=0.035)
    W, D = w / 2, d / 2
    run((-W, D, 0), (W, D, 0))
    run((-W, -D, 0), (-W, D, 0))
    run((W, -D, 0), (W, D, 0))
    run((-W, -D, 0), (-gap / 2, -D, 0))
    run((gap / 2, -D, 0), (W, -D, 0))


def _lean_to(root, c, loc, w, d, h, roof_m, wall_m):
    x, y, z = loc
    rbox('後牆', wall_m, (x, y + d / 2, z + h / 2), (w, 0.1, h), root, bevel=0.03)
    for s in (1, -1):
        prism('側牆', wall_m, [(-d / 2, 0), (d / 2, 0), (d / 2, h), (-d / 2, h * 0.7)], 0.1, root, loc=(x + s * w / 2, y, z)).rotation_euler = (0, 0, math.pi / 2)
    beam('棚頂', roof_m, (x, y - d / 2 - 0.2, z + h * 0.7 - 0.05), (x, y + d / 2 + 0.15, z + h + 0.05), w + 0.3, 0.12, root, bevel=0.04)


def _roof_y(root, m, x0, x1, y_front, y_back, z_front, z_back, t=0.12, name='棚頂'):
    """Roof slab sloping along Y (front lower)."""
    a, b = Vector((0, y_front, z_front)), Vector((0, y_back, z_back))
    p = pivot(name, ((x0 + x1) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2), root)
    p.rotation_euler = (math.atan2(b.z - a.z, b.y - a.y), 0, 0)
    rbox('板', m, (0, 0, 0), (x1 - x0, (b - a).length, t), p, bevel=0.04)
    return p


def pig_pen():
    c = C2()
    root = pivot('PigPen', (0, 0, 0))
    _pen(root, c, 4.0, 3.6, c['wood_dk'], c['wood'])
    blob('泥坑', c['mud'], (-0.5, -0.3, 0.0), (1.1, 0.8, 0.05), root, seg=28)
    blob('泥坑深', c['mud_dk'], (-0.4, -0.25, 0.01), (0.7, 0.5, 0.045), root, seg=24)
    random.seed(2)
    for i in range(5):
        blob(f'泥點{i}', c['mud'], (random.uniform(0.3, 1.4), random.uniform(-1.2, 0.2), 0.0), (0.15, 0.12, 0.03), root, seg=12)
    # little hut in the back-right corner
    hx, hy = 1.05, 1.0
    rbox('豬屋', c['wood_lt'], (hx, hy, 0.45), (1.4, 1.1, 0.9), root, bevel=0.05)
    blob('豬屋門', c['dark'], (hx, hy - 0.56, 0.32), (0.3, 0.03, 0.32), root, seg=20)
    rbox('門底', c['dark'], (hx, hy - 0.56, 0.12), (0.6, 0.04, 0.24), root, bevel=0.02)
    for s in (1, -1):
        beam('豬屋頂', c['roofred'], (hx + s * 0.85, hy, 0.82), (hx, hy, 1.3), 1.35, 0.1, root, bevel=0.04)
    blob('稻草', c['straw_mat'], (hx - 0.2, hy - 0.68, 0.02), (0.25, 0.12, 0.04), root, seg=12)


def sheep_pen():
    c = C2()
    root = pivot('SheepPen', (0, 0, 0))
    _pen(root, c, 4.4, 3.8, c['white'], c['white'])
    # A-frame shade shelter
    sx, sy = -0.9, 0.9
    for s in (1, -1):
        for yy in (-0.5, 0.5):
            beam('支架', c['wood'], (sx + s * 0.8, sy + yy, 0), (sx, sy + yy, 1.3), 0.1, 0.1, root)
        beam('斜頂', c['roof'], (sx + s * 0.95, sy, 0.15), (sx, sy, 1.42), 1.3, 0.09, root, bevel=0.04)
    for i in range(3):
        blob(f'草墊{i}', c['straw_mat'], (sx - 0.3 + 0.3 * i, sy, 0.02), (0.3, 0.4, 0.04), root, seg=14)
    # hay rack
    rx, ry = 1.2, 1.4
    rbox('草架底', c['wood_dk'], (rx, ry, 0.35), (1.2, 0.5, 0.1), root, bevel=0.03)
    for x in (-0.55, 0.55):
        rbox('草架腳', c['wood_dk'], (rx + x, ry, 0.3), (0.1, 0.1, 0.6), root, bevel=0.03)
    for i in range(7):
        beam(f'草架條{i}', c['wood'], (rx - 0.5 + i / 6, ry - 0.25, 0.4), (rx - 0.5 + i / 6, ry - 0.45, 0.95), 0.04, 0.04, root)
    for i in range(4):
        blob(f'乾草{i}', c['hay'], (rx - 0.4 + i * 0.27, ry, 0.7), (0.22, 0.25, 0.3), root, seg=14)


def cow_shed():
    c = C2()
    root = pivot('CowShed', (0, 0, 0))
    W, D = 4.0, 2.8
    rbox('地基', c['stone'], (0, 0, 0.06), (W + 0.2, D + 0.2, 0.12), root, bevel=0.05)
    rbox('後牆', c['red'], (0, D / 2, 1.2), (W, 0.16, 2.2), root, bevel=0.04)
    for s in (1, -1):
        prism('側牆', c['red'], [(-D / 2, 0.12), (D / 2, 0.12), (D / 2, 2.4), (-D / 2, 1.9)], 0.16, root,
              loc=(s * W / 2, 0, 0)).rotation_euler = (0, 0, math.pi / 2)
    for x in (-W / 2 + 0.08, 0, W / 2 - 0.08):
        rbox('前柱', c['white'], (x, -D / 2 + 0.08, 1.0), (0.18, 0.18, 1.9), root, bevel=0.05)
    rbox('橫樑', c['white'], (0, -D / 2 + 0.08, 1.92), (W + 0.1, 0.2, 0.16), root, bevel=0.04)
    _roof_y(root, c['roof'], -W / 2 - 0.3, W / 2 + 0.3, -D / 2 - 0.45, D / 2 + 0.25, 1.85, 2.55, 0.16)
    # stall divider and hay
    rbox('隔板', c['wood'], (0, 0.3, 0.55), (0.1, 1.8, 0.9), root, bevel=0.03)
    for x in (-1.0, 1.0):
        blob('稻草堆', c['straw_mat'], (x, 0.5, 0.12), (0.8, 0.7, 0.08), root, seg=20)
        rbox('牆上草槽', c['wood_lt'], (x, D / 2 - 0.25, 0.75), (1.0, 0.35, 0.3), root, bevel=0.04)
        blob('槽內草', c['hay'], (x, D / 2 - 0.25, 0.92), (0.45, 0.14, 0.08), root, seg=14)
    # milk can by the front post
    mc = (W / 2 - 0.45, -D / 2 - 0.05, 0.12)
    lathe('牛奶桶', mat('牛奶桶', '#cfd6dc', 0.4), [(0, 0), (0.17, 0), (0.17, 0.4), (0.11, 0.5), (0.09, 0.56), (0, 0.56)], root, loc=mc, seg=24)
    lathe('桶蓋', mat('桶蓋', '#aeb6bd', 0.4), [(0, 0.55), (0.11, 0.55), (0.11, 0.6), (0, 0.62)], root, loc=mc, seg=18)


def workshop():
    c = C2()
    root = pivot('Workshop', (0, 0, 0))
    W, D, H = 3.0, 2.6, 1.9
    rbox('牆基', c['stone'], (0, 0, 0.15), (W + 0.1, D + 0.1, 0.3), root, bevel=0.06)
    prism('牆', c['cream'], [(-W / 2, 0.3), (W / 2, 0.3), (W / 2, H), (0, H + 1.0), (-W / 2, H)], D, root)
    for s in (1, -1):
        beam('屋頂', mat('屋頂綠', '#7fae8a'), (s * (W / 2 + 0.3), 0, H - 0.2), (0, 0, H + 1.12), D + 0.5, 0.16, root, bevel=0.05)
    rbox('屋脊', mat('屋脊綠', '#6a9676'), (0, 0, H + 1.12), (0.18, D + 0.54, 0.14), root, bevel=0.05)
    # chimney with puffs
    rbox('煙囪', c['brick'], (0.8, 0.4, H + 0.85), (0.38, 0.38, 1.0), root, bevel=0.04)
    rbox('煙囪口', mat('煙囪口', '#a8604a'), (0.8, 0.4, H + 1.38), (0.46, 0.46, 0.12), root, bevel=0.03)
    smoke = pivot('Smoke', (0.8, 0.4, H + 1.6), root)
    for i, (dx, dz, r) in enumerate([(0, 0, 0.16), (0.12, 0.28, 0.2), (0.3, 0.6, 0.24)]):
        blob(f'煙{i}', mat('煙', '#eef0f2', 0.9), (dx, 0, dz), (r, r, r * 0.85), smoke, seg=14)
    bake({'idle': (90, {smoke: lambda t: dict(loc=(0.05 * sin(t), 0, 0.06 * sin(t, 1, 0.25)), scale=(1 + 0.06 * sin(t),) * 3)})})
    y = -D / 2 - 0.03
    rbox('門', c['wood'], (-0.65, y, 0.95), (0.75, 0.06, 1.3), root, bevel=0.03)
    blob('門頂', c['wood'], (-0.65, y, 1.6), (0.375, 0.03, 0.2), root, seg=20)
    blob('門把', c['gold'], (-0.4, y - 0.05, 0.95), (0.04, 0.03, 0.04), root, seg=10)
    rbox('窗', c['glass'], (0.6, y, 1.15), (0.9, 0.05, 0.65), root, bevel=0.03)
    for x in (0.13, 1.07):
        rbox('窗框', c['wood_lt'], (x, y - 0.02, 1.15), (0.08, 0.06, 0.75), root, bevel=0.02)
    for z in (0.81, 1.49):
        rbox('窗框', c['wood_lt'], (0.6, y - 0.02, z), (1.02, 0.06, 0.08), root, bevel=0.02)
    rbox('窗台', c['wood_lt'], (0.6, y - 0.1, 0.78), (1.05, 0.2, 0.06), root, bevel=0.02)
    for i in range(3):
        blob(f'窗花{i}', [c['pink'], c['yellow'], c['petal']][i], (0.35 + 0.25 * i, y - 0.12, 0.87), (0.07, 0.07, 0.06), root, seg=12)
    # hanging cheese + yarn sign
    rbox('招牌架', c['iron'], (-0.65, y - 0.25, 1.95), (0.05, 0.5, 0.05), root, bevel=0.02)
    p = pivot('招牌', (-0.65, y - 0.45, 1.75), root)
    blob('招牌板', c['wood_lt'], (0, 0, 0), (0.3, 0.04, 0.18), p, seg=20)
    prism('起司圖', c['cheese'], [(-0.18, -0.08), (0.02, -0.08), (-0.18, 0.08)], 0.02, p, loc=(0, -0.045, 0))
    blob('毛線圖', c['yarn'], (0.13, -0.045, 0), (0.07, 0.01, 0.07), p, seg=14)


def market_stall():
    c = C2()
    root = pivot('MarketStall', (0, 0, 0))
    W = 2.4
    rbox('櫃台', c['wood'], (0, 0, 0.5), (W, 0.9, 1.0), root, bevel=0.05)
    rbox('檯面', c['wood_lt'], (0, -0.05, 1.03), (W + 0.12, 1.05, 0.08), root, bevel=0.03)
    for i in range(3):
        rbox(f'板縫{i}', c['wood_dk'], (-0.8 + 0.8 * i, -0.455, 0.5), (0.03, 0.01, 0.9), root, bevel=0.005)
    for x in (-W / 2 + 0.06, W / 2 - 0.06):
        for y in (-0.4, 0.4):
            rbox('棚柱', c['wood_dk'], (x, y, 1.25), (0.1, 0.1, 2.5), root, bevel=0.03)
    # striped awning
    n = 8
    for i in range(n):
        x = -W / 2 - 0.1 + (W + 0.2) * (i + 0.5) / n
        _roof_y(root, c['stripe'] if i % 2 == 0 else c['stripe_w'], x - (W + 0.2) / n / 2, x + (W + 0.2) / n / 2, -0.85, 0.55, 2.25, 2.65, 0.07, f'棚{i}')
        blob(f'垂邊{i}', c['stripe'] if i % 2 == 0 else c['stripe_w'], (x, -0.86, 2.2), ((W + 0.2) / n / 2, 0.04, 0.1), root, seg=14)
    # produce crates on the counter
    for j, (x, m) in enumerate([(-0.75, c['apple']), (0.0, mat('蛋色', '#f7ead6', 0.6)), (0.75, c['cheese'])]):
        rbox(f'籃{j}', c['wood_lt'], (x, -0.1, 1.15), (0.6, 0.45, 0.18), root, bevel=0.03)
        for k in range(6):
            blob(f'貨{j}_{k}', m, (x - 0.18 + 0.18 * (k % 3), -0.2 + 0.18 * (k // 3), 1.27), (0.08, 0.08, 0.075), root, seg=12)
    # price board
    rbox('價目板', mat('黑板', '#4f5a4c', 0.9), (0.95, -0.55, 0.45), (0.5, 0.05, 0.6), root, rot=(0.15, 0, 0), bevel=0.03)
    rbox('價目框', c['wood_lt'], (0.95, -0.53, 0.45), (0.58, 0.04, 0.68), root, rot=(0.15, 0, 0), bevel=0.03)
    for k in range(3):
        rbox(f'粉筆{k}', c['white'], (0.95, -0.585, 0.6 - 0.14 * k), (0.32, 0.01, 0.03), root, rot=(0.15, 0, 0), bevel=0.005)


# ---------- cellar lab ----------

def cellar_cauldron():
    c = C2()
    root = pivot('Cauldron', (0, 0, 0))
    for i in range(3):
        a = 2 * math.pi * i / 3
        beam(f'鍋腳{i}', c['cauldron'], (0.38 * math.cos(a), 0.38 * math.sin(a), 0), (0.3 * math.cos(a), 0.3 * math.sin(a), 0.2), 0.07, 0.07, root)
    prof = [(0.0, 0.12)] + [(0.45 * math.sin(math.pi * k / 16), 0.5 - 0.38 * math.cos(math.pi * k / 16)) for k in range(1, 13)] + [(0.36, 0.82), (0.4, 0.84), (0.4, 0.88), (0.34, 0.88), (0.0, 0.88)]
    lathe('大鍋', c['cauldron'], prof, root, seg=32)
    goo = pivot('Goo', (0, 0, 0.86), root)
    blob('藥液', c['ooze'], (0, 0, 0), (0.34, 0.34, 0.03), goo, seg=28)
    bubbles = []
    for i, (x, y) in enumerate([(0.12, 0.05), (-0.1, -0.1), (0.0, 0.15)]):
        b = blob(f'泡泡{i}', c['ooze'], (x, y, 0.03), (0.06, 0.06, 0.06), goo, seg=12)
        bubbles.append((b, i))
    for i in range(4):
        a = i * 1.7
        blob(f'柴{i}', c['wood_dk'], (0.15 * math.cos(a), 0.15 * math.sin(a), 0.05), (0.2, 0.05, 0.05), root, rot=(0, 0, a), seg=10)
    blob('火光', emissive('火', '#ff9a4a', 3.0), (0, 0, 0.08), (0.12, 0.12, 0.08), root, seg=14)
    bake({'idle': (60, {b: (lambda ph: lambda t: dict(loc=(0, 0, 0.05 * max(0, sin(t, 1, ph))), scale=(1 + 0.4 * max(0, sin(t, 1, ph)),) * 3))(i / 3) for b, i in bubbles})})


def cellar_table():
    c = C2()
    root = pivot('LabTable', (0, 0, 0))
    rbox('桌面', c['lab_wood'], (0, 0, 0.82), (1.8, 0.8, 0.08), root, bevel=0.03)
    for x in (-0.8, 0.8):
        for y in (-0.32, 0.32):
            rbox('桌腳', c['lab_wood'], (x, y, 0.4), (0.09, 0.09, 0.8), root, bevel=0.03)
    # flasks
    for i, (x, y, m, s) in enumerate([(-0.6, -0.1, c['ooze'], 1.0), (-0.35, 0.15, c['green'], 0.8), (0.55, 0.1, c['ooze'], 0.7)]):
        lathe(f'燒瓶{i}', m, [(0, 0), (0.1 * s, 0), (0.12 * s, 0.06 * s), (0.04 * s, 0.2 * s), (0.0, 0.2 * s)], root, loc=(x, y, 0.86), seg=20)
        lathe(f'瓶頸{i}', c['glass'], [(0.0, 0.18 * s), (0.03 * s, 0.18 * s), (0.03 * s, 0.32 * s), (0.0, 0.32 * s)], root, loc=(x, y, 0.86), seg=14)
    # open notebook with spilled page
    for s in (1, -1):
        rbox('翻開頁', c['paper'], (0.05 + s * 0.14, -0.12, 0.875), (0.27, 0.36, 0.02), root, rot=(0, s * 0.06, 0), bevel=0.006)
        for k in range(4):
            rbox('字', c['ink'], (0.05 + s * 0.14, -0.22 + 0.06 * k, 0.887), (0.18, 0.012, 0.003), root, bevel=0.001)
    rbox('散落紙', c['paper'], (0.4, -0.25, 0.868), (0.2, 0.26, 0.008), root, rot=(0, 0, 0.5), bevel=0.003)
    # candle
    lathe('燭台', c['iron'], [(0, 0), (0.08, 0), (0.08, 0.02), (0.02, 0.03), (0.0, 0.03)], root, loc=(0.75, -0.2, 0.86), seg=14)
    capsule('蠟燭', c['cream'], (0.75, -0.2, 0.88), 0.03, 0.1, root, seg=12)
    blob('燭火', emissive('燭火', '#ffc46a', 4.0), (0.75, -0.2, 1.06), (0.02, 0.02, 0.04), root, seg=10)
    # mortar & pestle with bell herb
    lathe('研缽', c['stone'], [(0, 0), (0.08, 0), (0.11, 0.08), (0.09, 0.08), (0.06, 0.03), (0, 0.03)], root, loc=(-0.05, 0.25, 0.86), seg=18, cap=False)
    beam('研杵', c['stone_dk'], (-0.05, 0.25, 0.9), (0.05, 0.25, 1.06), 0.03, 0.03, root)


def cellar_shelf():
    c = C2()
    root = pivot('LabShelf', (0, 0, 0))
    W, H, D = 1.5, 2.0, 0.4
    for x in (-W / 2, W / 2):
        rbox('側板', c['lab_wood'], (x, 0, H / 2), (0.07, D, H), root, bevel=0.02)
    rbox('背板', mat('背板', '#5a3c29', 0.9), (0, D / 2 - 0.02, H / 2), (W, 0.04, H), root, bevel=0.01)
    random.seed(13)
    for k, z in enumerate((0.05, 0.6, 1.15, 1.7)):
        rbox(f'層板{k}', c['lab_wood'], (0, 0, z), (W, D, 0.05), root, bevel=0.015)
        if k == 0:
            continue
        x = -W / 2 + 0.15
        while x < W / 2 - 0.15:
            r = random.uniform(0.06, 0.1)
            h = random.uniform(0.15, 0.32)
            m = random.choice([c['jar'], c['ooze'], c['green'], c['jar']])
            lathe('罐', m, [(0, 0), (r, 0), (r, h), (r * 0.6, h + 0.03), (0, h + 0.03)], root, loc=(x + r, random.uniform(-0.05, 0.05), z + 0.025), seg=16)
            lathe('蓋', c['cork'], [(0, h + 0.02), (r * 0.62, h + 0.02), (r * 0.62, h + 0.06), (0, h + 0.06)], root, loc=(x + r, 0, z + 0.025), seg=12)
            x += 2 * r + random.uniform(0.04, 0.1)
    # something floating in the big jar on the bottom shelf
    lathe('大罐', c['jar'], [(0, 0), (0.22, 0), (0.22, 0.42), (0.15, 0.47), (0, 0.47)], root, loc=(-0.35, 0, 0.075), seg=24)
    blob('罐中眼', mat('眼白', '#f4eee2', 0.4), (-0.35, -0.2, 0.3), (0.07, 0.04, 0.07), root, seg=14)
    blob('罐中瞳', c['ink'], (-0.35, -0.235, 0.3), (0.035, 0.015, 0.035), root, seg=10)
    rbox('書', c['leather'], (0.35, 0, 0.32), (0.12, 0.3, 0.45), root, bevel=0.02)
    rbox('書2', c['purple'], (0.49, 0, 0.3), (0.1, 0.3, 0.4), root, rot=(0, 0.25, 0), bevel=0.02)


# ---------- processed goods ----------

def milk():
    c = C2()
    root = pivot('Milk', (0, 0, 0))
    lathe('牛奶瓶', c['milk'], [(0, 0), (0.07, 0), (0.075, 0.02), (0.075, 0.15), (0.045, 0.21), (0.04, 0.24), (0, 0.24)], root, seg=24)
    lathe('瓶蓋', c['cap'], [(0, 0.235), (0.045, 0.235), (0.045, 0.26), (0, 0.265)], root, seg=18)
    blob('牛斑', c['ink'], (0.04, -0.06, 0.1), (0.025, 0.01, 0.02), root, rot=(0, 0, 0.6), seg=10)
    blob('牛斑2', c['ink'], (-0.03, -0.067, 0.07), (0.018, 0.008, 0.015), root, rot=(0, 0, -0.4), seg=10)


def cheese():
    c = C2()
    root = pivot('Cheese', (0, 0, 0))
    # wheel with a wedge cut out
    seg, R, H = 40, 0.18, 0.13
    bm = bmesh.new()
    cut = 0.9
    angs = [cut / 2 + (2 * math.pi - cut) * i / seg for i in range(seg + 1)]
    top = [bm.verts.new((R * math.cos(a), R * math.sin(a), H)) for a in angs]
    bot = [bm.verts.new((R * math.cos(a), R * math.sin(a), 0)) for a in angs]
    ct, cb = bm.verts.new((0, 0, H)), bm.verts.new((0, 0, 0))
    for i in range(seg):
        bm.faces.new((bot[i], bot[i + 1], top[i + 1], top[i]))
        bm.faces.new((ct, top[i], top[i + 1]))
        bm.faces.new((cb, bot[i + 1], bot[i]))
    bm.faces.new((cb, bot[0], top[0], ct))
    bm.faces.new((cb, ct, top[-1], bot[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    from lib import _new_obj, _finish
    o = _finish(_new_obj('起司輪', bm), '起司輪', c['cheese'], root, (0, 0, 0), (0, 0, -math.pi / 2))
    for p in o.data.polygons:
        p.use_smooth = False
    torus('起司邊', c['cheese_rind'], (0, 0, H), R - 0.01, 0.012, root)
    for i, (x, y, z) in enumerate([(0.0, -0.06, 0.06), (0.05, -0.09, 0.03), (-0.04, -0.1, 0.09)]):
        blob(f'孔{i}', c['cheese_rind'], (x, y - 0.025, z), (0.018, 0.01, 0.018), root, seg=10)


def yarn():
    c = C2()
    root = pivot('Yarn', (0, 0, 0))
    blob('毛線球', c['yarn'], (0, 0, 0.12), (0.12, 0.12, 0.12), root, seg=28)
    for i in range(6):
        torus(f'線{i}', c['yarn_dk'], (0, 0, 0.12), 0.121, 0.005, root, rot=(i * 0.5, i * 0.9, 0))
    beam('棒針1', c['wood_lt'], (-0.2, 0, 0.05), (0.15, 0, 0.28), 0.015, 0.015, root)
    beam('棒針2', c['wood_lt'], (-0.15, 0.05, 0.28), (0.2, 0.05, 0.06), 0.015, 0.015, root)
    blob('線尾', c['yarn_dk'], (0.1, -0.1, 0.008), (0.08, 0.01, 0.008), root, rot=(0, 0, 0.6), seg=10)


# ---------- automation ----------

def egg_collector():
    c = C2()
    root = pivot('EggCollector', (0, 0, 0))
    rbox('機身', c['teal'], (0, 0, 0.55), (0.7, 0.6, 0.7), root, bevel=0.1)
    for x in (-0.25, 0.25):
        for y in (-0.2, 0.2):
            rbox('腳', c['iron'], (x, y, 0.1), (0.08, 0.08, 0.2), root, bevel=0.02)
    lathe('漏斗', c['teal_dk'], [(0.1, 0.0), (0.3, 0.22), (0.27, 0.22), (0.08, 0.02)], root, loc=(0, 0, 0.88), seg=24, cap=False)
    # chute to a basket
    a, b = Vector((0.33, 0, 0.45)), Vector((0.95, 0, 0.18))
    p = pivot('滑道', (a + b) / 2, root)
    p.rotation_euler = (0, -math.atan2(b.z - a.z, b.x - a.x), 0)
    rbox('滑道底', c['wood_lt'], (0, 0, 0), ((b - a).length, 0.22, 0.03), p, bevel=0.01)
    for s in (1, -1):
        rbox('滑道邊', c['wood'], (0, s * 0.11, 0.04), ((b - a).length, 0.03, 0.08), p, bevel=0.01)
    lathe('籃子', c['wood_lt'], [(0, 0), (0.18, 0), (0.24, 0.16), (0.21, 0.16), (0.15, 0.02), (0, 0.02)], root, loc=(1.1, 0, 0), seg=20, cap=False)
    torus('籃把', c['wood'], (1.1, 0, 0.16), 0.2, 0.015, root, rot=(math.pi / 2, 0, 0))
    for i, (x, y) in enumerate([(1.05, -0.05), (1.15, 0.06), (1.12, -0.08)]):
        blob(f'蛋{i}', c['egg'], (x, y, 0.08 + 0.02 * i), (0.05, 0.05, 0.065), root, seg=14)
    # dial & spinning gear on the front
    blob('錶盤', c['cream'], (-0.15, -0.31, 0.62), (0.1, 0.02, 0.1), root, seg=18)
    rbox('指針', c['ink'], (-0.15, -0.33, 0.65), (0.012, 0.01, 0.07), root, bevel=0.003)
    gear = pivot('Gear', (0.18, -0.31, 0.45), root)
    lathe('齒輪', c['gold'], [(0, -0.02), (0.08, -0.02), (0.08, 0.02), (0, 0.02)], gear, rot=(math.pi / 2, 0, 0), seg=16)
    for k in range(8):
        a = 2 * math.pi * k / 8
        rbox(f'齒{k}', c['gold'], (0.095 * math.cos(a), 0, 0.095 * math.sin(a)), (0.035, 0.04, 0.035), gear, rot=(0, -a, 0), bevel=0.008)
    blob('燈', emissive('綠燈', '#9af08f', 2.0), (0, -0.2, 0.93), (0.04, 0.04, 0.04), root, seg=10)
    bake({'idle': (60, {gear: lambda t: dict(rot=(0, 2 * math.pi * t, 0))})})


def sprinkler():
    c = C2()
    root = pivot('Sprinkler', (0, 0, 0))
    lathe('底座', c['iron'], [(0, 0), (0.12, 0), (0.1, 0.05), (0, 0.06)], root, seg=20)
    capsule('立管', c['teal_dk'], (0, 0, 0.04), 0.025, 0.5, root, seg=12)
    head = pivot('Head', (0, 0, 0.6), root)
    blob('噴頭', c['teal'], (0, 0, 0), (0.06, 0.06, 0.045), head, seg=16)
    sprays = []
    for s in (1, -1):
        beam('噴臂', c['teal_dk'], (0, 0, 0), (s * 0.16, 0, 0.03), 0.03, 0.03, head)
        for k in range(4):
            r = 0.25 + 0.17 * k
            blob(f'水滴{s}{k}', c['water'], (s * r, 0, 0.12 - 0.05 * k * k * 0.6), (0.03, 0.03, 0.035), head, seg=10)
    bake({'idle': (60, {head: lambda t: dict(rot=(0, 0, 2 * math.pi * t))})})


MODELS = dict(pig_pen=pig_pen, sheep_pen=sheep_pen, cow_shed=cow_shed, workshop=workshop, market_stall=market_stall,
              cellar_cauldron=cellar_cauldron, cellar_table=cellar_table, cellar_shelf=cellar_shelf,
              item_milk=milk, item_cheese=cheese, item_yarn=yarn, egg_collector=egg_collector, sprinkler=sprinkler)

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    out = args[0]
    for n in (args[1:] or list(MODELS)):
        reset()
        MODELS[n]()
        export(os.path.join(out, f'farm_{n}.glb'))
        print('BUILT', n)
