# Compose a preview farm scene from the exported GLBs. usage: python scene.py out.png
import bpy, sys, math, random, mathutils
out = sys.argv[-1]
P = '/tmp/farm/props/farm_%s.glb'
A = '/tmp/farm/out/%s.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def place(path, loc, rz=0.0, s=1.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.parent is None:
            o.location = loc; o.rotation_euler = (0, 0, math.radians(rz)); o.scale = (s, s, s)
    return new

def mat(hexcol):
    m = bpy.data.materials.new(hexcol); m.use_nodes = True
    h = hexcol.lstrip('#'); c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    m.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (*c, 1)
    m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 1
    return m

bpy.ops.mesh.primitive_plane_add(size=200); bpy.context.object.data.materials.append(mat('#8fcf6f'))
for x, y, rx, ry, rz, col in [(-14, 26, 14, 9, 4.5, '#9fd47e'), (6, 30, 18, 10, 3.5, '#8cc96d'), (24, 24, 12, 8, 4.0, '#9fd47e'), (-30, 34, 16, 10, 5, '#93cd74')]:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, location=(x, y, 0)); o = bpy.context.object
    o.scale = (rx, ry, rz); o.data.materials.append(mat(col)); bpy.ops.object.shade_smooth()

place(P % 'barn', (7.5, 7.5, 0), -18)
place(P % 'silo', (12.6, 9.0, 0), 0)
place(P % 'windmill', (-11.5, 23, 3.6), 15, 1.1)
for x in range(-12, 7, 2):
    place(P % ('fence_gate' if x == 0 else 'fence'), (x, 4, 0))
place(P % 'fence_post', (7, 4, 0))
place(P % 'haystack', (-6.3, 3.0, 0), 5)
place(P % 'sign', (-9.0, 1.8, 0), 12, 1.2)
place(P % 'barrel', (9.6, 3.6, 0), 0)
place(P % 'crate', (11.0, 3.4, 0), -15)
place(P % 'planter', (3.6, 3.2, 0), -5)
for x, y, s in [(-16, 10, 1.3), (-9, 13, 1.1), (-3, 16, 1.0), (2, 14, 0.9), (13, 15, 1.2), (-19, 16, 1.4), (4.5, 19, 1.0)]:
    place(P % 'tree', (x, y, 0), random.uniform(0, 360), s)
for x, y, s in [(-9.5, -3.5, 1.6), (9.5, -3.2, 1.8), (-12, 3.2, 1.0), (13, 4.0, 1.0)]:
    place(P % 'bush', (x, y, 0), random.uniform(0, 360), s)
random.seed(5)
for i in range(26):
    place(P % random.choice(['grass', 'grass', 'daisy']), (random.uniform(-10, 10), random.uniform(-4, 3.5), 0), random.uniform(0, 360), random.uniform(0.9, 1.4))
place(A % 'cow', (-2.6, 0.8, 0), -20, 0.9)
place(A % 'sheep', (2.0, 1.2, 0), 25, 0.9)
place(A % 'pig', (-0.6, -1.6, 0), -5, 0.85)
place(A % 'chicken', (3.6, -1.5, 0), 35, 0.8)
place(A % 'dog', (-4.8, -1.8, 0), -35, 0.85)

w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.45, 0.68, 0.95, 1); bg.inputs[1].default_value = 1.0
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sun.data.energy = 3.2; sun.data.angle = 0.2
sun.rotation_euler = (math.radians(50), 0, math.radians(-35)); sc.collection.objects.link(sun)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.location = (0, -11, 3.2); cam.data.lens = 26
d = mathutils.Vector((0, 6, 1.6)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x, sc.render.resolution_y = 1600, 900
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
