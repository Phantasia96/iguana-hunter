"""dread_chicken.py 的預覽：--preview <輸出.png> <動作:時間:有毛或光溜溜:角度> ..."""
import math

import bpy
from mathutils import Vector

GAP = 0.62


def run(mod, arm, obs, args):
    out, shots = args[0], args[1:]
    sc = bpy.context.scene
    for n in ("Feathers", "Naked", "Common", "Flock"):
        obs[n].hide_render = True
    # 有毛的部分染上顏色（遊戲裡是 shader 做的）
    main, dark, hack = [mod.srgb(*c) for c in ((0.95, 0.92, 0.85), (0.72, 0.64, 0.54), (0.98, 0.93, 0.8))]
    dg = bpy.context.evaluated_depsgraph_get
    anims = {a[0]: a[1] for a in mod.ANIMS}
    for i, spec in enumerate(shots):
        name, t, kind, yaw = spec.split(":")
        mod.apply_pose(arm, anims[name](float(t)) if name in anims else {})
        bpy.context.view_layer.update()
        for part in {"f": ("Feathers", "Common"), "n": ("Naked", "Common"), "k": ("Flock",)}[kind]:
            me = bpy.data.meshes.new_from_object(obs[part].evaluated_get(dg()), preserve_all_data_layers=True, depsgraph=dg())
            for d in me.color_attributes["Color"].data:
                r, g, b, a = d.color
                if a > 0.5:
                    c = [(m + (q - m) * g) for m, q in zip(main, dark)]
                    c = [(m + (q - m) * b) * r for m, q in zip(c, hack)]
                    d.color = (*c, 1)
            ob = bpy.data.objects.new("s%d" % i, me)
            ob.location = ((i - (len(shots) - 1) / 2) * GAP, 0, 0)
            ob.rotation_euler = (0, 0, math.radians(float(yaw)))
            sc.collection.objects.link(ob)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 20
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = min(480 * len(shots), 1900), min(520, int(1900 / len(shots) * 1.08))
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.68, 0.85, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.2
    sun.data.color = (1, 0.9, 0.75)
    sun.data.angle = 0.1
    sun.rotation_euler = (0.75, 0.35, math.pi + 0.5)
    sc.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=20)
    gm = bpy.data.materials.new("g")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (0.25, 0.3, 0.12, 1)
    bpy.context.object.data.materials.append(gm)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = GAP * len(shots) if len(shots) > 1 else 0.85
    ctr = Vector((0, 0, 0.36))
    cam.location = ctr + Vector((0, 5, 1.0))
    cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
