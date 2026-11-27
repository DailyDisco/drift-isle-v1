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
const STAMINA_STEP := 0.12     # one swim-flask find buys +12% capacity, and six of them exist
# Swimming. The snorkel is not a speed upgrade; it is the difference between crossing the lake and
# reading what lies under it, versus standing in the shallows. It costs no stamina and nothing can
# drown you here - without it the island simply refuses to let you past chest depth.
const SWIM_SPEED := 3.6        # between a wade and a walk, so a lake crossing stays a slow read
const SWIM_SURFACE := -0.18    # the chest floats here: head above, eyes able to look down
const WADE_DEPTH := 0.85       # water deeper than this over your head stops a walk cold

var ui_move := Vector2.ZERO      # from the touch joystick, camera space
var ui_jump := false
var ui_modal := false  # a panel/dialog is open: pad A is accept there, never a jump
# Phase 3 row 2 (POLISH-BRIEF: "coyote ~0.10 s; radial deadzone ~0.12 with rescale; run reachable
# without a full-edge push"). Armed with --feel; every number below is what --feeltest measures.
var feel := false
var running := false             # was a local; the feeltest reads it
var _coyote := 0.0               # seconds of grace left after leaving the floor
var cam_yaw := 0.0
var in_water := false
var walk_phase := 0.0
var moving := false
var can_climb := false
var can_glide := false
var can_swim := false          # the snorkel: without it, chest-deep water is the end of the walk
var stamina := STAMINA_MAX
var climbing := false
var gliding := false
var swimming := false
var has_lantern := false
var blocked_deep := false      # true the frame the shoreline turned you back; the UI says why
var stamina_max := STAMINA_MAX

var _jump_buffer := 0.0
var _jump_prev := false
var _run_latch := false        # M8 run_mode=toggle: one gesture latches run, the next clears it
var _stick_run_prev := false   # so the stick reaching the run threshold is a rising edge
var _prev_climb := false
var _prev_glide := false
var _prev_swim := false
var _prev_deep := false
var _deep_log_t := 0.0
var _lantern: OmniLight3D = null
var _flasks := {}
var _last_shore := Vector3.ZERO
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
	# Gear arrives once and stays. Every discovery calls this, and a restored save calls it again
	# for everything already found, so each branch is a rising edge: no double prints, and a flask
	# counted on load cannot buy its capacity twice.
	if id == "gloves" and not can_climb:
		can_climb = true
		print("PLAYER gloves=1")
	if id == "cloak" and not can_glide:
		can_glide = true
		print("PLAYER cloak=1")
	if id == "snorkel" and not can_swim:
		can_swim = true
		print("PLAYER snorkel=1")
	if id == "lantern" and not has_lantern:
		has_lantern = true
		_make_lantern()
		print("PLAYER lantern=1")
	if String(id).begins_with("stamina_") and not _flasks.has(id):
		_flasks[id] = true
		raise_stamina(STAMINA_STEP)


## A capacity upgrade, not a refill: six flasks are hidden around the island and each one makes a
## climb or a long glide possible that was not possible before.
func raise_stamina(step: float) -> void:
	stamina_max = minf(STAMINA_MAX * 1.8, stamina_max + STAMINA_MAX * step)
	stamina = clampf(stamina, 0.0, stamina_max)
	print("PLAYER flask=%d stamina_max=%d" % [_flasks.size(), int(stamina_max)])


## The lantern is one warm, short-range light, and the only one the player carries. Deliberately
## dim: this renderer is lit by the sun, and a carried sun would both cost frames and flatten the
## caves it is meant to reveal.
func _make_lantern() -> void:
	if _lantern != null:
		return
	_lantern = OmniLight3D.new()
	_lantern.name = "Lantern"
	_lantern.light_energy = 1.35
	_lantern.light_color = Color(1.0, 0.78, 0.45)
	_lantern.light_indirect_energy = 0.5
	_lantern.omni_range = 9.5
	_lantern.omni_attenuation = 1.45
	_lantern.shadow_enabled = false
	_lantern.position = Vector3(0.45, 1.45, 0.35)
	add_child(_lantern)


## Lit means carried and burning. The world decides when - night, or a cave mouth - rather than
## asking a player to fight a touch screen for a lamp switch while also trying to steer.
func set_lantern_lit(on: bool) -> void:
	if _lantern == null:
		return
	var want := on and has_lantern
	if _lantern.visible == want:
		return
	_lantern.visible = want
	print("LANTERN lit=%d" % (1 if want else 0))


