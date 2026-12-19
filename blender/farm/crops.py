# Crops (原料): carrot, pasture grass, corn, purification herb; plots; harvested items.
# usage: blender -b -P crops.py -- <out_dir> [name ...]
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from lib import *


def C(evil=False):
    if evil:
        return dict(leaf=mat('腐葉', '#6e6a78', 0.7), leaf2=mat('腐葉暗', '#55505e', 0.7), orange=mat('腐紅蘿蔔', '#8a5a5a', 0.5),
                    straw=mat('腐草', '#5b5466', 0.8), tip=mat('腐穗', '#8a2a33', 0.6), stalk=mat('腐莖', '#6b6a74', 0.7),
                    kernel=mat('牙粒', '#e8e0cc', 0.4), cob=mat('腐玉米芯', '#5a1f2a', 0.5), husk=mat('腐苞葉', '#7a7468', 0.7),
                    vein=mat('紋路', '#4a1830', 0.5), eye=mat('眼黑', '#2a1f1c', 0.25), red=emissive('紅瞳', '#ff3b30', 3.0))
    return dict(leaf=mat('葉綠', '#7cc35f', 0.8), leaf2=mat('葉深綠', '#5fa84c', 0.8), orange=mat('紅蘿蔔', '#f08a3c', 0.6),
                straw=mat('牧草', '#9ccf62', 0.85), tip=mat('草穗', '#e6c565', 0.8), stalk=mat('玉米莖', '#8cc268', 0.8),
                kernel=mat('玉米粒', '#f6cf4a', 0.5), cob=mat('玉米芯', '#f1c040', 0.5), husk=mat('苞葉', '#b8d67a', 0.75),
                herb=mat('白鈴草葉', '#8fd0a8', 0.7), petal=emissive('白鈴花', '#f4fbff', 0.6), core=mat('花蕊', '#fff2a8', 0.5),
                ribbon=mat('緞帶', '#b98ac2', 0.6))


SOIL = lambda: mat('泥土', '#8a5f42', 0.95)


def mound(root, r=0.16):
    blob('土堆', SOIL(), (0, 0, 0.0), (r, r, r * 0.45), root, seg=16)


def leaf(parent, m, base, d, L, w, name='葉'):
    """A soft leaf: ellipsoid of length L pointing along direction d from base."""
    p = pivot(name, base, parent)
    p.rotation_euler = Vector(d).normalized().to_track_quat('Z', 'Y').to_euler()
    blob('片', m, (0, 0, L / 2), (w, w * 0.35, L / 2), p, seg=12)
    return p


def tuft(parent, m, m2, n, L, w, spread=0.6, z=0.0, seed=1):
    random.seed(seed)
    for i in range(n):
        a = 2 * math.pi * i / n + random.uniform(-0.2, 0.2)
        s = spread * random.uniform(0.7, 1.1)
        leaf(parent, m if i % 2 else m2, (0, 0, z), (math.cos(a) * s, math.sin(a) * s, 1), L * random.uniform(0.8, 1.1), w)


# ---------- plots ----------

def plot(kind='dry'):
    root = pivot('Plot', (0, 0, 0))
    col = {'dry': '#8a5f42', 'wet': '#5e3f2c', 'corrupt': '#4a3040'}[kind]
    m = mat('田土' + kind, col, 0.95 if kind != 'wet' else 0.55)
    rbox('田', m, (0, 0, 0.08), (1.2, 1.2, 0.16), root, bevel=0.06)
    for i in range(3):
        rbox(f'田溝{i}', mat('田溝' + kind, '#6b4632' if kind == 'dry' else ('#4a3022' if kind == 'wet' else '#33202c'), 0.95),
             (0, -0.4 + 0.4 * i, 0.162), (1.05, 0.06, 0.01), root, bevel=0.004)
    if kind == 'corrupt':
        random.seed(2)
        for i in range(8):
            rbox(f'紋路{i}', mat('紋路', '#7a1f3a', 0.5), (random.uniform(-0.45, 0.45), random.uniform(-0.45, 0.45), 0.163),
                 (random.uniform(0.15, 0.4), 0.02, 0.008), root, rot=(0, 0, random.uniform(0, 3.14)), bevel=0.004)


# ---------- carrot ----------

