extends RefCounted

const Actor = preload("res://view/actor.gd")

static func _inspect(test,surfaces,subject):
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
	test.verify(surfaces.size()>=10 and valid,"mesh winding and normals "+subject)
	return tally

static func run(test):
	var triangles = 0
	var library = {}
	for role in 4:
		var unit = {"id":role,"team":0,"role":role,"hp":9}
		var rig = Actor.new().setup(unit,null,library)
		var surfaces = rig.find_children("*","MeshInstance3D",true,false)
		var tally = _inspect(test,surfaces,"suit "+str(role))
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
		var reserve = Actor.new().setup({"id":role,"team":0,"member":role+4,"role":role,"hp":7,"perks":[1,0,1]},matte,library)
		test.verify(reserve.service==role+5 and reserve.grade==3 and reserve.torso.get_node("Harness").mesh==rig.torso.get_node("Harness").mesh,"same suit shares body")
		test.verify(reserve.helmet.get_child(0).mesh!=rig.helmet.get_child(0).mesh,"reserve helmet has independent livery")
		_inspect(test,reserve.find_children("*","MeshInstance3D",true,false),"reserve "+str(role))
		reserve.free()
		other.free()
		triangles += tally
		rig.free()
	var machines = 0
	for role in 4:
		var drone = Actor.new().setup({"id":4+role,"team":1,"role":role,"hp":7},null,library)
		test.verify(drone.limbs.size() == (6 if role>=2 else 4),"machine legs")
		test.verify(drone.limbs[0][0].get_child(0).mesh == drone.limbs[-1][0].get_child(0).mesh,"shared struts")
		machines += _inspect(test,drone.find_children("*","MeshInstance3D",true,false),"machine "+str(role))
		var floor_y = drone.bulk*drone.Machine.PADS
		for speed in [0.0,1.0]:
			var good_stance = true
			var planted = true
			var raised = false
			drone.motion = speed
			for f in 85:
				drone._animate(1.0/60.0)
				var grounded = 0
				for leg in drone.limbs:
					var pad = leg[0].transform * leg[3].transform * leg[4].transform
					var h = pad.origin.y
					if h<floor_y-0.002 or pad.basis.y.normalized().dot(Vector3.UP)<0.99999:
						good_stance = false
					if h<floor_y+0.002:
						grounded += 1
					if h>floor_y+0.067:
						raised = true
				if grounded<(drone.limbs.size() if speed==0 else drone.limbs.size()/2):
					planted = false
			test.verify(good_stance and planted,"planted machine feet "+str(role)+" speed "+str(speed))
			test.verify(raised==(speed>0),"machines lift feet in step "+str(role))
		drone.free()
	print("ASHLINE_FLEET_TRIANGLES ",machines)
	test.verify(library.size()==8,"one collection per role and team")
	print("ASHLINE_SUIT_TRIANGLES ",triangles)
