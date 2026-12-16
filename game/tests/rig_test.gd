extends RefCounted

const Actor = preload("res://view/actor.gd")

static func run(test):
	var triangles = 0
	var library = {}
	for role in 4:
		var unit = {"id":role,"team":0,"role":role,"hp":9}
		var rig = Actor.new().setup(unit,null,library)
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
		var matte = StandardMaterial3D.new()
		var other = Actor.new().setup(unit,matte,library)
		var copies = other.find_children("*","MeshInstance3D",true,false)
		var shared = copies.size() == surfaces.size()
		for i in mini(copies.size(),surfaces.size()):
			if copies[i].mesh != surfaces[i].mesh or copies[i].material_override != matte or surfaces[i].material_override != null:
				shared = false
		test.verify(shared,"mesh reuse and independent surface overrides")
		test.verify(other.crouch==0.0 and rig.crouch>0.99 and other.helmet != rig.helmet,"independent poses")
		other.free()
		triangles += tally
		rig.free()
	for role in 4:
		var drone = Actor.new().setup({"id":4+role,"team":1,"role":role,"hp":7},null,library)
		test.verify(drone.limbs.size() == (6 if role>=2 else 4),"machine legs")
		test.verify(drone.limbs[0][0].get_child(0).mesh == drone.limbs[-1][0].get_child(0).mesh,"shared struts")
		drone.free()
	test.verify(library.size()==8,"one collection per role and team")
	print("ASHLINE_SUIT_TRIANGLES ",triangles)
