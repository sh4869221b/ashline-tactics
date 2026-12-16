extends RefCounted

# A small batch builder. One indexed surface per rigid group, not one draw
# call per bolt. Positions are in metres. Vertex alpha selects the finish.
var verts = PackedVector3Array()
var normals = PackedVector3Array()
var tints = PackedColorArray()
var indices = PackedInt32Array()
var axis = Basis.IDENTITY
var offset = Vector3.ZERO
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK

static func tone(raw, finish = 0.76):
	var c = Color(raw) if raw is String else raw
	c.a = finish
	return c

func frame(p = Vector3.ZERO, yaw = 0.0):
	offset = p
	axis = Basis(Y,yaw)

func _vertex(p,n,c):
	verts.append(p)
	normals.append(n)
	tints.append(c)

func _quad(i,j,k,l):
	indices.append_array(PackedInt32Array([i,k,j,i,l,k]))

func face(center,u,v,c):
	var i = verts.size()
	var n = u.cross(v).normalized()
	_vertex(center-u-v,n,c)
	_vertex(center+u-v,n,c)
	_vertex(center+u+v,n,c)
	_vertex(center-u+v,n,c)
	_quad(i,i+1,i+2,i+3)

func box(p,d,col,rot = Basis.IDENTITY):
	var c = Color(col) if col is String else col
	var a = axis*rot
	var x = a.x*d.x*0.5
	var y = a.y*d.y*0.5
	var z = a.z*d.z*0.5
	var pos = offset+axis*p
	face(pos+x,y,z,c)
	face(pos-x,z,y,c)
	face(pos+y,z,x,c)
	face(pos-y,x,z,c)
	face(pos+z,x,y,c)
	face(pos-z,y,x,c)

func beam(a,b,w,h,col):
	var along = (b-a).normalized()
	var side = (Y if absf(along.y) < 0.95 else Z).cross(along).normalized()
	var up = along.cross(side)
	box((a+b)*0.5,Vector3(w,h,a.distance_to(b)),col,Basis(side,up,along))

# An arbitrary ring profile. Each ring is [height, radius x, radius z,
# optional centre z]. Useful for tailored clothing, machinery and helmets.
func lathe(p,rings,col,sides = 12,rot = Basis.IDENTITY):
	var color = Color(col) if col is String else col
	var start = verts.size()
	var a = axis*rot
	var pos = offset+axis*p
	var radial = []
	for j in sides:
		var ang = TAU*j/sides
		radial.append(Vector2(cos(ang),sin(ang)))
	for r in rings.size():
		var ring = rings[r]
		var prev = rings[maxi(0,r-1)]
		var nxt = rings[mini(rings.size()-1,r+1)]
		var dh = nxt[0]-prev[0]
		var z_shift = ring[3] if ring.size() >= 4 else 0.0
		for j in sides:
			var x = radial[j].x
			var z = radial[j].y
			var local = Vector3(x*ring[1],ring[0],z*ring[2]+z_shift)
			var slope = (nxt[1]-prev[1])*x*x+(nxt[2]-prev[2])*z*z
			var n = Vector3(x*dh*ring[2],-slope*(ring[1]+ring[2])*0.5,z*dh*ring[1]).normalized()
			_vertex(pos+a*local,a*n,color)
			if r > 0:
				var i = start+(r-1)*sides+j
				var next = start+(r-1)*sides+(j+1)%sides
				_quad(i,i+sides,next+sides,next)
	for r in [0,rings.size()-1]:
		var cap = verts.size()
		var ring = rings[r]
		var n = -a.y if r == 0 else a.y
		_vertex(pos+a*Vector3(0,ring[0],ring[3] if ring.size() >= 4 else 0.0),n,color)
		for j in sides:
			_vertex(verts[start+r*sides+j],n,color)
			var v = cap+1+j
			var k = cap+1+(j+1)%sides
			indices.append_array(PackedInt32Array([cap,k,v] if r == 0 else [cap,v,k]))

func pipe(a,b,r1,r2,col,sides = 10):
	var distance = a.distance_to(b)
	if distance < 0.0001:
		return
	var along = (b-a)/distance
	var x = along.cross(Z if absf(along.z) < 0.95 else X).normalized()
	var rot = Basis(x,along,x.cross(along))
	lathe(a,[[0.0,r1,r1],[distance,r2,r2]],col,sides,rot)

func oval(p,r,col,sides = 12,segments = 7,rot = Basis.IDENTITY):
	var rings = []
	for i in range(segments+1):
		var t = PI * (float(i)/segments - 0.5)
		var w = maxf(0.01,cos(t))
		rings.append([sin(t)*r.y,w*r.x,w*r.z])
	lathe(p,rings,col,sides,rot)

func mesh(material = null):
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_INDEX] = indices
	var result = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if material:
		result.surface_set_material(0,material)
	return result

func spawn(parent,mat,tag = "Assembly",shadows = true):
	var obj = MeshInstance3D.new()
	obj.name = tag
	obj.mesh = mesh(mat)
	if not shadows:
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj
