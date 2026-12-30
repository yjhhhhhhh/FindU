shader_type spatial;
render_mode unshaded, cull_disabled;
varying float height;
varying float flicker;
void vertex() {
	float h = VERTEX.y;
	float phase = MODEL_MATRIX[3].x * 12.7 + MODEL_MATRIX[3].z * 7.3;
	float t = TIME*5.0 + phase;
	float wave = sin(t-7.0*h) + 0.48*sin(t*1.72-14.0*h);
	VERTEX.x += 0.14 * h * h * wave;
	VERTEX.z += 0.062 * h * sin(4.0*h - t*1.14);
	VERTEX.y *= 1.0 + 0.09*sin(t) + 0.045*sin(t*2.8);
	height = h;
	flicker = wave;
}
void fragment() {
	float facing = abs(dot(NORMAL,VIEW));
	float h = clamp(height + 0.27*(1.0-facing) + flicker*0.053, 0.0, 1.0);
	vec3 hot = mix(vec3(1.0,0.98,0.46),vec3(1.0,0.39,0.016),smoothstep(0.12,0.52,h));
	ALBEDO = mix(hot,vec3(0.94,0.029,0.005),smoothstep(0.39,0.88,h));
	EMISSION = ALBEDO * 0.25;
}
