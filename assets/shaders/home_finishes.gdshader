shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 tint : source_color;
uniform int finish = 0;
uniform float scale = 1.0;
varying vec3 pos;
varying vec3 local;
varying vec3 axis;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	u = u*u*(3.0-2.0*u);
	return mix(mix(hash(i), hash(i+vec2(1,0)), u.x), mix(hash(i+vec2(0,1)), hash(i+1.0), u.x), u.y);
}

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	local = VERTEX;
	axis = abs(NORMAL);
}

float band(float x, float size) {
	float aa = max(fwidth(x),0.0001);
	return 1.0 - smoothstep(size-aa*0.5, size+aa*0.5, abs(x));
}

void fragment() {
	vec2 p = axis.y > max(axis.x,axis.z) ? local.xz : vec2(axis.x>axis.z ? local.z : local.x,local.y);
	vec3 color = tint;
	float rough = .82;
	if (finish <= 1) {
		// Stagger the end joints and give every board its own grain phase.
		float seed = hash(floor(NODE_POSITION_WORLD.xz*16.0));
		float joint = 0.0;
		if (finish == 1) {
			p = pos.xz;
			float row = p.y/.295;
			float plank = p.x/2.18 + hash(vec2(floor(row),9.7));
			seed = hash(floor(vec2(row,plank)));
			vec2 d = (0.5-abs(fract(vec2(plank,row))-0.5))*vec2(2.18,.295);
			float gap = min(d.x,d.y);
			joint = 1.0-smoothstep(.001,.006+min(.01,fwidth(p.y)),gap);
			color *= 0.92+seed*.16;
		}
		vec2 t = p*scale+vec2(7.5,32.1)*seed;
		float drift = noise2(t*vec2(.84,4.)) + .21*noise2(t*vec2(3.,13.));
		float grain = noise2(vec2(t.x*1.4,t.y*63.+drift*4.));
		float fibers = noise2(vec2(t.x*4.,t.y*205.+drift*8.));
		float rings = sin(t.y*128.+drift*13.+grain*.58);
		color *= .84+drift*.105+grain*.13+fibers*.065+rings*.027;
		color *= 1.0 - joint*.37;
		rough = .58 + .16*grain + joint*.18;
	} else if (finish == 3) {
		float edge = smoothstep(0.,.80,pos.y);
		color *= .91 + .07*edge + .03*noise2(p*8.) + .017*noise2(p*120.);
	} else if (finish == 4) {
		vec2 stone = pos.xz*2.1;
		float vein = noise2(stone+noise2(stone*2.3)*.34);
		color *= .89 + vein*.14 + noise2(stone*41.)*.06 - .07*band(vein-.58,.009);
		rough = .37 + vein*.16;
	} else {
		// Wrap the weave around soft forms without UV seams.
		vec2 cloth = vec2(local.x+.37*local.z,local.y+local.z);
		if (finish == 5) {
			vec2 check = abs(fract(cloth*5.)-.5);
			float lines = band(check.x,.096)+band(check.y,.096);
			color = mix(color,vec3(1.,.88,.67),lines*.25);
		} else if (finish == 6) {
			float r = length(local.xz);
			float a = atan(local.z,local.x);
			float ring = r/scale;
			vec3 honey = vec3(.81,.53,.29);
			vec3 ink = vec3(.24,.39,.34);
			float petal = .5+.5*cos(a*16.);
			color = mix(color, honey,band(ring-.745-.048*petal,.018));
			color = mix(color, ink,max(band(ring-.93,.028),band(ring-.64,.009)));
			color = mix(color, honey,band(ring-.875,.007));
			color = mix(color, ink,band(abs(ring-.76)+abs(fract(a*2.54648)-.5)*.22,.05));
			color = mix(color, honey,band(ring-.37-.05*cos(a*8.),.014));
			color *= .97+.03*sin(r*370.)/(1.+fwidth(r)*220.);
		}
		vec2 freq = cloth*780.;
		float woven = sin(freq.x)*cos(freq.y)/(1.+length(fwidth(freq)));
		color *= .93 + woven*.16 + .09*noise2(cloth*116.) + .055*noise2(cloth*20.);
		rough = .94;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = .22;
}

