# 原型截圖：godot --path . res://farm/dread/dread_proto.tscn -- --shots <輸出資料夾>
extends Node

var p
var out := "/tmp"


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("SHOT ", name)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func face_scarecrows() -> void:
	for s in p.scarecrow_nodes:
		var to: Vector3 = p.player.global_position - s.global_position
		s.get_node("Head").rotation.y = atan2(-to.x, -to.z)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0 and args.size() > i + 1:
		out = args[i + 1]
	p = get_parent()
	await frames(2)
	if "--tools" in args:
		p.debug_pose(Vector3(0.2, 0, 5.0), 0.05, -0.45)
		for k in 4:
			await frames(20)
			await shot("tool%d" % p.tool_lv)
			p.buy("tool", true)
		get_tree().quit()
		return
	# 1. 剛開始：一個人、一盞燈、一塊田
	p.debug_pose(Vector3(1.2, 0, 6.6), 0.18, -0.22)
	p.show_note("start")
	await frames(40)
	await shot("1_start")

	# 2. 拔起來的瞬間
	p.buy("tool", true)
	p.money = 38
	for c in p.crops:
		c.grow = 1.0
		p._apply_crop_visual(c)
	p.crops[5 * 8 + 6].mutated = true
	p._apply_crop_visual(p.crops[5 * 8 + 6])
	p.debug_pose(Vector3(0.2, 0, 4.6), 0.05, -0.72)
	await frames(3)
	Engine.time_scale = 0.02
	p.swing()
	await frames(4)
	await shot("2_harvest")
	Engine.time_scale = 1.0

	# 3. 帳本
	await frames(30)
	p.money = 1480
	p.buy("fert", true)
	p.buy("scarecrow", true)
	p.debug_pose(Vector3(0.0, 0, 6.2), 0.0, -0.3)
	p.toggle_ledger()
	await frames(10)
	await shot("3_ledger")
	p.toggle_ledger()

	# 4. 中期：稻草人、變異、肥料、地窖挖到第 3 層
	for k in 3:
		p.buy("scarecrow", true)
	p.buy("tool", true)
	for k in 3:
		p.buy("fert", true)
	for k in 3:
		p.buy("dig", true)
	p.money = 48230
	for c in p.crops:
		c.grow = 1.0
		c.mutated = randf() < 0.3
		p._apply_crop_visual(c)
	p.debug_pose(Vector3(-3.0, 0, 3.6), 0.62, -0.1)
	face_scarecrows()
	await frames(40)
	await shot("4_midgame")

	# 5. 地窖打開
	p.buy("dig", true)
	p.buy("dig", true)
	p.debug_pose(Vector3(9.7, 0.2, 1.2), PI * 0.5, -0.92)
	await frames(40)
	await shot("5_cellar")

	# 6. 走到底：田的正下方
	p.debug_pose(Vector3(4.3, -4.1, 1.5), PI * 0.5, 0.16)
	p.tool_holder.visible = false
	await frames(40)
	await shot("6_room")
	p.tool_holder.visible = true

	# 7. 結尾
	p.debug_pose(Vector3(2.0, -4.1, 1.2), PI * 0.5, -0.05)
	p.start_ending()
	await frames(60)
	await shot("7_ending")
	get_tree().quit()