func _physics_process(delta: float) -> void:
	_deep_log_t = maxf(0.0, _deep_log_t - delta)
	var grounded := is_on_floor()
	if feel:
		_coyote = 0.10 if grounded else maxf(0.0, _coyote - delta)
	if not grounded:
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0 and not climbing:
		velocity.y = -0.6

	var jump_held := (Input.is_action_pressed("jump") and not ui_modal) or ui_jump
	var jump_press := (Input.is_action_just_pressed("jump") and not ui_modal) \
		or (ui_jump and not _jump_prev)
	_jump_prev = ui_jump
	if jump_press:
		_jump_buffer = 0.15
	_jump_buffer -= delta

	var kv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var v := kv if kv.length() > 0.12 else ui_move
	if feel and kv.length() <= 0.12:
		# Radial deadzone on the stick only (the keyboard path already has its 0.12 gate above),
		# with the output rescaled so 1.0 deflection still means full speed after the cut.
		var _l := v.length()
		v = Vector2.ZERO if _l < 0.12 else v / _l * clampf((_l - 0.12) / 0.88, 0.0, 1.0)
	v = v.limit_length(1.0)
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(v.x, 0.0, v.y)
	dir = dir.limit_length(1.0)
	var pushing := dir.length() > 0.25
	var wall := pushing and Island.climbable(global_position + dir * 1.3)

	climbing = can_climb and jump_held and wall and pushing and stamina > 0.0 and not swimming
	if climbing:
		_jump_buffer = 0.0
		velocity.y = CLIMB_SPEED
		velocity.x = move_toward(velocity.x, dir.x * 1.4, 20.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * 1.4, 20.0 * delta)
	elif _jump_buffer > 0.0 and (grounded or (feel and _coyote > 0.0)):
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0

	var want_glide := can_glide and jump_held and not grounded and not climbing \
		and velocity.y < 1.5 and stamina > 0.0
	gliding = want_glide
	if gliding:
		velocity.y = maxf(velocity.y, -GLIDE_FALL)
		var fwd := dir * GLIDE_FORWARD * minf(v.length(), 1.0)
		velocity.x = move_toward(velocity.x, fwd.x, 12.0 * delta)
		velocity.z = move_toward(velocity.z, fwd.z, 12.0 * delta)

	# M8 run_mode: "hold" is the shipped rule, byte-identical (key/button held, or the stick
	# pushed past the run threshold). "toggle" makes any run gesture a latch instead: one push
	# past the same threshold runs, the next push walks again; Shift and pad X latch the same
	# way. Touch has no run key, so the stick edge is its press. This is the hold/toggle run
	# option for one-thumb or low-grip players.
	var stick_over := v.length() > (0.75 if feel else 0.92)
	if String(SaveService.setting("run_mode")) == "toggle":
		if (Input.is_action_just_pressed("run") and not ui_modal) \
				or (stick_over and not _stick_run_prev):
			_run_latch = not _run_latch
			print("RUNTOGGLE latched=%d" % (1 if _run_latch else 0))
		running = (_run_latch or Input.is_action_pressed("run")) and stamina > 1.0
	else:
		running = (Input.is_action_pressed("run") or stick_over) and stamina > 1.0
	_stick_run_prev = stick_over
	if gliding:
		stamina = maxf(0.0, stamina - STAMINA_GLIDE * delta)
	elif climbing:
		stamina = maxf(0.0, stamina - STAMINA_CLIMB * delta)
	elif grounded and running and pushing:
		stamina = maxf(0.0, stamina - STAMINA_RUN * delta)
	else:
		stamina = minf(stamina_max, stamina + (STAMINA_IDLE if not pushing else STAMINA_REGEN) * delta)

	# Which of the three water states this is. Depth comes from the height field rather than a
	# trigger volume, so any channel dug anywhere obeys the same rule as the lake: wade, or - with
	# the snorkel - swim, or, without it, be turned back at the edge with a reason.
	var deep := Island.depth(global_position.x, global_position.z) > WADE_DEPTH
	swimming = deep and can_swim
	if deep and not can_swim:
		blocked_deep = true
		velocity = Vector3.ZERO
		global_position = _last_shore
	else:
		blocked_deep = false
		if swimming:
			# Buoyancy: the chest seeks the float line instead of sinking through it.
			velocity.y = clampf((SWIM_SURFACE - global_position.y) * 5.0, -3.0, 3.0)
		else:
			_last_shore = global_position

	var speed := (RUN_SPEED if running else SPEED) * (WADE_SCALE if in_water and not swimming else 1.0)
	if gliding:
		speed = GLIDE_FORWARD
	if swimming:
		speed = SWIM_SPEED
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
	if swimming and not _prev_swim:
		print("TRAVERSE swim stam=%d at=%s" % [int(stamina), str(global_position)])
	if blocked_deep and not _prev_deep and _deep_log_t <= 0.0:
		# A player leaning on the stick flips this state every other frame, so the log line is
		# rate-limited: one per second is a signal, sixty per second is a flood that pushes the
		# device evidence out of the logcat ring.
		_deep_log_t = 1.0
		print("TRAVERSE deep-block at=%s" % str(global_position))
	_prev_deep = blocked_deep
	_prev_climb = climbing
	_prev_glide = gliding
	_prev_swim = swimming