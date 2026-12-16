extends RefCounted

const Actor = preload("res://view/actor.gd")

static func run(test):
	var triangles = 0
	for role in 4:
		var rig = Actor.new().setup({"id":role,"team":0,"role":role,"hp":9},null)
		var surfaces = rig.find_children("*","MeshInstance3D",true,false)
		var valid = true
		var tally = 0
		for item in surfaces:
			var arrays = item.mesh.surface_get_arrays(0)
			var points = arrays[Mesh.ARRAY_VERTEX]
			var normals = arrays[Mesh.ARRAY_NORMAL]
			var idx = arrays[Mesh.ARRAY_INDEX]
			tally += idx.size()/3
			for i in points.size():
				if not points[i].is_finite() or not normals[i].is_normalized():
					valid = false
					break
			for i in range(0,idx.size(),3):
				var a = points[idx[i]]
				var b = points[idx[i+1]]
				var c = points[idx[i+2]]
				var direction = (c-a).cross(b-a)
				if direction.length_squared() < 1e-16 or direction.dot(normals[idx[i]]) <= 0.0:
					valid = false
					printerr("Malformed triangle ",item.name," ",i," ",a," ",b," ",c)
					break
		test.verify(surfaces.size() >= 10 and valid,"suit mesh winding and normals "+str(role))
		for stance in [false,true]:
			rig.at_cover = stance
			for frame in 60:
				rig._animate(1.0/60.0)
			for leg in rig.limbs:
				var foot = leg[0].transform * leg[1].transform * leg[3].transform
				test.verify(absf(foot.origin.y-0.113)<0.008,"grounded in cover "+str(stance))
				test.verify(foot.basis.y.dot(Vector3.UP)>0.99999,"planted sole")
		triangles += tally
		rig.free()
	print("ASHLINE_SUIT_TRIANGLES ",triangles)
