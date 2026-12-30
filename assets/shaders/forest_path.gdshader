shader_type spatial;
render_mode cull_disabled;
varying vec2 p;
void vertex(){
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
float grit(vec2 q){
	vec3 v = fract(q.xyx * vec3(.1031,.11369,.13787));
	v += dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float patch(vec2 q){
	vec2 i = floor(q);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(q));
	return mix(mix(grit(i),grit(i+vec2(1,0)),f.x),mix(grit(i+vec2(0,1)),grit(i+1.),f.x),f.y);
}
void fragment(){
	float grain = patch(p*33.);
	float soil = patch(p*1.17)+patch(p*5.9)*.4;
	ALBEDO = COLOR.rgb*(.775+.18*soil+.135*grain);
	ROUGHNESS = .83+.15*grain;
	SPECULAR = .13;
}
