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
var on_dock := false           # M9: the last physics frame's feet were on dock planks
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
# M10 pose rig: the limbs hang from ball pivots at hip, shoulder and neck so the
# explorer can breathe, swing, reach and gesture instead of bobbing as one block.
# `pose` is "auto" in play (the traversal state drives the limbs below) or a forced
# name from --pose for the seven-pose evidence set; both run through _animate, so a
# pose frame shows the shipped animation rather than a screenshot-only mannequin.
var pose := "auto"
var _anim_t := 0.0
var talk_anim := 0.0
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _head: Node3D


func _dock_floor_probe() -> bool:
	## Is a dock collider carrying these boots right now? The plank box and its boarding
	## ramp live on terrain layer 3 and sit in group "dock_deck"; a 0.7 m downward ray
	## from the boot line answers per frame. The capsule's feet are at global y + 0.005
	## (radius 0.42, height 1.95, offset 0.98), so the ray starts 0.1 m over them and
	## stops 0.6 m down: enough to catch the 0.2 m deck slab through its own top face,
	## short enough to never touch the sea floor a metre under the walkway.
	var st := get_world_3d().direct_space_state
	if st == null:
		return false
	var from := global_position + Vector3(0, 0.1, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -0.7, 0), 3, [get_rid()])
	var hit: Dictionary = st.intersect_ray(q)
	if hit.is_empty():
		return false
	var c: Object = hit.get("collider")
	return c != null and c.is_in_group("dock_deck")


