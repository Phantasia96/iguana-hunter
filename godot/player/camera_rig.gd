# Over-the-shoulder follow camera. Mouse turns it, wheel zooms, a SpringArm3D stops it clipping walls.
class_name PlayerCameraRig
extends Node3D

@export var mouse_sensitivity := 0.0025
@export var invert_y := false
@export var pitch_min_deg := -65.0
@export var pitch_max_deg := 25.0
@export var distance := 4.8
@export var distance_min := 2.0
@export var distance_max := 8.0
@export var height := 1.55  ## look-at height above the player's feet
@export var follow_sharpness := 14.0

var yaw := 0.0
var pitch := deg_to_rad(-18.0)
var input_enabled := true

@onready var _pitch: Node3D = $Pitch
@onready var _arm: SpringArm3D = $Pitch/SpringArm3D
@onready var camera: Camera3D = $Pitch/SpringArm3D/Camera3D
@onready var _body: CollisionObject3D = get_parent() as CollisionObject3D


func _ready() -> void:
	top_level = true
	if _body:
		_arm.add_excluded_object(_body.get_rid())
		global_position = _body.global_position + Vector3.UP * height
	_apply()


func is_mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if not is_mouse_captured() and event.button_index == MOUSE_BUTTON_LEFT and input_enabled:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()  # this click only grabs the mouse
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance - 0.4, distance_min)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance + 0.4, distance_max)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and is_mouse_captured() and input_enabled:
		yaw -= event.relative.x * mouse_sensitivity
		pitch -= event.relative.y * mouse_sensitivity * (-1.0 if invert_y else 1.0)
		pitch = clampf(pitch, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func _process(delta: float) -> void:
	if _body:
		var want := _body.global_position + Vector3.UP * height
		global_position = global_position.lerp(want, 1.0 - exp(-follow_sharpness * delta))
	_apply()


func _apply() -> void:
	rotation = Vector3(0, yaw, 0)
	_pitch.rotation = Vector3(pitch, 0, 0)
	_arm.spring_length = lerpf(_arm.spring_length, distance, 0.2)
