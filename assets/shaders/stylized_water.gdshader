shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.06, 0.28, 0.42, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.14, 0.62, 0.68, 1.0);
uniform vec4 foam_color : source_color = vec4(0.86, 0.97, 0.99, 1.0);
uniform vec2 flow_dir = vec2(0.0, 1.0);
uniform float flow_speed : hint_range(0.0, 3.0) = 0.55;
uniform float wave_scale : hint_range(0.2, 6.0) = 1.35;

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

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bank_v = abs(UV.x - 0.5) * 2.0;
	float rim_keep = 1.0 - smoothstep(0.62, 0.96, bank_v);
	VERTEX.y += (sin(wp.x * 1.9 + TIME * 2.2) * cos(wp.z * 1.7 - TIME * 1.9)) * 0.016 * rim_keep;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.x spans 0..1 across width -> shore distance!
	float bank = abs(UV.x - 0.5) * 2.0;
	vec2 wuv = v_world_pos.xz * wave_scale;
	// Along the steep chute, stretch the texture in the flow direction
	// and taper the surface streaks as they approach the mist.
	float chute = step(2.0, flow_speed);
	wuv.x += chute * .067*sin(wuv.y*2.0 + TIME*1.15);
	wuv *= mix(vec2(1.),vec2(1.58,.633),chute);
	float t = TIME * flow_speed;

	float n1 = vnoise(wuv + flow_dir * t);
	float n2 = vnoise(wuv * 1.85 - flow_dir * (t * 0.72) + vec2(4.1, 2.7));
	float nx = vnoise(wuv + vec2(0.08, 0.0) + flow_dir * t);
	float nz = vnoise(wuv + vec2(0.0, 0.08) + flow_dir * t);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(n1 - nx, 0.0, n1 - nz) * 0.24, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	float caustic = smoothstep(0.56, 0.78, n1 * 0.55 + n2 * 0.45);

	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.15, 0.92, bank * 0.78 + n1 * 0.28));
	water_col = mix(water_col, foam_color.rgb, caustic * 0.12 + fresnel * 0.18);

	// Animated shoreline foam ribbons near banks
	float shore_foam = smoothstep(0.74, 0.95, bank + (n2 - 0.5) * 0.22);
	water_col = mix(water_col, foam_color.rgb, shore_foam * 0.72);

	float glints = smoothstep(.68,.83,vnoise(wuv * vec2(2.7,11.) + t + n1*2.)) * smoothstep(.42,.64,n2);
	water_col = mix(water_col, foam_color.rgb, glints*.68);
	if (chute > .5) {
		float thread = vnoise(wuv*vec2(4.,1.35)+vec2(0.,-t*1.71));
		float foam = smoothstep(.76,.91,thread+.10*n1);
		water_col = mix(water_col, shallow_color.rgb, .18);
		water_col += vec3(.26,.43,.39)*foam*(1.-bank*.48);
		water_col *= .847;
	}
	ALBEDO = water_col;
	ROUGHNESS = mix(0.07, 0.24, shore_foam);
	SPECULAR = 0.68;
	EMISSION = (shallow_color.rgb * 0.18 + foam_color.rgb * (caustic * 0.08 + glints*mix(.24,.07,chute) + shore_foam * 0.16 + fresnel * 0.08));
}
