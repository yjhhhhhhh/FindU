extends RefCounted

# Each piece uses a single vertex-painted mesh. The preview and the placed
# fruit share the same cut, including the curved rind and seeds.
static var _meshes := {}
static var _juice: StandardMaterial3D

static func piece(guava: bool, cut: int, size: float = .096) -> Node3D:
	var variant := posmod(cut, 3 if guava else 4)
	var key := variant + (4 if guava else 0)
	if not _meshes.has(key):
		_meshes[key] = _slice(variant) if guava else _chunk(variant)
	if not _juice:
		_juice = StandardMaterial3D.new()
		_juice.vertex_color_use_as_albedo = true
		_juice.vertex_color_is_srgb = true
		_juice.roughness = .30
		_juice.metallic_specular = .22
		_juice.clearcoat_enabled = true
		_juice.clearcoat = .16
		_juice.clearcoat_roughness = .31
	var holder := Node3D.new()
	var fruit := CraftMesh.put(holder, _meshes[key], Vector3.ZERO, _juice)
	fruit.scale = Vector3.ONE * size
	return holder


# Connect two consecutive contours, in order from the underside to the top.
static func _join(st: SurfaceTool, prev: int, row: int, count: int, bottom: bool, top: bool) -> void:
	for i in count:
		var j := (i+1) % count
		if not bottom:
			st.add_index(prev+i)
			st.add_index(prev+j)
			st.add_index(row+j)
		if not top:
			st.add_index(prev+i)
			st.add_index(row+j)
			st.add_index(row+i)


static func _chunk(variant: int) -> ArrayMesh:
	# Knife cuts from the edge and centre of a mango cheek, in plan view.
	var cuts := [
		[Vector2(-.54,-.32),Vector2(.25,-.43),Vector2(.54,-.12),Vector2(.37,.33),Vector2(-.18,.47),Vector2(-.53,.20)],
		[Vector2(-.60,-.34),Vector2(.37,-.33),Vector2(.62,-.10),Vector2(.21,.23),Vector2(-.35,.43)],
		[Vector2(-.61,-.15),Vector2(-.10,-.46),Vector2(.41,-.32),Vector2(.58,.20),Vector2(.09,.42),Vector2(-.47,.22)],
		[Vector2(-.56,-.26),Vector2(.17,-.41),Vector2(.56,-.04),Vector2(.44,.42),Vector2(-.30,.25)]
	]
	var outline: Array = cuts[variant]
	var contour := PackedVector2Array()
	for i in outline.size():
		var p: Vector2 = outline[i]
		var a := p.lerp(outline[i-1], .23)
		var b := p.lerp(outline[(i+1)%outline.size()], .23)
		for j in 5:
			var t := j/4.0
			contour.append(a.lerp(p,t).lerp(p.lerp(b,t),t))
		contour.append(b.lerp(outline[(i+1)%outline.size()],.38)*1.025)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := contour.size()
	var profile := [Vector2(0,-.38),Vector2(.53,-.365),Vector2(.81,-.302),
		Vector2(.955,-.211),Vector2(1,-.092),Vector2(.993,.065),Vector2(.954,.218),
		Vector2(.919,.285),Vector2(.845,.329),Vector2(.69,.348),Vector2(.37,.358),Vector2(0,.363)]
	var honey: Color = [Color("f89008"),Color("f58a04"),Color("ec7203"),Color("fa9710")][variant]
	var slope: float = [.24,-.35,.29,-.29][variant]
	var tilt: float = [-.13,.19,.03,.26][variant]
	for k in profile.size():
		var layer: Vector2 = profile[k]
		for v in contour:
			var x := v.x * layer.x
			var z := v.y * layer.x
			var y := layer.y
			var high := smoothstep(-.23,.29,y)
			# One face is sheared by the knife, the underside retains the round of the fruit.
			y += high*(slope*x + tilt*z) + .052*z
			x += .154*layer.y - .36*z*z
			x *= 1.0 - .09*high
			z += (.09 if variant%2==0 else -.12)*layer.y + .135*x*layer.x
			var glow := clampf(.13 + .46*high + .44*x - .22*z,0.,1.)
			var c := honey.lerp(Color("ffbc2a"),glow)
			c = c.lerp(Color("db5703"), .33*(1.-high))
			var fibre := sin(45.*x+6.*z-4.*y)*sin(16.*z+3.*x)
			c.g += fibre * .016 - .048 * smoothstep(.25, .36, y)
			c.b += fibre * .009
			st.set_color(c)
			st.add_vertex(Vector3(x,y,z))
		if k > 0:
			_join(st, (k-1)*n, k*n, n, k==1, k==profile.size()-1)
	st.generate_normals()
	return st.commit()


