class_name FighterPlayer
extends CharacterBody3D
## Player controller for After Bell Brawl: smooth 3D XZ movement, jump,
## 3-hit punching/kicking combo, pick-up/throw school desks, and NPC talking.

signal stats_changed(hp: float, max_hp: float, spirit: float, max_spirit: float)
signal attack_hit(attacker: Node3D, victim: Node3D, hit_pos: Vector3, heavy: bool, dmg: float)
signal spoke_line(speaker: String, line: String)
signal player_ko

const WALK_SPEED := 5.6
const RUN_SPEED := 8.2
const JUMP_VEL := 9.2
const GRAVITY := 24.0

var rig: PaperDollRig
var max_hp: float = 100.0
var hp: float = 100.0
var max_spirit: float = 100.0
var spirit: float = 100.0

var touch_move: Vector2 = Vector2.ZERO
var world_ref: Node3D = null
var carried_desk: ThrowableDesk = null

var _combo_step: int = 0
var _attack_timer: float = 0.0
var _combo_window: float = 0.0
var _hit_stun: float = 0.0
var _step_sfx_timer: float = 0.0
var _knockdown_timer: float = 0.0


func _ready() -> void:
	add_to_group("fighters")
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

	rig = PaperDollRig.new()
	rig.setup("player", 2.05)
	add_child(rig)
	stats_changed.emit(hp, max_hp, spirit, max_spirit)


func reset_fighter(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	hp = max_hp
	spirit = max_spirit
	_attack_timer = 0.0
	_combo_step = 0
	_hit_stun = 0.0
	_knockdown_timer = 0.0
	if carried_desk != null:
		carried_desk = null
	stats_changed.emit(hp, max_hp, spirit, max_spirit)


func _physics_process(delta: float) -> void:
	if GameClock.paused:
		return

	# Gentle spirit regeneration during break/active combat
	spirit = clampf(spirit + delta * 3.5, 0.0, max_spirit)

	if _combo_window > 0.0:
		_combo_window -= delta
		if _combo_window <= 0.0:
			_combo_step = 0

	if _knockdown_timer > 0.0:
		_knockdown_timer -= delta
		rig.set_anim("knockdown" if _knockdown_timer > 0.35 else "get_up")
		velocity.x = lerpf(velocity.x, 0.0, delta * 6.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 6.0)
		_apply_gravity_and_move(delta)
		return

	if _hit_stun > 0.0:
		_hit_stun -= delta
		rig.set_anim("hit")
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
		_apply_gravity_and_move(delta)
		return

	if _attack_timer > 0.0:
		_attack_timer -= delta
		velocity.x = lerpf(velocity.x, 0.0, delta * 10.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 10.0)
		_apply_gravity_and_move(delta)
		return

	# Movement input (touch thumbstick or keyboard)
	var mv: Vector2 = touch_move
	if mv.length() < 0.05:
		mv = Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
		)
	if mv.length() > 1.0:
		mv = mv.normalized()

	var spd: float = RUN_SPEED if mv.length() > 0.72 else WALK_SPEED
	if carried_desk != null:
		spd *= 0.80

	velocity.x = mv.x * spd
	velocity.z = mv.y * spd
	if absf(mv.x) > 0.12:
		rig.set_facing(mv.x)

	if Input.is_action_just_pressed("jump"):
		do_jump()
	if Input.is_action_just_pressed("punch"):
		do_punch()
	if Input.is_action_just_pressed("grab"):
		do_grab_or_talk()

	_apply_gravity_and_move(delta)

	if carried_desk != null:
		rig.set_anim("grab_carry")
	elif not is_on_floor():
		rig.set_anim("jump")
	elif mv.length() > 0.72:
		rig.set_anim("run")
		_step_sfx(delta, 0.24)
	elif mv.length() > 0.12:
		rig.set_anim("walk")
		_step_sfx(delta, 0.34)
	else:
		rig.set_anim("idle")


func _step_sfx(delta: float, interval: float) -> void:
	_step_sfx_timer -= delta
	if _step_sfx_timer <= 0.0:
		_step_sfx_timer = interval
		AudioManager.play_sfx("footstep", -10.0, randf_range(0.9, 1.15))


