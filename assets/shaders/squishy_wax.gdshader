shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Base silicone core appearance
uniform vec4 core_color : source_color = vec4(1.0, 0.88, 0.82, 1.0);
uniform sampler2D core_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float use_core_tex = 0.0;
uniform float core_roughness = 0.24;
uniform float core_metallic = 0.0;
uniform float is_face_detail = 0.0;

// Unified toy-local transform so every child mesh (head, hair, glasses, face, body)
// deforms and cracks together as ONE seamless soft body!
uniform mat4 toy_inv_xform = mat4(1.0);

// 4 simultaneous slow-rebound viscoelastic finger dents
uniform vec4 dent_pos_depth[4];
uniform vec4 dent_dir_rad[4];

// Whole-body squash-and-stretch (progressive drop compression / table press-down / lift stretch) + inertia shear
uniform vec3 pull_origin;
uniform vec3 pull;
uniform float jiggle_squash = 0.0;
uniform vec2 jiggle_shear = vec2(0.0, 0.0);
uniform float is_airborne = 0.0;

// Continuous 3D spherical surface wax-damage map (96x48 equirectangular, ZERO gaps/dead seams!)
uniform sampler2D wax_damage_map : filter_linear, repeat_enable;

// Re-dipping warm wax wave animation
uniform float dip_active = 0.0;
uniform float dip_wave_y = -0.4;

varying vec3 v_toy_pos;
varying vec3 v_toy_nrm;

vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

vec3 voronoi3d(vec3 x) {
	vec3 n = floor(x);
	vec3 f = fract(x);
	float md1 = 8.0;
	float md2 = 8.0;
	vec3 best_cell = vec3(0.0);

	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec3 g = vec3(float(i), float(j), float(k));
				vec3 o = hash33(n + g);
				vec3 r = g + o - f;
				float d = dot(r, r);
				if (d < md1) {
					md2 = md1;
					md1 = d;
					best_cell = n + g;
				} else if (d < md2) {
					md2 = d;
				}
			}
		}
	}
	float f1 = sqrt(md1);
	float f2 = sqrt(md2);
	float cid = hash33(best_cell).x;
	return vec3(f1, f2 - f1, cid);
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 local_p = (toy_inv_xform * vec4(world_pos, 1.0)).xyz;
	vec3 world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 local_n = normalize((toy_inv_xform * vec4(world_nrm, 0.0)).xyz);

	v_toy_pos = local_p;
	v_toy_nrm = local_n;

	// 1. Accumulate up to 4 independent slow-rising viscoelastic finger dents + volume-conserving bulge
	float floor_guard = mix(smoothstep(0.0, 0.14, local_p.y), 1.0, is_airborne);
	vec3 disp_local = vec3(0.0);
	vec3 n_tilt_accum = vec3(0.0);

	for (int s = 0; s < 4; s++) {
		float d_depth = dent_pos_depth[s].w;
		if (d_depth <= 0.001) {
			continue;
		}
		vec3 d_pos = dent_pos_depth[s].xyz;
		vec3 pdir = normalize(dent_dir_rad[s].xyz + vec3(0.0001));
		float r = max(dent_dir_rad[s].w, 0.10);

		vec3 delta_p = local_p - d_pos;
		float dist = length(delta_p);
		float u = dist / r;
		float indent_w = exp(-u * u * 2.05);
		float rim = (u - 0.96) / 0.45;
		float bulge_ring = exp(-rim * rim);

		vec3 radial = delta_p - pdir * dot(delta_p, pdir);
		float rad_len = length(radial);
		vec3 radial_dir = rad_len > 0.001 ? (radial / rad_len) : local_n;

		disp_local += pdir * (d_depth * 0.258 * indent_w * (0.35 + 0.65 * floor_guard));
		disp_local += radial_dir * (d_depth * 0.077 * bulge_ring);
		disp_local += local_n * (d_depth * 0.038 * bulge_ring * floor_guard);
		n_tilt_accum -= radial_dir * (d_depth * indent_w * u * 1.65);
	}

	float disp_len = length(disp_local);
	if (disp_len > 0.30) {
		disp_local = disp_local * (0.30 / disp_len);
	}

	// 2. Whole-body squash/stretch (height-based drop pancake, table press-down, airborne lift stretch)
	float h_factor = clamp(local_p.y / 1.10, 0.0, 1.28);
	float squash_y = clamp(1.0 - jiggle_squash, 0.44, 1.12);
	float expand_xz = 1.0 / sqrt(squash_y);
	vec3 jiggled = vec3(
		local_p.x * expand_xz + jiggle_shear.x * h_factor * 0.13,
		local_p.y * squash_y,
		local_p.z * expand_xz + jiggle_shear.y * h_factor * 0.13
	);
	vec3 span = local_p - pull_origin;
	float stretch = exp(-dot(span,span)*3.36) * floor_guard;
	vec3 final_local = jiggled + disp_local * (1.0-0.94*length(pull)) + pull*stretch;
	n_tilt_accum += 4.6 * stretch * dot(local_n, pull) * span;
	float min_y = mix(0.002, -0.08, is_airborne);
	final_local.y = max(min_y, final_local.y);

	vec3 offset_local = final_local - local_p;
	mat3 toy_to_world_rot = inverse(mat3(toy_inv_xform));
	vec3 offset_world = toy_to_world_rot * offset_local;
	mat3 world_to_mesh_rot = inverse(mat3(MODEL_MATRIX));
	VERTEX += world_to_mesh_rot * offset_world;

	vec3 n_tilt = normalize(local_n + n_tilt_accum);
	vec3 n_world = normalize(toy_to_world_rot * n_tilt);
	NORMAL = normalize(world_to_mesh_rot * n_world);
}

