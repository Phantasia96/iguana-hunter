# Shared four-legged chibi skeleton: root -> Body -> Head/Tail, Leg1..4 under root.
import math
from lib import *


def legs4(root, m_leg, m_hoof, xs, yf, yb, hip_z, r, hoof_h=0.07, hoof_m_scale=1.0):
    legs = []
    names = [('Leg1', xs, yf), ('Leg2', -xs, yf), ('Leg3', xs, yb), ('Leg4', -xs, yb)]
    for n, x, y in names:
        p = pivot(n, (x, y, hip_z), root)
        capsule('腿', m_leg, (0, 0, -hip_z + hoof_h * 0.6), r, hip_z - hoof_h - r * 0.6, p)
        capsule('蹄', m_hoof, (0, 0, -hip_z), r * 1.04 * hoof_m_scale, 0.0, p, rz=hoof_h * 0.75)
        legs.append(p)
    return legs


def quad_anims(body, head, tail, legs, ears=(), tail_axis=1, swing=0.5, step=0.05, idle_frames=72, walk_frames=28):
    l1, l2, l3, l4 = legs
    idle = {
        body: lambda t: dict(loc=(0, 0, 0.012 * sin(t, 2)), scale=(1 + 0.02 * sin(t, 2), 1, 1 + 0.02 * sin(t, 2))),
        head: lambda t: dict(rot=(0.06 * sin(t, 1), 0, 0.15 * sin(t, 1, 0.25))),
    }
    walk = {
        body: lambda t: dict(loc=(0, 0, step * abs(sin(t))), rot=(0, 0.04 * sin(t), 0)),
        head: lambda t: dict(rot=(0.07 * sin(t, 2), 0, 0.05 * sin(t))),
        l1: lambda t: dict(rot=(swing * sin(t), 0, 0)),
        l4: lambda t: dict(rot=(swing * sin(t), 0, 0)),
        l2: lambda t: dict(rot=(-swing * sin(t), 0, 0)),
        l3: lambda t: dict(rot=(-swing * sin(t), 0, 0)),
    }
    if tail is not None:
        if tail_axis == 1:
            idle[tail] = lambda t: dict(rot=(0, 0, 0.35 * sin(t, 3)))
            walk[tail] = lambda t: dict(rot=(0, 0, 0.5 * sin(t, 2)))
        else:
            idle[tail] = lambda t: dict(rot=(0, 0.35 * sin(t, 3), 0))
            walk[tail] = lambda t: dict(rot=(0, 0.5 * sin(t, 2), 0))
    for e, s in ears:
        idle[e] = (lambda s: lambda t: dict(rot=(0, s * 0.12 * max(0, sin(t, 1, 0.3)) ** 8, 0)))(s)
        walk[e] = (lambda s: lambda t: dict(rot=(0, s * 0.1 * sin(t, 2), 0)))(s)
    return {'idle': (idle_frames, idle), 'walk': (walk_frames, walk)}
