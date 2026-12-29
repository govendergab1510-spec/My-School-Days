class_name PaperDollRig
extends Node3D
## Individual articulated 2.5D anime paper-doll rig (Node3D joint hierarchy).
## Loads unique .png parts strictly from res://assets/sprites/characters/<character_id>/.
## NO BILLBOARD_FIXED_Y on individual limb Sprite3Ds — only visual_root faces the Camera3D horizontally.
## Uses slight Z-depth offsets to prevent Z-fighting and ALPHA_CUT_OPAQUE_PREPASS on all sprites.

@export var character_id: String = "player"
@export var rig_height: float = 1.95

var visual_root: Node3D
var flip_pivot: Node3D
var body_pivot: Node3D
var neck_joint: Node3D
var head_sprite: Sprite3D
var shoulder_f: Node3D
var elbow_f: Node3D
var shoulder_b: Node3D
var elbow_b: Node3D
var hip_f: Node3D
var knee_f: Node3D
var hip_b: Node3D
var knee_b: Node3D
var carry_anchor: Node3D
var shadow_blob: Sprite3D

var _anim_state: String = "idle"
var _anim_time: float = 0.0
var _facing: float = 1.0  # +1 right, -1 left
var _parts_loaded: Dictionary = {}

# Real-time facial expression state
var _head_textures: Dictionary = {}
var _active_expr: String = "default"
var _override_expr: String = ""
var _override_timer: float = 0.0
var _blink_wait: float = 2.8
var _blink_timer: float = 0.0
var _expr_pop: float = 0.0
var _expr_tilt: float = 0.0
var _talk_timer: float = 0.0


func setup(p_character_id: String, p_height: float = 1.95) -> void:
	character_id = p_character_id
	rig_height = p_height


func _ready() -> void:
	# Grounded dark oval shadow pinned on floor (never rotates with billboard or jump!)
	shadow_blob = SpriteLoader.make_shadow_blob(1.15, 0.58)
	shadow_blob.position = Vector3(0.0, 0.02, 0.0)
	add_child(shadow_blob)

	visual_root = Node3D.new()
	visual_root.name = "VisualRoot"
	add_child(visual_root)

	flip_pivot = Node3D.new()
	flip_pivot.name = "FlipPivot"
	visual_root.add_child(flip_pivot)

	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0.0, rig_height * 0.44, 0.0)
	flip_pivot.add_child(body_pivot)

	var base_dir: String = "res://assets/sprites/characters/%s" % character_id

	# Back arm (shoulder -> elbow) z = -0.06 / -0.05
	shoulder_b = _make_joint(body_pivot, "ShoulderB", Vector3(-0.14, rig_height * 0.22, -0.06))
	var ua_b := _attach_limb(shoulder_b, "%s/upper_arm_b.png" % base_dir, rig_height * 0.22, Vector3(0.0, -rig_height * 0.10, 0.0))
	elbow_b = _make_joint(shoulder_b, "ElbowB", Vector3(0.0, -rig_height * 0.19, 0.01))
	_attach_limb(elbow_b, "%s/forearm_b.png" % base_dir, rig_height * 0.21, Vector3(0.04, -rig_height * 0.09, 0.0))

	# Back leg (hip -> knee) z = -0.04 / -0.03
	hip_b = _make_joint(body_pivot, "HipB", Vector3(-0.08, -rig_height * 0.02, -0.04))
	_attach_limb(hip_b, "%s/thigh_b.png" % base_dir, rig_height * 0.24, Vector3(0.0, -rig_height * 0.11, 0.0))
	knee_b = _make_joint(hip_b, "KneeB", Vector3(0.0, -rig_height * 0.21, 0.01))
	_attach_limb(knee_b, "%s/shin_b.png" % base_dir, rig_height * 0.25, Vector3(0.02, -rig_height * 0.12, 0.0))

	# Torso z = 0.00
	_attach_limb(body_pivot, "%s/torso.png" % base_dir, rig_height * 0.38, Vector3(0.0, rig_height * 0.12, 0.0))

	# Front leg (hip -> knee) z = +0.02 / +0.03
	hip_f = _make_joint(body_pivot, "HipF", Vector3(0.08, -rig_height * 0.02, 0.02))
	_attach_limb(hip_f, "%s/thigh_f.png" % base_dir, rig_height * 0.24, Vector3(0.0, -rig_height * 0.11, 0.0))
	knee_f = _make_joint(hip_f, "KneeF", Vector3(0.0, -rig_height * 0.21, 0.01))
	_attach_limb(knee_f, "%s/shin_f.png" % base_dir, rig_height * 0.25, Vector3(0.02, -rig_height * 0.12, 0.0))

	# Head (neck) z = +0.05
	neck_joint = _make_joint(body_pivot, "Neck", Vector3(0.0, rig_height * 0.29, 0.05))
	head_sprite = _attach_limb(neck_joint, "%s/head.png" % base_dir, rig_height * 0.34, Vector3(0.02, rig_height * 0.15, 0.0))
	_load_expression_heads(base_dir)
	_blink_wait = randf_range(1.6, 4.6)

	# Front arm (shoulder -> elbow) z = +0.07 / +0.08
	shoulder_f = _make_joint(body_pivot, "ShoulderF", Vector3(0.14, rig_height * 0.22, 0.07))
	_attach_limb(shoulder_f, "%s/upper_arm_f.png" % base_dir, rig_height * 0.22, Vector3(0.0, -rig_height * 0.10, 0.0))
	elbow_f = _make_joint(shoulder_f, "ElbowF", Vector3(0.0, -rig_height * 0.19, 0.01))
	_attach_limb(elbow_f, "%s/forearm_f.png" % base_dir, rig_height * 0.21, Vector3(0.04, -rig_height * 0.09, 0.0))

	# Overhead anchor for grabbed/carried school desks
	carry_anchor = _make_joint(body_pivot, "CarryAnchor", Vector3(0.05, rig_height * 0.68, 0.10))

	if ua_b == null:
		pass


