shader_type spatial;
render_mode cull_disabled;

uniform vec3 tea_color : source_color;
uniform float fall = 0.5;
varying float ribbon;

void vertex() {
	// A widening, tumbling stream leaves the beak and accelerates toward the cup.
	float t = 1.0 - VERTEX.y;
	float q = t * t * 0.72 + t * 0.28;
	float pulse = sin(24.0 * t - TIME * 14.0);
	float radius = mix(0.025, 0.012, sqrt(t)) + 0.0016 * pulse + 0.009 * smoothstep(0.90, 1.0, t);
	vec2 axis = VERTEX.xz;
	VERTEX.xz *= radius;
	VERTEX.x += 0.14 * (1.0 - t * 1.15) + 0.004 * pulse * sin(3.14159*t);
	VERTEX.y = -q * fall;
	VERTEX.z += 0.003*sin(19.0*t - TIME * 9.0)*t;
	NORMAL = normalize(vec3(axis.x, -axis.x*0.161/(fall * (1.44*t+0.28)), axis.y));
	ribbon = pulse * 0.5 + 0.5;
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0), 2.5);
	ALBEDO = mix(tea_color * (0.69+0.15*ribbon), vec3(1.0,0.92,0.7), edge*.43);
	EMISSION = tea_color * 0.1;
	ROUGHNESS = 0.20;
	SPECULAR = 0.66;
}
