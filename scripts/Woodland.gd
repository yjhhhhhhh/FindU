extends RefCounted
class_name Woodland

## The same sapling has a stationary trunk and a separate crown for wind.
## Instances reuse meshes. All placement uses private seeded RNGs.
static var library := {}


static func _radial(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))


static func _trunk() -> ArrayMesh:
	var b := CraftMesh.new()
	var bark := Color("754131")
	var fork := Vector3(.065,1.26,-.08)
	b.tube(Vector3.DOWN*.07,fork,.36,.224,bark,11)
	b.tube(fork,Vector3(-.08,2.75,.1),.229,.089,bark,10)
	for i in range(6):
		var r := _radial(2.4*i)
		b.tube(r*.75+Vector3.DOWN*.042,r*.15+Vector3.UP*(.34+i*.048),.048,.196,bark.darkened(.09),7)
		var limb := Vector3(.01,1.19+i*.15,-.05)
		var elbow := limb+r*.59+Vector3.UP*.38
		b.tube(limb,elbow,.153,.082,bark,7)
		b.tube(elbow,elbow+r*.33+Vector3.UP*.48,.085,.031,bark,6)
		for k in range(4):
			b.leaf(r*.36,r.rotated(Vector3.UP,k*.78-1.1)*(.34+.065*k)+Vector3.UP*.13,.091,.16,Color("5d9446"))
	return b.mesh()


static func _pine(col: Color) -> ArrayMesh:
	var b := CraftMesh.new()
	for layer in range(4):
		var y := -.43 + layer*.665
		var radius := 1.39-.217*layer
		var center := Vector3(.047*layer,y,.045*sin(layer))
		var tone := col.darkened(.21-.064*layer)
		var tips := 13-layer
		var count := tips*4
		var prev := PackedVector3Array()
		for ring in range(4):
			var row := PackedVector3Array()
			for i in range(count):
				var a := TAU*i/count + layer*.44
				var scallop := .5+.5*cos(i*PI*.5)
				var wave := .08*sin(a*3.+layer)+.045*sin(a*7.)
				var d := radius*(.79+.21*scallop+wave)
				var r: float = [.38*radius,d,.56*d,.035][ring]
				var h: float = [.14,.20*(1.-scallop)+wave,.49+.09*scallop,1.31][ring]
				row.append(center+_radial(a)*r+Vector3.UP*h)
			if ring > 0:
				for i in range(count):
					var j := (i+1)%count
					var c := tone.lightened(.024*(ring-1)+.025*sin(i*1.7))
					b.quad(prev[i],prev[j],row[j],row[i],c.darkened(.35) if ring == 1 else c,
						Vector3.DOWN if ring == 1 else Vector3.UP)
			prev = row
	return b.mesh()


static func _grove(col: Color, bush: bool) -> ArrayMesh:
	var b := CraftMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 807
	for k in range(8):
		var top := k == 7
		var c := _radial(k*2.4)*(.0 if top else .67) + Vector3.UP*(1.31 if top else .6+.26*sin(k*5.1))
		var rad := Vector3(.83,.72,.84)*rng.randf_range(.80,1.13)
		if bush:
			c = c*Vector3(.57,.47,.57) + Vector3.UP*.036
			rad *= .585
		var shade := col.lightened(.1 if top else rng.randf_range(-.08,.052))
		b.lobe(c,rad,shade,10,6,.14)
		for i in range(16):
			var d := (_radial(i*2.4)+Vector3.UP*rng.randf_range(-.18,1.31)).normalized()
			var p := c + rad*d*.94
			var s := .58 if bush else 1.
			var span := d*s*.29
			b.leaf(p,span+Vector3.UP*.12*s,.118*s,.086*s,shade.lightened(.13))
			b.leaf(p,span.rotated(Vector3.UP,.84),.086*s,.05*s,shade.lightened(.065))
			if bush and i%4 == 0:
				b.lobe(p+d*.058,Vector3.ONE*.055,Color("f25d50") if i%8 else Color("ffc55d"),7,4)
	return b.mesh()


static func tree(parent: Node3D, pine: bool, col: Color) -> Node3D:
	if not library.has("trunk"):
		library.trunk = _trunk()
	CraftMesh.put(parent,library.trunk)
	var key := ("pine" if pine else "broad")+col.to_html()
	if not library.has(key):
		library[key] = _pine(col) if pine else _grove(col,false)
	return CraftMesh.put(parent,library[key],Vector3.UP*1.65)