def carrot_top(parent, c, z, evil=False):
    blob('紅蘿蔔頭', c['orange'], (0, 0, z), (0.07, 0.07, 0.06), parent, seg=16)
    if evil:
        blob('眼', c['eye'], (0, -0.06, z + 0.01), (0.025, 0.012, 0.03), parent, seg=10)
        blob('紅瞳', c['red'], (0, -0.072, z + 0.01), (0.009, 0.005, 0.011), parent, seg=8)
        for i in range(3):
            rbox(f'紋路{i}', c['vein'], (0.05 * math.cos(i * 2.1), 0.05 * math.sin(i * 2.1), z + 0.01), (0.005, 0.005, 0.06), parent,
                 rot=(0, 0.3, i * 2.1), bevel=0.002)


def carrot(stage, evil=False):
    c = C(evil)
    root = pivot('Carrot', (0, 0, 0))
    mound(root)
    if stage == 1:
        blob('種子洞', mat('洞', '#5a3c2a'), (0, 0, 0.065), (0.03, 0.03, 0.01), root, seg=10)
        return
    n, L, w = {2: (2, 0.12, 0.03), 3: (5, 0.25, 0.045), 4: (7, 0.36, 0.055)}[stage]
    tuft(root, c['leaf'], c['leaf2'], n, L, w, spread=0.5, z=0.05)
    if stage == 4:
        carrot_top(root, c, 0.06, evil)


def carrot_item():
    c = C()
    root = pivot('CarrotItem', (0, 0, 0))
    p = pivot('紅蘿蔔', (0, 0, 0.08), root)
    p.rotation_euler = (0, math.pi / 2, 0.3)
    lathe('身', c['orange'], [(0.0, -0.32)] + [(0.085 * math.sin(math.pi / 2 * i / 10) ** 0.6, -0.32 + 0.38 * i / 10) for i in range(1, 11)] + [(0.07, 0.08), (0.0, 0.1)], p, seg=20)
    for i in range(4):
        torus(f'紋{i}', mat('紅蘿蔔紋', '#d9722e', 0.6), (0, 0, -0.2 + 0.08 * i), 0.055 + 0.008 * i, 0.006, p)
    tuft(p, c['leaf'], c['leaf2'], 5, 0.22, 0.04, spread=0.35, z=0.08)


# ---------- pasture grass ----------

def grass(stage, evil=False):
    c = C(evil)
    root = pivot('Pasture', (0, 0, 0))
    mound(root, 0.2)
    if stage == 1:
        for i in range(4):
            leaf(root, c['straw'], (0.06 * math.cos(i * 1.6), 0.06 * math.sin(i * 1.6), 0.07), (0, 0, 1), 0.05, 0.012)
        return
    H = {2: 0.2, 3: 0.4, 4: 0.6}[stage]
    random.seed(stage)
    for i in range(14):
        a = 2 * math.pi * i / 14
        r = random.uniform(0.0, 0.12)
        d = (math.cos(a) * 0.25 + random.uniform(-0.1, 0.1), math.sin(a) * 0.25, 1)
        p = leaf(root, c['straw'], (r * math.cos(a), r * math.sin(a), 0.05), d, H * random.uniform(0.8, 1.15), 0.02)
        if stage == 4 and i % 2 == 0:
            blob('穗', c['tip'], (0, 0, H * 1.02), (0.025, 0.02, 0.07), p, seg=10)
    if evil:
        for i in range(5):  # thin red veins creeping up
            leaf(root, c['tip'], (0.05 * math.cos(i), 0.05 * math.sin(i), 0.05), (math.cos(i) * 0.4, math.sin(i) * 0.4, 1), H * 0.7, 0.008)


def hay_item():
    c = C()
    root = pivot('HayBundle', (0, 0, 0))
    p = pivot('乾草束', (0, 0, 0.1), root)
    p.rotation_euler = (0, math.pi / 2, 0)
    random.seed(4)
    hay = mat('乾草', '#e8c768', 0.95)
    for i in range(22):
        a, r = random.uniform(0, 6.28), random.uniform(0, 0.08)
        capsule(f'草{i}', hay, (r * math.cos(a), r * math.sin(a), -0.25), 0.015, 0.47, p, rot=(random.uniform(-0.08, 0.08), random.uniform(-0.08, 0.08), 0), seg=6)
    torus('繩', mat('麻繩', '#b5864a', 0.8), (0, 0, 0.0), 0.1, 0.018, p)


