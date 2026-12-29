class_name ThrowableDesk
extends CharacterBody3D
## Interactive school desk Sprite3D prop that can be picked up, carried overhead, and thrown!

signal impacted(desk: ThrowableDesk, target: Node3D, hit_pos: Vector3)

var sprite: Sprite3D
var shadow_blob: Sprite3D
var is_carried: bool = false
var is_thrown: bool = false
var throw_owner: Node3D = null
var _home_pos: Vector3 = Vector3.ZERO
var _spin_t: float = 0.0
var _floor_bounds := Rect2(-18.0, -26.0, 36.0, 42.0)


func _ready() -> void:
	_home_pos = global_position
	collision_layer = 8
	collision_mask = 1

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.15, 0.9, 0.72)
	col.shape = box
	col.position = Vector3(0.0, 0.45, 0.0)
	add_child(col)

	shadow_blob = SpriteLoader.make_shadow_blob(1.45, 0.85)
	shadow_blob.position = Vector3(0.0, 0.02, 0.0)
	add_child(shadow_blob)

	sprite = SpriteLoader.make_sprite3d("res://assets/sprites/props/school_desk.png", 1.15, BaseMaterial3D.BILLBOARD_FIXED_Y)
	sprite.position = Vector3(0.0, 0.56, 0.0)
	add_child(sprite)


func pick_up(holder_anchor: Node3D, owner_node: Node3D) -> void:
	is_carried = true
	is_thrown = false
	throw_owner = owner_node
	velocity = Vector3.ZERO
	collision_layer = 0
	shadow_blob.visible = false
	sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sprite.rotation = Vector3.ZERO
	reparent(holder_anchor)
	position = Vector3.ZERO
	rotation = Vector3.ZERO


func throw_forward(world_parent: Node3D, dir_xz: Vector3, launch_pos: Vector3) -> void:
	is_carried = false
	is_thrown = true
	reparent(world_parent)
	global_position = launch_pos
	velocity = dir_xz.normalized() * 14.5 + Vector3(0.0, 4.4, 0.0)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	collision_layer = 8
	shadow_blob.visible = true
	AudioManager.play_sfx("kick_whoosh", -1.5, 0.85)


func _physics_process(delta: float) -> void:
	if is_carried:
		return
	if is_thrown:
		_spin_t += delta * 14.0
		sprite.rotation.z = _spin_t
		velocity.y -= 18.0 * delta
		global_position += velocity * delta
		shadow_blob.global_position = Vector3(global_position.x, 0.02, global_position.z)

		# Check impact with NPCs / fighters
		for npc in get_tree().get_nodes_in_group("fighters"):
			if npc == throw_owner:
				continue
			if npc.global_position.distance_to(global_position) < 1.35:
				impacted.emit(self, npc, global_position + Vector3(0.0, 0.7, 0.0))
				AudioManager.play_sfx("desk_crash", 0.0, randf_range(0.92, 1.08))
				velocity = Vector3(-velocity.x * 0.25, 3.2, -velocity.z * 0.25)
				is_thrown = false
				break

		if global_position.y <= 0.0:
			global_position.y = 0.0
			velocity = Vector3.ZERO
			sprite.rotation = Vector3.ZERO
			is_thrown = false
			AudioManager.play_sfx("desk_crash", -4.0, 1.05)

		global_position.x = clampf(global_position.x, _floor_bounds.position.x + 1.0, _floor_bounds.end.x - 1.0)
		global_position.z = clampf(global_position.z, _floor_bounds.position.y + 1.0, _floor_bounds.end.y - 1.0)
	else:
		global_position.y = 0.0
		shadow_blob.global_position = Vector3(global_position.x, 0.02, global_position.z)
