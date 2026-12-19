# usage: python sheet.py out.png yaw glb1 glb2 ...  -> renders each glb at 400px into /tmp/farm/sheet/<name>.png
import bpy, sys, math, mathutils, os
args = sys.argv[1:]
yaw = float(args[0]); glbs = args[1:]
os.makedirs('/tmp/farm/sheet', exist_ok=True)
for glb in glbs:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb)
    objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    mn = mathutils.Vector((1e9,) * 3); mx = -mn
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ mathutils.Vector(c)
            mn = mathutils.Vector(map(min, mn, w)); mx = mathutils.Vector(map(max, mx, w))
    ctr = (mn + mx) / 2; size = (mx - mn).length
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 20; sc.cycles.device = 'CPU'
    sc.render.resolution_x = sc.render.resolution_y = 400
    world = bpy.data.worlds.new('w'); sc.world = world; world.use_nodes = True
    world.node_tree.nodes['Background'].inputs[0].default_value = (0.8, 0.86, 0.92, 1); world.node_tree.nodes['Background'].inputs[1].default_value = 0.9
    bpy.ops.mesh.primitive_plane_add(size=50, location=(0, 0, mn.z))
    pm = bpy.data.materials.new('g'); pm.use_nodes = True; pm.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (0.55, 0.7, 0.42, 1)
    bpy.context.object.data.materials.append(pm)
    sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sun.data.energy = 3.5; sun.rotation_euler = (0.7, 0.2, 0.8); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.lens = 50
    r = size * float(os.environ.get('DIST', '1.75')); a = math.radians(yaw)
    cam.location = ctr + mathutils.Vector((r * math.sin(a), -r * math.cos(a), size * 0.55))
    cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = '/tmp/farm/sheet/' + os.path.basename(glb).replace('.glb', '.png')
    bpy.ops.render.render(write_still=True)
