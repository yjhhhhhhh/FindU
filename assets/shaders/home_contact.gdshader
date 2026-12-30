shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float opacity = .34;
uniform float power = 2.;
void fragment() {
	vec2 d = abs(UV * 2. - 1.);
	float dist = pow(pow(d.x,power)+pow(d.y,power),1./power);
	ALBEDO = vec3(.105,.047,.039);
	ALPHA = opacity*(1.0-smoothstep(.26,1.,dist));
}
