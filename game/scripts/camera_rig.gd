extends Node3D
## Smooth third-person orbit camera. Drag to look, eases back level on its own,
## and pulls in when terrain gets between you and the view.

var target := Vector3.ZERO
var yaw := 0.0
var pitch := 0.30
var dist := 10.0

var cam: Camera3D
const BASE_FOV := 62.0   # ART-DIRECTION pillar 9 asks for a lower FOV, and 56.0 was built, framed and
                         # priced (docs/POLISH-REPORT.md row 2: tighter composition, draw medians 145 ->
                         # 133, no session cost) but then reverted: at 56 the day frame's own gate falls to
                         # glow_k 0.99 (floor 1.00), because `check_frame` samples a frame-relative box and
                         # a narrower FOV moves that box to a lower, creamier slice of the dome. The only
                         # honest levers left were the noon horizon glow (the historic washout) or an
                         # overlay (measured at 12-33 points of frame rate), so the framing gain waits for
                         # the gate question to be settled. `--fov 56` reproduces the experiment on any build.
var _yaw_s := 0.0
var _pitch_s := 0.30
var _idle := 99.0
var _reduced := false


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = BASE_FOV
	cam.current = true
	add_child(cam)
	_yaw_s = yaw
	_pitch_s = pitch


var _hold := false


func set_reduced_motion(on: bool) -> void:
	_reduced = on


func hold() -> void:
	## Pin the view: a dev check that aims the camera at the moon must not have the idle
	## auto-level drift it back to the calm gameplay angle a few seconds later.
	_hold = true


func drag(dx: float, dy: float) -> void:
	# 0.0055 rad/px was a 180 degree turn in 571 px of drag on a 2944 px panel - about a fifth
	# of the screen's width. On a tablet that is a whip, and a cozy game spends more time looking
	# at things than dodging them, so the turn is roughly halved: 180 degrees for about a third
	# of the screen width, with pitch eased a little less than yaw so framing a landmark at the
	# top of a hill stays easier than spinning on the spot.
	yaw -= dx * 0.0032
	pitch = clampf(pitch + dy * 0.0034, -0.90, 1.10)
	_idle = 0.0


## Aim the rig at a world direction. Used by the night-sky check so the moon is reliably in
## frame, and useful for any future "look over there" hint.
func face_dir(d: Vector3) -> void:
	## Aim the rig so the camera looks along world direction d.
	## _process places the camera at anchor + rot*(0, dist*sin(max(pitch,0.06)) + 1.2,
	## dist*cos(max(pitch,0.06))) and aims it at anchor + (0, -pitch*(dist+3), 0), so the
	## elevation the camera actually gets is atan((lift - 1.72) / (dist*cos(0.06))).
	## Inverting that exact expression is what puts a distant object (the moon) in the
	## middle of the frame; a rough version left it about 20 degrees off.
	yaw = atan2(d.x, d.z) + PI
	var el := asin(clampf(d.y, -1.0, 1.0))
	var rise := dist * cos(0.06) * tan(el) + 1.2 + dist * sin(0.06)
	pitch = clampf(-rise / (dist + 3.0), -0.90, 1.10)
	_idle = 0.0


func get_yaw() -> float:
	return _yaw_s


func _process(delta: float) -> void:
	_idle = 0.0 if _hold else _idle + delta
	# Reduced motion leaves the camera exactly where the player left it. The slow drift
	# back is gentle, but it is still the view moving on its own.
	if _idle > 6.0 and not _reduced:
		pitch = lerpf(pitch, 0.40, 0.25 * delta)   # drift back to a calm angle
	_yaw_s = lerp_angle(_yaw_s, yaw, 10.0 * delta)
	_pitch_s = lerpf(_pitch_s, pitch, 10.0 * delta)

	# Looking up is allowed, but the camera body itself never goes under the ground: a
	# negative pitch raises what the camera aims at instead of dropping the camera below
	# the player, so you can watch the moon without the view clipping through the hill.
	var pos_pitch := maxf(_pitch_s, 0.06)
	var lift := maxf(0.0, -_pitch_s) * (dist + 3.0)
	var rot := Basis(Vector3.UP, _yaw_s)
	var offset := rot * Vector3(0.0, dist * sin(pos_pitch) + 1.2, dist * cos(pos_pitch))
	var anchor := target + Vector3(0.0, 1.5, 0.0)
	var want := anchor + offset
	var focus := anchor + Vector3(0.0, lift, 0.0)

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