extends CharacterBody3D
## The cozy explorer: walk / run / jump, camera-relative, no dash, wades slowly.

const SPEED := 4.6
const RUN_SPEED := 7.4
const GRAVITY := 24.0
const JUMP_VELOCITY := 8.2
const WADE_SCALE := 0.45

var ui_move := Vector2.ZERO      # from the touch joystick, camera space
var ui_jump := false
var cam_yaw := 0.0
var in_water := false
var walk_phase := 0.0
var moving := false

var _jump_buffer := 0.0
var _jump_prev := false
var _pivot: Node3D


func _ready() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	Art.mesh_node(Art.box(0.60, 0.95, 0.46), Art.mat(Color(0.93, 0.86, 0.72)),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.18, 0)), _pivot)
	Art.mesh_node(Art.box(0.18, 0.62, 0.20), Art.mat(Color(0.30, 0.34, 0.40)),
		Transform3D(Basis.IDENTITY, Vector3(-0.15, 0.36, 0)), _pivot)
	Art.mesh_node(Art.box(0.18, 0.62, 0.20), Art.mat(Color(0.30, 0.34, 0.40)),
		Transform3D(Basis.IDENTITY, Vector3(0.15, 0.36, 0)), _pivot)
	Art.mesh_node(Art.box(0.14, 0.55, 0.16), Art.mat(Color(0.93, 0.86, 0.72)),
		Transform3D(Basis.IDENTITY, Vector3(-0.37, 1.16, 0)), _pivot)
	Art.mesh_node(Art.box(0.14, 0.55, 0.16), Art.mat(Color(0.93, 0.86, 0.72)),
		Transform3D(Basis.IDENTITY, Vector3(0.37, 1.16, 0)), _pivot)
	Art.mesh_node(Art.sph(0.3), Art.mat(Color(0.87, 0.69, 0.55)),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.82, 0)), _pivot)
	Art.mesh_node(Art.box(0.5, 0.55, 0.32), Art.mat(Color(0.62, 0.35, 0.22)),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.05, -0.4)), _pivot)
	Art.mesh_node(Art.cyl(0.52, 0.52, 0.06), Art.mat(Color(0.55, 0.44, 0.26)),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.86, 0)), _pivot)
	Art.mesh_node(Art.cyl(0.26, 0.3, 0.24), Art.mat(Color(0.55, 0.44, 0.26)),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.99, 0)), _pivot)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.95
	col.shape = shape
	col.position = Vector3(0, 0.98, 0)
	add_child(col)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.6

	var jump_press := Input.is_action_just_pressed("jump") or (ui_jump and not _jump_prev)
	_jump_prev = ui_jump
	if jump_press:
		_jump_buffer = 0.15
	_jump_buffer -= delta
	if _jump_buffer > 0.0 and is_on_floor():
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0

	var kv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var v := kv if kv.length() > 0.12 else ui_move
	v = v.limit_length(1.0)
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(v.x, 0.0, v.y)
	var running := Input.is_action_pressed("run")
	var speed := (RUN_SPEED if running else SPEED) * (WADE_SCALE if in_water else 1.0)
	var target := dir * (speed * minf(v.length(), 1.0))
	velocity.x = move_toward(velocity.x, target.x, 55.0 * delta)
	velocity.z = move_toward(velocity.z, target.z, 55.0 * delta)
	move_and_slide()

	moving = dir.length() > 0.15
	if moving:
		var face := atan2(dir.x, dir.z)
		_pivot.rotation.y = lerp_angle(_pivot.rotation.y, face, 12.0 * delta)
		walk_phase += delta * (8.5 if running else 6.0) * v.length()
		_pivot.position.y = absf(sin(walk_phase)) * 0.07
		_pivot.rotation.z = sin(walk_phase) * 0.035
	else:
		_pivot.position.y = move_toward(_pivot.position.y, 0.0, 2.0 * delta)
		_pivot.rotation.z = move_toward(_pivot.rotation.z, 0.0, 0.3 * delta)