static func _guava_color(p: Vector2, variant: int, edge: bool) -> Color:
	var radius := Vector2(p.x, p.y+.28).length()/.68
	var streak := sin(p.x*39.+p.y*31.) * sin(p.y*32.+variant)
	var tone := Color("df6464").lerp(Color("f69880"),clampf(.21+streak*.14+radius*.43,0,1))
	tone = tone.lerp(Color("d23952"),smoothstep(.19,.41,radius)*(1.-smoothstep(.44,.68,radius))*.38)
	tone = tone.lerp(Color("ffebbb"),smoothstep(.65,.86,radius))
	var green := Color("93be42").lerp(Color("ccea62"), .36+streak*.23+.2*p.x)
	if edge:
		green = green.darkened(.052)
	return tone.lerp(green, smoothstep(.916,.971,radius))


static func _slice(variant: int) -> ArrayMesh:
	# A rounded cross-cut. The convex arc carries the skin, the chord exposes flesh.
	var contour := PackedVector2Array()
	for i in 33:
		var a := PI*i/32.0
		contour.append(Vector2(cos(a),sin(a))*.68 - Vector2(0,.28))
	for i in 17:
		contour.append(Vector2(lerpf(-.68,.68,(i+1)/18.0),-.28))
	var n := contour.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := .205 + .013 * variant
	var profile := [Vector2(0,-half),Vector2(.50,-half),Vector2(.72,-half),
		Vector2(.88,-half),Vector2(.96,-half+.006),Vector2(.992,-half+.036),
		Vector2(1.0,-half*.42),Vector2(1.0,half*.42),Vector2(.993,half-.043),
		Vector2(.975,half-.012),Vector2(.942,half),Vector2(.90,half+.006),
		Vector2(.84,half+.008),Vector2(.77,half+.009),Vector2(.66,half+.009),
		Vector2(.50,half+.010),Vector2(.34,half+.012),Vector2(.17,half+.012),Vector2(0,half+.012)]
	var bend: float = [.07,-.09,.032][variant]
	for k in profile.size():
		var layer: Vector2 = profile[k]
		for p in contour:
			var q := p*layer.x
			var x := q.x*(1.+bend*q.x) * .952
			var z := q.y*(.97+.10*variant) + .07*q.x*q.x + .011*sin(13.*x + variant)*smoothstep(.04,.35,q.y)
			var y := layer.y + .067*q.x - .044*q.y
			st.set_color(_guava_color(q,variant,k>=5 and k<=8))
			st.add_vertex(Vector3(x,y,z))
		if k > 0:
			_join(st,(k-1)*n,k*n,n,k==1,k==profile.size()-1)
	# Shallow, off-white pips follow the two lobes of the seed pulp.
	var index := n*profile.size()
	for sign_i in [-1,1]:
		var side: float = sign_i
		for j in 6:
			var a := .18 + j*.51 + variant*.07
			var q := Vector2(side*(.183+.128*cos(a)), -.196+.19*sin(a))
			q.y += .017*sin(j*19.+side*3.)
			var center := Vector3(q.x*(1.+bend*q.x)*.952, half+.018+.067*q.x-.044*q.y, q.y*(.97+.10*variant)+.07*q.x*q.x)
			var axis := Vector3(side*cos(a),0,sin(a))
			var normal := Vector3(-.067,1,.044).normalized()
			var tangent := axis.cross(normal).normalized()
			axis = normal.cross(tangent)
			var radius := .028+.006*cos(a*7.)
			for k in 4:
				var lat := PI*k/3.0 - PI*.5
				for l in 7:
					var ang := TAU*l/7.
					var long := cos(lat)*cos(ang)
					var across := cos(lat)*sin(ang)*(.56+.16*long)
					st.set_color(Color("ffde9e").lerp(Color("ffefcc"), k/3.0))
					st.add_vertex(center + radius*(axis*long + tangent*across + normal*.45*sin(lat)))
				if k>0:
					_join(st,index-7,index,7,k==1,k==3)
				index += 7
	st.generate_normals()
	return st.commit()
