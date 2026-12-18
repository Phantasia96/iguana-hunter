# Shared helpers for building chibi farm animals in Blender (bpy) and exporting GLB.
# Blender axes: +Z up, model faces -Y (becomes glTF +Z, same as the chibi cow).
import bpy, bmesh, math
from mathutils import Vector

FPS = 30
_mats = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
    bpy.context.scene.render.fps = FPS


def mat(name, hexcol, rough=0.75):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    h = hexcol.lstrip('#')
    srgb = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*lin, 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = 0.0
    m.diffuse_color = (*lin, 1)
    _mats[name] = m
    return m


def pivot(name, loc, parent=None):
    """Empty used as an animation joint. loc is relative to parent."""
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.1
    bpy.context.scene.collection.objects.link(e)
    e.parent = parent
    e.location = Vector(loc)
    return e


def _finish(o, name, m, parent, loc, rot):
    o.name = name
    o.data.name = name
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    o.parent = parent
    o.location = Vector(loc)
    o.rotation_euler = rot
    return o


def _new_obj(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def blob(name, m, loc, size, parent=None, rot=(0, 0, 0), seg=28, squash=None):
    """Ellipsoid with radii size=(rx, ry, rz). squash(v)->v lets callers bend the shape."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(8, seg // 2), radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if squash:
            v.co = squash(v.co)
    return _finish(_new_obj(name, bm), name, m, parent, loc, rot)


def capsule(name, m, loc, r, h, parent=None, rot=(0, 0, 0), seg=20, rz=None):
    """Vertical capsule, base of the lower hemisphere at local z=0 when loc is its bottom."""
    rz = rz or r
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(8, seg // 2), radius=1.0)
    for v in bm.verts:
        z = v.co.z * rz
        z = z + h if v.co.z > 1e-4 else z
        v.co = Vector((v.co.x * r, v.co.y * r, z + rz))
    return _finish(_new_obj(name, bm), name, m, parent, loc, rot)


def cone(name, m, loc, r1, r2, h, parent=None, rot=(0, 0, 0), seg=16):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=h)
    for v in bm.verts:
        v.co.z += h / 2
    return _finish(_new_obj(name, bm), name, m, parent, loc, rot)


def torus(name, m, loc, R, r, parent=None, rot=(0, 0, 0), scale=(1, 1, 1)):
    bm = bmesh.new()
    segs, ring = 32, 10
    verts = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        row = []
        for j in range(ring):
            b = 2 * math.pi * j / ring
            x = (R + r * math.cos(b)) * math.cos(a)
            y = (R + r * math.cos(b)) * math.sin(a)
            z = r * math.sin(b)
            row.append(bm.verts.new((x * scale[0], y * scale[1], z * scale[2])))
        verts.append(row)
    for i in range(segs):
        for j in range(ring):
            bm.faces.new((verts[i][j], verts[(i + 1) % segs][j], verts[(i + 1) % segs][(j + 1) % ring], verts[i][(j + 1) % ring]))
    return _finish(_new_obj(name, bm), name, m, parent, loc, rot)


def eye(prefix, side, loc, r, parent, black, white, tilt=0.0):
    """Glossy black dot eye with two highlights, facing -Y."""
    e = blob(f'{prefix}{side}', black, loc, (r, r * 0.5, r * 1.15), parent, rot=(0, 0, tilt), seg=20)
    hl = blob(f'{prefix}{side}光', white, (loc[0] + r * 0.35, loc[1] - r * 0.42, loc[2] + r * 0.45), (r * 0.32,) * 3, parent, seg=12)
    hl2 = blob(f'{prefix}{side}光2', white, (loc[0] - r * 0.3, loc[1] - r * 0.45, loc[2] - r * 0.4), (r * 0.15,) * 3, parent, seg=10)
    return e


# ---------- animation ----------

def bake(anims):
    """anims: {name: (frames, {obj: fn(t)->dict(loc=..., rot=..., scale=...)})}, t in [0,1).
    Each animation goes on its own NLA track so the glTF exporter writes separate clips."""
    sc = bpy.context.scene
    objs = set()
    for name, (frames, tracks) in anims.items():
        for o in tracks:
            objs.add(o)
    rest = {o: (o.location.copy(), o.rotation_euler.copy(), o.scale.copy()) for o in objs}
    for name, (frames, tracks) in anims.items():
        for o, fn in tracks.items():
            o.animation_data_create()
            act = bpy.data.actions.new(f'{name}_{o.name}')
            o.animation_data.action = act
            l0, r0, s0 = rest[o]
            for f in range(0, frames + 1, 2):
                t = (f % frames) / frames
                d = fn(t)
                o.location = l0 + Vector(d.get('loc', (0, 0, 0)))
                r = d.get('rot', (0, 0, 0))
                o.rotation_euler = (r0.x + r[0], r0.y + r[1], r0.z + r[2])
                s = d.get('scale', (1, 1, 1))
                o.scale = (s0.x * s[0], s0.y * s[1], s0.z * s[2])
                for p in ('location', 'rotation_euler', 'scale'):
                    o.keyframe_insert(p, frame=f + 1)
            tr = o.animation_data.nla_tracks.new()
            tr.name = name
            st = tr.strips.new(name, 1, act)
            o.animation_data.action = None
            o.location, o.rotation_euler, o.scale = l0, r0, s0
    sc.frame_start, sc.frame_end = 1, max(f for f, _ in anims.values()) + 1


def export(path):
    bpy.ops.export_scene.gltf(
        filepath=path, export_format='GLB', export_apply=True,
        export_animations=True, export_animation_mode='NLA_TRACKS',
        export_force_sampling=True, export_optimize_animation_size=True,
        export_yup=True)


def sin(t, k=1, ph=0.0):
    return math.sin(2 * math.pi * (k * t + ph))


# ---------- props helpers ----------

def rbox(name, m, loc, size, parent=None, rot=(0, 0, 0), bevel=0.05, segs=3):
    """Rounded box centred at loc with full size=(sx, sy, sz)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    b = min(bevel, min(size) * 0.49)
    if b > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=segs, affect='EDGES', profile=0.5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _finish(_new_obj(name, bm), name, m, parent, loc, rot)


def beam(name, m, a, b, w, t, parent=None, bevel=0.03, roll_y=False):
    """Rounded bar from point a to point b in the XZ plane (y taken from a). w along Y, t thickness."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    ang = math.atan2(d.z, d.x)
    return rbox(name, m, (a + b) / 2, (L, w, t), parent, rot=(0, -ang, 0), bevel=bevel)


def lathe(name, m, prof, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), seg=32, cap=True):
    """Surface of revolution around Z. prof = [(r, z), ...] from bottom to top."""
    bm = bmesh.new()
    rings = []
    for r, z in prof:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)])
    for k in range(len(rings) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    if cap:
        if prof[0][0] > 1e-4:
            bm.faces.new(list(reversed(rings[0])))
        if prof[-1][0] > 1e-4:
            bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _finish(_new_obj(name, bm), name, m, parent, loc, rot)


def prism(name, m, pts, depth, parent=None, loc=(0, 0, 0), smooth=False):
    """Extrude a convex-or-not XZ polygon pts along Y (centred)."""
    bm = bmesh.new()
    f = [bm.verts.new((x, -depth / 2, z)) for x, z in pts]
    b = [bm.verts.new((x, depth / 2, z)) for x, z in pts]
    bm.faces.new(f)
    bm.faces.new(list(reversed(b)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((f[i], f[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _finish(_new_obj(name, bm), name, m, parent, loc, (0, 0, 0))
    if not smooth:
        for p in o.data.polygons:
            p.use_smooth = False
    return o


def emissive(name, hexcol, strength=2.0):
    m = mat(name, hexcol, 0.4)
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Emission Color'].default_value = b.inputs['Base Color'].default_value
    b.inputs['Emission Strength'].default_value = strength
    return m