static func bush(parent: Node3D) -> void:
	if not library.has("berry"):
		library.berry = _grove(Color("428853"),true)
	CraftMesh.put(parent,library.berry)


static func stone(parent: Node3D, autumn: bool) -> void:
	var key := "ochre" if autumn else "slate"
	if not library.has(key):
		var b := CraftMesh.new()
		var base := Color("99624b") if autumn else Color("758091")
		for i in range(3):
			var p := Vector3.ZERO if i == 0 else _radial(i*3.54)*.7
			var s := 1.0 if i == 0 else .56
			b.lobe(p+Vector3.UP*.29*s,Vector3(.84,.58,.71)*s,base,9,5,.15)
			b.lobe(p+Vector3.UP*.713*s,Vector3(.54,.158,.47)*s,Color("bd7730") if autumn else Color("638744"),9,4,.21)
		library[key] = b.mesh()
	CraftMesh.put(parent,library[key])


static func _plants(kind: int, autumn: bool) -> ArrayMesh:
	var b := CraftMesh.new()
	var sage := Color("c68332") if autumn else Color("4f934a")
	if kind <= 2:
		for i in range(12):
			var d := _radial(i*2.4)
			var p := d*(.12 if i%2 else .03)
			var v := d*(.12+.085*sin(i))+Vector3.UP*(.19+.074*cos(i*1.7))
			b.leaf(p,v,.036,.053,sage.lightened(.12*sin(i)))
		if kind > 0:
			for i in range(3):
				var p := _radial(2.4*i)*.205+Vector3.UP*(.225+.075*i)
				b.tube(p*.43-Vector3.UP*.17,p,.012,.009,sage,4)
				for j in range(6):
					b.leaf(p,_radial(j*TAU/6.)*.116+Vector3.UP*.025,.046,.014,Color("fff2b8") if kind == 1 else Color("ff95a2"))
				b.lobe(p+Vector3.UP*.018,Vector3(.045,.034,.045),Color("ffb82e"),6,3)
	elif kind == 3:
		for i in range(5):
			var d := _radial(2.4*i)
			var p := d*.12
			var s := .68+.28*cos(i)
			b.leaf(p,d*.48*s+Vector3.UP*.22*s,.077,.19,sage.lightened(.08))
			for k in range(5):
				var t := k*.17+.06
				var start := p + d*.48*s*t + Vector3.UP*(.22*s*t+minf(t,1.-t)*.38)
				for side in [-1.,1.]:
					b.leaf(start,d.rotated(Vector3.UP,side*.87)*s*(.24-.022*k)+Vector3.UP*.075,.043,.02,sage.lightened(.12))
	elif kind == 4:
		b.lobe(Vector3.ZERO,Vector3(.12,.064,.082),Color("af9174") if autumn else Color("a6a291"),7,4)
	else:
		for i in range(4):
			var p := _radial(i*2.4)*.23
			for k in range(5):
				b.leaf(p+Vector3.UP*.025,_radial(i*2.4+k*.64)*.134,.036,.016,Color("faa933") if i%2 else Color("d65326"))
	return b.mesh()


static func _scatter(parent: Node, scatter: Array, autumn: bool) -> void:
	for k in range(scatter.size()):
		if scatter[k].is_empty():
			continue
		var key := "plant%d%s" % [k,autumn]
		if not library.has(key):
			library[key] = _plants(k,autumn)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = library[key]
		mm.instance_count = scatter[k].size()
		for i in range(mm.instance_count):
			mm.set_instance_transform(i,scatter[k][i])
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(m)


static func _place(scatter: Array, rng: RandomNumberGenerator, k: int, p: Vector3, size: float) -> void:
	scatter[k].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),p))


static func _on_water(p: Vector3, level: int) -> bool:
	return (level == 1 and absf(p.x-7.5)<1.63) or (level == 2 and absf(p.length()-9.5)<1.45)


