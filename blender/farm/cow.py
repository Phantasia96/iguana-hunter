# Rig the existing chibi cow: split its single mesh into parts, hang them on joints, add idle/walk.
# usage: blender -b -P cow.py -- <in chibi_cow.glb> <out.glb>
import sys, os, bpy, bmesh
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from quad import quad_anims

src, out = sys.argv[-2], sys.argv[-1]
reset()
bpy.ops.import_scene.gltf(filepath=src)
cow = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
me = cow.data

# joints in world space (Blender axes, cow faces -Y)
J = {
    'Body': Vector((0, 0.25, 0.5)),
    'Head': Vector((0, -0.3, 1.0)),
    'EarL': Vector((0.48, -0.28, 1.6)), 'EarR': Vector((-0.48, -0.28, 1.6)),
    'Tail': Vector((0, 0.84, 1.08)),
    'Leg1': Vector((0.24, -0.08, 0.53)), 'Leg2': Vector((-0.24, -0.08, 0.53)),
    'Leg3': Vector((0.24, 0.62, 0.53)), 'Leg4': Vector((-0.24, 0.62, 0.53)),
}


def classify(c, s):
    x, y, z = c
    if max(s) <= 0.055 and y < -0.83 and 1.55 < z < 1.68:
        return 'Hi'  # eye highlights
    if z < 0.56 and abs(x) >= 0.12 and s.z < 0.6:
        return ('Leg1' if x > 0 else 'Leg2') if y < 0.3 else ('Leg3' if x > 0 else 'Leg4')
    if y > 0.78 and s.x < 0.15:
        return 'Tail'
    if abs(x) > 0.55 and 1.35 < z < 1.85:
        return 'EarL' if x > 0 else 'EarR'
    if 0.85 < z < 1.12 and 0.5 < s.x < 0.8 and s.y <= 0.2 and s.z <= 0.12:
        return 'Head'  # collar ring rides with the head
    if y < -0.55 and z > 0.7:
        return 'Head'  # bell, muzzle underside
    if z >= 1.12 or (z >= 0.9 and y < -0.25):
        return 'Head'
    return 'Body'


bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
group = {}
seen = set()
for v in bm.verts:
    if v.index in seen:
        continue
    stack, comp = [v], []
    seen.add(v.index)
    while stack:
        a = stack.pop(); comp.append(a)
        for e in a.link_edges:
            b = e.other_vert(a)
            if b.index not in seen:
                seen.add(b.index); stack.append(b)
    mn = Vector([min(p.co[i] for p in comp) for i in range(3)])
    mx = Vector([max(p.co[i] for p in comp) for i in range(3)])
    g = classify((mn + mx) / 2, mx - mn)
    for p in comp:
        group[p.index] = g
bm.free()

root = pivot('Cow', (0, 0, 0))
piv = {}
parents = {'Body': 'Cow', 'Head': 'Body', 'EarL': 'Head', 'EarR': 'Head', 'Tail': 'Body',
           'Leg1': 'Cow', 'Leg2': 'Cow', 'Leg3': 'Cow', 'Leg4': 'Cow'}
world = {'Cow': Vector((0, 0, 0))}
world.update(J)
for n in ['Body', 'Head', 'EarL', 'EarR', 'Tail', 'Leg1', 'Leg2', 'Leg3', 'Leg4']:
    par = root if parents[n] == 'Cow' else piv[parents[n]]
    piv[n] = pivot(n, J[n] - world[parents[n]], par)

counts = {}
for n in piv:
    o = cow.copy(); o.data = me.copy(); o.name = o.data.name = n + '_mesh'
    bpy.context.scene.collection.objects.link(o)
    b = bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table()
    import corrupt
    keep = {n, 'Hi'} if n == 'Head' and corrupt.level() == 0 else {n}
    kill = [v for v in b.verts if group[v.index] not in keep]
    counts[n] = len(b.verts) - len(kill)
    bmesh.ops.delete(b, geom=kill, context='VERTS')
    b.to_mesh(o.data); b.free()
    o.data.transform(Matrix.Translation(-J[n]))
    o.parent = piv[n]
    o.location = (0, 0, 0)
bpy.data.objects.remove(cow)
print('PARTS', counts)

legs = [piv[f'Leg{i}'] for i in range(1, 5)]
an = quad_anims(piv['Body'], piv['Head'], piv['Tail'], legs,
                ears=[(piv['EarL'], 1), (piv['EarR'], -1)], tail_axis=2, swing=0.5, step=0.05)
# the tail hangs down, so wag it sideways around the forward axis
an['idle'][1][piv['Tail']] = lambda t: dict(rot=(0, 0.3 * sin(t, 2), 0))
an['walk'][1][piv['Tail']] = lambda t: dict(rot=(0.1 * sin(t, 2), 0.35 * sin(t, 2), 0))
import corrupt
an = corrupt.apply(corrupt.level(), dict(head=piv['Head'], eyes=[(0.25, -0.5, 0.6), (-0.25, -0.5, 0.6)], eye_r=0.08,
                   third=(0, -0.5, 0.86), mouth=(0, -0.69, 0.14), mouth_w=0.16, body=piv['Body'],
                   body_c=(0, 0.02, 0.3), body_r=(0.37, 0.5, 0.31), s=1.1, r4=1.7), an)
bake(an)
export(out)
