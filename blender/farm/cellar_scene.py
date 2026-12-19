# Dark cellar preview: low camera, under-lighting. usage: python cellar_scene.py boss.glb out.png
import bpy, sys, math, mathutils
boss, out = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def place(path, loc, rz=0.0, s=1.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    for o in bpy.data.objects:
        if o not in before and o.parent is None:
            o.location = loc; o.rotation_euler = (0, 0, math.radians(rz)); o.scale = (s, s, s)
def m(col, rough=0.9):
    mm = bpy.data.materials.new(str(col)); mm.use_nodes = True
    b = mm.node_tree.nodes['Principled BSDF']; b.inputs[0].default_value = (*col, 1); b.inputs['Roughness'].default_value = rough
    return mm
place(boss, (0, 6, 0))
place('/tmp/farm/out/cow.glb', (-3.0, 0.5, 0), 150, 0.9)
place('/tmp/farm/props/farm_barrel.glb', (-6.5, 4, 0), 0, 1.4)
place('/tmp/farm/props/farm_crate.glb', (6.8, 3.5, 0), 20, 1.6)
place('/tmp/farm/props/farm_crate.glb', (7.4, 5.2, 0), -10, 1.4)
bpy.ops.mesh.primitive_plane_add(size=80); bpy.context.object.data.materials.append(m((0.05, 0.04, 0.045), 0.6))
for loc, sz in [((0, 15, 5), (40, 1, 12)), ((-12, 5, 5), (1, 30, 12)), ((12, 5, 5), (1, 30, 12))]:
    bpy.ops.mesh.primitive_cube_add(location=loc); o = bpy.context.object; o.scale = (sz[0] / 2, sz[1] / 2, sz[2] / 2)
    o.data.materials.append(m((0.06, 0.05, 0.055)))
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.004, 0.003, 0.005, 1)
def light(loc, col, e, size=0.5, kind='POINT'):
    L = bpy.data.objects.new('l', bpy.data.lights.new('l', kind)); L.data.energy = e; L.data.color = col
    L.data.shadow_soft_size = size; L.location = loc; sc.collection.objects.link(L); return L
light((0, 0.5, 0.1), (1.0, 0.2, 0.12), 1300, 1.5)
light((2, -4, 7), (0.55, 0.4, 0.75), 900, 3.0)     # red glow from below, in front
light((-3, 12, 9), (0.35, 0.45, 1.0), 2500, 2.0)      # cold rim from behind
light((-3.0, -1.0, 1.2), (1.0, 0.7, 0.4), 60, 0.2)    # tiny warm light on the cow
import os
if os.environ.get('CLOSE'):
    bpy.context.view_layer.update()
    light(bpy.data.objects['Head'].matrix_world.translation + mathutils.Vector((0.5, -3.0, 0.2)), (0.75, 0.8, 1.0), 300, 0.5)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.location = (1.2, -8.5, 0.7); cam.data.lens = 22
if os.environ.get('CLOSE'):
    bpy.context.view_layer.update()
    hp = bpy.data.objects['Head'].matrix_world.translation + mathutils.Vector((0, 0, 1.0))
    print('HEAD', hp)
    cam.location = hp + mathutils.Vector((1.8, -7.5, -1.6)); cam.data.lens = 45
    d = hp - cam.location
else:
    d = mathutils.Vector((0, 5, 3.6)) - cam.location
cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.samples = 64; sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - High Contrast'
sc.render.resolution_x, sc.render.resolution_y = 1280, 720
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
