# Close over-the-shoulder follow camera. Mouse turns it, wheel zooms, a SpringArm3D stops it clipping walls.
#
# Mood hooks for other systems:
#   set_tension(t)   0 = normal farm day, 1 = night / cellar / boss: lower, closer, narrower view.
#   focus(seconds)   short push-in, e.g. while petting or feeding an animal (the player calls it on E).
class_name PlayerCameraRig
extends Node3D

@export var mouse_sensitivity := 0.0025
@export var invert_y := false
@export var pitch_min_deg := -65.0
@export var pitch_max_deg := 25.0
@export var distance := 3.0  ## player's chosen distance (mouse wheel)
@export var distance_min := 1.6
@export var distance_max := 6.0
@export var height := 1.5  ## look-at height above the player's feet
@export var shoulder := 0.45  ## sideways offset to the right, for an over-the-shoulder view
@export var fov := 60.0
@export var follow_sharpness := 14.0
@export_group("First person")
@export var eye_height := 1.42
@export var first_person_fov := 70.0
@export_group("Tension (night / cellar / boss)")
@export var tense_distance_mult := 0.85
@export var tense_height_drop := 0.25
@export var tense_fov := 55.0
@export_group("Focus (interacting)")
@export var focus_distance_mult := 0.7

var yaw := 0.0
var pitch := deg_to_rad(-14.0)
var input_enabled := true
var first_person := false
var tension := 0.0  ## target value set by set_tension(); _tension_now eases toward it
var _tension_now := 0.0
var _focus_left := 0.0
var _focus_now := 0.0

@onready var _pitch: Node3D = $Pitch
@onready var _arm: SpringArm3D = $Pitch/SpringArm3D
@onready var camera: Camera3D = $Pitch/SpringArm3D/Camera3D
@onready var _body: CollisionObject3D = get_parent() as CollisionObject3D


func _ready() -> void:
	top_level = true
	if _body:
		_arm.add_excluded_object(_body.get_rid())
		global_position = _body.global_position + Vector3.UP * height
	_arm.spring_length = distance
	_apply(1.0)


func is_mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func set_first_person(on: bool) -> void:
	first_person = on
	var lo := -80.0 if on else pitch_min_deg
	var hi := 80.0 if on else pitch_max_deg
	pitch = clampf(pitch, deg_to_rad(lo), deg_to_rad(hi))
	if _body:  # snap, so the camera never sweeps through the head
		global_position = _body.global_position + Vector3.UP * (eye_height if on else height)
	_arm.spring_length = 0.0 if on else distance


## 0 = normal, 1 = full tension. Eases over about a second.
func set_tension(t: float) -> void:
	tension = clampf(t, 0.0, 1.0)


## Push the camera in for a moment (seconds).
func focus(seconds := 1.2) -> void:
	_focus_left = maxf(_focus_left, seconds)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if not is_mouse_captured() and event.button_index == MOUSE_BUTTON_LEFT and input_enabled:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()  # this click only grabs the mouse
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance - 0.3, distance_min)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance + 0.3, distance_max)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and is_mouse_captured() and input_enabled:
		yaw -= event.relative.x * mouse_sensitivity
		pitch -= event.relative.y * mouse_sensitivity * (-1.0 if invert_y else 1.0)
		var lo := -80.0 if first_person else pitch_min_deg
		var hi := 80.0 if first_person else pitch_max_deg
		pitch = clampf(pitch, deg_to_rad(lo), deg_to_rad(hi))


func _process(delta: float) -> void:
	_focus_left = maxf(_focus_left - delta, 0.0)
	_focus_now = move_toward(_focus_now, 1.0 if _focus_left > 0.0 else 0.0, delta * 2.5)
	_tension_now = move_toward(_tension_now, tension, delta)
	var h := eye_height if first_person else height - tense_height_drop * _ease(_tension_now)
	if _body:
		var want := _body.global_position + Vector3.UP * h
		var sharp := 40.0 if first_person else follow_sharpness
		global_position = global_position.lerp(want, 1.0 - exp(-sharp * delta))
	_apply(1.0 - exp(-8.0 * delta))


func _apply(k: float) -> void:
	rotation = Vector3(0, yaw, 0)
	_pitch.rotation = Vector3(pitch, 0, 0)
	var t := _ease(_tension_now)
	var f := _ease(_focus_now)
	if first_person:
		_arm.position.x = 0.0
		_arm.spring_length = 0.0
		camera.fov = lerpf(camera.fov, lerpf(first_person_fov, first_person_fov - 6.0, t), k)
		return
	var d := distance * lerpf(1.0, tense_distance_mult, t) * lerpf(1.0, focus_distance_mult, f)
	_arm.position.x = shoulder * lerpf(1.0, 0.6, f)  # camera looks down -Z, so +X is over the right shoulder
	_arm.spring_length = lerpf(_arm.spring_length, d, k)
	camera.fov = lerpf(camera.fov, lerpf(fov, tense_fov, t), k)


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)