func _make_joint(parent_node: Node3D, jname: String, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = jname
	j.position = pos
	parent_node.add_child(j)
	return j


func _attach_limb(joint: Node3D, res_path: String, target_h: float, offset_local: Vector3) -> Sprite3D:
	# Strictly BILLBOARD_DISABLED so limbs rotate purely with their parent Node3D joint!
	var sp: Sprite3D = SpriteLoader.make_sprite3d(res_path, target_h, BaseMaterial3D.BILLBOARD_DISABLED)
	sp.position = offset_local
	joint.add_child(sp)
	_parts_loaded[res_path] = (sp.texture != null)
	return sp


func set_facing(dir_sign: float) -> void:
	if absf(dir_sign) > 0.05:
		_facing = 1.0 if dir_sign > 0.0 else -1.0
		if flip_pivot:
			flip_pivot.scale.x = _facing


func get_facing() -> float:
	return _facing


func set_anim(state_name: String, restart: bool = false) -> void:
	if state_name != _anim_state or restart:
		_anim_state = state_name
		_anim_time = 0.0


func update_billboard(cam: Camera3D, air_height: float = 0.0) -> void:
	if cam == null or visual_root == null:
		return
	# Rotate ONLY root visual_root horizontally around Y to face Camera3D
	var cp: Vector3 = cam.global_position
	var vp: Vector3 = visual_root.global_position
	var angle: float = atan2(cp.x - vp.x, cp.z - vp.z)
	visual_root.global_rotation = Vector3(0.0, angle, 0.0)

	# Keep shadow grounded on floor Y=0.02 and shrink softly while airborne
	if shadow_blob:
		shadow_blob.global_position = Vector3(global_position.x, 0.02, global_position.z)
		var shrink: float = clampf(1.0 - air_height * 0.22, 0.45, 1.0)
		var tw: float = maxf(1.0, float(shadow_blob.texture.get_width())) if shadow_blob.texture else 128.0
		var th: float = maxf(1.0, float(shadow_blob.texture.get_height())) if shadow_blob.texture else 64.0
		shadow_blob.scale = Vector3((1.15 * shrink) / tw, (0.58 * shrink) / th, 1.0)


func _load_expression_heads(base_dir: String) -> void:
	_head_textures.clear()
	_head_textures["default"] = head_sprite.texture
	for expr in ["blink", "attack", "hit", "ko", "happy"]:
		var p: String = "%s/head_%s.png" % [base_dir, expr]
		var tex: Texture2D = SpriteLoader.load_png(p)
		if tex != null:
			_head_textures[expr] = tex


func trigger_expression(expr: String, duration: float = 0.45, talking: bool = false) -> void:
	_override_expr = expr
	_override_timer = maxf(_override_timer, duration) if expr == _active_expr else duration
	if talking:
		_talk_timer = maxf(_talk_timer, minf(duration, 1.5))
	_apply_expression(expr, true)


func _apply_expression(expr: String, pulse: bool = false) -> void:
	var target_key: String = expr if _head_textures.has(expr) else "default"
	if target_key != _active_expr or pulse:
		_active_expr = target_key
		if head_sprite != null:
			var tex: Texture2D = _head_textures.get(target_key, null)
			if tex != null:
				head_sprite.texture = tex
				var h: float = maxf(1.0, float(tex.get_height()))
				head_sprite.pixel_size = (rig_height * 0.34) / h
		if pulse:
			_expr_pop = 1.0


func _update_expressions(delta: float) -> void:
	_expr_pop = maxf(0.0, _expr_pop - delta * 5.8)
	_talk_timer = maxf(0.0, _talk_timer - delta)

	var desired: String = "default"
	if _override_timer > 0.0:
		_override_timer -= delta
		desired = _override_expr
		if _override_timer <= 0.0:
			_override_expr = ""
	else:
		# Tie automatic state expressions directly to current rig action
		if _anim_state in ["punch_1", "punch_2", "kick", "grab_carry"]:
			desired = "attack"
		elif _anim_state == "hit":
			desired = "hit"
		elif _anim_state == "knockdown":
			desired = "ko"
		else:
			# Real-time natural idle blinking
			if _blink_timer > 0.0:
				_blink_timer -= delta
				desired = "blink"
			else:
				_blink_wait -= delta
				if _blink_wait <= 0.0:
					_blink_timer = 0.13
					_blink_wait = randf_range(2.2, 5.2)
					desired = "blink"

	if desired != _active_expr:
		var use_pulse: bool = (desired != "blink" and _active_expr != "blink")
		_apply_expression(desired, use_pulse)

	# Smooth anime reactive tilt per emotion
	var tilt_target: float = 0.0
	match _active_expr:
		"attack": tilt_target = -0.14
		"hit": tilt_target = 0.24
		"ko": tilt_target = 0.18
		"happy": tilt_target = sin(_anim_time * 7.5) * 0.08
		"blink": tilt_target = -0.04
	_expr_tilt = lerpf(_expr_tilt, tilt_target, minf(1.0, delta * 14.0))


func _process(delta: float) -> void:
	_anim_time += delta
	_update_expressions(delta)
	_pose_joints(_anim_state, _anim_time)


func _pose_joints(state: String, t: float) -> void:
	if body_pivot == null:
		return
	var base_y: float = rig_height * 0.44
	var b_rot: float = 0.0
	var b_off_y: float = 0.0
	var n_rot: float = 0.0
	var sf: float = 0.0
	var ef: float = 0.0
	var sb: float = 0.0
	var eb: float = 0.0
	var hf: float = 0.0
	var kf: float = 0.0
	var hb: float = 0.0
	var kb: float = 0.0

	match state:
		"idle":
			var br: float = sin(t * 2.8)
			b_off_y = br * 0.03
			n_rot = br * 0.04
			sf = 0.14 + br * 0.05
			ef = 0.38
			sb = -0.10 - br * 0.05
			eb = 0.32
			hf = 0.05
			hb = -0.05
		"walk":
			var w: float = sin(t * 9.0)
			b_off_y = absf(w) * 0.055
			b_rot = -0.07
			n_rot = 0.05
			hf = w * 0.52
			kf = -maxf(0.0, -w) * 0.45
			hb = -w * 0.52
			kb = -maxf(0.0, w) * 0.45
			sf = -w * 0.48
			ef = 0.45
			sb = w * 0.48
			eb = 0.45
		"run":
			var r: float = sin(t * 14.0)
			b_off_y = absf(r) * 0.09
			b_rot = -0.22
			n_rot = 0.16
			hf = r * 0.90
			kf = -maxf(0.0, -r) * 0.85
			hb = -r * 0.90
			kb = -maxf(0.0, r) * 0.85
			sf = -r * 0.85
			ef = 0.95
			sb = r * 0.85
			eb = 0.95
		"jump":
			b_rot = -0.16
			sf = 1.15
			ef = 0.65
			sb = -0.65
			eb = 0.85
			hf = 0.62
			kf = -0.95
			hb = -0.35
			kb = -0.55
		"punch_1":
			var p: float = sin(minf(t * 16.0, PI))
			b_rot = -0.20 * p
			sf = 1.48 * p
			ef = 0.10
			sb = -0.55 * p
			eb = 0.95
			hf = 0.35 * p
			hb = -0.40 * p
		"punch_2":
			var p2: float = sin(minf(t * 14.0, PI))
			b_rot = -0.28 * p2
			sb = 1.55 * p2
			eb = 0.10
			sf = -0.45 * p2
			ef = 1.0
			hf = 0.45 * p2
			hb = -0.45 * p2
		"kick":
			var k: float = sin(minf(t * 13.0, PI))
			b_rot = 0.25 * k
			hf = 1.42 * k
			kf = -0.10
			hb = -0.28 * k
			kb = -0.35 * k
			sf = -0.55 * k
			ef = 0.85
			sb = 0.45 * k
			eb = 0.75
		"grab_carry":
			b_off_y = sin(t * 8.0) * 0.03
			sf = 2.65
			ef = 0.15
			sb = 2.55
			eb = 0.15
			hf = sin(t * 7.0) * 0.25
			hb = -hf
		"hit":
			b_rot = 0.36
			n_rot = 0.32
			sf = -0.85
			ef = 0.55
			sb = -0.65
			eb = 0.45
			hf = 0.15
			hb = -0.20
		"knockdown":
			var fall: float = minf(t * 4.8, 1.0)
			b_rot = lerpf(0.0, 1.52, fall)
			b_off_y = lerpf(0.0, -rig_height * 0.30, fall)
			sf = 1.05 * fall
			sb = 0.75 * fall
			hf = 0.22 * fall
			kf = -0.45 * fall
			hb = -0.15 * fall
		"get_up":
			var g: float = minf(t * 3.0, 1.0)
			b_rot = lerpf(1.45, 0.0, g)
			b_off_y = lerpf(-rig_height * 0.28, 0.0, g)
			sf = lerpf(0.9, 0.14, g)
			sb = lerpf(0.6, -0.1, g)

	body_pivot.position.y = base_y + b_off_y
	body_pivot.rotation.z = b_rot
	var talk_bob: float = absf(sin(_anim_time * 18.0)) * 0.022 if _talk_timer > 0.0 else 0.0
	neck_joint.position.y = rig_height * 0.29 + talk_bob
	neck_joint.rotation.z = n_rot + _expr_tilt
	if _active_expr in ["hit", "blink", "ko"]:
		neck_joint.scale = Vector3(1.0 + _expr_pop * 0.12, 1.0 - _expr_pop * 0.10, 1.0)
	else:
		neck_joint.scale = Vector3(1.0 - _expr_pop * 0.07, 1.0 + _expr_pop * 0.11, 1.0)
	shoulder_f.rotation.z = sf
	elbow_f.rotation.z = ef
	shoulder_b.rotation.z = sb
	elbow_b.rotation.z = eb
	hip_f.rotation.z = hf
	knee_f.rotation.z = kf
	hip_b.rotation.z = hb
	knee_b.rotation.z = kb
