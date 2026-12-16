extends RefCounted

const Beacon = preload("res://view/beacon.gd")

static func run(test):
	for mode in ["link","hold","carry","relay","final"]:
		var obj = Beacon.new().build(mode,0,null)
		test.verify(obj.visible and obj.idle.visible and not obj.switched.visible,"unpowered objective")
		var body = obj.get_node("Service cabinet")
		var box = body.mesh.get_aabb()
		test.verify(box.position.x>=-1.025 and box.end.x<=1.025 and box.position.z>=-1.025 and box.end.z<=1.025,"terminal footprint "+mode)
		if mode=="carry":
			obj.set_status(false,true)
			test.verify(not obj.visible and obj.channel!=null,"collected cylinder")
			obj.set_status(false,false)
			test.verify(obj.visible,"dropped cylinder")
		else:
			obj.set_status(true,false)
			test.verify(not obj.idle.visible and obj.switched.visible,"online objective unique state")
		if mode=="hold":
			test.verify(obj.rotor!=null and obj.lamp!=null,"working observation lamp")
		obj.free()
