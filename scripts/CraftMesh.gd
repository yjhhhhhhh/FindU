extends RefCounted
class_name CraftMesh

## Small stationary parts can share one vertex-coloured surface. World-space
## collision, pivots and animation continue to live on the owning scene.
var st := SurfaceTool.new()
var count := 0
static var _edge_cache: Dictionary = {}
static var _paint: StandardMaterial3D


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func point(p: Vector3, normal: Vector3, color: Color) -> void:
	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(p)
	count += 1


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, outside: Vector3) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx():
		return
	var flip := n.dot(outside) < 0.
	if flip:
		n = -n
	point(a,n,color)
	point(c if flip else b,n,color)
	point(b if flip else c,n,color)


func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,n: Vector3) -> void:
	tri(a,b,c,color,n)
	tri(a,c,d,color,n)


func tube(a: Vector3, b: Vector3, r1: float, r2: float, col: Color, sides: int = 8) -> void:
	var axis := (b-a).normalized()
	if axis.is_zero_approx():
		return
	var u := axis.cross(Vector3.UP if absf(axis.y) < .91 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var prev := u
	for i in range(1,sides+1):
		var ang := TAU*i/sides
		var cur := cos(ang)*u + sin(ang)*v
		quad(a+prev*r1,b+prev*r2,b+cur*r2,a+cur*r1,col,prev+cur)
		if r2 > 0.0:
			tri(b,b+prev*r2,b+cur*r2,col,axis)
		prev = cur


func leaf(p: Vector3, vector: Vector3, width: float, bend: float, color: Color) -> void:
	var side := vector.cross(Vector3.UP).normalized() * width
	var mid := p + vector*.48 + Vector3.UP*bend
	var ridge := mid + Vector3.UP*(width*.28)
	for sign_v in [-1.,1.]:
		var edge: Vector3 = mid + side*sign_v
		tri(p,edge,ridge,color.darkened(.10),Vector3.UP)
		tri(edge,p+vector,ridge,color,Vector3.UP)


func lobe(center: Vector3, radii: Vector3, col: Color, sides: int = 9, rows: int = 6, crag: float = .055) -> void:
	var previous := PackedVector3Array()
	for j in range(rows+1):
		var lat := PI*(float(j)/rows-.5)
		var row := PackedVector3Array()
		for i in range(sides):
			var ang := TAU*(i+.25*(j%2))/sides
			var radial := Vector3(cos(ang)*cos(lat),sin(lat),sin(ang)*cos(lat))
			var rough := crag*sin(ang*3.+center.z*22.+j)*cos(lat)
			row.append(center + radii*radial*(1.+rough))
		if j > 0:
			for i in range(sides):
				var prev := (i+sides-1)%sides
				var out := ((previous[i]+row[prev])*.5-center)
				var shade := .24*(1.-float(j)/rows)
				quad(previous[prev],previous[i],row[i],row[prev],col.darkened(shade),out)
		previous = row


func mesh() -> ArrayMesh:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.roughness = .82
		_paint.metallic_specular = .14
		_paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	st.set_material(_paint)
	st.index()
	return st.commit()


static func put(parent: Node, geometry: Mesh, pos := Vector3.ZERO, material: Material = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = geometry
	part.material_override = material
	part.position = pos
	parent.add_child(part)
	return part


## Uniform radius, including elongated objects. The flat center of each
## panel remains planar and the normals match along all twelve fillets.
static func rounded(size: Vector3, requested: float = .04) -> ArrayMesh:
	var r := minf(requested, size[size.min_axis_index()]*.46)
	var key := Vector4(size.x,size.y,size.z,r)
	if _edge_cache.has(key):
		return _edge_cache[key]
	var half := size*.5
	var core := half-Vector3.ONE*r
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := 0
	for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		var u: Vector3 = Vector3(axis.z,axis.x,axis.y)
		for polarity in [-1.,1.]:
			var n: Vector3 = axis*polarity
			var v := u.cross(n)
			for y in [-1.,-.5,0.,1.,1.5,2.]:
				for x in [-1.,-.5,0.,1.,1.5,2.]:
					var tx: float = signf(x-.5)*(core.dot(u.abs())+r*absf(x-clampf(x,0.,1.)))
					var ty: float = signf(y-.5)*(core.dot(v.abs())+r*absf(y-clampf(y,0.,1.)))
					var p: Vector3 = n*half + u*tx + v*ty
					var anchor := p.clamp(-core,core)
					var normal := (p-anchor).normalized()
					surface.set_normal(normal)
					surface.set_uv(Vector2(tx/size.dot(u.abs())+.5,ty/size.dot(v.abs())+.5))
					surface.add_vertex(anchor+normal*r)
			for j in range(5):
				for i in range(5):
					var k := start+6*j+i
					for vertex in [k,k+1,k+7,k,k+7,k+6]:
						surface.add_index(vertex)
			start += 36
	var shape := surface.commit()
	# A few procedural props vary in length, so keep the shared cache bounded.
	if _edge_cache.size() >= 512:
		_edge_cache.erase(_edge_cache.keys()[0])
	_edge_cache[key] = shape
	return shape


static func block(parent: Node, pos: Vector3, size: Vector3, material: Material, radius := .04) -> MeshInstance3D:
	return put(parent,rounded(size,radius),pos,material)


## A compact stage fits a single directional shadow map. The outdoor
## courses still use cascades so their long views keep their depth.
static func stage_shadows(source: DirectionalLight3D, distance: float) -> void:
	source.shadow_enabled = true
	source.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	source.directional_shadow_max_distance = distance
	source.shadow_normal_bias = 1.12
	source.shadow_bias = .072
