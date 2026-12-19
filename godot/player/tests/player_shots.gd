# Screenshot smoke test for the player module.
#   godot --path . res://player/tests/player_shots.tscn -- <output folder>
extends Node

var out := "/tmp"
var demo: Node3D
var pl: FarmPlayer


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("SHOT ", n)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func hold(action: String, s: float) -> void:
	Input.action_press(action)
	await wait(s)
	Input.action_release(action)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	TranslationServer.set_locale("zh_TW")
	demo = load("res://player/demo/player_demo.tscn").instantiate()
	add_child(demo)
	pl = demo.get_node("Player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(1.0)
	pl.camera_rig.yaw = 0.0
	await wait(0.5)
	await shot("p1_start")
	# walk toward the animals
	Input.action_press("move_forward")
	await wait(0.45)
	await shot("p2_walk")
	Input.action_press("run")
	await wait(0.5)
	await shot("p3_run")
	Input.action_release("run")
	Input.action_release("move_forward")
	await wait(0.6)
	print("pos ", pl.global_position, " target ", pl.target, " prompt ", pl.target_prompt)
	await shot("p4_prompt")
	pl.do_interact()
	await wait(0.6)
	await shot("p5_interact")
	pl.select_slot(4)
	await wait(0.3)
	print("tool prompt ", pl.target_tool_prompt)
	await shot("p5b_feed_prompt")
	pl.select_slot(1)
	await wait(0.5)
	pl.do_use_tool()
	await wait(0.3)
	await shot("p6_tool")
	# camera from the front to see the face, and hair styles
	await wait(0.6)
	pl.camera_rig.yaw = PI + 0.4
	pl.camera_rig.pitch = -0.15
	pl.camera_rig.distance = 2.4
	var look: PlayerLook = pl.get_node("Look")
	var styles := [["Short", "7a5440", "8fb1d9"], ["Bob", "3b2c2a", "e89a9a"], ["Ponytail", "d9a45b", "9fcf9a"], ["Buns", "8a7fc4", "f2cf7a"]]
	for i in styles.size():
		look.hair_style = styles[i][0]
		look.hair_color = Color(styles[i][1])
		look.overalls_color = Color(styles[i][2])
		await wait(0.7)
		await shot("p7_look_%d" % i)
	pl.camera_rig.yaw = PI + 0.9
	pl.camera_rig.distance = 3.2
	for t in ["hoe", "watering_can", "seeds", "feed", "pitchfork", "spray_gun", "shock_baton"]:
		pl.set_tools([t] as Array[String])
		await wait(0.4)
		await shot("p9_tool_" + t)
		if t in ["hoe", "pitchfork"]:
			pl.camera_rig.yaw = 0.3
			await wait(0.4)
			await shot("p9_tool_back_" + t)
			pl.do_use_tool()
			await wait(0.25)
			await shot("p9_tool_swing_" + t)
			await wait(0.6)
			pl.camera_rig.yaw = PI + 0.9
	pl.set_tools(["hand", "hoe", "watering_can", "seeds:carrot", "feed:hay"] as Array[String])
	pl.camera_rig.yaw = 0.0
	pl.camera_rig.pitch = deg_to_rad(-14.0)
	pl.camera_rig.distance = 3.0
	pl.set_camera_tension(1.0)
	await wait(1.6)
	await shot("p7b_tense")
	pl.set_camera_tension(0.0)
	await wait(1.4)
	pl.set_tools(["hoe"] as Array[String])
	pl.camera_rig.yaw = 0.3
	pl.camera_rig.pitch = -0.2
	pl.set_first_person(true)
	await wait(0.6)
	print("fp facing ", pl.facing())
	await shot("p7c_first_person")
	pl.do_use_tool()
	await wait(0.3)
	await shot("p7d_first_person_swing")
	await wait(0.6)
	pl.set_first_person(false)
	pl.set_tools(["hand", "hoe", "watering_can", "seeds:carrot", "feed:hay"] as Array[String])
	TranslationServer.set_locale("en")
	pl.camera_rig.yaw = 0.6
	pl.camera_rig.pitch = -0.35
	pl.camera_rig.distance = 3.0
	await wait(0.8)
	await shot("p8_english")
	get_tree().quit()
