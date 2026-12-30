class_name Atelier
extends RefCounted

# Each group of buildings and trim is batched per street.
static func street(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var b := CraftMesh.new()
	var glow := HomeFurniture3D.mat(Color("ffc078"),.68,0.,Color("ffb462"),.7)
	for i in range(7):
		var x := (i-3)*3.62
		var h := 5.+cos(i*4.)*1.4
		var p := Vector3(x,0,-sin(i*3.7)*.45)
		var facade: Color = [Color("405366"),Color("6f575b"),Color("315059")][i%3]
		var e := Vector3.RIGHT*1.78
		var top := p+Vector3.UP*h
		b.quad(p-e,p+e,top+e,top-e,facade,Vector3.BACK)
		b.tri(top-e,top+e,top+Vector3.UP*1.58,facade.lightened(.12),Vector3.BACK)
		for d in [-1.,1.]:
			b.tube(top+e*d,top+Vector3.UP*1.65,.124,.124,Color("222b3d"))
			for k in range(2):
				var c := p+Vector3(.79*d,1.42+k*1.87,.02)
				if (k+i+int(d))%4!=0:
					CraftMesh.block(root,c,Vector3(.742,1.012,.024),glow,.01)
				for side in [-1.,0.,1.]:
					var a := c+Vector3(.401*side,0,.038)
					b.tube(a-Vector3.UP*.55,a+Vector3.UP*.55,.036,.036,Color("2a2634"),5)
					var m := c+Vector3(0,.54*side,.038)
					b.tube(m-Vector3.RIGHT*.445,m+Vector3.RIGHT*.445,.04,.04,Color("252734"),5)
		for j in range(9):
			var c := p+Vector3((j-4)*.37,2.24,.39)
			var u := Vector3(.184,0,0)
			var v := Vector3(0,-.27,.46)
			var stripe := Color("a34346") if j%2 else Color("e8cd9d")
			b.quad(c-u-v,c+u-v,c+u+v,c-u+v,stripe,Vector3.UP)
			b.lobe(c+v,Vector3(.194,.134,.059),stripe,8,4)
	CraftMesh.put(root,b.mesh())
	for i in range(6):
		var tree := Node3D.new()
		tree.position = Vector3(-9.+3.6*i,0,1.54)
		tree.scale = Vector3.ONE*(.83+sin(i*5.)*.16)
		root.add_child(tree)
		Woodland.tree(tree,i%2==0,Color("285348"))


static func panel(parent: Node3D, at: Vector3, width: float, height: float, col: Color) -> void:
	var wood := HomeFurniture3D.wood_mat(col)
	var gold := HomeFurniture3D.mat(Color("c6914a"),.36,.43)
	var count := ceili(width/.45)
	CraftMesh.block(parent,at+Vector3.UP*height*.5,Vector3(width,height,.058),wood)
	for i in range(count+1):
		CraftMesh.block(parent,at+Vector3((float(i)/count-.5)*width,height*.5,.037),Vector3(.036,height,.045),wood,.01)
	for y in [.06,height]:
		CraftMesh.block(parent,at+Vector3(0,y,.05),Vector3(width+.034,.105,.148),wood,.023)
	CraftMesh.block(parent,at+Vector3(0,height-.069,.073),Vector3(width,.021,.025),gold)


static func garland(parent: Node3D, start: Vector3, length: float) -> void:
	var cable := CraftMesh.new()
	var prev := start
	var bulb := HomeFurniture3D.mat(Color("ffe097"),.48,0.,Color("ffc26a"),1.23)
	for i in range(1,25):
		var c := start+Vector3(length*i/24.,-.39*sin(i*PI/24.),0)
		cable.tube(prev,c,.009,.009,Color("51342d"),5)
		prev = c
		if i%2:
			cable.tube(c,c-Vector3.UP*.075,.021,.03,Color("86513e"))
			HomeFurniture3D.sphere(parent,c-Vector3.UP*.11,Vector3(.088,.115,.088),bulb,10,6)
	CraftMesh.put(parent,cable.mesh())


static func canister(parent: Node3D, pos: Vector3, col: Color, size: float) -> void:
	var root := Node3D.new()
	root.scale = Vector3.ONE*size
	root.position = pos
	parent.add_child(root)
	var jar := HomeFurniture3D.mat(col,.29)
	var cream := HomeFurniture3D.mat(Color("ffdfb5"))
	var lid := HomeFurniture3D.wood_mat(Color("704436"))
	var brass := HomeFurniture3D.mat(Color("ce9945"),.24,.54)
	CraftMesh.put(root,HomeFurniture3D.lathed_mesh([Vector2(0,.005),Vector2(.107,.005),Vector2(.126,.026),Vector2(.128,.243),Vector2(.113,.279),Vector2(.092,.286),Vector2(.092,.312)],24),Vector3.ZERO,jar)
	HomeFurniture3D.cyl(root,Vector3.UP*.316,.114,.112,.045,lid)
	HomeFurniture3D.cyl(root,Vector3.UP*.294,.116,.116,.012,brass)
	HomeFurniture3D.sphere(root,Vector3.UP*.357,Vector3(.074,.052,.074),brass)
	HomeFurniture3D.cyl(root,Vector3.UP*.152,.13,.13,.092,cream)
	HomeFurniture3D.sphere(root,Vector3(0,.15,.13),Vector3(.057,.058,.012),jar)