static func meadow(parent: Node, half_extents: Vector2, level: int, height := 0.) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9224+level
	var scatter := [[],[],[],[],[],[]]
	var origin := Vector3.UP*height
	var clear: Dictionary = parent.get_meta(&"trail_clear",{})
	for i in range(int(half_extents.x*half_extents.y*.53)):
		var center := Vector3(rng.randf_range(-half_extents.x,half_extents.x),0,rng.randf_range(-half_extents.y,half_extents.y))
		for k in range(rng.randi_range(3,8)):
			var p := center+_radial(rng.randf()*TAU)*rng.randf_range(.04,1.35)
			if _on_water(p,level) or clear.has(Vector2i(roundi(p.x*2.),roundi(p.z*2.))):
				continue
			var kind: int = [0,0,0,0,0,0,3,4,1,2][rng.randi()%10]
			if level == 3 and k%3 == 0:
				kind = 5
			_place(scatter,rng,kind,origin+p,rng.randf_range(.48,1.1))
	_scatter(parent,scatter,level == 3)


static func trail(parent: Node, route: Array, level: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 537+level
	var scatter := [[],[],[],[],[],[]]
	var strip := CraftMesh.new()
	var sand := Color("cf9963") if level == 3 else Color("c7aa79")
	var line := PackedVector3Array()
	for i in range(route.size()-1):
		var a: Vector3 = route[i]
		var b: Vector3 = route[i+1]
		var intervals := maxi(4,ceili(a.distance_to(b)*3.6))
		for k in range(intervals):
			var p := a.cubic_interpolate(b,route[maxi(i-1,0)],route[mini(i+2,route.size()-1)],float(k)/intervals)
			line.append(Vector3(p.x,0,p.z))
	line.append(route[-1])
	# Round both ends into small clearings and reserve the walking surface.
	for end in [0,-1]:
		var start := line[end]
		var direction := (start-line[1 if end==0 else -2]).normalized()
		for k in range(1,7):
			var tip := start + direction * (.24*k)
			if end == 0:
				line.insert(0,tip)
			else:
				line.append(tip)
	var clear := {}
	for v in line:
		var key := Vector2i(roundi(v.x*2.),roundi(v.z*2.))
		for dx in range(-1,2):
			for dz in range(-1,2):
				clear[key+Vector2i(dx,dz)] = true
	parent.set_meta(&"trail_clear",clear)
	var prev := PackedVector3Array()
	for i in range(line.size()):
		var p := line[i]
		var tangent := line[mini(line.size()-1,i+1)]-line[maxi(0,i-1)]
		var right := tangent.cross(Vector3.UP).normalized()
		var width := .91+.104*sin(i*.19)+rng.randf_range(-.054,.054)
		var dist := mini(i,line.size()-1-i)
		width *= sqrt(maxf(.001,1.-pow(maxf(0.,1.-dist*.25),2.)))
		var row := PackedVector3Array()
		for u in [-1.,-.84,-.42,.42,.84,1.]:
			row.append(p+right*u*width+Vector3.UP*(.021-.017*absf(u)))
		if i > 0 and not _on_water(p,level) and not _on_water(line[i-1],level):
			for j in range(5):
				var color := sand.darkened(.22 if j in [0,4] else .04 if j in [1,3] else 0.)
				strip.quad(prev[j],prev[j+1],row[j+1],row[j],color,Vector3.UP)
		prev = row
		for side in [-1,1]:
			var border: Vector3 = p + side*right*rng.randf_range(.72,1.08)*width
			if _on_water(border,level):
				continue
			if rng.randf() < .71:
				_place(scatter,rng,4,border+Vector3.UP*.014,rng.randf_range(.36,1.12))
			if rng.randf() < .49:
				var k: int = [0,0,3,5 if level==3 else 0,1,2][rng.randi()%6]
				_place(scatter,rng,k,border+right*side*rng.randf_range(.09,.83),rng.randf_range(.57,1.03))
	var trail_mat := ShaderMaterial.new()
	trail_mat.shader = preload("res://assets/shaders/forest_path.gdshader")
	CraftMesh.put(parent,strip.mesh(),Vector3.ZERO,trail_mat)
	_scatter(parent,scatter,level == 3)


# Pools of lilies and naturally grouped reeds in the local space of the water.
static func banks(water: Node3D, width: float, length: float, bridge_z: float) -> void:
	var detail := CraftMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1659
	var scatter := [[],[],[],[],[],[]]
	for sign_x in [-1.,1.]:
		for i in range(int(length*1.9)):
			var z := rng.randf_range(-length*.49,length*.49)
			if absf(z-bridge_z) < 1.18:
				continue
			var p := Vector3((width*.5+rng.randf_range(-.03,.3))*sign_x,-.03,z)
			for j in range(5):
				var leaf := _radial(j*2.4)*rng.randf_range(.07,.24)
				detail.leaf(p,leaf+Vector3.UP*rng.randf_range(.14,.37),.032,.07,Color("719945") if j%2 else Color("3d7846"))
				var root: Vector3 = p+_radial(j*2.3)*rng.randf_range(.14,.45)+Vector3.RIGHT*.25*sign_x
				_place(scatter,rng,[0,3,1,2,0][j],root,rng.randf_range(.65,1.12))
			if i%2==0:
				detail.lobe(p,Vector3(.21,.12,.28)*rng.randf_range(.66,1.16),Color("778581"),8,4,.13)
			if i%4 == 1:
				var center := Vector3(sign_x*width*.28,.027,z)
				for k in range(3):
					var pad := center if k==0 else center+_radial(k*1.9)*.27
					var rad := .178-.033*k
					for j in range(14):
						detail.tri(pad,pad+_radial(j*.416+k)*rad+Vector3.UP*.014,pad+_radial((j+1)*.416+k)*rad+Vector3.UP*.014,Color("45956a") if j%2 else Color("43895b"),Vector3.UP)
				for j in range(11):
					detail.leaf(center,_radial(j*2.4)*(.105 if j<7 else .068)+Vector3.UP*(.065 if j<7 else .115),.032,.005,Color("ffabc5") if j<7 else Color("fff2d5"))
				detail.lobe(center+Vector3.UP*.08,Vector3(.043,.042,.043),Color("ffb53a"))
	CraftMesh.put(water,detail.mesh())
	_scatter(water,scatter,false)


static func hedgehog(hh: Node3D) -> void:
	var fur := HomeFurniture3D.mat(Color("754835"))
	var face := HomeFurniture3D.mat(Color("f4d4a8"))
	var black := HomeFurniture3D.mat(Color("301e1b"),.22)
	HomeFurniture3D.sphere(hh,Vector3(0,.216,-.043),Vector3(.72,.425,.934),fur)
	HomeFurniture3D.sphere(hh,Vector3(0,.196,.34),Vector3(.459,.358,.544),face,20)
	HomeFurniture3D.sphere(hh,Vector3(0,.162,.53),Vector3(.262,.201,.262),face)
	HomeFurniture3D.sphere(hh,Vector3(0,.194,.652),Vector3(.117,.092,.082),black)
	for sign_x in [-1.,1.]:
		HomeFurniture3D.sphere(hh,Vector3(sign_x*.145,.242,.548),Vector3(.069,.076,.072),black)
		HomeFurniture3D.sphere(hh,Vector3(sign_x*.138,.26,.578),Vector3.ONE*.019,HomeFurniture3D.mat(Color.WHITE))
		HomeFurniture3D.sphere(hh,Vector3(sign_x*.209,.06,.273),Vector3(.161,.12,.252),face)
	var quills := CraftMesh.new()
	for i in range(97):
		var a := i*2.39996
		var r := sqrt(i/97.)
		var n := Vector3(cos(a)*r,sqrt(1.-r*r),sin(a)*r)
		var base := Vector3(0,.206,-.049)+n*Vector3(.34,.20,.424)
		var tint: Color = [Color("784732"),Color("553628"),Color("976344")][i%3]
		var tip := base+n*.119+Vector3(0,.032,-.082)
		quills.tube(base,tip,.066,.008,tint,6)
		quills.tube(tip.lerp(base,.23),tip,.023,.002,Color("e4bb87"),6)
	for d in [-1.,1.]:
		quills.lobe(Vector3(.188*d,.321,.374),Vector3(.072,.069,.033),Color("9a6243"))
		quills.lobe(Vector3(.188*d,.321,.393),Vector3(.046,.05,.023),Color("f39e8b"))
		quills.lobe(Vector3(.144*d,.231,.548),Vector3(.026,.031,.023),Color("281514"))
		quills.lobe(Vector3(.158*d,.169,.54),Vector3(.048,.019,.02),Color("ee9d88"))
	CraftMesh.put(hh,quills.mesh())


