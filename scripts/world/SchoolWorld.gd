class_name SchoolWorld
extends Node3D
## Complete 2.5D anime school world for After Bell Brawl:
## Cherry-blossom schoolyard, hallway, and classroom built with seamless tiled PNGs on MeshInstance3D,
## upright Sprite3D billboard props with grounded blob shadows, tilted ~38° Camera3D,
## pastel distance fog in WorldEnvironment, 6 unique autonomous NPCs + Player (7 active total),
## throwable school desks, sakura petals, hit-stop impact frames, and comic hit FX!

const NPC_ROSTER: Array[Dictionary] = [
	{"id": "npc_delinquent", "name": "Riku Takeda", "role": "Delinquent", "voice": "delinquent_taunt", "aggressive": true, "hp": 90.0, "pos": Vector3(-5.0, 0.0, 3.5),
	 "lines": ["Hey! The bell's about to ring — let's settle this!", "Nobody messes with my courtyard turf!"]},
	{"id": "npc_rival", "name": "Ren Kuroda", "role": "Rival", "voice": "rival_taunt", "aggressive": true, "hp": 95.0, "pos": Vector3(6.5, 0.0, 2.5),
	 "lines": ["Show me your best combo after class!", "You've got spirit — don't blink!"]},
	{"id": "npc_class_rep", "name": "Aoi Fujimoto", "role": "Class Rep", "voice": "class_rep_greet", "aggressive": false, "hp": 70.0, "pos": Vector3(-2.5, 0.0, -5.5),
	 "lines": ["Please keep the hallway neat before Period 1!", "Wait — did you just pick up a desk?!"]},
	{"id": "npc_teacher", "name": "Mr. Tanaka", "role": "Teacher", "voice": "teacher_shout", "aggressive": false, "hp": 120.0, "pos": Vector3(4.5, 0.0, -14.5),
	 "lines": ["Settle down, students! Detention is no joke!", "Good hustle out there — just watch the chalkboard!"]},
	{"id": "npc_club_member", "name": "Mina Hoshino", "role": "Sports Club", "voice": "club_cheer", "aggressive": false, "hp": 75.0, "pos": Vector3(-8.5, 0.0, 6.0),
	 "lines": ["Track practice starts right after the bell!", "Jump kicks build Spirit twice as fast!"]},
	{"id": "npc_hall_monitor", "name": "Kaito Mori", "role": "Hall Monitor", "voice": "monitor_warn", "aggressive": true, "hp": 85.0, "pos": Vector3(8.5, 0.0, -6.0),
	 "lines": ["No running in the hallway — unless it's sparring!", "Rules are rules, even after the final bell!"]},
]

var player: FighterPlayer
var camera: Camera3D
var hud: GameHUD
var _cel_shader: Shader
var _shake_t: float = 0.0
var _shake_amp: float = 0.0
var _hitstop_active: bool = false
var _petals: CPUParticles3D


func _ready() -> void:
	_cel_shader = load("res://shaders/anime_world_cel.gdshader")
	_setup_environment()
	_setup_lighting()
	_build_campus_geometry()
	_build_props()
	_build_throwable_desks()
	_spawn_characters()
	_build_sakura_petals()
	_setup_camera()
	_setup_hud()


func get_camera() -> Camera3D:
	return camera


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.76, 0.89, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.96, 0.98)
	env.ambient_light_energy = 0.85
	# Subtle pastel sakura-sky distance fog (very cheap on Mali-G57!)
	env.fog_enabled = true
	env.fog_light_color = Color(0.95, 0.89, 0.96)
	env.fog_light_energy = 0.85
	env.fog_density = 0.012
	we.environment = env
	add_child(we)


func _setup_lighting() -> void:
	# Single directional sun with NO real-time shadow maps (uses blob shadows instead!)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	sun.light_color = Color(1.0, 0.97, 0.91)
	sun.light_energy = 0.95
	sun.shadow_enabled = false
	add_child(sun)


