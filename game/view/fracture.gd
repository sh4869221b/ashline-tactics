extends RefCounted

# Scattered material stays below half-cover height. Larger broken sections
# sit against the sides of the old footprint, leaving its centre clear.
const G = preload("res://view/geometry.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const EDGE = "595f5e"
const IRON = "373e41"
const RUST = "8e513b"
const CHALK = "aba391"
const TAPE = "e0b575"

static func draw(g,variant,former,join_end):
	var rng = RandomNumberGenerator.new()
	rng.seed = 7703+variant*31+maxi(0,["wall","pillar","case","barrier","planter","freight"].find(former))
	var palette = ["797775","999282","514c44","625d50",RUST,"b0aa9e"]
	match former:
		"freight","case":
			var coat = ["904c37","365666","616958","a3633b"][variant] if former=="freight" else ["61716a","8d6541","576b70","817761"][variant]
			palette = [coat,coat,IRON,RUST,CHALK,EDGE]
			_fold(g,coat,former=="freight",variant)
		"wall":
			_wall(g,variant,join_end,rng)
			palette.append("355867")
		"barrier":
			_bollard(g,variant)
			palette.append(TAPE)
		"pillar":
			_column(g,variant)
		"planter":
			_garden(g,rng)
			palette = ["44372a","55412c","87847a","968d86","515d32","55412c"]
		_:
			# Generic aggregate for an older save without the source material.
			_column(g,variant)
	for i in 49:
		var p = Vector3(rng.randf_range(-0.832,0.832),0.013,rng.randf_range(-0.828,0.828))
		var small = p.length()<0.44
		var radius = rng.randf_range(0.032,0.072 if small else 0.158)
		if i>29:
			radius *= 0.58
		var top = radius*rng.randf_range(0.46,1.08)
		var tilt = Basis(Y,rng.randf()*TAU)*Basis(Z,rng.randf_range(-0.32,0.32))
		var rock = palette[rng.randi()%palette.size()]
		g.lathe(p,[[-0.02,radius*0.87,radius*0.649],[top*0.28,radius,radius*0.71],
			[top,radius*0.651,radius*0.432,radius*0.065]],rock,5+i%2,tilt)
	for i in 5:
		var start = Vector3(rng.randf_range(-0.81,0.55),0.041,rng.randf_range(-0.576,0.851))
		var end = start+Vector3(0.295,0.026,-0.329)
		g.beam(start,end,0.024,0.017,EDGE if i%2 else IRON)

static func _wall(g,v,turn,rng):
	var cement = ["a29e91","bbb6a5","9d9c91","afa491"][v]
	var face = ["587578","846450","506576","476268"][v]
	for s in [-1,1]:
		# Two irregular end faces under the threshold of a walkable tile.
		for step in 4:
			var x = s*(0.896-step*0.138)
			var peak = rng.randf_range(0.381,0.454)-0.099*step
			var low = maxf(0.018,peak-0.093)
			var edge = Vector3(x,0.006,0)
			g.box(edge+Y*low*0.5,Vector3(0.148,low,0.527),cement)
			g.lathe(edge,[[low-0.021,0.113,0.317],[low+0.035,0.108,0.299],
				[peak,0.062,0.215,0.03]],"89867e",5,Basis(Y,rng.randf_range(-0.13,0.13)))
			if step<2:
				g.box(edge+Y*0.068,Vector3(0.151,0.136,0.623),EDGE)
		g.tube([Vector3(s*0.901,0.18,0.156),Vector3(s*0.889,0.483,0.137),
			Vector3(s*0.752,0.438,0.092),Vector3(s*0.59,0.416,0.135)],0.014,RUST,7)
		g.pipe(Vector3(s*0.804,0.174,-0.161),Vector3(s*0.718,0.327,-0.151),0.018,0.016,IRON,7)
		var a = Vector3(s*0.869,0.223,-0.317)
		var b = Vector3(s*0.531,0.112,-0.552)
		g.beam(a,b,0.076,0.055,face)
		g.beam(b,Vector3(s*0.134,0.045,-0.686),0.076,0.055,face)
		if v!=1:
			for n in 4:
				var p = Vector3(s*(0.183+0.167*n),0.044,0.51+0.076*(n%2))
				g.lathe(p,[[-0.03,0.163,0.118],[0.019,0.147,0.112]],G.tone("416474",0.179),3,Basis(Y,n*1.61)*Basis(X,0.128*s))
	if turn:
		g.box(Vector3(0,0.044,0.798*turn),Vector3(0.563,0.085,0.37),EDGE)
		g.panel(Vector3(0.024,0.127,0.871*turn),Vector3(0.425,0.128,0.21),cement,0.038,0.013,Basis(Z,0.18))

static func _fold(g,coat,freight,v):
	for s in [-1,1]:
		var roll = Basis(Y,s*(0.112+v*0.018))*Basis(Z,s*0.31)
		var center = Vector3(s*0.642,0.132,s*0.067)
		var cover = Vector3(0.498,1.402 if freight else 1.058,0.069)
		g.panel(center,cover,coat,0.048,0.018,roll*Basis(X,PI*0.5))
		var count = 6 if freight else 4
		for j in count:
			var strip = center+roll*Vector3(0,0.051,(j-(count-1)*0.5)*0.21)
			g.box(strip,Vector3(0.474,0.047,0.067),Color(coat).darkened(0.188),roll)
		g.panel(center+roll*Vector3(-0.101*s,0.083,-0.197),Vector3(0.18,0.256,0.017),
			CHALK,0.023,0.005,roll*Basis(X,PI*0.5))
		g.box(center+roll*Vector3(-0.098*s,0.094,-0.215),Vector3(0.148,0.008,0.052),RUST,roll)
		if freight:
			var p = Vector3(0.58*s,0.097,0.807*s)
			var bend = p-X*0.318*s+Y*0.081
			g.beam(p,bend,0.119,0.074,IRON)
			g.beam(bend,bend-X*0.347*s-Y*0.132,0.119,0.074,IRON)
			g.pipe(p-X*0.087,p+X*0.273,0.032,0.032,EDGE,8)
		else:
			g.box(Vector3(0.434*s,0.072,0.688*s),Vector3(0.282,0.144,0.123),IRON,Basis(Y,0.268*s))
			g.box(Vector3(0.424*s,0.159,0.698*s),Vector3(0.124,0.033,0.085),TAPE,Basis(Y,0.268*s))

static func _bollard(g,v):
	for s in [-1,1]:
		var mat = ["a5a290","a7a697","9b998e","b8ad96"][v]
		var tilt = Basis(Z,(0.242+0.049*(v%2))*s)
		var p = X*0.704*s+Y*0.122
		g.box(p,Vector3(0.501,0.225,0.813),mat,tilt)
		g.panel(p+Y*0.121,Vector3(0.455,0.28,0.462),mat,0.054,0.022,tilt)
		var band = Basis(Y,0.46*s)*Basis(X,PI*0.5-0.171*s)
		var a = Vector3(s*0.392,0.103,0.632*s)
		g.box(a,Vector3(0.758,0.263,0.034),IRON,band)
		for j in 3:
			g.box(a+band*Vector3(-0.23+j*0.216,0,-0.021),Vector3(0.113,0.241,0.027),TAPE,band*Basis(Z,0.46))

static func _column(g,v):
	for s in [-1,1]:
		var p = Vector3(0.556*s,0,0.498*s)
		var tilt = Basis(Y,0.33*s)*Basis(X,0.079*s)
		g.lathe(p,[[0.0,0.448,0.376],[0.138,0.403,0.35],[0.259,0.217,0.226,-0.061]],"777771",5,tilt)
		for i in 2:
			var at = p+Vector3(0.17*s,0.115,0.198*i-0.13)
			g.pipe(at,at+Vector3(-0.119*s,0.208+i*0.087,0.092),0.025,0.02,RUST,8)
		var q = Vector3(0.441*s,0.109,-0.551*s)
		var fall = Basis(Y,0.52*s)*Basis(Z,-0.276*s)
		g.box(q,Vector3(0.651,0.132,0.224),IRON,fall)
		g.box(q+fall.y*0.076,Vector3(0.618,0.022,0.133),TAPE if v%2 else CHALK,fall)

static func _garden(g,rng):
	for s in [-1,1]:
		var p = Vector3(0.709*s,0.123,0.079*s)
		g.panel(p,Vector3(0.29,0.253,1.132),"77776f",0.074,0.021,Basis(Z,s*0.236))
		g.panel(p-Y*0.027-X*0.144*s,Vector3(0.296,0.174,1.124),"4c4234",0.038,0.009)
		for i in 27:
			var leaf = p+Vector3(-0.17*s,0.053,rng.randf_range(-0.541,0.541))
			var q = leaf+Vector3(rng.randf_range(-0.227,0.227),rng.randf_range(0.017,0.176),rng.randf_range(-0.166,0.166))
			g.beam(leaf,q,0.051,0.016,["485837","706739","717647"][i%3])
