# Renders the hand-tool models (assets/farm/farm_tool_*.glb) into backpack icons
# (assets/farm/icons/tool_<id>.png, 128×128, transparent, brown outline like FarmIcons).
#   godot --path . res://tools/render_tool_icons.tscn
# Needs a real renderer (not --headless). Re-run after changing a tool model.
extends Node

const TOOLS := ["hoe", "watering_can", "seeds", "feed", "pitchfork", "spray_gun", "shock_baton"]
const OUT := "res://assets/farm/icons/"
const PX := 128
const OUTLINE := Color(0.42, 0.28, 0.2)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for t in TOOLS:
		var path := "res://assets/farm/farm_tool_%s.glb" % t
		if ResourceLoader.exists(path):
			var img := await _render(load(path))
			img.save_png(ProjectSettings.globalize_path(OUT + "tool_%s.png" % t))
			print("ICON ", t)
	get_tree().quit()


func _render(scene: PackedScene) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(PX * 2, PX * 2)  # render at 2× and shrink for smooth edges
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 0.97, 0.92)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var holder := Node3D.new()
	vp.add_child(holder)
	var m: Node3D = scene.instantiate()
	holder.add_child(m)
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation("idle"):
		ap.play("idle")
		ap.seek(0.0, true)
		ap.pause()
	# Lean the tool diagonally (head top-right) and turn it a little so it reads as 3D.
	holder.rotation = Vector3(0, deg_to_rad(-30), deg_to_rad(-40))
	await get_tree().process_frame
	var box := _bounds(holder)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var c := box.get_center()
	cam.size = maxf(box.size.x, box.size.y) * 1.12
	cam.position = c + Vector3(0, 0, 10)
	cam.near = 0.1
	cam.far = 30
	vp.add_child(cam)
	cam.current = true
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
	return _outline(img, 3)


func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


# Soft brown outline around the opaque pixels, matching the drawn product icons.
func _outline(img: Image, r: int) -> Image:
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var best := 0.0
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if dx * dx + dy * dy > r * r:
						continue
					var xx := x + dx
					var yy := y + dy
					if xx >= 0 and yy >= 0 and xx < w and yy < h:
						best = maxf(best, img.get_pixel(xx, yy).a)
			if best > 0.0:
				out.set_pixel(x, y, Color(OUTLINE, best))
	out.blend_rect(img, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return out