# ---------- corn ----------

def cob(parent, c, loc, rot, s=1.0, evil=False, open_husk=0.6):
    p = pivot('玉米', loc, parent)
    p.rotation_euler = rot
    p.scale = (s, s, s)
    blob('芯', c['cob'], (0, 0, 0.13), (0.055, 0.055, 0.14), p, seg=16)
    # kernels (teeth when corrupted)
    for row in range(7):
        for k in range(8):
            a = 2 * math.pi * k / 8 + row * 0.39
            z = 0.04 + row * 0.03
            rr = 0.055 * math.sqrt(max(0.1, 1 - ((z - 0.13) / 0.14) ** 2))
            if evil:
                cone(f'牙{row}{k}', c['kernel'], (rr * math.cos(a), rr * math.sin(a), z), 0.011, 0.0, 0.03, p,
                     rot=(math.pi / 2, 0, a + math.pi / 2), seg=6)
            else:
                blob(f'粒{row}{k}', c['kernel'], (rr * math.cos(a), rr * math.sin(a), z), (0.014, 0.014, 0.013), p, seg=8)
    for k in range(3):
        a = 2 * math.pi * k / 3
        hp = pivot(f'苞葉{k}', (0, 0, 0.0), p)
        hp.rotation_euler = (0, 0, a)
        h2 = pivot('葉', (0.05, 0, 0.0), hp)
        h2.rotation_euler = (0, open_husk * 0.5, 0)
        blob('苞', c['husk'], (0.01, 0, 0.13), (0.03, 0.05, 0.15), h2, seg=12)
    return p


def corn(stage, evil=False):
    c = C(evil)
    root = pivot('Corn', (0, 0, 0))
    mound(root)
    if stage == 1:
        leaf(root, c['leaf'], (0, 0, 0.06), (0.2, 0, 1), 0.1, 0.02)
        leaf(root, c['leaf2'], (0, 0, 0.06), (-0.2, 0.1, 1), 0.08, 0.02)
        return
    H = {2: 0.35, 3: 0.9, 4: 1.3}[stage]
    capsule('莖', c['stalk'], (0, 0, 0.02), 0.055 if stage > 2 else 0.035, H, root, seg=12)
    nl = {2: 2, 3: 5, 4: 7}[stage]
    for i in range(nl):
        z = 0.1 + (H - 0.1) * i / max(1, nl)
        a = i * 2.4
        leaf(root, c['leaf'] if i % 2 else c['leaf2'], (0, 0, z), (math.cos(a) * 1.2, math.sin(a) * 1.2, 0.35), 0.3 + 0.2 * (stage > 2), 0.075)
    if stage == 4:
        for k in range(5):
            leaf(root, c['tip'] if not evil else c['tip'], (0, 0, H + 0.05), (math.cos(k * 1.26) * 0.4, math.sin(k * 1.26) * 0.4, 1), 0.15, 0.01)
        cob(root, c, (0.06, 0, H * 0.55), (0, 0.5, 0), 1.3, evil)
        cob(root, c, (-0.06, 0.02, H * 0.38), (0, -0.55, 0.4), 1.15, evil)


def corn_item():
    c = C()
    root = pivot('CornItem', (0, 0, 0))
    cob(root, c, (0, -0.13, 0.06), (math.pi / 2, 0, 0.3), 1.2, open_husk=0.35)


# ---------- 白鈴草 bell herb (purification) ----------

def bell(parent, c, loc, s=1.0, name='鈴'):
    b = pivot(name, loc, parent)
    b.scale = (s, s, s)
    lathe('花', c['petal'], [(0.0, 0.0), (0.012, 0.0), (0.03, -0.02), (0.04, -0.05), (0.048, -0.07), (0.04, -0.075), (0.0, -0.06)], b, seg=16, cap=False)
    for k in range(5):  # scalloped rim
        a = 2 * math.pi * k / 5
        blob(f'緣{k}', c['petal'], (0.045 * math.cos(a), 0.045 * math.sin(a), -0.072), (0.014, 0.014, 0.01), b, seg=8)
    blob('蕊', c['core'], (0, 0, -0.065), (0.012, 0.012, 0.014), b, seg=8)
    return b


