extends RefCounted

# The flood control fleet. A shared sealed drive, four different upper
# assemblies, and parts built in their own joint space for animation.
const G = preload("res://view/geometry.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const ORIGIN = Vector3.ZERO
const INK = "182329"
const BELT = "333d43"
const CERAMIC = "d9d2bd"
const HEIGHT = [0.81,0.616,0.79,0.783]
const WIDTH = [0.833,0.838,0.98,1.02]
const RADIUS = [0.898,0.94,0.88,0.872]
const FRONT = [Vector3(0,0.011,-0.382),Vector3(0,0.014,-0.449),Vector3(0,0.012,-0.426),Vector3(0,0.028,-0.455)]
const UPPER = [0.444,0.46,0.454,0.456]
const LOWER = [0.845,0.632,0.819,0.815]
const PAINT = ["a85838","bc593c","754341","9e4434"]
const PADS = 0.088

static func steel():
	return G.tone("8e9695",0.303)

static func enamel(role):
	return G.tone(PAINT[role],0.425)

static func lamp():
	return G.tone("ff412a",0.025)

static func lens():
	return G.tone("ffd5a5",0.026)

static func dark_glass():
	return G.tone("27202e",0.12)

static func shell(role):
	var g = G.new()
	var varnish = enamel(role)
	var broad = 0.387 if role>=2 else 0.336
	g.lathe(ORIGIN,[[-0.302,0.209,0.243],[-0.232,broad-0.04,0.343],
		[-0.16,broad,0.378],[0.096,broad+0.023,0.435],[0.162,broad,0.411]],G.tone(BELT,0.358),18)
	g.pipe(-Y*0.315,-Y*0.257,0.184,0.244,INK,14)
	g.pipe(-Y*0.33,-Y*0.314,0.144,0.177,steel(),14)
	for angle in 8:
		g.frame(ORIGIN,TAU*angle/8)
		g.panel(Vector3(0,-0.211,-0.336),Vector3(0.156,0.061,0.058),INK,0.013,0.004)
		g.box(Vector3(0,-0.209,-0.365),Vector3(0.083,0.018,0.011),lamp())
	g.frame()
	# Recessed intake, vent louvers and a protective tubular rear grab rail.
	g.panel(Vector3(0,-0.042,0.383),Vector3(0.463,0.304,0.131),varnish,0.052,0.014)
	g.panel(Vector3(0,-0.035,0.454),Vector3(0.331,0.201,0.027),INK,0.022,0.008)
	for i in 5:
		g.box(Vector3(0,-0.111+i*0.039,0.471),Vector3(0.288,0.023,0.039),steel(),Basis(X,0.4))
	g.tube([Vector3(-0.19,0.062,0.424),Vector3(-0.218,0.121,0.49),
		Vector3(-0.183,0.157,0.504),Vector3(0.183,0.157,0.504),
		Vector3(0.218,0.121,0.49),Vector3(0.19,0.062,0.424)],0.015,CERAMIC)
	match role:
		0: _patrol(g,varnish)
		1: _runner(g,varnish)
		2: _shellback(g,varnish)
		3: _tower(g,varnish)
	return g.mesh()

# High, circular lighthouse dome. The scan band is a separate part.
static func _patrol(g,paint):
	g.lathe(ORIGIN,[[0.07,0.392,0.417],[0.146,0.451,0.469],[0.211,0.441,0.455],
		[0.314,0.343,0.368],[0.365,0.255,0.264]],paint,22)
	g.hoop(Y*0.14,X*0.445,Z*0.464,0.016,steel(),24)
	g.hoop(Y*0.215,X*0.437,Z*0.451,0.019,lamp(),24)
	g.pipe(Y*0.354,Y*0.42,0.267,0.228,INK,22)
	g.pipe(Y*0.386,Y*0.405,0.249,0.245,CERAMIC,22)
	for j in 12:
		g.frame(ORIGIN,TAU*j/12)
		var outward = Basis(X,0.82)
		g.rivet(Vector3(0,0.282,-0.407),0.018,steel(),outward)
	g.frame()
	for s in [-1,1]:
		var end = Vector3(s*0.49,0.73,0.294)
		var base = Vector3(s*0.315,0.224,0.184)
		g.pipe(base,base.lerp(end,0.263),0.059,0.038,INK,10)
		g.pipe(base.lerp(end,0.251),end,0.017,0.012,steel(),9)
		g.oval(end,Vector3(0.019,0.027,0.019),lens(),8,5)
		g.panel(Vector3(s*0.383,0.008,-0.039),Vector3(0.095,0.214,0.373),paint,0.031,0.012)
		g.panel(Vector3(s*0.391,0.004,-0.24),Vector3(0.067,0.162,0.039),INK)
		g.box(Vector3(s*0.391,0.037,-0.263),Vector3(0.032,0.071,0.011),lamp())
		g.cable(Vector3(s*0.188,-0.017,0.444),Vector3(s*0.425,-0.278,0.462),
			Vector3(s*0.371,-0.095,0.102),0.024,"7e432a",9)

# A low twin nacelle body with swept fairings. The vertical fins and
# pale stripes remain visible when the camera is high above the quay.
static func _runner(g,paint):
	g.lathe(ORIGIN,[[0.08,0.368,0.425],[0.165,0.364,0.443,0.01],
		[0.205,0.292,0.381,0.073],[0.256,0.131,0.267,0.073]],INK,14)
	g.panel(Vector3(0,0.238,0.039),Vector3(0.252,0.643,0.068),paint,0.06,0.014,Basis(X,1.48))
	for j in 7:
		g.box(Vector3(0,0.27+j*0.004,0.195-j*0.048),Vector3(0.18,0.013,0.026),BELT,Basis(X,0.125))
	for s in [-1,1]:
		var skew = Basis(Y,0.149*s)*Basis(X,-0.12)
		var shift = X*0.378*s
		g.lathe(shift,[[-0.114,0.088,0.315,0.15],[-0.072,0.131,0.514,0.093],
			[0.046,0.168,0.588,0.058],[0.152,0.153,0.555,0.083],
			[0.241,0.122,0.432,0.129],[0.268,0.072,0.286,0.142]],paint,12,skew)
		g.hoop(shift+skew*Vector3(0,0.152,0.083),skew.x*0.146,skew.z*0.552,0.022,lamp(),24,6)
		g.panel(shift+skew*Vector3(0,0.255,0.168),Vector3(0.049,0.545,0.041),CERAMIC,
			0.014,0.007,skew*Basis(X,1.56))
		var a = Vector3(s*0.362,0.241,0.061)
		var b = Vector3(s*0.582,0.529,0.563)
		var c = Vector3(s*0.601,0.494,0.691)
		var d = Vector3(s*0.44,0.189,0.463)
		var side = X*s*0.039
		g.sheet(a,b,c,d,-side,INK)
		g.sheet(a+side,b+side,c+side,d+side,side,paint)
		g.sheet(a,b,b+side,a+side,-Z,CERAMIC)
		g.sheet(b,c,c+side,b+side,Y,lamp())
		g.sheet(c,d,d+side,c+side,Z,BELT)
		g.pipe(d+Y*0.049,c,0.016,0.012,steel(),7)
		for j in 3:
			var f = 0.33+j*0.108
			g.beam(a.lerp(b,f)+side+X*0.018*s,d.lerp(c,f)+side+X*0.018*s,0.022,0.027,INK)
		g.pipe(Vector3(s*0.42,0.156,0.566),Vector3(s*0.475,0.172,0.659),0.11,0.096,BELT)
		g.pipe(Vector3(s*0.475,0.172,0.656),Vector3(s*0.48,0.173,0.666),0.078,0.079,lamp())

# A double stack of clamshell plates and two caged warning lamps.
static func _shellback(g,paint):
	g.panel(Vector3(0,0.196,0.044),Vector3(0.869,0.758,0.216),INK,0.167,0.044,Basis(X,PI*0.5))
	g.panel(Vector3(0,0.293,0.062),Vector3(0.538,0.723,0.18),steel(),0.11,0.04,Basis(X,PI*0.5))
	g.panel(Vector3(0,0.374,0.043),Vector3(0.417,0.524,0.046),BELT,0.069,0.014,Basis(X,PI*0.5))
	for j in 7:
		g.box(Vector3(0,0.407,0.23-j*0.061),Vector3(0.329,0.024,0.035),INK,Basis(X,0.33))
	for s in [-1,1]:
		for j in 3:
			var skew = Basis(Y,PI*0.5*s)*Basis(X,0.254)
			var p = Vector3(s*(0.48-j*0.028),0.204+j*0.036,-0.242+j*0.269)
			g.panel(p,Vector3(0.365,0.476,0.215),paint,0.083,0.027,skew)
			g.panel(p+skew*Vector3(0,0.077,0.101),Vector3(0.253,0.238,0.044),
				G.tone("a0503d",0.51),0.042,0.014,skew)
			g.box(p+skew*Vector3(0,-0.087,0.115),Vector3(0.292,0.048,0.022),CERAMIC,skew)
			g.box(p+skew*Vector3(0,0.215,0.069),Vector3(0.251,0.027,0.045),lamp(),skew)
			for i in [-1,1]:
				g.rivet(p+skew*Vector3(i*0.092,0.144,0.126),0.016,steel(),skew*Basis(Y,PI))
		var p = Vector3(s*0.33,0.35,0.215)
		g.pipe(p,p+Y*0.173,0.156,0.136,INK,14)
		g.pipe(p+Y*0.114,p+Y*0.161,0.141,0.141,steel(),14)
		g.pipe(p+Y*0.164,p+Y*0.302,0.104,0.088,lamp(),14)
		g.pipe(p+Y*0.295,p+Y*0.323,0.115,0.102,paint,14)
		for j in 5:
			var dir = Basis(Y,j*TAU/5)*X
			g.pipe(p+dir*0.128+Y*0.119,p+dir*0.098+Y*0.316,0.012,0.011,BELT,6)
		g.cable(p+Y*0.036,p+Vector3(0,0.249,0.394),Vector3(0.214*s,0.086,0.424),0.026,INK)
		g.rivet(Vector3(s*0.371,0.237,-0.421),0.024,steel())

# The gate controller rises above its moorings. A moving halo closes
# around the centre when the two relay stations release its interlock.
static func _tower(g,paint):
	g.lathe(ORIGIN,[[-0.05,0.411,0.411],[0.078,0.513,0.513],[0.165,0.516,0.516],
		[0.25,0.435,0.435],[0.315,0.419,0.419]],paint,24)
	g.pipe(Y*0.31,Y*0.345,0.43,0.424,steel(),24)
	g.pipe(Y*0.338,Y*0.422,0.397,0.365,INK,24)
	g.hoop(Y*0.376,X*0.39,Z*0.39,0.017,lamp(),24)
	g.lathe(ORIGIN,[[0.415,0.304,0.304],[0.516,0.343,0.343],
		[0.81,0.319,0.319],[0.886,0.284,0.284]],dark_glass(),28)
	g.pipe(Y*0.869,Y*0.953,0.327,0.31,paint,24)
	g.pipe(Y*0.952,Y*0.983,0.286,0.259,CERAMIC,24)
	g.oval(Y*0.946,Vector3(0.215,0.145,0.215),lamp(),22)
	for i in 12:
		g.frame(ORIGIN,TAU*i/12)
		g.box(Vector3(0,0.619,-0.337),Vector3(0.038,0.421,0.034),steel())
		if i%2:
			g.panel(Vector3(0,0.235,-0.455),Vector3(0.228,0.289,0.195),BELT,0.038,0.016)
			g.panel(Vector3(0,0.255,-0.567),Vector3(0.193,0.214,0.061),paint,0.036,0.014)
			g.rivet(Vector3(0,0.197,-0.612),0.03,steel())
			g.box(Vector3(0,0.312,-0.607),Vector3(0.116,0.026,0.018),lamp())
			g.cable(Vector3(0,0.188,-0.545),Vector3(0,-0.35,-0.675),Vector3(0,-0.27,-0.195),0.033,INK)
	g.frame()

static func crown(role):
	var g = G.new()
	var paint = enamel(role)
	match role:
		0:
			g.pipe(Y*0.414,Y*0.532,0.203,0.217,dark_glass(),22)
			g.pipe(Y*0.518,Y*0.572,0.237,0.194,paint,22)
			g.pipe(Y*0.57,Y*0.586,0.086,0.091,steel(),16)
			for i in 4:
				g.frame(ORIGIN,i*PI*0.5)
				g.panel(Vector3(0,0.459,-0.209),Vector3(0.169,0.061,0.025),lamp(),0.018,0.004)
				g.box(Vector3(0,0.462,-0.225),Vector3(0.077,0.019,0.01),lens())
		1:
			g.panel(Vector3(0,0.259,0.31),Vector3(0.252,0.108,0.185),INK,0.028,0.009)
			for s in [-1,1]:
				g.box(Vector3(s*0.076,0.305,0.336),Vector3(0.074,0.03,0.096),lamp())
		2:
			g.panel(Vector3(0,0.38,-0.267),Vector3(0.429,0.174,0.164),INK,0.031,0.016)
			for j in 7:
				var p = Vector3((j-3)*0.05,0.382,-0.348)
				g.box(p,Vector3(0.023,0.104,0.017),lamp())
				g.box(p+Y*0.092+Z*0.059,Vector3(0.023,0.016,0.083),lamp())
		3:
			g.hoop(Y*0.691,X*0.48,Z*0.48,0.024,steel(),32)
			g.hoop(Y*0.741,X*0.48,Z*0.48,0.019,lamp(),32)
			for i in 6:
				g.frame(ORIGIN,i*TAU/6)
				var p = Vector3(0,0.738,-0.487)
				g.panel(p,Vector3(0.217,0.334,0.079),paint,0.048,0.016)
				g.panel(p-Z*0.052,Vector3(0.161,0.247,0.046),INK,0.034,0.012)
				g.panel(p-Z*0.081,Vector3(0.047,0.204,0.019),lens(),0.015,0.005)
				g.pipe(p+Y*0.149,p+Y*0.262,0.019,0.013,steel(),8)
				g.oval(p+Y*0.26,Vector3.ONE*0.029,lamp(),8,5)
	return g.mesh()

static func _optic(g,p,r):
	g.pipe(p,p-Z*r*0.41,r*1.14,r*1.05,INK,18)
	g.pipe(p-Z*r*0.404,p-Z*r*0.531,r*1.01,r*0.977,steel(),18)
	g.oval(p-Z*r*0.519,Vector3(r*0.877,r*0.877,r*0.448),dark_glass(),18)
	g.hoop(p-Z*r*0.771,X*r*0.704,Y*r*0.704,r*0.076,lamp(),20,6)
	g.oval(p-Z*r*0.932,Vector3(0.342,0.342,0.091)*r,lamp(),14)
	g.oval(p-Z*r*1.021,Vector3(0.186,0.186,0.044)*r,lens(),12)
	g.oval(p+Vector3(0.322,0.319,-0.92)*r,Vector3.ONE*0.067*r,G.tone("c4d1df",0.05),8,4)

static func optics(role):
	var g = G.new()
	var paint = enamel(role)
	if role in [0,3]:
		g.oval(ORIGIN,Vector3(0.256,0.241,0.224),INK,18)
		g.pipe(-Z*0.052,-Z*0.168,0.226,0.219,paint,20)
		_optic(g,-Z*0.165,0.169)
		for j in 6:
			var p = Basis(Z,j*TAU/6+PI/6)*X*0.201-Z*0.17
			g.rivet(p,0.016,steel())
	else:
		var wide = 0.633 if role==2 else 0.517
		var r = 0.108 if role==2 else 0.092
		g.panel(ORIGIN,Vector3(wide,0.315,0.234),paint,0.081,0.019)
		g.panel(-Z*0.118,Vector3(wide-0.039,0.258,0.056),INK,0.058,0.014)
		for s in [-1,1]:
			_optic(g,Vector3(wide*0.242*s,0,-0.146),r)
			g.rivet(Vector3(wide*0.421*s,0.076,-0.149),0.011,steel())
		g.panel(Vector3(0,0.148,-0.052),Vector3(wide*0.946,0.065,0.239),BELT,0.022,0.009)
	return g.mesh()

# Link geometry is defined along +X. The knee and lower joint rotate
# around local Z. Flexible sleeves stay with the part on their own side.
static func arm(role):
	var g = G.new()
	var length = UPPER[role]
	var end = X*length
	var paint = enamel(role)
	g.pipe(ORIGIN,end,0.096,0.084,BELT,10)
	g.panel(end*0.522+Y*0.044,Vector3(length*0.817,0.153,0.166),paint,0.047,0.018)
	g.box(end*0.52+Y*0.123,Vector3(0.143,0.009,0.111),INK)
	for i in 3:
		g.box(end*(0.419+i*0.107)+Y*0.129,Vector3(0.016,0.007,0.105),CERAMIC,Basis(Y,0.19))
	g.cable(end*0.121-Y*0.038,end*0.533-Y*0.236,end*0.899-Y*0.033,0.018,INK,6,6)
	g.pipe(end-Z*0.107,end+Z*0.107,0.112,0.112,INK,12)
	for s in [-1,1]:
		g.pipe(end+Z*0.1*s,end+Z*0.126*s,0.089,0.078,steel(),12)
		g.pipe(end+Z*0.125*s,end+Z*0.137*s,0.046,0.046,BELT,6)
	return g.mesh()

static func link(role):
	var g = G.new()
	var length = LOWER[role]
	var end = X*length
	var thick = 0.14 if role>=2 else 0.103
	g.pipe(ORIGIN,end,0.077,0.042,INK,10)
	g.lathe(ORIGIN,[[0.056,0.082,0.086],[0.11,thick,thick*0.84],
		[length*0.47,thick*0.877,0.077],[length*0.63,0.078,0.073]],
		enamel(role),9,Basis(Z,-PI*0.5))
	g.pipe(end*0.48,end*0.548,thick*0.89,thick*0.866,CERAMIC,9)
	g.pipe(end*0.625,end*0.683,0.081,0.068,BELT,9)
	g.pipe(end*0.683,end*0.94,0.046,0.042,steel(),9)
	g.pipe(end*0.877,end,0.068,0.05,INK,9)
	var a = Y*(thick*0.75)+X*0.061
	var b = end*0.634+Y*0.09
	g.pipe(a,b,0.038,0.024,steel(),8)
	g.pipe(a,a.lerp(b,0.5),0.041,0.038,BELT,8)
	g.panel(end*0.238+Y*thick,Vector3(length*0.187,0.022,0.058),lamp(),0.008,0.004)
	return g.mesh()

static func pad(role):
	var g = G.new()
	var width = 0.208 if role>=2 else 0.184
	g.pipe(-Z*0.079,Z*0.079,0.062,0.062,BELT,9)
	g.panel(Vector3(0.014,-0.039,0),Vector3(width,0.064,0.156),enamel(role),0.029,0.011)
	g.panel(Vector3(0.013,-0.071,0),Vector3(width+0.013,0.034,0.162),INK,0.011,0.005)
	for s in [-1,1]:
		g.pipe(Z*0.072*s,Z*0.089*s,0.042,0.031,steel(),8)
	return g.mesh()
