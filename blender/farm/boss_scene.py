import bpy, sys, math, mathutils
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def place(path, loc, rz=0.0, s=1.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    for o in bpy.data.objects:
        if o not in before and o.parent is None:
            o.location = loc; o.rotation_euler = (0, 0, math.radians(rz)); o.scale = (s, s, s)
place('/tmp/farm/mut/boss.glb', (0, 3, 0))
place('/tmp/farm/out/cow.glb', (-1.3, -2.2, 0), 160, 0.9)
bpy.ops.mesh.primitive_plane_add(size=60)
m = bpy.data.materials.new('floor'); m.use_nodes = True
m.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (0.09, 0.07, 0.08, 1)
bpy.context.object.data.materials.append(m)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.03, 0.02, 0.035, 1)
for loc, col, e in [((0, -3, 6), (1, 0.55, 0.45), 1800), ((-4, 2, 3), (0.6, 0.5, 1.0), 500)]:
    L = bpy.data.objects.new('l', bpy.data.lights.new('l', 'POINT')); L.data.energy = e; L.data.color = col
    L.location = loc; sc.collection.objects.link(L)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.location = (2.5, -9, 2.4); cam.data.lens = 30
d = mathutils.Vector((0, 1.5, 1.8)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x, sc.render.resolution_y = 1280, 720
sc.render.filepath = sys.argv[-1]
bpy.ops.render.render(write_still=True)
