shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Dual Yuanyang Hotpot Broth Shader (shader-visual-polish: PCG hash, fBm boil eddies,
// exact Taiji S-curve split hidden beneath copper divider, warm/cool light contrast, telepathy wave).

uniform float pot_radius = 23.0;
uniform float s_amp = 5.4;

	// Spicy Sichuan Red Broth palette (rich glossy beef-tallow crimson + fiery chili oil glints!)
	uniform vec4 red_deep : source_color = vec4(0.46, 0.04, 0.018, 1.0);
	uniform vec4 red_oil : source_color = vec4(0.96, 0.22, 0.04, 1.0);
	uniform vec4 red_foam : source_color = vec4(1.0, 0.62, 0.18, 1.0);

	// Creamy Mushroom Clear Broth palette (velvety ivory bone-broth + warm golden oil pearls!)
	uniform vec4 white_deep : source_color = vec4(0.84, 0.78, 0.64, 1.0);
	uniform vec4 white_cream : source_color = vec4(0.97, 0.94, 0.84, 1.0);
	uniform vec4 white_foam : source_color = vec4(1.0, 0.99, 0.93, 1.0);

// Telepathy golden ripple wave across broth surface
uniform vec2 telepathy_origin = vec2(0.0, 0.0);
uniform float telepathy_radius = -10.0;
uniform float telepathy_alpha = 0.0;

varying vec3 v_world_pos;

float pcg_hash12(uvec2 p) {
	uvec2 v = p * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	return float(v.x >> 8u) * (1.0 / 16777215.0);
}

float vnoise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	vec2 u = f * f * (3.0 - 2.0 * f);
	uvec2 iu = uvec2(ivec2(i) + ivec2(32768));
	float a = pcg_hash12(iu);
	float b = pcg_hash12(iu + uvec2(1u, 0u));
	float c = pcg_hash12(iu + uvec2(0u, 1u));
	float d = pcg_hash12(iu + uvec2(1u, 1u));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		s += amp * vnoise(p);
		p = rot * p * 2.04 + vec2(3.7, 1.9);
		amp *= 0.5;
	}
	return s;
}

