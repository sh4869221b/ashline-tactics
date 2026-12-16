extends RefCounted

const G = preload("res://view/geometry.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const IRON = "373e41"
const EDGE = "6e797b"
const RUBBER = "242b2e"
const PAINT = "deb46b"
const OFFWHITE = "d2cdbc"
const RUST = "975a3f"

static func make(kind,variant,material,join_end = 0):
	var g = G.new()
	match kind:
		"wall":
			_wall(g,variant)
			if join_end:
				g.box(Vector3(0,1.56,0.63*join_end),Vector3(0.55,3.12,0.81),"858981")
				g.box(Vector3(0,3.13,0.63*join_end),Vector3(0.61,0.17,0.81),IRON)
				g.box(Vector3(0,3.236,0.63*join_end),Vector3(0.65,0.045,0.81),"747d7a")
				g.box(Vector3(0,0.12,0.63*join_end),Vector3(0.66,0.24,0.81),"52524b")
		"freight": _freight(g,variant)
		"pillar": _pillar(g,variant)
		"case": _case(g,variant)
		"barrier": _barrier(g,variant)
		"planter": _planter(g,variant)
		"rubble": _rubble(g,variant)
	return g.mesh(material)

static func _wall(g,v):
	var concrete = ["a29e91","bbb6a5","9d9c91","afa491"][v%4]
	var siding = ["587578","846450","506576","476268"][v%4]
	# A reinforced lower wall, a service window, and a cutaway roof beam.
	g.box(Vector3(0,0.56,0),Vector3(2.055,1.12,0.53),concrete)
	g.box(Vector3(0,0.11,0),Vector3(2.06,0.22,0.66),"52524b")
	g.box(Vector3(0,0.93,0),Vector3(2.056,0.14,0.55),siding)
	g.box(Y*2.88,Vector3(2.057,0.48,0.45),concrete)
	g.box(Y*3.13,Vector3(2.06,0.17,0.6),IRON)
	g.box(Y*3.236,Vector3(2.058,0.045,0.64),G.tone("747d7a",0.44))
	for sign_x in [-1,1]:
		var x = sign_x*0.94
		g.box(Vector3(x,1.6,0),Vector3(0.175,3.2,0.58),concrete)
		g.box(Vector3(x,2.15,0),Vector3(0.11,1.98,0.62),siding)
		for side in [-1,1]:
			for y in [0.4,0.77,1.3,2.44,2.94]:
				g.box(Vector3(x,y,side*0.312),Vector3(0.045,0.045,0.016),IRON)
	if v%4 != 1:
		var glass = G.tone(["395664","324b54","334750","3f535a"][v%4],0.18)
		g.box(Y*1.89,Vector3(1.78,1.6,0.19),glass)
		for x in [-0.824,-0.285,0.285,0.824]:
			g.box(Vector3(x,1.89,0),Vector3(0.055,1.57,0.31),IRON)
		for y in [1.14,1.70,2.55]:
			g.box(Y*y,Vector3(1.82,0.075,0.32),IRON)
		for side in [-1,1]:
			for x in [-0.55,0.0,0.55]:
				g.box(Vector3(x,2.47,0.102*side),Vector3(0.49,0.06,0.01),G.tone("6b858a",0.3))
			g.box(Vector3(0,1.16,0.31*side),Vector3(1.9,0.08,0.23),"767872")
			if v == 3:
				g.beam(Vector3(-0.82,1.28,0.2*side),Vector3(0.82,2.44,0.2*side),0.075,0.08,RUST)
	else:
		g.box(Y*1.9,Vector3(1.78,1.63,0.38),siding)
		for j in 12:
			g.box(Vector3(0,1.17+j*0.125,0),Vector3(1.75,0.047,0.42),IRON)
	for sign_z in [-1,1]:
		g.box(Vector3(0,2.76,sign_z*0.25),Vector3(1.75,0.12,0.075),siding)
		if v%4 == 2:
			g.box(Vector3(-0.54,0.61,sign_z*0.29),Vector3(0.46,0.44,0.12),IRON)
			g.box(Vector3(-0.54,0.66,sign_z*0.36),Vector3(0.37,0.075,0.03),PAINT)
			g.pipe(Vector3(-0.6,0,sign_z*0.365),Vector3(-0.6,0.4,sign_z*0.365),0.039,0.039,EDGE,7)

static func _freight(g,v):
	var body = ["904c37","365666","616958","a3633b"][v%4]
	g.box(Y*1.19,Vector3(2.0,2.36,1.72),body)
	for side in [-1,1]:
		for j in 8:
			g.box(Vector3(-0.82+j*0.235,1.2,side*0.888),Vector3(0.106,2.2,0.08),Color(body).darkened(0.13))
		for h in [0.075,2.36]:
			g.box(Vector3(0,h,side*0.88),Vector3(2.05,0.15,0.16),IRON)
		g.box(Vector3(side*0.977,1.2,0),Vector3(0.08,2.36,1.84),body)
		for j in [-0.46,0.46]:
			g.pipe(Vector3(side*1.01,0.15,j),Vector3(side*1.01,2.24,j),0.039,0.039,EDGE,7)
		for i in [-1,1]:
			g.box(Vector3(side*0.955,1.2,i*0.884),Vector3(0.135,2.31,0.125),IRON)
	for j in 9:
		g.box(Vector3(-0.84+j*0.21,2.389,0),Vector3(0.085,0.048,1.61),Color(body).lightened(0.14))
	g.box(Vector3(0.33,1.69,0.94),Vector3(0.63,0.41,0.025),OFFWHITE)
	g.box(Vector3(0.33,1.74,0.96),Vector3(0.53,0.078,0.018),RUST)

static func _pillar(g,v):
	g.box(Y*0.22,Vector3(1.36,0.44,1.36),"656763")
	g.box(Y*0.50,Vector3(1.11,0.12,1.11),IRON)
	g.box(Y*1.63,Vector3(0.83,2.3,0.83),"a5a49a")
	g.box(Y*2.8,Vector3(1.05,0.2,1.05),IRON)
	for y in [0.66,0.87,1.1]:
		g.box(Y*y,Vector3(0.86,0.105,0.86),PAINT if y != 0.87 else IRON)
	for x in [-1,1]:
		for z in [-1,1]:
			g.box(Vector3(0.4*x,1.64,0.4*z),Vector3(0.08,2.19,0.08),RUST if v%2 else IRON)
	g.pipe(Y*2.9,Y*2.96,0.23,0.22,G.tone("ffc77f",0.04),12)

static func _case(g,v):
	var shade = ["61716a","8d6541","576b70","817761"][v%4]
	g.box(Y*0.54,Vector3(1.57,0.91,1.29),shade)
	g.box(Y*0.13,Vector3(1.67,0.18,1.34),RUBBER)
	g.box(Y*0.965,Vector3(1.66,0.19,1.36),IRON)
	g.box(Y*1.05,Vector3(1.5,0.08,1.2),Color(shade).lightened(0.09))
	for z in [-1,1]:
		g.box(Vector3(0,0.61,z*0.66),Vector3(0.44,0.25,0.05),IRON)
		g.box(Vector3(0,0.61,z*0.697),Vector3(0.26,0.065,0.024),PAINT)
		for x in [-1,1]:
			g.box(Vector3(x*0.715,0.56,z*0.587),Vector3(0.21,0.91,0.189),Color(shade).darkened(0.25))
			g.box(Vector3(x*0.53,0.90,z*0.697),Vector3(0.135,0.26,0.059),EDGE)
	for x in [-0.54,0.54]:
		g.box(Vector3(x,1.08,0),Vector3(0.1,0.07,1.32),IRON)
	for z in [-0.36,-0.17,0.02,0.21,0.40]:
		g.box(Vector3(0,1.091,z),Vector3(0.81,0.023,0.055),Color(shade).darkened(0.3))

static func _barrier(g,v):
	var body = ["a5a290","a7a697","9b998e","b8ad96"][v%4]
	g.box(Y*0.23,Vector3(1.99,0.42,0.85),body)
	g.box(Y*0.65,Vector3(1.99,0.78,0.46),body)
	for side in [-1,1]:
		g.box(Vector3(0,0.46,side*0.29),Vector3(1.99,0.28,0.235),body,Basis(X,-0.55*side))
		g.box(Vector3(0,0.86,side*0.233),Vector3(1.87,0.27,0.02),IRON)
		for j in 7:
			g.box(Vector3(-0.78+j*0.26,0.86,side*0.247),Vector3(0.13,0.29,0.018),PAINT,Basis(Z,-0.49*side))
		for x in [-0.69,0.69]:
			g.box(Vector3(x,0.09,side*0.427),Vector3(0.27,0.15,0.025),RUBBER)
	g.box(Y*1.04,Vector3(1.97,0.04,0.41),Color(body).lightened(0.07))

static func _planter(g,v):
	var rng = RandomNumberGenerator.new()
	rng.seed = 39+v
	g.box(Y*0.38,Vector3(1.84,0.76,1.42),"80817a")
	g.box(Y*0.77,Vector3(1.9,0.095,1.49),"9e9e93")
	g.box(Y*0.832,Vector3(1.67,0.05,1.28),"303a32")
	for i in 45:
		var p = Vector3(rng.randf_range(-0.78,0.78),0.84,rng.randf_range(-0.57,0.57))
		for j in 3:
			var q = p+Vector3(rng.randf_range(-0.22,0.22),rng.randf_range(0.1,0.55),rng.randf_range(-0.22,0.22))
			g.beam(p,q,0.018,0.072,["667147","566440","98915b","8f8955"][rng.randi()%4])

static func _rubble(g,v):
	var rng = RandomNumberGenerator.new()
	rng.seed = 7703+v
	for i in 26:
		var p = Vector3(rng.randf_range(-0.9,0.9),0.07,rng.randf_range(-0.84,0.84))
		var r = rng.randf_range(0.11,0.46)
		var rot = Basis(Y,rng.randf()*TAU)*Basis(X,rng.randf_range(-0.48,0.48))
		g.box(p,Vector3(r,0.38*r,0.69*r),["757573","959185","514c44","625d50",RUST][i%5],rot)
	for j in 4:
		var a = Vector3(rng.randf_range(-0.72,0.72),0.09,rng.randf_range(-0.72,0.72))
		g.beam(a,a+Vector3(0.41,0.09,-0.34),0.04,0.04,IRON)
