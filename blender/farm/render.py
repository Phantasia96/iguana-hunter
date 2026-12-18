# usage: python render.py model.glb out.png [yaw_deg]
import bpy, sys, math, mathutils
args=sys.argv[1:]
glb,out=args[0],args[1]
yaws=[float(x) for x in args[2:]] or [35]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
mn=mathutils.Vector((1e9,)*3); mx=-mn
for o in objs:
    for c in o.bound_box:
        w=o.matrix_world@mathutils.Vector(c)
        mn=mathutils.Vector(map(min,mn,w)); mx=mathutils.Vector(map(max,mx,w))
ctr=(mn+mx)/2; size=(mx-mn).length
sc=bpy.context.scene
sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.device='CPU'
sc.render.resolution_x=sc.render.resolution_y=480
world=bpy.data.worlds.new('w'); sc.world=world; world.use_nodes=True
world.node_tree.nodes['Background'].inputs[0].default_value=(0.75,0.85,0.95,1); world.node_tree.nodes['Background'].inputs[1].default_value=0.9
bpy.ops.mesh.primitive_plane_add(size=50,location=(0,0,mn.z))
pm=bpy.data.materials.new('g'); pm.use_nodes=True; pm.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(0.45,0.65,0.3,1)
bpy.context.object.data.materials.append(pm)
sun=bpy.data.objects.new('sun',bpy.data.lights.new('sun','SUN')); sun.data.energy=3.5; sun.rotation_euler=(0.7,0.2,0.8); sc.collection.objects.link(sun)
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
cam.data.lens=50
for i,y in enumerate(yaws):
    import os
    r=size*float(os.environ.get('DIST','1.9')); a=math.radians(y)
    # glTF +Z forward -> blender -Y ; view from front-ish
    cam.location=ctr+mathutils.Vector((r*math.sin(a),-r*math.cos(a),size*0.6))
    d=ctr-cam.location; cam.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=out.replace('.png',f'_{i}.png') if len(yaws)>1 else out
    bpy.ops.render.render(write_still=True)