float s_divider_x(float z_pos) {
	float zn = clamp(z_pos / pot_radius, -1.0, 1.0);
	return s_amp * sin(zn * 3.14159265);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sx = s_divider_x(wp.z);
	float is_white = smoothstep(-0.35, 0.35, wp.x - sx);
	float t = TIME;

	// Stronger rolling boil on spicy red side, gentler simmer on milky clear side
	float boil_red = (sin(wp.x * 0.95 + t * 3.2) * cos(wp.z * 0.88 - t * 2.7)
		+ sin((wp.x - wp.z) * 1.45 + t * 4.4) * 0.45) * 0.085;
	float boil_white = (sin(wp.x * 0.72 - t * 2.1) * cos(wp.z * 0.78 + t * 1.8)
		+ sin((wp.x + wp.z) * 1.15 - t * 2.8) * 0.35) * 0.048;

	// Dampen heave near outer pot rim and S-divider for clean metal contact
	float r_edge = smoothstep(pot_radius, pot_radius - 1.6, length(wp.xz));
	float wall_d = smoothstep(0.35, 1.4, abs(wp.x - sx));
	float heave = mix(boil_red, boil_white, is_white) * r_edge * wall_d;
	VERTEX.y += heave;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float sx = s_divider_x(xz.y);
	float side_signed = xz.x - sx;
	float is_white = smoothstep(-0.18, 0.18, side_signed);
	float wall_dist = abs(side_signed);
	float rim_dist = pot_radius - length(xz);

	float t = TIME;

	// Domain-warped organic broth motion (zero plastic grid!)
	vec2 warp = vec2(
		fbm(xz * 0.24 + vec2(t * 0.22, -t * 0.18)),
		fbm(xz * 0.24 + vec2(-t * 0.16, t * 0.24) + vec2(7.3, 4.1))
	);
	vec2 p_red = xz * 0.44 + (warp - 0.5) * 2.1 + vec2(0.0, -t * 0.38);
	vec2 p_white = xz * 0.34 + (warp - 0.5) * 1.4 + vec2(t * 0.14, t * 0.22);

	// --- Red Spicy Beef-Tallow Broth ---
	float r_n1 = fbm(p_red);
	float r_n2 = vnoise(xz * 1.35 + vec2(t * 0.72, -t * 0.65) + warp * 1.8);
	float oil_glint = smoothstep(0.56, 0.80, r_n1 * 0.62 + r_n2 * 0.38);
	float boil_cell_r = smoothstep(0.70, 0.88, vnoise(xz * 1.85 + vec2(-t * 1.15, t * 1.35)));
	vec3 col_red = mix(red_deep.rgb, red_oil.rgb, smoothstep(0.24, 0.78, r_n1 * 0.75 + r_n2 * 0.35));
	col_red = mix(col_red, red_foam.rgb, oil_glint * 0.34 + boil_cell_r * 0.42);

	// --- Clear Creamy Mushroom Bone Broth ---
	float w_n1 = fbm(p_white);
	float w_n2 = vnoise(xz * 1.05 - vec2(t * 0.38, t * 0.42) + warp * 1.2);
	float oil_pearl = smoothstep(0.68, 0.86, w_n2 * 0.60 + w_n1 * 0.40);
	float boil_cell_w = smoothstep(0.74, 0.90, vnoise(xz * 1.45 + vec2(t * 0.65, -t * 0.78)));
	vec3 col_white = mix(white_deep.rgb, white_cream.rgb, smoothstep(0.20, 0.78, w_n1 * 0.72 + w_n2 * 0.38));
	// Warm golden chicken-oil shimmer rings floating in creamy soup
	col_white = mix(col_white, vec3(0.99, 0.88, 0.56), oil_pearl * 0.26);
	col_white = mix(col_white, white_foam.rgb, boil_cell_w * 0.36);

	// Simmering edge foam hugging outer copper pot wall & S-shaped divider
	float edge_noise = (r_n2 - 0.5) * 0.42;
	float edge_foam = max(
		smoothstep(1.35, 0.12, rim_dist + edge_noise),
		smoothstep(1.25, 0.25, wall_dist + edge_noise)
	);
	col_red = mix(col_red, red_foam.rgb, edge_foam * 0.68);
	col_white = mix(col_white * 0.82, white_foam.rgb * 0.86, edge_foam * 0.66);

	vec3 final_col = mix(col_red, col_white, is_white);
	float final_rough = mix(mix(0.14, 0.34, edge_foam), mix(0.24, 0.40, edge_foam), is_white);
	vec3 final_emit = mix(
		red_oil.rgb * (0.18 + oil_glint * 0.22 + boil_cell_r * 0.18) + red_foam.rgb * (edge_foam * 0.12),
		white_cream.rgb * (0.025 + boil_cell_w * 0.03) + vec3(1.0, 0.90, 0.68) * (oil_pearl * 0.03),
		is_white
	);

	// Telepathy golden expanding ripple across broth surface
	if (telepathy_alpha > 0.005) {
		float td = length(xz - telepathy_origin);
		float ring = exp(-pow((td - telepathy_radius) / 0.85, 2.0)) * telepathy_alpha;
		vec3 gold_wave = vec3(1.0, 0.90, 0.46);
		final_col = mix(final_col, gold_wave, clamp(ring * 0.72, 0.0, 1.0));
		final_emit += gold_wave * ring * 1.45;
	}

	// Analytical surface tension ripple relief for glistening chili oil glints & broth swirls
	float r_hdx = vnoise(xz * 1.35 + vec2(0.09, 0.0) + vec2(t * 0.72, -t * 0.65) + warp * 1.8);
	float r_hdz = vnoise(xz * 1.35 + vec2(0.0, 0.09) + vec2(t * 0.72, -t * 0.65) + warp * 1.8);
	float oil_bump = mix(0.28, 0.14, is_white);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(r_n2 - r_hdx, 0.0, r_n2 - r_hdz) * oil_bump, 0.0)).xyz);

	ALBEDO = final_col;
	ROUGHNESS = final_rough;
	SPECULAR = mix(0.72, 0.46, is_white);
	EMISSION = final_emit;
}
