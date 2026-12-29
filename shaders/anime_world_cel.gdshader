shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_disabled;

// Lightweight gl_compatibility-friendly anime cel shader for seamless tiled floor/wall PNGs.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float shadow_band = 0.78;

void fragment() {
	vec4 tex = texture(albedo_tex, UV * uv_scale);
	ALBEDO = tex.rgb * tint.rgb;
	ROUGHNESS = 0.95;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float cel = smoothstep(0.05, 0.14, ndl);
	float shade = mix(shadow_band, 1.04, cel);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * shade * ATTENUATION * 0.55;
}
