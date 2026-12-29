extends Node
## Safe, 1080p-preserving .png texture loader and Sprite3D factory for After Bell Brawl.
## Never downscales textures and never creates ColorRect/Polygon2D/CSGBox placeholders.

var _tex_cache: Dictionary = {}
var _missing_logged: Dictionary = {}


func load_png(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path]
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			tex = res
	elif FileAccess.file_exists(res_path):
		# Runtime fallback if a PNG was added outside editor reimport
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	if tex == null:
		if not _missing_logged.has(res_path):
			_missing_logged[res_path] = true
			push_warning("SpriteLoader: awaiting PNG asset at %s" % res_path)
	else:
		_tex_cache[res_path] = tex
	return tex


func make_sprite3d(res_path: String, world_height: float, billboard_mode: BaseMaterial3D.BillboardMode = BaseMaterial3D.BILLBOARD_DISABLED) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = billboard_mode
	var tex: Texture2D = load_png(res_path)
	if tex != null:
		sp.texture = tex
		var h: float = maxf(1.0, float(tex.get_height()))
		sp.pixel_size = world_height / h
	return sp


func make_shadow_blob(width_m: float, depth_m: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.shaded = false
	sp.double_sided = false
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp.render_priority = -2
	var tex: Texture2D = load_png("res://assets/sprites/fx/shadow_blob.png")
	if tex != null:
		sp.texture = tex
		var tw: float = maxf(1.0, float(tex.get_width()))
		var th: float = maxf(1.0, float(tex.get_height()))
		sp.pixel_size = 1.0
		sp.scale = Vector3(width_m / tw, depth_m / th, 1.0)
	return sp


func make_tiled_material(res_path: String, uv_scale: Vector3, cel_shader: Shader = null) -> Material:
	var tex: Texture2D = load_png(res_path)
	if cel_shader != null and tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = cel_shader
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("uv_scale", Vector2(uv_scale.x, uv_scale.y))
		return sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.roughness = 0.92
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if tex != null:
		mat.albedo_texture = tex
		mat.uv1_scale = uv_scale
	else:
		# Neutral subtle paper tone only if user hasn't dropped the floor PNG yet
		mat.albedo_color = Color(0.82, 0.85, 0.88, 1.0)
	return mat