def sprig(parent, c, base, rz, L=0.3, nb=4, s=1.0, name='花枝'):
    q = pivot(name, base, parent)
    q.rotation_euler = (0, 0, rz)
    prev = q
    for j in range(5):  # arching stem
        seg = pivot(f'莖{j}', (0, 0, 0) if j == 0 else (0, 0, L / 5), prev)
        seg.rotation_euler = (0, 0.18 if j else 0.0, 0)
        capsule('莖', c['herb'], (0, 0, 0), 0.009, L / 5, seg, seg=6)
        if j >= 5 - nb:
            hp = pivot('鈴柄', (0, 0, L / 10), seg)
            hp.rotation_euler = (0, 1.4, 0)
            bell(hp, c, (0, 0, 0.03), s)
        prev = seg
    return q


# ---------- purification herb ----------

def herb(stage):
    c = C()
    root = pivot('Herb', (0, 0, 0))
    mound(root)
    if stage == 1:
        leaf(root, c['herb'], (0, 0, 0.06), (0.3, 0, 1), 0.06, 0.02)
        leaf(root, c['herb'], (0, 0, 0.06), (-0.3, 0, 1), 0.06, 0.02)
        return
    n = {2: 4, 3: 6, 4: 7}[stage]
    for i in range(n):  # round soft leaves in a rosette
        a = 2 * math.pi * i / n
        p = pivot(f'葉{i}', (0, 0, 0.06), root)
        p.rotation_euler = (0, 0, a)
        blob('葉', c['herb'], (0.09, 0, 0.03), (0.08, 0.06, 0.02), p, rot=(0, -0.35, 0), seg=14)
    if stage == 3:
        capsule('花莖', c['herb'], (0, 0, 0.06), 0.01, 0.14, root, seg=8)
        for k in range(3):
            blob(f'花苞{k}', c['petal'], (0.02 * math.cos(k * 2.1), 0.02 * math.sin(k * 2.1), 0.2 + 0.03 * k), (0.018, 0.018, 0.025), root, seg=10)
    if stage == 4:
        sps = [sprig(root, c, (0, 0, 0.06), a, 0.45, 3, 0.55, f'花枝{i}') for i, a in enumerate((0.3, 2.4, 4.4))]
        bake({'sway': (90, {sp: (lambda ph: lambda t: dict(rot=(0.06 * sin(t, 1, ph), 0.05 * sin(t, 1, ph + 0.25), 0)))(i * 0.3) for i, sp in enumerate(sps)})})


def herb_item():
    c = C()
    root = pivot('HerbBundle', (0, 0, 0))
    p = pivot('草藥束', (0, 0, 0.05), root)
    p.rotation_euler = (0, math.pi / 2 - 0.2, 0)
    for i in range(3):
        sp = sprig(p, c, (0, 0, -0.15), (i - 1) * 0.5, 0.36, 3, 0.5, f'花枝{i}')
        sp.rotation_euler = ((i - 1) * 0.15, 0, (i - 1) * 0.5 + 1.57)
    torus('緞帶', c['ribbon'], (0, 0, -0.02), 0.035, 0.012, p)


MODELS = {}
for s in (1, 2, 3, 4):
    MODELS[f'crop_carrot_s{s}'] = (lambda s=s: carrot(s))
    MODELS[f'crop_grass_s{s}'] = (lambda s=s: grass(s))
    MODELS[f'crop_corn_s{s}'] = (lambda s=s: corn(s))
    MODELS[f'crop_bellherb_s{s}'] = (lambda s=s: herb(s))
MODELS.update(crop_carrot_corrupt=lambda: carrot(4, True), crop_grass_corrupt=lambda: grass(4, True), crop_corn_corrupt=lambda: corn(4, True),
              item_carrot=carrot_item, item_hay=hay_item, item_corn=corn_item, item_bellherb=herb_item,
              plot=lambda: plot('dry'), plot_wet=lambda: plot('wet'), plot_corrupt=lambda: plot('corrupt'))

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    out = args[0]
    for n in (args[1:] or list(MODELS)):
        reset()
        MODELS[n]()
        export(os.path.join(out, f'farm_{n}.glb'))
        print('BUILT', n)
