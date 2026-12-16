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

# Chamfered case or rigid plate. The two narrow bevel rings catch light even
# on a small prop, while a flat front surface keeps labels and fasteners flush.
func panel(p, d, col, chamfer = 0.012, edge = 0.003, rot = Basis.IDENTITY):
	var color = Color(col) if col is String else col
	var a = axis*rot
	var center = offset+axis*p
	var r = minf(chamfer,minf(d.x,d.y)*0.39)
	var bevel = minf(edge,minf(d.z*0.39,r*0.72))
	var rings = []
	for k in 4:
		var inset = bevel if k == 0 or k == 3 else 0.0
		var x = d.x*0.5-inset
		var y = d.y*0.5-inset
		var z = [-d.z*0.5, -d.z*0.5+bevel, d.z*0.5-bevel, d.z*0.5][k]
		var h = r-inset*0.57
		var ring = PackedVector3Array()
		for q in [Vector3(-x+h,-y,z),Vector3(x-h,-y,z),Vector3(x,-y+h,z),
				Vector3(x,y-h,z),Vector3(x-h,y,z),Vector3(-x+h,y,z),
				Vector3(-x,y-h,z),Vector3(-x,-y+h,z)]:
			ring.append(center+a*q)
		rings.append(ring)
		if k == 0 or k == 3:
			var base = verts.size()
			var n = -a.z if k==0 else a.z
			for pt in ring:
				_vertex(pt,n,color)
			for i in range(1,7):
				var face_ids = [base,base+i,base+i+1] if k==0 else [base,base+i+1,base+i]
				indices.append_array(PackedInt32Array(face_ids))
		if k > 0:
			var prev = rings[k-1]
			for i in 8:
				var j = (i+1)%8
				var n = (prev[j]-prev[i]).cross(ring[i]-prev[i]).normalized()
				var v = verts.size()
				for pt in [prev[i],prev[j],ring[j],ring[i]]:
					_vertex(pt,n,color)
				_quad(v,v+1,v+2,v+3)

# Parallel-transported rings for jacket welts, cables and curved pipes.
func tube(points, radius, col, sides = 7):
	if points.size() < 2: return
	var color = Color(col) if col is String else col
	var right = X
	var previous = Y
	for j in points.size():
		var p = points[j]
		var along = (points[mini(j+1,points.size()-1)]-points[maxi(0,j-1)]).normalized()
		if j > 0:
			# Turn the complete frame through the smallest rotation.
			# Projecting only the old right vector can flip a narrow elbow.
			right = Quaternion(previous,along)*right
		elif absf(along.dot(right)) > 0.995:
			right = Y if absf(along.y)<0.9 else Z
		previous = along
		var forward = right.cross(along).normalized()
		right = along.cross(forward).normalized()
		var base = verts.size()
		for i in sides:
			var ang = TAU*i/sides
			var n = cos(ang)*right + sin(ang)*forward
			_vertex(offset+axis*(p+radius*n),axis*n,color)
			if j > 0:
				var ix = base+i
				var nxt = base+(i+1)%sides
				_quad(ix-sides,ix,nxt,nxt-sides)

func cable(a, knot, b, radius, col, divisions = 8, sides = 7):
	var points = PackedVector3Array()
	for i in range(divisions+1):
		var t = float(i)/divisions
		points.append(a.lerp(knot,t).lerp(knot.lerp(b,t),t))
	tube(points,radius,col,sides)

func rivet(p, size, col, rot = Basis.IDENTITY):
	var outward = -rot.z
	pipe(p,p+outward*size*0.53,size,size*0.86,col,8)
	box(p+outward*size*0.56,Vector3(size*1.25,size*0.27,size*0.09),"212a30",rot)

# A four-corner sheet with a requested outward normal. Curved hulls and roof
# pitches can share an edge without leaving rectangular stair-steps.
func sheet(a,b,c,d,outward,col):
	var shade = Color(col) if col is String else col
	var i = verts.size()
	var n = (b-a).cross(d-a).normalized()
	var points = [a,b,c,d]
	if n.dot(outward) < 0.0:
		n = -n
		points = [a,d,c,b]
	for pt in points:
		_vertex(offset+axis*pt,axis*n,shade)
	_quad(i,i+1,i+2,i+3)

func hoop(p, horizontal, vertical, radius, material, steps = 20, sides = 7):
	var points = PackedVector3Array()
	for i in range(steps+1):
		var ang = TAU*i/steps
		points.append(p+cos(ang)*horizontal+sin(ang)*vertical)
	tube(points,radius,material,sides)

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
	var c = Color(col) if col is String else col
	var a = axis*rot
	var center = offset+axis*p
	var base = verts.size()
	_vertex(center-a.y*r.y,-a.y,c)
	for row in range(1,segments):
		var altitude = PI * (float(row)/segments - 0.5)
		var horizontal = cos(altitude)
		for j in sides:
			var ang = TAU*j/sides
			var dir = Vector3(horizontal*cos(ang),sin(altitude),horizontal*sin(ang))
			_vertex(center+a*(dir*r),a*(dir/r).normalized(),c)
			var i = base+1+(row-1)*sides+j
			var nxt = base+1+(row-1)*sides+(j+1)%sides
			if row == 1:
				indices.append_array(PackedInt32Array([base,nxt,i]))
			else:
				_quad(i-sides,i,nxt,nxt-sides)
	var top = verts.size()
	_vertex(center+a.y*r.y,a.y,c)
	for j in sides:
		indices.append_array(PackedInt32Array([top,top-sides+j,top-sides+(j+1)%sides]))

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
