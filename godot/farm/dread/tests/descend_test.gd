# 測試：地窖打開後，能不能從洞口走到底下的房間、再走回地面
# godot --headless --path . -s res://farm/dread/tests/descend_test.gd
extends SceneTree

var proto
var frame := 0
var phase := 0
var lowest := 0.0


func _initialize() -> void:
	proto = load("res://farm/dread/dread_proto.tscn").instantiate()
	root.add_child(proto)


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame == 5:
		for k in 5:
			proto.buy("dig", true)
		proto.debug_pose(Vector3(10.2, 0, 1.2), PI * 0.5, 0.0)
		Input.action_press("ui_up")
	if frame > 5:
		lowest = minf(lowest, proto.player.position.y)
	if frame == 5 + 60 * 8 and phase == 0:
		print("down: pos=", proto.player.position, " near_heart=", proto._near_heart())
		phase = 1
		Input.action_release("ui_up")
		Input.action_press("ui_down")
	if frame == 5 + 60 * 18:
		print("back: pos=", proto.player.position)
		var ok_down: bool = lowest < -3.9
		var ok_up: bool = proto.player.position.y > -0.2
		print("RESULT down=", ok_down, " up=", ok_up)
		quit(0 if ok_down and ok_up else 1)
	return false