func _apply_gravity_and_move(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if global_position.y < 0.0:
		global_position.y = 0.0
		velocity.y = 0.0
	if world_ref and world_ref.has_method("get_camera"):
		var cam: Camera3D = world_ref.call("get_camera")
		rig.update_billboard(cam, global_position.y)


func do_jump() -> void:
	if GameClock.paused or _knockdown_timer > 0.0 or _hit_stun > 0.0:
		return
	if is_on_floor() or global_position.y <= 0.08:
		velocity.y = JUMP_VEL
		rig.set_anim("jump", true)
		AudioManager.play_sfx("jump_pop", -4.0, randf_range(0.95, 1.10))


func do_punch() -> void:
	if GameClock.paused or _knockdown_timer > 0.0 or _hit_stun > 0.0 or _attack_timer > 0.05:
		return
	if carried_desk != null:
		do_grab_or_talk()
		return

	_combo_step = (_combo_step % 3) + 1
	_combo_window = 0.72
	var is_heavy: bool = (_combo_step == 3)
	_attack_timer = 0.28 if is_heavy else 0.19
	var anim_name: String = "kick" if is_heavy else ("punch_1" if _combo_step == 1 else "punch_2")
	rig.set_anim(anim_name, true)
	rig.trigger_expression("attack", 0.42 if is_heavy else 0.28)
	spirit = clampf(spirit + (6.0 if is_heavy else 3.0), 0.0, max_spirit)
	stats_changed.emit(hp, max_hp, spirit, max_spirit)

	# Forward micro-lunge
	var fwd: float = rig.get_facing()
	velocity.x = fwd * (5.2 if is_heavy else 3.4)
	AudioManager.play_sfx("kick_whoosh" if is_heavy else "punch_light", -3.0, randf_range(0.95, 1.12))

	# Hitbox check in front of player
	var reach: float = 2.15 if is_heavy else 1.85
	var strike_pt: Vector3 = global_position + Vector3(fwd * 1.15, 0.95, 0.0)
	var hit_any: bool = false
	for other in get_tree().get_nodes_in_group("fighters"):
		if other == self:
			continue
		var dvec: Vector3 = other.global_position - strike_pt
		dvec.y = 0.0
		if dvec.length() < reach:
			var dmg: float = 22.0 if is_heavy else 11.0
			attack_hit.emit(self, other, (other.global_position + strike_pt) * 0.5, is_heavy, dmg)
			hit_any = true
	if not hit_any and randf() < 0.35:
		AudioManager.play_voice("player_hia")


func do_grab_or_talk() -> void:
	if GameClock.paused or _knockdown_timer > 0.0 or _hit_stun > 0.0:
		return
	if carried_desk != null:
		var dir := Vector3(rig.get_facing(), 0.0, 0.0)
		var launch_pos: Vector3 = global_position + Vector3(rig.get_facing() * 0.9, 1.45, 0.0)
		var d: ThrowableDesk = carried_desk
		carried_desk = null
		d.throw_forward(world_ref, dir, launch_pos)
		rig.trigger_expression("attack", 0.45)
		AudioManager.play_voice("player_throw")
		return

	# Check nearby desk first
	var nearest_desk: ThrowableDesk = null
	var best_d: float = 2.35
	for node in get_tree().get_nodes_in_group("desks"):
		if node is ThrowableDesk and not node.is_carried:
			var dist: float = global_position.distance_to(node.global_position)
			if dist < best_d:
				best_d = dist
				nearest_desk = node
	if nearest_desk != null:
		carried_desk = nearest_desk
		nearest_desk.pick_up(rig.carry_anchor, self)
		rig.trigger_expression("attack", 0.35)
		AudioManager.play_sfx("ui_click", -2.0, 0.9)
		return

	# Otherwise check nearby NPC to greet/talk!
	var nearest_npc: FighterNpc = null
	var best_n: float = 2.85
	for f in get_tree().get_nodes_in_group("fighters"):
		if f is FighterNpc and f.hp > 0.0:
			var dist2: float = global_position.distance_to(f.global_position)
			if dist2 < best_n:
				best_n = dist2
				nearest_npc = f
	if nearest_npc != null:
		var line: String = nearest_npc.get_greeting()
		rig.trigger_expression("happy", 1.8, true)
		AudioManager.play_voice(nearest_npc.voice_id)
		spoke_line.emit(nearest_npc.display_name, line)
		spirit = clampf(spirit + 8.0, 0.0, max_spirit)
		stats_changed.emit(hp, max_hp, spirit, max_spirit)


func take_damage(amount: float, knock_dir: Vector3, heavy: bool = false) -> void:
	if _knockdown_timer > 0.0:
		return
	hp = maxf(0.0, hp - amount)
	spirit = maxf(0.0, spirit - amount * 0.35)
	velocity.x = knock_dir.x * (6.2 if heavy else 3.6)
	velocity.z = knock_dir.z * (4.0 if heavy else 2.2)
	if heavy or hp <= 0.0:
		_knockdown_timer = 1.45
		rig.set_anim("knockdown", true)
		rig.trigger_expression("ko", 1.45)
	else:
		_hit_stun = 0.25
		rig.set_anim("hit", true)
		rig.trigger_expression("hit", 0.35)
	stats_changed.emit(hp, max_hp, spirit, max_spirit)
	if hp <= 0.0:
		AudioManager.play_sfx("ko_ding", 0.0)
		player_ko.emit()
