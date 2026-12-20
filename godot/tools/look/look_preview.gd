## 畫面風格預覽：載入農場 demo，套用一種風格，拍幾張固定角度的截圖。
## godot --path . res://tools/look/look_preview.tscn -- --look <base|cozy|gloom|toon> --out <資料夾>
extends Node

var out := "/tmp/look"
var look := "base"
var demo: Node3D
var cam: Camera3D

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--look")
	if i >= 0: look = args[i + 1]
	i = args.find("--out")
	if i >= 0: out = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out)
	TranslationServer.set_locale("zh_TW")
	get_window().size = Vector2i(1280, 720)
	demo = (load("res://farm/systems/demo/farm_systems_demo.tscn") as PackedScene).instantiate()
	add_child(demo)
	await get_tree().process_frame
	cam = Camera3D.new()
	cam.fov = 60
	demo.add_child(cam)
	var st: FarmState = demo.state
	st.clock.paused = true
	if look != "base":
		var fl = Node3D.new()
		fl.set_script(load("res://tools/look/farm_look.gd"))
		fl.name = "Look"
		fl.style = look
		demo.add_child(fl)
	await get_tree().create_timer(1.0).timeout
	for s in [["day", 10.0 * 60, Vector3(-2, 3.4, 9.5), Vector3(1, 1.0, -4)],
			["dusk", 18.2 * 60, Vector3(8, 2.6, 9), Vector3(-2, 1.4, -6)],
			["night", 22.0 * 60, Vector3(-0.8, 2.5, 5.0), Vector3(7, 0.6, -4)]]:
		st.clock.minutes = s[1]
		if s[0] == "night":
			demo.player.global_position = Vector3(1.5, 0, 1.5)
			demo.player.rotation.y = deg_to_rad(-140)
		cam.position = s[2]
		cam.look_at(s[3])
		cam.make_current()
		for k in 40:
			cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, look, s[0]])
		print("SHOT ", look, " ", s[0])
	get_tree().quit()
