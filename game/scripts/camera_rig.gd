extends Node3D
## Smooth third-person orbit camera. Drag to look, eases back level on its own,
## and pulls in when terrain gets between you and the view.

var target := Vector3.ZERO
var yaw := 0.0
var pitch := 0.30
var dist := 10.0

var cam: Camera3D
var _yaw_s := 0.0
var _pitch_s := 0.30
var _idle := 99.0


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.current = true
	add_child(cam)
	_yaw_s = yaw
	_pitch_s = pitch


func drag(dx: float, dy: float) -> void:
	yaw -= dx * 0.0055
	pitch = clampf(pitch + dy * 0.0045, 0.10, 1.10)
	_idle = 0.0


func get_yaw() -> float:
	return _yaw_s


func _process(delta: float) -> void:
	_idle += delta
	if _idle > 3.0:
		pitch = lerpf(pitch, 0.40, 0.4 * delta)   # drift back to a calm angle
	_yaw_s = lerp_angle(_yaw_s, yaw, 10.0 * delta)
	_pitch_s = lerpf(_pitch_s, pitch, 10.0 * delta)

	var rot := Basis(Vector3.UP, _yaw_s)
	var offset := rot * Vector3(0.0, dist * sin(_pitch_s) + 1.2, dist * cos(_pitch_s))
	var focus := target + Vector3(0.0, 1.5, 0.0)
	var want := focus + offset

	# Wall pullback: terrain is physics layer 2.
	var from := focus
	var to := want + Vector3(0.0, 0.3, 0.0)
	var space := get_world_3d().direct_space_state
	if space != null:
		var res := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 2))
		if not res.is_empty():
			var full: float = from.distance_to(to)
			var hit: float = from.distance_to(res.position)
			want = from + (to - from).normalized() * maxf(hit - 0.4, full * 0.25)

	cam.global_position = want
	if want.distance_squared_to(focus) > 0.01:
		cam.look_at(focus, Vector3.UP)