void fragment() {
	vec4 base_c = core_color;
	if (use_core_tex > 0.5) {
		vec4 tex_c = texture(core_tex, UV);
		if (tex_c.a < 0.06) {
			discard;
		}
		base_c = vec4(tex_c.rgb * core_color.rgb, tex_c.a);
	}

	// True rich original silicone color (NO milky white fresnel washout once wax is peeled!)
	float micro_g = (hash33(floor(v_toy_pos * 180.0)).x - 0.5) * 0.022;
	vec3 silicone_col = clamp(base_c.rgb + vec3(micro_g), vec3(0.0), vec3(1.0));
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	// Continuous 3D spherical wax damage lookup (ZERO dead gaps between zones — click anywhere to peel 100%!)
	vec3 d_dir = normalize(v_toy_pos - vec3(0.0, 0.56, 0.0) + vec3(0.0, 0.0001, 0.0));
	float u_s = atan(d_dir.x, d_dir.z) / (2.0 * PI) + 0.5;
	float v_s = clamp(asin(clamp(d_dir.y, -1.0, 1.0)) / PI + 0.5, 0.015, 0.985);
	float local_dmg = clamp(texture(wax_damage_map, vec2(u_s, v_s)).r, 0.0, 1.0);

	// Multi-scale 3D Voronoi paraffin wax spiderweb cracks & CLEAN 100% peeling!
	vec3 v_main = voronoi3d(v_toy_pos * 6.8 + vec3(1.3, 0.7, 2.1));
	vec3 v_fine = voronoi3d(v_toy_pos * 15.5 + vec3(4.2, 2.6, 0.9));
	float edge_main = v_main.y;
	float edge_fine = v_fine.y;
	float shard_id = v_main.z;
	float sub_id = v_fine.z;

	// Decisive peel fade: once local_dmg reaches 0.76, ALL white wax & chalk rim vanish to 0.000!
	float full_peel = 1.0 - smoothstep(0.54, 0.76, local_dmg);

	float crack_appear = smoothstep(0.07, 0.22, local_dmg) * full_peel;
	float main_w = mix(0.026, 0.145, smoothstep(0.08, 0.65, local_dmg));
	float fine_w = mix(0.015, 0.115, smoothstep(0.24, 0.68, local_dmg));

	float crack_line_main = (1.0 - smoothstep(main_w * 0.55, main_w, edge_main)) * crack_appear;
	float crack_line_fine = (1.0 - smoothstep(fine_w * 0.50, fine_w, edge_fine)) * smoothstep(0.22, 0.46, local_dmg) * full_peel;
	float crack_mask = clamp(max(crack_line_main, crack_line_fine * 0.85), 0.0, 1.0);

	float chalk_rim = (1.0 - smoothstep(main_w, main_w + 0.048, edge_main)) * crack_appear * (1.0 - crack_line_main);

	float flake_thresh = smoothstep(0.18, 0.66, local_dmg);
	float shard_keep = smoothstep(flake_thresh - 0.06, flake_thresh + 0.06, shard_id * 0.72 + sub_id * 0.28);
	float wax_present = shard_keep * (1.0 - crack_mask * 0.96) * full_peel;

	float dip_meniscus = 0.0;
	if (dip_active > 0.5) {
		float wave_edge = dip_wave_y - v_toy_pos.y + sin(v_toy_pos.x * 11.0 + v_toy_pos.z * 9.0) * 0.035;
		float dip_cover = smoothstep(-0.04, 0.05, wave_edge);
		dip_meniscus = exp(-pow(abs(wave_edge) / 0.045, 2.0));
		wax_present = mix(wax_present, 1.0, dip_cover);
		crack_mask *= (1.0 - dip_cover);
		chalk_rim *= (1.0 - dip_cover);
	}

	float base_wax_opacity = is_face_detail > 0.5 ? 0.50 : 0.80;
	float wax_alpha = clamp(wax_present * base_wax_opacity, 0.0, 0.84);
	vec3 wax_col = vec3(0.975, 0.968, 0.945) + vec3(micro_g * 0.9);
	wax_col = mix(wax_col, vec3(1.0, 0.99, 0.96), fresnel * 0.48);
	wax_col = mix(wax_col, vec3(1.0, 1.0, 0.99), chalk_rim * 0.72);

	// Subtle crevice shadow ONLY where wax shell still borders the crack; 0 when fully peeled!
	vec3 core_with_crevice = silicone_col * (1.0 - crack_mask * 0.14 * full_peel);
	vec3 final_albedo = mix(core_with_crevice, wax_col, wax_alpha);
	final_albedo = mix(final_albedo, vec3(1.0, 0.985, 0.93), dip_meniscus * 0.52);

	// Subtle crystalline paraffin relief along unpeeled wax glaze and crack rims
	float wax_relief = (v_main.x * 0.6 + v_fine.x * 0.4) * (wax_alpha + chalk_rim * 0.5);
	NORMAL = normalize(NORMAL + normalize(v_toy_nrm + vec3(0.001)) * ((wax_relief - 0.35) * 0.12));

	ALBEDO = final_albedo;
	// Peeled silicone has crisp satin-gel sheen (0.28 roughness, modest specular) so true vibrant colors never wash out to white!
	float rough_val = mix(core_roughness, 0.44, wax_alpha);
	rough_val = mix(rough_val, 0.66, chalk_rim * 0.75);
	rough_val = mix(rough_val, 0.12, dip_meniscus);
	ROUGHNESS = clamp(rough_val, 0.10, 0.85);
	METALLIC = mix(core_metallic, 0.0, wax_alpha);
	SPECULAR = mix(0.42, 0.34, wax_alpha);
	RIM = mix(0.08, 0.22, wax_alpha);
	RIM_TINT = 0.25;
}
