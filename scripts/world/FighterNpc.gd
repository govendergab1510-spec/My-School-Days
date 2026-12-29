class_name FighterNpc
extends CharacterBody3D
## Autonomous student/teacher NPC powered by its own unique PaperDollRig folder!
## Roams smoothly between patrol points, greets on Talk, and spars back during After Bell Brawl.

signal attack_hit(attacker: Node3D, victim: Node3D, hit_pos: Vector3, heavy: bool, dmg: float)

var character_id: String = "npc_delinquent"
var display_name: String = "Riku"
var role: String = "Brawler"
var voice_id: String = "delinquent_taunt"
var aggressive: bool = true
var max_hp: float = 80.0
var hp: float = 80.0
var patrol_center: Vector3 = Vector3.ZERO
var patrol_radius: float = 5.0
var world_ref: Node3D = null
var rig: PaperDollRig

var _target_pt: Vector3 = Vector3.ZERO
var _wait_t: float = 1.5
var _hit_stun: float = 0.0
var _knockdown_t: float = 0.0
var _attack_cd: float = 1.2
var _attack_anim_t: float = 0.0
var _provoked: bool = false
var _lines: Array[String] = []


func setup_npc(cfg: Dictionary, spawn_pos: Vector3) -> void:
	character_id = str(cfg["id"])
	display_name = str(cfg["name"])
	role = str(cfg["role"])
	voice_id = str(cfg["voice"])
	aggressive = bool(cfg.get("aggressive", false))
	max_hp = float(cfg.get("hp", 80.0))
	hp = max_hp
	patrol_center = spawn_pos
	_target_pt = spawn_pos
	position = spawn_pos
	_lines.clear()
	for l in cfg.get("lines", ["See you after the bell!"]):
		_lines.append(str(l))


func _ready() -> void:
	add_to_group("fighters")
	collision_layer = 4
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

	rig = PaperDollRig.new()
	rig.setup(character_id, 1.98 if role == "Teacher" else 1.92)
	add_child(rig)
	_wait_t = randf_range(0.8, 2.5)


func get_greeting() -> String:
	if rig:
		rig.trigger_expression("happy", 2.4, true)
	if _lines.is_empty():
		return "Ready for After Bell Brawl?"
	return _lines[randi() % _lines.size()]


func take_damage(amount: float, knock_dir: Vector3, heavy: bool = false) -> void:
	_provoked = true
	hp = maxf(0.0, hp - amount)
	velocity.x = knock_dir.x * (7.5 if heavy else 4.2)
	velocity.z = knock_dir.z * (4.8 if heavy else 2.6)
	if heavy or hp <= 0.0:
		_knockdown_t = 2.0 if hp <= 0.0 else 1.15
		rig.set_anim("knockdown", true)
		rig.trigger_expression("ko", _knockdown_t)
	else:
		_hit_stun = 0.28
		rig.set_anim("hit", true)
		rig.trigger_expression("hit", 0.35)


func _physics_process(delta: float) -> void:
	if GameClock.paused:
		return

	if _knockdown_t > 0.0:
		_knockdown_t -= delta
		rig.set_anim("knockdown" if _knockdown_t > 0.45 else "get_up")
		velocity.x = lerpf(velocity.x, 0.0, delta * 5.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 5.0)
		_move_and_face(delta)
		if _knockdown_t <= 0.0 and hp <= 0.0:
			hp = max_hp  # Recover and stay lively in the schoolyard!
			_provoked = false
		return

	if _hit_stun > 0.0:
		_hit_stun -= delta
		rig.set_anim("hit")
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
		_move_and_face(delta)
		return

	if _attack_anim_t > 0.0:
		_attack_anim_t -= delta
		velocity.x = lerpf(velocity.x, 0.0, delta * 10.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 10.0)
		_move_and_face(delta)
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	var player: FighterPlayer = world_ref.get("player") if world_ref else null
	var brawl_active: bool = bool(GameClock.get_current_period().get("brawl", true)) and (aggressive or _provoked)

	if brawl_active and player != null and player.hp > 0.0:
		var to_p: Vector3 = player.global_position - global_position
		to_p.y = 0.0
		var dist: float = to_p.length()
		if dist < 11.0 and dist > 1.55:
			var dir: Vector3 = to_p / dist
			velocity.x = dir.x * 3.85
			velocity.z = dir.z * 3.85
			rig.set_facing(dir.x)
			rig.set_anim("run")
		elif dist <= 1.65 and _attack_cd <= 0.0:
			_attack_cd = randf_range(1.25, 2.15)
			_attack_anim_t = 0.28
			rig.set_facing(to_p.x)
			var is_kick: bool = randf() < 0.3
			rig.set_anim("kick" if is_kick else "punch_1", true)
			rig.trigger_expression("attack", 0.38)
			AudioManager.play_sfx("punch_light", -5.0, randf_range(0.88, 1.05))
			attack_hit.emit(self, player, (global_position + player.global_position) * 0.5 + Vector3(0.0, 0.9, 0.0), is_kick, 8.0 if is_kick else 5.0)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			rig.set_anim("idle")
	else:
		# Peaceful patrol around anchor
		var to_t: Vector3 = _target_pt - global_position
		to_t.y = 0.0
		if to_t.length() > 0.55:
			var d: Vector3 = to_t.normalized()
			velocity.x = d.x * 2.15
			velocity.z = d.z * 2.15
			rig.set_facing(d.x)
			rig.set_anim("walk")
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			rig.set_anim("idle")
			_wait_t -= delta
			if _wait_t <= 0.0:
				_target_pt = patrol_center + Vector3(randf_range(-patrol_radius, patrol_radius), 0.0, randf_range(-patrol_radius * 0.6, patrol_radius * 0.6))
				_wait_t = randf_range(1.6, 4.0)

	_move_and_face(delta)


func _move_and_face(delta: float) -> void:
	if global_position.y > 0.0:
		velocity.y -= 24.0 * delta
	move_and_slide()
	if global_position.y < 0.0:
		global_position.y = 0.0
		velocity.y = 0.0
	if world_ref and world_ref.has_method("get_camera"):
		var cam: Camera3D = world_ref.call("get_camera")
		rig.update_billboard(cam, global_position.y)