func _ready() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	# M10 character pass (ART-DIRECTION pillar 7): warm peach coat, deep-teal trousers
	# and boots, a soft-coral scarf at the neck, a friendly face under a brimmed hat.
	# All colours are pillar 1 (warm cream/peach/coral over cool teal), no greys. The
	# materials go through Art.mat, which carries pillar 2's rim light, so the rim the
	# acceptance names is the same cached-material mechanism as the rest of the island.
	var skin := Art.mat(Color(0.87, 0.69, 0.55))
	var coat := Art.mat(Color(0.90, 0.66, 0.44))
	var pants := Art.mat(Color(0.20, 0.31, 0.35))
	var boot := Art.mat(Color(0.33, 0.24, 0.17))
	var coral := Art.mat(Color(0.78, 0.30, 0.26))
	var dark := Art.mat(Color(0.16, 0.13, 0.12))
	var pack := Art.mat(Color(0.62, 0.35, 0.22))
	var hat := Art.mat(Color(0.55, 0.44, 0.26))
	# Torso (unchanged size: the collision capsule and every camera framing were built
	# around it) and the scarf over its top edge, with one tail hanging behind so the
	# silhouette says "scarf" from the side and from behind too.
	Art.mesh_node(Art.box(0.60, 0.95, 0.46), coat,
		Transform3D(Basis.IDENTITY, Vector3(0, 1.18, 0)), _pivot)
	Art.mesh_node(Art.box(0.58, 0.17, 0.48), coral,
		Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0)), _pivot)
	Art.mesh_node(Art.box(0.17, 0.46, 0.07), coral,
		Transform3D(Basis.IDENTITY, Vector3(-0.15, 1.28, -0.26)), _pivot)
	# Legs from hip pivots, boots capping the shin so the feet read at gameplay distance.
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.15, 0.66, 0)
	_pivot.add_child(_leg_l)
	Art.mesh_node(Art.box(0.18, 0.62, 0.20), pants,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.31, 0)), _leg_l)
	Art.mesh_node(Art.box(0.21, 0.15, 0.30), boot,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.575, 0.04)), _leg_l)
	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.15, 0.66, 0)
	_pivot.add_child(_leg_r)
	Art.mesh_node(Art.box(0.18, 0.62, 0.20), pants,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.31, 0)), _leg_r)
	Art.mesh_node(Art.box(0.21, 0.15, 0.30), boot,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.575, 0.04)), _leg_r)
	# Arms from shoulder pivots, hands as small skin caps so a raised arm still ends in
	# something readable instead of a peach stump.
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.37, 1.44, 0)
	_pivot.add_child(_arm_l)
	Art.mesh_node(Art.box(0.14, 0.55, 0.16), coat,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.275, 0)), _arm_l)
	Art.mesh_node(Art.box(0.15, 0.12, 0.17), skin,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.60, 0)), _arm_l)
	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.37, 1.44, 0)
	_pivot.add_child(_arm_r)
	Art.mesh_node(Art.box(0.14, 0.55, 0.16), coat,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.275, 0)), _arm_r)
	Art.mesh_node(Art.box(0.15, 0.12, 0.17), skin,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.60, 0)), _arm_r)
	# Head from a neck pivot: face, brows and hat all ride the turn, so a talk gesture
	# or a look up reads in the face and not just the body. The anti-goal is explicit:
	# simple friendly eyes and brows, NOT giant anime eyes. Two short dark eyes, brows
	# tilted a touch inward for warmth, under the shipped brimmed hat.
	_head = Node3D.new()
	_head.position = Vector3(0, 1.62, 0)
	_pivot.add_child(_head)
	Art.mesh_node(Art.sph(0.3), skin, Transform3D(Basis.IDENTITY, Vector3(0, 0.20, 0)), _head)
	Art.mesh_node(Art.box(0.065, 0.10, 0.02), dark,
		Transform3D(Basis.IDENTITY, Vector3(-0.105, 0.245, 0.283)), _head)
	Art.mesh_node(Art.box(0.065, 0.10, 0.02), dark,
		Transform3D(Basis.IDENTITY, Vector3(0.105, 0.245, 0.283)), _head)
	Art.mesh_node(Art.box(0.10, 0.028, 0.02), dark,
		Transform3D(Basis(Vector3(0, 0, 1), -0.14), Vector3(-0.105, 0.315, 0.292)), _head)
	Art.mesh_node(Art.box(0.10, 0.028, 0.02), dark,
		Transform3D(Basis(Vector3(0, 0, 1), 0.14), Vector3(0.105, 0.315, 0.292)), _head)
	Art.mesh_node(Art.cyl(0.52, 0.52, 0.06), hat,
		Transform3D(Basis.IDENTITY, Vector3(0, 0.36, 0)), _head)
	Art.mesh_node(Art.cyl(0.26, 0.3, 0.24), hat,
		Transform3D(Basis.IDENTITY, Vector3(0, 0.49, 0)), _head)
	Art.mesh_node(Art.box(0.5, 0.55, 0.32), pack,
		Transform3D(Basis.IDENTITY, Vector3(0, 1.05, -0.4)), _pivot)
	# The kite cloak: folded against the back, opens into a wing while gliding.
	_cape = Art.mesh_node(Art.box(1.5, 0.04, 0.9), coral,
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
	# The dock deck is the one floor that sits over deep water on purpose (M9): the
	# height field knows nothing about planks, so the rule asks what is actually under
	# the boots. A short downward ray against the terrain layer answers it: a boot on
	# wood (or the ramp that boards it) is a dry boot, and the deep-shore bounce is
	# suspended for that frame. get_floor_collider() does not exist in this engine's
	# CharacterBody3D (probed: parse error), so the ray is the honest mechanism.
	on_dock = _dock_floor_probe()
	var deep := Island.depth(global_position.x, global_position.z) > WADE_DEPTH
	swimming = deep and can_swim and not on_dock
	if deep and not can_swim and not on_dock:
		blocked_deep = true
		velocity = Vector3.ZERO
		global_position = _last_shore
	else:
		blocked_deep = false
		if swimming:
			# Buoyancy: the chest seeks the float line instead of sinking through it.
			velocity.y = clampf((SWIM_SURFACE - global_position.y) * 5.0, -3.0, 3.0)
		elif not deep:
			# Only solid ground is a shore worth returning to. (M9: the dock deck is
			# deep-but-dry, so it must not become the bounce-back point, or falling
			# off a plank would teleport you back onto open water, forever.)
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

	_cape.visible = gliding or pose == "glide"
	if gliding or pose == "glide":
		_cape.scale = _cape.scale.lerp(Vector3(2.2, 1.0, 1.6), 9.0 * delta)
		_cape.rotation.x = lerpf(_cape.rotation.x, -0.5, 8.0 * delta)
	elif pose != "glide":
		# A forced glide frame (the M10 pose set) holds the wing open; in play the
		# cloak folds the moment glide ends.
		_cape.scale = _cape.scale.move_toward(Vector3.ONE, 6.0 * delta)
		_cape.rotation.x = move_toward(_cape.rotation.x, 0.0, 5.0 * delta)

	moving = dir.length() > 0.15
	if moving and pose == "auto":
		var face := atan2(dir.x, dir.z)
		_pivot.rotation.y = lerp_angle(_pivot.rotation.y, face, 12.0 * delta)
		var rate := 8.5 if running else 6.0
		if climbing:
			rate = 4.0
		walk_phase += delta * rate * v.length()
		_pivot.position.y = absf(sin(walk_phase)) * (0.16 if climbing else 0.07)
		_pivot.rotation.z = sin(walk_phase) * (0.09 if climbing else 0.035)
	elif pose == "auto":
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


## The seven M10 poses, procedural on the pivots built in _ready: idle breathe, walk,
## run, jump, climb, glide, talk. Auto mode reads the real traversal state, so the
## shipped animation and the --pose evidence frames run through the SAME code path (a
## forced frame cannot flatter a pose the game never shows). `talk` also fires from a
## real conversation: on_talk_pressed calls show_talk_gesture().
func _process(delta: float) -> void:
	_animate(delta)


func show_talk_gesture() -> void:
	## One raised-arm gesture, held about 1.1 s: the same arm path --pose talk forces,
	## so the dialogue code path and the evidence frame are one code path.
	talk_anim = 1.1


var _forced_pose := ""    # M12b: "sit"/"lean" from a micro-interaction, "" when at rest
var _forced_t := 0.0


func show_warm_gesture(kind: String) -> void:
	## M12b warmth: the sit and lean gestures, held about 1.6 s. They run through the
	## SAME _animate path as the seven evidence poses, so a micro-interaction animates
	## on the shipped rig rather than a screenshot-only shape. Ringing, feeding and
	## lighting ride the talk gesture's arm raise (show_talk_gesture).
	if kind == "sit" or kind == "lean":
		_forced_pose = kind
		_forced_t = 1.6


func facing_yaw() -> float:
	# The same smoothed yaw the body pivot carries (see _animate's lerp_angle): what the
	# minimap arrow should point along, walk or stand.
	return _pivot.rotation.y


## Face the rig at a world point (--pose frames pin the character to the camera).
func set_pose_facing(at: Vector3) -> void:
	var d := at - global_position
	if absf(d.x) + absf(d.z) > 0.01:
		_pivot.rotation.y = atan2(d.x, d.z)


func _animate(delta: float) -> void:
	_anim_t += delta
	var st := pose
	if _forced_t > 0.0:
		_forced_t -= delta
		if _forced_t <= 0.0:
			_forced_pose = ""
	if st == "auto":
		talk_anim = maxf(0.0, talk_anim - delta)
		if climbing:
			st = "climb"
		elif gliding:
			st = "glide"
		elif _forced_pose != "" and is_on_floor() and not moving:
			# A warmth gesture holds only while the player stands still: walking off
			# cancels it at once, because mid-stride sitting would be a fall, not a sit.
			st = _forced_pose
		elif talk_anim > 0.0:
			st = "talk"
		elif not is_on_floor():
			st = "jump"
		elif moving and running:
			st = "run"
		elif moving:
			st = "walk"
		else:
			st = "idle"
	var t := _anim_t
	if _leg_l == null:
		return   # _ready has not finished yet on the very first frame
	# M12b: the lean pose tilts the whole body; every other state runs with a level
	# spine, so the tilt always eases back out rather than sticking on.
	if st != "lean":
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.0, 8.0 * delta)
	# A forced talk frame holds the gesture at full: the wave and the nod stay visible
	# whenever the shot lands, instead of decaying out like the in-play version does.
	if pose == "talk":
		talk_anim = 1.1
	# Only glide tilts the arms outward; everything starts from hanging straight.
	_arm_l.rotation.z = 0.0
	_arm_r.rotation.z = 0.0
	# A forced walk/run frame freezes the phase mid-stride instead of advancing it: the
	# evidence sheet wants a definite stride, and a phase that keeps running would put
	# one frame at full stride and the next with the feet together, depending on when
	# the shot landed. In play (pose == "auto") the physics block owns walk_phase.
	if st in ["walk", "run"] and pose != "auto":
		walk_phase = 0.9 if st == "walk" else 1.15
	match st:
		"idle":
			# Breathe: a slow chest rise and one arm drifting, the two things that make
			# a standing low-poly figure look alive instead of parked.
			_pivot.position.y = sin(t * 1.6) * 0.015
			_head.rotation.x = sin(t * 1.6 + 0.6) * 0.03
			_arm_l.rotation.x = sin(t * 1.6) * 0.05
			_arm_r.rotation.x = sin(t * 1.6 + PI) * 0.05
			_leg_l.rotation.x = 0.0
			_leg_r.rotation.x = 0.0
		"walk":
			var w := walk_phase
			_leg_l.rotation.x = sin(w) * 0.62
			_leg_r.rotation.x = sin(w + PI) * 0.62
			_arm_l.rotation.x = sin(w + PI) * 0.50
			_arm_r.rotation.x = sin(w) * 0.50
			_head.rotation.x = 0.0
			if pose != "auto":
				# In play the shipped body bob (the physics block) owns this; only a
				# forced frame needs its own.
				_pivot.position.y = maxf(0.0, sin(w * 2.0)) * 0.05
		"run":
			var r := walk_phase * 1.45
			_leg_l.rotation.x = sin(r) * 0.95
			_leg_r.rotation.x = sin(r + PI) * 0.95
			_arm_l.rotation.x = sin(r + PI) * 0.85 - 0.15
			_arm_r.rotation.x = sin(r) * 0.85 - 0.15
			_head.rotation.x = -0.08
			if pose != "auto":
				_pivot.position.y = maxf(0.0, sin(r * 2.0)) * 0.07
		"jump":
			# Tuck on the way up, reach on the way down: velocity.y picks the variant
			# so a launch and a fall are visibly different mid-air shapes. A forced
			# jump frame stands on the ground, so it gets the launch tuck by name.
			var up := (velocity.y > 0.5) if pose == "auto" else true
			_leg_l.rotation.x = -0.55 if up else 0.25
			_leg_r.rotation.x = -0.35 if up else -0.15
			_arm_l.rotation.x = -2.4 if up else -0.9
			_arm_r.rotation.x = -2.4 if up else -0.9
			_head.rotation.x = -0.12 if up else 0.10
		"climb":
			# Alternating reach against the wall; the body's own bob already comes from
			# the walk_phase block in _physics_process.
			var c := t * 4.0
			_arm_l.rotation.x = -2.0 + sin(c) * 0.5
			_arm_r.rotation.x = -2.0 + sin(c + PI) * 0.5
			_leg_l.rotation.x = sin(c + PI) * 0.45
			_leg_r.rotation.x = sin(c) * 0.45
			_head.rotation.x = -0.25
		"glide":
			# Arms out to the wing spars: the kite cloak is the wing, the arms hold it.
			_arm_l.rotation.x = -1.35
			_arm_r.rotation.x = -1.35
			_arm_l.rotation.z = 0.45
			_arm_r.rotation.z = -0.45
			_leg_l.rotation.x = 0.30
			_leg_r.rotation.x = 0.18
			_head.rotation.x = -0.15
		"talk":
			# One arm raised, palm forward, with a small wave; the head nods on the
			# line. In play the gesture decays through talk_anim (and the hold above
			# keeps it at full only while a pose is forced), so the conversation wave
			# ends and the explorer goes back to breathing.
			var g := clampf(talk_anim / 1.1, 0.0, 1.0)
			_arm_r.rotation.x = (-1.9 + sin(t * 7.0) * 0.22) * g
			_arm_l.rotation.x = -0.12 * g
			if pose == "auto" and moving:
				# Talking while walking keeps the legs swinging; only the forced
				# evidence frame stands the feet square.
				_leg_l.rotation.x = sin(walk_phase) * 0.62
				_leg_r.rotation.x = sin(walk_phase + PI) * 0.62
			else:
				_leg_l.rotation.x = 0.0
				_leg_r.rotation.x = 0.0
			_head.rotation.x = sin(t * 3.4) * 0.07 * g
		"sit":
			# M12b warmth: hips fold, the body drops onto them, hands rest. The pivot
			# lowers so the figure reads as sitting on the prop, not standing folded.
			_pivot.position.y = lerpf(_pivot.position.y, -0.42, 10.0 * delta)
			_leg_l.rotation.x = -1.15
			_leg_r.rotation.x = -1.15
			_arm_l.rotation.x = -0.35
			_arm_r.rotation.x = -0.35
			_head.rotation.x = sin(t * 1.4) * 0.04
		"lean":
			# M12b warmth: weight onto one shoulder; the body tilt is eased in the
			# guard above so leaving the pose returns the spine level.
			_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.16, 10.0 * delta)
			_pivot.rotation.z = lerpf(_pivot.rotation.z, -0.10, 10.0 * delta)
			_leg_l.rotation.x = 0.18
			_leg_r.rotation.x = -0.12
			_arm_l.rotation.x = -0.22
			_arm_r.rotation.x = 0.10
			_head.rotation.x = -0.06 + sin(t * 1.6) * 0.03
		_:
			pass