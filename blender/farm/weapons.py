# Weapons (from farm tools). Origin = hand grip, shaft along +Z (Godot +Y), front toward -Y (Godot +Z).
# Player auto-loads res://assets/farm/farm_tool_<id>.glb
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from gear import G


def pitchfork():
    c = G()
    root = pivot('Pitchfork', (0, 0, 0))
    capsule('柄', c['wood'], (0, 0, -0.32), 0.03, 1.15, root, seg=14)
    capsule('柄尾', c['wood_dk'], (0, 0, -0.34), 0.036, 0.04, root, seg=14)
    lathe('鐵箍', c['iron'], [(0.0, 0.0), (0.042, 0.0), (0.042, 0.1), (0.0, 0.1)], root, loc=(0, 0, 0.86), seg=18)
    # curved crossbar + 3 tines
    rbox('叉座', c['iron'], (0, 0, 0.99), (0.3, 0.06, 0.06), root, bevel=0.025)
    for x in (-0.13, 0.0, 0.13):
        capsule('叉齒', c['blade'], (x, 0, 0.98), 0.02, 0.26, root, seg=10, rz=0.02)
        cone('齒尖', c['blade'], (x, 0, 1.28), 0.02, 0.004, 0.06, root, seg=10)


def spray_gun():
    c = G()
    root = pivot('SprayGun', (0, 0, 0))
    # pistol grip (origin) with the body above and the nozzle forward
    rbox('握把', c['teal_dk'], (0, 0.02, 0.0), (0.07, 0.09, 0.2), root, rot=(-0.25, 0, 0), bevel=0.03)
    rbox('槍身', c['teal'], (0, -0.06, 0.15), (0.11, 0.34, 0.12), root, bevel=0.05)
    rbox('扳機護圈', c['iron'], (0, -0.08, 0.06), (0.03, 0.1, 0.012), root, bevel=0.005)
    rbox('扳機', c['iron'], (0, -0.06, 0.08), (0.025, 0.02, 0.06), root, rot=(0.3, 0, 0), bevel=0.008)
    a, b = Vector((0, -0.22, 0.15)), Vector((0, -0.42, 0.15))
    p = pivot('槍管', (a + b) / 2, root)
    p.rotation_euler = (math.pi / 2, 0, 0)
    cone('管', c['teal_dk'], (0, 0, -0.1), 0.035, 0.025, 0.2, p, seg=16)
    lathe('噴嘴', c['gold'], [(0.0, 0.0), (0.03, 0.0), (0.045, 0.05), (0.0, 0.05)], p, loc=(0, 0, 0.1), seg=16)
    # glass tank with glowing purifier on top
    lathe('液罐', c['cyan'], [(0, 0), (0.06, 0), (0.065, 0.02), (0.065, 0.16), (0.04, 0.19), (0, 0.19)], root, loc=(0, 0.0, 0.21), seg=20)
    torus('罐箍', c['gold'], (0, 0.0, 0.25), 0.067, 0.01, root)
    torus('罐箍2', c['gold'], (0, 0.0, 0.34), 0.067, 0.01, root)
    lathe('罐蓋', c['cork'], [(0, 0.39), (0.035, 0.39), (0.035, 0.43), (0, 0.43)], root, seg=14)
    # pump handle at the back
    rbox('打氣桿', c['iron'], (0, 0.15, 0.17), (0.02, 0.12, 0.02), root, bevel=0.006)
    capsule('打氣把', c['wood_lt'], (0, 0.21, 0.14), 0.025, 0.04, root, seg=12)
    # bell-flower emblem on both sides
    for s in (1, -1):
        blob('鈴花徽', c['petal'], (s * 0.058, -0.08, 0.15), (0.005, 0.025, 0.03), root, seg=12)
        blob('葉徽', c['leaf'], (s * 0.058, -0.03, 0.14), (0.004, 0.02, 0.012), root, rot=(0.6, 0, 0), seg=10)


def shock_baton():
    c = G()
    root = pivot('ShockBaton', (0, 0, 0))
    # a scrap-built rod: old pipe, taped grip, coil and prongs fed by a vial of the recipe
    capsule('握把', mat('膠帶', '#3e3a40', 0.9), (0, 0, -0.18), 0.04, 0.26, root, seg=14)
    for i in range(5):
        torus(f'膠帶{i}', mat('膠帶邊', '#56505a', 0.9), (0, 0, -0.12 + 0.07 * i), 0.042, 0.008, root)
    capsule('管身', c['iron'], (0, 0, 0.12), 0.03, 0.42, root, seg=14)
    lathe('護手', c['iron'], [(0, 0.12), (0.075, 0.12), (0.075, 0.15), (0, 0.15)], root, seg=18)
    # recipe vial strapped to the side
    lathe('藥瓶', c['ooze'], [(0, 0), (0.028, 0), (0.028, 0.14), (0.015, 0.16), (0, 0.16)], root, loc=(0.06, 0, 0.2), seg=14)
    for z in (0.23, 0.32):
        torus('綁帶', c['rope'], (0.045, 0, z), 0.045, 0.008, root, scale=(1, 0.8, 1))
    # coil and prongs
    for i in range(9):
        torus(f'線圈{i}', c['gold'], (0, 0, 0.55 + 0.022 * i), 0.042, 0.009, root)
    lathe('頂座', c['iron'], [(0, 0.75), (0.05, 0.75), (0.05, 0.79), (0, 0.79)], root, seg=16)
    sparks = []
    for s in (1, -1):
        beam('電極', c['blade'], (s * 0.025, 0, 0.78), (s * 0.06, 0, 0.92), 0.02, 0.02, root)
        blob('電極頭', c['ooze'], (s * 0.062, 0, 0.93), (0.022, 0.022, 0.022), root, seg=12)
    sp = pivot('Spark', (0, 0, 0.93), root)
    for i, (x, z, r) in enumerate([(-0.03, 0.01, 0.02), (0.0, -0.01, 0.025), (0.03, 0.015, 0.018)]):
        blob(f'電光{i}', emissive('電光', '#e0a8ff', 5.0), (x, 0, z), (r, r * 0.6, r), sp, seg=10)
    sparks.append(sp)
    bake({'idle': (30, {sp: lambda t: dict(scale=(0.6 + 0.6 * abs(sin(t, 3)), 1, 0.6 + 0.6 * abs(sin(t, 5, 0.3))), rot=(0, 0.5 * sin(t, 7), 0))})})


MODELS = dict(tool_pitchfork=pitchfork, tool_spray_gun=spray_gun, tool_shock_baton=shock_baton)

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    out = args[0]
    for n in (args[1:] or list(MODELS)):
        reset()
        MODELS[n]()
        export(os.path.join(out, f'farm_{n}.glb'))
        print('BUILT', n)