func _make_plane_mesh(pos: Vector3, size_xz: Vector2, tex_path: String, uv_scale: Vector2, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size_xz
	mi.mesh = pm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = SpriteLoader.make_tiled_material(tex_path, Vector3(uv_scale.x, uv_scale.y, 1.0), _cel_shader)
	add_child(mi)
	return mi


func _make_boundary_wall(pos: Vector3, size_xyz: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size_xyz
	cs.shape = bx
	sb.add_child(cs)
	add_child(sb)


func _build_campus_geometry() -> void:
	# --- 1. CHERRY-BLOSSOM SCHOOLYARD (South, z = 0..16) ---
	_make_plane_mesh(Vector3(0, 0, 8), Vector2(38, 18), "res://assets/sprites/textures/floor_schoolyard_grass.png", Vector2(12, 6))
	_make_plane_mesh(Vector3(0, 0.01, 7), Vector2(14, 16), "res://assets/sprites/textures/floor_schoolyard_stone.png", Vector2(5, 6))

	# --- 2. MAIN SCHOOL HALLWAY (Middle, z = -10..0) ---
	_make_plane_mesh(Vector3(0, 0, -5), Vector2(36, 10), "res://assets/sprites/textures/floor_hallway_tile.png", Vector2(12, 4))

	# --- 3. CLASSROOM (North, z = -22..-10) ---
	_make_plane_mesh(Vector3(0, 0, -16), Vector2(28, 12), "res://assets/sprites/textures/floor_classroom_wood.png", Vector2(10, 5))

	# Tiled Walls (rear classroom chalkboard wall, hallway dividers, exterior facade)
	_make_plane_mesh(Vector3(0, 3.2, -22.0), Vector2(28, 6.4), "res://assets/sprites/textures/wall_classroom_chalk.png", Vector2(6, 1), Vector3(90, 0, 0))
	_make_plane_mesh(Vector3(-12.5, 3.0, -10.0), Vector2(11, 6.0), "res://assets/sprites/textures/wall_hallway_cream.png", Vector2(3, 1), Vector3(90, 0, 0))
	_make_plane_mesh(Vector3(12.5, 3.0, -10.0), Vector2(11, 6.0), "res://assets/sprites/textures/wall_hallway_cream.png", Vector2(3, 1), Vector3(90, 0, 0))
	_make_plane_mesh(Vector3(-12.0, 3.0, -0.2), Vector2(14, 6.0), "res://assets/sprites/textures/wall_school_exterior.png", Vector2(4, 1), Vector3(90, 0, 0))
	_make_plane_mesh(Vector3(12.0, 3.0, -0.2), Vector2(14, 6.0), "res://assets/sprites/textures/wall_school_exterior.png", Vector2(4, 1), Vector3(90, 0, 0))

	# Solid Ground & Invisible Campus Boundary Colliders (zero CSGBox3D!)
	_make_boundary_wall(Vector3(0, -0.5, -3), Vector2(44, 48).x * Vector3(1, 0, 0) + Vector3(0, 1, 48))
	_make_boundary_wall(Vector3(0, 2.5, -22.3), Vector3(38, 6, 0.8))
	_make_boundary_wall(Vector3(0, 2.5, 16.5), Vector3(38, 6, 0.8))
	_make_boundary_wall(Vector3(-18.5, 2.5, -3), Vector3(0.8, 6, 44))
	_make_boundary_wall(Vector3(18.5, 2.5, -3), Vector3(0.8, 6, 44))
	# Doorway wing walls (leaves generous open center arch from yard->hall->classroom!)
	_make_boundary_wall(Vector3(-12.0, 2.0, -0.2), Vector3(14.0, 4.0, 0.6))
	_make_boundary_wall(Vector3(12.0, 2.0, -0.2), Vector3(14.0, 4.0, 0.6))
	_make_boundary_wall(Vector3(-12.5, 2.0, -10.0), Vector3(11.0, 4.0, 0.6))
	_make_boundary_wall(Vector3(12.5, 2.0, -10.0), Vector3(11.0, 4.0, 0.6))


func _place_prop(png_name: String, pos: Vector3, height_m: float, shadow_w: float = 2.0) -> void:
	var sh := SpriteLoader.make_shadow_blob(shadow_w, shadow_w * 0.52)
	sh.position = Vector3(pos.x, 0.02, pos.z)
	add_child(sh)
	var sp := SpriteLoader.make_sprite3d("res://assets/sprites/props/%s.png" % png_name, height_m, BaseMaterial3D.BILLBOARD_FIXED_Y)
	sp.position = Vector3(pos.x, height_m * 0.5, pos.z)
	add_child(sp)


func _build_props() -> void:
	# Schoolyard props
	_place_prop("sakura_tree", Vector3(-11.5, 0, 10.5), 5.6, 4.0)
	_place_prop("sakura_tree", Vector3(12.0, 0, 10.0), 5.8, 4.2)
	_place_prop("sakura_tree", Vector3(-13.5, 0, 3.0), 5.2, 3.8)
	_place_prop("sakura_tree", Vector3(13.8, 0, 3.2), 5.4, 3.8)
	_place_prop("school_gate", Vector3(0.0, 0, 14.5), 3.6, 5.2)
	_place_prop("bench", Vector3(-7.0, 0, 9.2), 1.3, 2.6)
	_place_prop("bench", Vector3(7.0, 0, 9.2), 1.3, 2.6)
	_place_prop("basketball_hoop", Vector3(10.8, 0, 6.5), 4.0, 2.2)
	_place_prop("bush_flowers", Vector3(-5.8, 0, 1.5), 1.2, 2.0)
	_place_prop("bush_flowers", Vector3(5.8, 0, 1.5), 1.2, 2.0)
	_place_prop("trash_can", Vector3(-4.2, 0, 0.9), 1.25, 1.0)

	# Hallway props
	_place_prop("locker_bank", Vector3(-10.5, 0, -2.5), 2.5, 3.4)
	_place_prop("locker_bank", Vector3(10.5, 0, -2.5), 2.5, 3.4)
	_place_prop("vending_machine", Vector3(-8.5, 0, -8.5), 2.6, 1.8)
	_place_prop("notice_board", Vector3(8.5, 0, -8.5), 2.3, 2.6)

	# Classroom props
	_place_prop("chalkboard", Vector3(0.0, 0, -21.0), 3.0, 4.8)
	_place_prop("podium", Vector3(0.0, 0, -18.5), 1.55, 1.8)


func _build_throwable_desks() -> void:
	var spots := [
		Vector3(-4.2, 0, -13.0), Vector3(0.0, 0, -13.0), Vector3(4.2, 0, -13.0),
		Vector3(-4.2, 0, -16.2), Vector3(4.2, 0, -16.2),
		Vector3(-3.0, 0, 5.2),  # One desk outside in the courtyard for instant brawl fun!
	]
	for p in spots:
		var desk := ThrowableDesk.new()
		desk.add_to_group("desks")
		desk.position = p
		desk.impacted.connect(_on_desk_impact)
		add_child(desk)


func _spawn_characters() -> void:
	player = FighterPlayer.new()
	player.world_ref = self
	player.position = Vector3(0.0, 0.0, 6.5)
	player.attack_hit.connect(_on_attack_hit)
	player.spoke_line.connect(_on_spoke_line)
	player.player_ko.connect(_on_player_ko)
	add_child(player)

	for cfg in NPC_ROSTER:
		var npc := FighterNpc.new()
		npc.world_ref = self
		npc.setup_npc(cfg, cfg["pos"])
		npc.attack_hit.connect(_on_attack_hit)
		add_child(npc)


func _build_sakura_petals() -> void:
	var tex: Texture2D = SpriteLoader.load_png("res://assets/sprites/fx/sakura_petal.png")
	if tex == null:
		return
	_petals = CPUParticles3D.new()
	_petals.amount = 28
	_petals.lifetime = 6.5
	_petals.position = Vector3(0.0, 8.5, 6.0)
	_petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_petals.emission_box_extents = Vector3(16.0, 1.0, 10.0)
	_petals.direction = Vector3(-0.6, -1.0, 0.25)
	_petals.spread = 32.0
	_petals.initial_velocity_min = 1.4
	_petals.initial_velocity_max = 2.6
	_petals.gravity = Vector3(-0.2, -0.35, 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = mat
	_petals.mesh = quad
	add_child(_petals)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 44.0
	camera.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
	camera.position = player.position + Vector3(0.0, 10.2, 12.6)
	camera.current = true
	add_child(camera)


func _setup_hud() -> void:
	hud = GameHUD.new()
	add_child(hud)
	hud.start_requested.connect(func():
		GameClock.reset_session()
		AudioManager.play_voice("player_start")
	)
	hud.restart_requested.connect(func():
		player.reset_fighter(Vector3(0.0, 0.0, 6.5))
		GameClock.reset_session()
	)
	hud.punch_pressed.connect(func(): player.do_punch())
	hud.jump_pressed.connect(func(): player.do_jump())
	hud.grab_pressed.connect(func(): player.do_grab_or_talk())
	player.stats_changed.connect(func(hp: float, mhp: float, sp: float, msp: float):
		hud.update_meters(hp, mhp, sp, msp)
	)


func _process(delta: float) -> void:
	if player and hud:
		player.touch_move = hud.thumbstick.output
	if camera and player:
		var target := player.global_position + Vector3(0.0, 10.2, 12.6)
		camera.position = camera.position.lerp(target, minf(1.0, delta * 7.5))
		if _shake_t > 0.0:
			_shake_t -= delta
			camera.position += Vector3(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp), 0.0)


func _on_attack_hit(attacker: Node3D, victim: Node3D, hit_pos: Vector3, heavy: bool, dmg: float) -> void:
	var knock_dir: Vector3 = victim.global_position - attacker.global_position
	knock_dir.y = 0.0
	if knock_dir.length() < 0.05:
		knock_dir = Vector3.RIGHT
	knock_dir = knock_dir.normalized()

	if victim.has_method("take_damage"):
		victim.call("take_damage", dmg, knock_dir, heavy)

	_spawn_comic_fx("hit_star", hit_pos, 1.55 if heavy else 1.05, 0.22)
	_spawn_comic_fx("punch_arc", hit_pos + knock_dir * 0.25, 1.45 if heavy else 0.95, 0.16)
	AudioManager.play_sfx("punch_heavy" if heavy else "punch_light", 0.0 if heavy else -3.0, randf_range(0.92, 1.12))

	if attacker == player:
		var ko_flag: bool = (victim is FighterNpc and victim.hp <= 0.0)
		GameClock.register_hit(100 if heavy else 45, ko_flag)
		if ko_flag:
			AudioManager.play_sfx("ko_ding", 0.0)
			AudioManager.play_voice("ko_announcer")
		if heavy or ko_flag:
			hud.flash_speed_lines(0.16)
			_trigger_hitstop(0.065)
			_shake_t = 0.18
			_shake_amp = 0.26
		else:
			_trigger_hitstop(0.032)
			_shake_t = 0.08
			_shake_amp = 0.11


func _on_desk_impact(_desk: ThrowableDesk, target: Node3D, hit_pos: Vector3) -> void:
	if target == player:
		return
	_on_attack_hit(player, target, hit_pos, true, 32.0)


func _on_spoke_line(speaker: String, line: String) -> void:
	hud.show_speech(speaker, line)


func _on_player_ko() -> void:
	GameClock.paused = true
	hud.show_ko()


func _spawn_comic_fx(fx_name: String, pos: Vector3, height_m: float, life: float) -> void:
	var sp := SpriteLoader.make_sprite3d("res://assets/sprites/fx/%s.png" % fx_name, height_m, BaseMaterial3D.BILLBOARD_ENABLED)
	if sp.texture == null:
		sp.queue_free()
		return
	sp.position = pos
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp.render_priority = 5
	add_child(sp)
	var tw := create_tween()
	tw.tween_property(sp, "scale", Vector3(1.35, 1.35, 1.35), life)
	tw.parallel().tween_property(sp, "modulate:a", 0.0, life)
	tw.finished.connect(func(): sp.queue_free())


func _trigger_hitstop(real_seconds: float) -> void:
	if _hitstop_active:
		return
	_hitstop_active = true
	Engine.time_scale = 0.08
	await get_tree().create_timer(real_seconds, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false
