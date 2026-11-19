extends CharacterBody3D
## The cozy explorer. Walk / run / jump from the start; cliff climbing and gliding arrive as
## gear you find in the world. Everything is stamina-gated, never death-gated.

const SPEED := 4.6
const RUN_SPEED := 7.4
const GRAVITY := 24.0
const JUMP_VELOCITY := 8.2
const WADE_SCALE := 0.45
const STAMINA_MAX := 100.0
const STAMINA_REGEN := 17.0
const STAMINA_IDLE := 24.0
const STAMINA_RUN := 13.0
const STAMINA_CLIMB := 19.0
const STAMINA_GLIDE := 11.0
const STAMINA_TO_START := 10.0
const CLIMB_SPEED := 2.8
const GLIDE_FALL := 2.3
const GLIDE_FORWARD := 8.4

var ui_move := Vector2.ZERO      # from the touch joystick, camera space
var ui_jump := false
var cam_yaw := 0.0
var in_water := false
var walk_phase := 0.0
var moving := false
var can_climb := false
var can_glide := false
var stamina := STAMINA_MAX
var climbing := false
var gliding := false

var _jump_buffer := 0.0
var _jump_prev := false
var _prev_climb := false
var _prev_glide := false
var _pivot: Node3D
var _cape: MeshInstance3D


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
	# The kite cloak: folded against the back, opens into a wing while gliding.
	_cape = Art.mesh_node(Art.box(1.5, 0.04, 0.9), Art.mat(Color(0.78, 0.30, 0.26)),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.25, -0.62)), _pivot, false)
	_cape.visible = false
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.95
	col.shape = shape
	col.position = Vector3(0, 0.98, 0)
	add_child(col)


func grant(id: String) -> void:
	if id == "gloves":
		can_climb = true
	if id == "cloak":
		can_glide = true


func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()
	if not grounded:
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0 and not climbing:
		velocity.y = -0.6

	var jump_held := Input.is_action_pressed("jump") or ui_jump
	var jump_press := Input.is_action_just_pressed("jump") or (ui_jump and not _jump_prev)
	_jump_prev = ui_jump
	if jump_press:
		_jump_buffer = 0.15
	_jump_buffer -= delta

	var kv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var v := kv if kv.length() > 0.12 else ui_move
	v = v.limit_length(1.0)
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(v.x, 0.0, v.y)
	dir = dir.limit_length(1.0)
	var pushing := dir.length() > 0.25
	var wall := pushing and Island.climbable(global_position + dir * 1.3)

	climbing = can_climb and jump_held and wall and pushing and stamina > 0.0
	if climbing:
		_jump_buffer = 0.0
		velocity.y = CLIMB_SPEED
		velocity.x = move_toward(velocity.x, dir.x * 1.4, 20.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * 1.4, 20.0 * delta)
	elif _jump_buffer > 0.0 and grounded:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0

	var want_glide := can_glide and jump_held and not grounded and not climbing \
		and velocity.y < 1.5 and stamina > 0.0
	gliding = want_glide
	if gliding:
		velocity.y = maxf(velocity.y, -GLIDE_FALL)
		var fwd := dir * GLIDE_FORWARD * minf(v.length(), 1.0)
		velocity.x = move_toward(velocity.x, fwd.x, 12.0 * delta)
		velocity.z = move_toward(velocity.z, fwd.z, 12.0 * delta)

	var running := (Input.is_action_pressed("run") or v.length() > 0.92) and stamina > 1.0
	if gliding:
		stamina = maxf(0.0, stamina - STAMINA_GLIDE * delta)
	elif climbing:
		stamina = maxf(0.0, stamina - STAMINA_CLIMB * delta)
	elif grounded and running and pushing:
		stamina = maxf(0.0, stamina - STAMINA_RUN * delta)
	else:
		stamina = minf(STAMINA_MAX, stamina + (STAMINA_IDLE if not pushing else STAMINA_REGEN) * delta)

	var speed := (RUN_SPEED if running else SPEED) * (WADE_SCALE if in_water else 1.0)
	if gliding:
		speed = GLIDE_FORWARD
	var target := dir * (speed * minf(v.length(), 1.0))
	if not climbing:
		velocity.x = move_toward(velocity.x, target.x, (14.0 if gliding else 55.0) * delta)
		velocity.z = move_toward(velocity.z, target.z, (14.0 if gliding else 55.0) * delta)
	move_and_slide()

	_cape.visible = gliding
	if gliding:
		_cape.scale = _cape.scale.lerp(Vector3(2.2, 1.0, 1.6), 9.0 * delta)
		_cape.rotation.x = lerpf(_cape.rotation.x, -0.5, 8.0 * delta)
	else:
		_cape.scale = _cape.scale.move_toward(Vector3.ONE, 6.0 * delta)
		_cape.rotation.x = move_toward(_cape.rotation.x, 0.0, 5.0 * delta)

	moving = dir.length() > 0.15
	if moving:
		var face := atan2(dir.x, dir.z)
		_pivot.rotation.y = lerp_angle(_pivot.rotation.y, face, 12.0 * delta)
		var rate := 8.5 if running else 6.0
		if climbing:
			rate = 4.0
		walk_phase += delta * rate * v.length()
		_pivot.position.y = absf(sin(walk_phase)) * (0.16 if climbing else 0.07)
		_pivot.rotation.z = sin(walk_phase) * (0.09 if climbing else 0.035)
	else:
		_pivot.position.y = move_toward(_pivot.position.y, 0.0, 2.0 * delta)
		_pivot.rotation.z = move_toward(_pivot.rotation.z, 0.0, 0.3 * delta)
	_report_traversal()


## Log each traversal on its rising edge, so device tests can assert on real state changes.
func _report_traversal() -> void:
	if climbing and not _prev_climb:
		print("TRAVERSE climb stam=%d at=%s" % [int(stamina), str(global_position)])
	if gliding and not _prev_glide:
		print("TRAVERSE glide stam=%d at=%s" % [int(stamina), str(global_position)])
	_prev_climb = climbing
	_prev_glide = gliding