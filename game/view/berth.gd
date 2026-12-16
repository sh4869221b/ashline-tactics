extends Node3D

# Working waterfront beyond the playable quay. Its moving pieces never enter
# the navigation grid and cannot be mistaken for shelter within the district.
const Board = preload("res://core/board.gd")
const G = preload("res://view/geometry.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const IRON = "25343b"
const STEEL = "566367"
const FRESH = "a8b3af"
const PALE = "dfd9c6"
const TIRE = "1a2226"
const TEAK = "7c6350"
const RUST = "9d603e"
const AMBER = "e4a453"
const SAFETY = "c8512c"
const BLUE = "364d58"
const CORD = "92886f"
const WATER = -1.345
var floating = []
var elapsed = 0.0

# X runs along the edge of the rotated dock. Sample the physical tile at
# this position so canals remain open and raised bays have longer ladders.
static func shore_cell(cells, side, x):
	var count = Board.W if side%2 == 0 else Board.D
	var i = clampi(floori(x/Board.TILE + count*0.5),0,count-1)
	match side:
		0: return cells[Board.at(i,0)]
		1: return cells[Board.at(0,Board.D-1-i)]
		2: return cells[Board.at(Board.W-1-i,Board.D-1)]
		_: return cells[Board.at(Board.W-1,i)]

func build(state, material):
	var stage = state.stage
	var shore = G.new()
	for side in range(4):
		var angle = side*PI*0.5
		var distance = 14.35 if side%2==0 else 16.4
		var a = Basis(Y,angle)
		shore.frame(a*Vector3(0,0,-distance),angle)
		_quay(shore,side,state)
		var offset = -5.8+float((stage+side*2)%4)*3.25
		if (side+stage)%3 != 1:
			shore.frame(a*Vector3(offset,-0.57,-distance-2.72),angle)
			_float_walk(shore,stage+side,side,state.cells,offset)
		for j in [-1,1]:
			var pos = a*Vector3(12.6*j,WATER,-distance-3.4)
			_buoy(pos,material,(side+j+1)%3)
	shore.frame()
	shore.spawn(self,material,"Tidal hardware")
	# The relief boat follows the operation, then joins a second ship at dawn.
	var points = [Vector3(-21.9,WATER,1.45), Vector3(22.6,WATER,-1.1),
		Vector3(-22.4,WATER,-6.9), Vector3(-22.45,WATER,2.62),
		Vector3(22.61,WATER,1.5), Vector3(-22.63,WATER,-1.1)]
	_launch(points[stage], PI if stage in [0,3,5] else 0.0,material,stage%3)
	if stage == 5:
		_launch(Vector3(22.67,WATER,0.65),0,material,1)
	else:
		var x = 23.39 if points[stage].x < 0.0 else -23.39
		_lighter(Vector3(x,WATER,-4.0+stage*1.9),material,stage)
	# A stepped service dock and far switchyard break up the waterline.
	var rack = G.new()
	rack.frame(Vector3(4.1,WATER,-21.33),0.0)
	_service_dock(rack,stage)
	rack.frame(Vector3(-7.0,WATER,21.16),PI)
	_service_dock(rack,stage+1)
	rack.spawn(self,material,"Pier works")

func _quay(g,side,state):
	var stage = state.stage
	for j in range(-12,13,4):
		var cell = shore_cell(state.cells,side,j)
		if cell.kind == "pool":
			continue
		var h = cell.level*Board.STEP
		var post = Vector3(j,h-0.04,-0.14)
		g.box(post+Y*0.01,Vector3(0.65,0.18,0.38),IRON)
		for dx in [-0.16,0.16]:
			var p = post + X*dx
			g.pipe(p,p+Y*0.27,0.102,0.127,STEEL)
			g.pipe(p+Y*0.25,p+Y*0.31,0.139,0.139,AMBER)
		g.box(post-Y*(0.79+h*0.5),Vector3(0.9,1.43+h,0.204),TIRE)
		for k in [-1,1]:
			g.box(post+Vector3(k*0.33,-0.7-h*0.5,-0.122),Vector3(0.064,1.32+h,0.065),STEEL)
		if (j+side*4+stage*4)%8==0 and shore_cell(state.cells,side,j+1.04).level==cell.level and shore_cell(state.cells,side,j+1.04).kind!="pool":
			var center = post+Vector3(1.04,-0.74-h*0.69,-0.19)
			g.hoop(center,X*0.36,Y*0.36,0.124,TIRE,16)
			g.hoop(center-Z*0.119,X*0.35,Y*0.35,0.021,IRON,16,5)
			g.cable(center+Y*0.39,post+Vector3(0.85,0.13,-0.325),post+Vector3(0.21,0.22,0.0),0.028,CORD)
		if (j+stage*4)%8==0 and shore_cell(state.cells,side,j-0.97).level==cell.level and shore_cell(state.cells,side,j-0.97).kind!="pool":
			# Side ladder, narrow enough to keep the path on the tile clear.
			for dx in [-0.274,0.274]:
				var p = post+X*(dx-0.97)-Z*0.13
				g.tube(PackedVector3Array([p-Y*(1.77+h),p+Y*0.123,p+Y*0.24+Z*0.086,p+Y*0.24+Z*0.24,p+Z*0.32]),0.038,AMBER)
			for k in ceili((1.78+h)/0.31):
				g.box(post+Vector3(-0.97,-k*0.31,-0.128),Vector3(0.55,0.063,0.077),STEEL)
	for j in [-9,9]:
		var p = Vector3(j,-0.86,-0.99)
		g.pipe(p-Z*0.45,p+Z*0.88,0.176,0.176,RUST,12)
		g.pipe(p+Z*0.27,p+Z*0.332,0.229,0.229,STEEL,12)
		g.pipe(p,p+Y*0.43,0.041,0.041,IRON)
		g.hoop(p+Y*0.461,X*0.205,Z*0.205,0.028,SAFETY,14)
		g.box(p+Y*0.46,Vector3(0.401,0.048,0.039),SAFETY)
		g.box(p+Y*0.46,Vector3(0.039,0.048,0.401),SAFETY)

func _float_walk(g,seed_index,bank,cells,offset):
	g.box(Vector3(0,-0.26,0),Vector3(9.21,0.49,1.66),IRON)
	for j in 32:
		var p = Vector3(-4.43+j*0.286,0.027,0)
		g.box(p,Vector3(0.272,0.089,1.609),Color(TEAK).lightened(float((j*7+seed_index)%9)*0.016))
		for s in [-1,1]:
			g.box(p+Vector3(0,0.05,0.643*s),Vector3(0.06,0.014,0.06),IRON)
	for side in [-1,1]:
		g.box(Z*side*0.806,Vector3(9.213,0.205,0.081),STEEL)
		for j in range(-4,5,2):
			var p = Vector3(j,-0.351,side*0.848)
			g.pipe(p-X*0.79,p+X*0.79,0.25,0.25,BLUE,10)
			g.pipe(p-X*0.61,p-X*0.536,0.263,0.263,RUST,10)
			g.pipe(p+X*0.61,p+X*0.536,0.263,0.263,RUST,10)
		var moor = Vector3(side*4.29,-1.37,-0.66)
		g.pipe(moor,moor+Y*2,0.14,0.129,TEAK,9)
		g.pipe(moor+Y*1.79,moor+Y*2.025,0.143,0.146,PALE,9)
		var anchor = shore_cell(cells,bank,offset+side*4.21)
		if anchor.kind != "pool":
			var tie = Vector3(side*4.21,0.635+anchor.level*Board.STEP,2.64)
			g.box(tie,Vector3(0.207,0.137,0.291),IRON)
			g.cable(moor+Y*1.72,Vector3(side*4.58,0.21+anchor.level*0.44,0.52),tie+Y*0.03,0.036,CORD)
		else:
			g.cable(moor+Y*1.72,Vector3(side*4.58,0.193,0.41),Vector3(side*4.0,0.09,0.55),0.034,CORD)
	for j in 4:
		var p = Vector3(2.84,0.1+j*0.039,0.03)
		g.hoop(p,X*(0.373-0.02*j),Z*0.316,0.026,CORD,18,6)
	if seed_index%2==0:
		for j in 3:
			var p = Vector3(-3.29+j*0.636,0.12,-0.18)
			g.pipe(p,p+Y*0.636,0.26,0.257,RUST if j!=1 else BLUE,12)
			for h in [0.06,0.52]:
				g.pipe(p+Y*h,p+Y*(h+0.04),0.274,0.274,STEEL,12)

func _buoy(pos,mat,variant):
	var g = G.new()
	var stripe = [SAFETY,"57978a",AMBER][variant]
	g.lathe(Vector3.ZERO,[[-0.46,0.233,0.233],[0.08,0.356,0.356],[0.19,0.372,0.372],
		[0.39,0.185,0.185],[0.48,0.134,0.134]],stripe)
	g.pipe(Y*0.083,Y*0.146,0.373,0.384,PALE)
	g.pipe(Y*0.45,Y*0.823,0.067,0.061,STEEL)
	g.pipe(Y*0.822,Y*0.938,0.092,0.084,G.tone("ffb758",0.04))
	_bob(g.spawn(self,mat,"Marker"),pos,0.0,0.07)

func _bob(obj,pos,angle,rise):
	obj.position = pos
	obj.rotation.y = angle
	floating.append([obj,pos.y,rise,float(floating.size())*2.43])

func _process(delta):
	elapsed += delta
	for item in floating:
		var node = item[0]
		var t = elapsed*1.31+item[3]
		node.position.y = item[1]+(sin(t)+0.32*sin(t*1.73))*item[2]
		node.rotation.z = sin(t*0.73+0.6)*item[2]*0.488
		node.rotation.x = cos(t*0.77)*item[2]*0.31

func _hull(g,cross,paint):
	# Each station contains longitudinal position, half-beam and freeboard.
	var last = []
	for station in cross:
		var z = station[0]
		var width = station[1]
		var h = station[2]
		var row = []
		for side in [-1,1]:
			var w = width*side
			row.append([Vector3(w*0.72,-0.56,z), Vector3(w*0.92,0.14,z),
				Vector3(w*0.94,0.23,z), Vector3(w,h-0.13,z), Vector3(w,h,z)])
		if last.is_empty():
			g.sheet(row[0][0],row[1][0],row[1][4],row[0][4],-Z,paint)
		else:
			for k in 2:
				var a = last[k]
				var b = row[k]
				var outward = -X if k == 0 else X
				for j in 4:
					g.sheet(a[j],b[j],b[j+1],a[j+1],outward,[RUST,PALE,paint,TIRE][j])
				g.pipe(a[4],b[4],0.051,0.051,IRON,7)
			g.sheet(last[0][4],last[1][4],row[1][4],row[0][4],Y,"717970")
		last = row
	g.sheet(last[0][0],last[1][0],last[1][4],last[0][4],Z,paint)

func _launch(pos,angle,mat,variant):
	var g = G.new()
	var paint = [SAFETY,"3b6775",RUST][variant]
	var low = G.tone("243f4a",0.22)
	var pane = G.tone("4a7580",0.26)
	_hull(g,[[-5.7,0.16,1.12],[-4.85,1.01,1.02],[-3.56,1.58,0.94],
		[-2.8,1.74,0.9],[2.83,1.79,0.88],[4.8,1.61,0.82],[5.15,1.42,0.79]],paint)
	# Sloping windscreen and reinforced cabin roof.
	g.box(Vector3(0,1.148,-0.51),Vector3(2.66,0.62,3.93),PALE)
	g.box(Vector3(0,1.518,-0.71),Vector3(2.47,0.18,3.26),paint)
	g.box(Vector3(0,2.054,-0.67),Vector3(2.39,0.94,2.68),low)
	g.box(Vector3(0,2.065,-2.16),Vector3(2.41,1.041,0.092),pane,Basis(X,0.32))
	for dx in [-1.18,-0.408,0.408,1.18]:
		g.box(Vector3(dx,2.05,-2.218),Vector3(0.065,1.124,0.078),PALE,Basis(X,0.32))
	for j in [-1,0,1]:
		g.beam(Vector3(0.79*j+0.193,1.64,-2.427),Vector3(0.79*j-0.14,2.2,-2.257),0.027,0.028,IRON)
	g.panel(Vector3(0,2.573,-0.693),Vector3(2.796,0.21,3.18),PALE,0.087,0.043)
	g.box(Vector3(0,2.671,-0.717),Vector3(2.596,0.059,2.986),FRESH)
	g.box(Vector3(0,2.693,-0.587),Vector3(1.729,0.099,1.084),STEEL)
	for side in [-1,1]:
		for j in 5:
			g.box(Vector3(1.199*side,2.051,-2.037+j*0.67),Vector3(0.062,0.991,0.069),PALE)
			if j < 4:
				g.box(Vector3(1.205*side,2.073,-1.7+j*0.67),Vector3(0.023,0.705,0.526),pane)
				g.box(Vector3(1.225*side,2.379,-1.7+j*0.67),Vector3(0.024,0.082,0.536),G.tone("97acb2",0.37))
		for j in range(-3,5,2):
			var p = Vector3(side*1.75,0.531,j)
			g.hoop(p,Y*0.326,Z*0.326,0.103,TIRE,16)
			g.cable(p+Y*0.29,p+Vector3(0,0.551,0.18),Vector3(side*1.545,1.23,j+0.1),0.024,CORD)
		var ring = Vector3(1.268*side,1.994,0.013)
		g.hoop(ring,Y*0.364,Z*0.364,0.087,SAFETY,20)
		for n in [Y,-Y,Z,-Z]:
			var p = ring+n*0.36
			g.pipe(p-X.cross(n)*0.065,p+X.cross(n)*0.065,0.093,0.093,PALE)
		for j in range(-3,5):
			var k = Vector3(1.584*side,0.879,j)
			g.pipe(k,k+Y*0.608,0.028,0.028,FRESH,6)
		for h in [1.188,1.481]:
			g.tube(PackedVector3Array([Vector3(0,h+0.201,-5.39),Vector3(0.926*side,h+0.135,-4.58),
				Vector3(1.584*side,h,-3.00),Vector3(1.584*side,h,4.00),Vector3(1.245*side,h,4.81)]),0.031,FRESH)
		var exhaust = Vector3(1.051*side,1.072,1.10)
		g.pipe(exhaust,exhaust+Y*1.309,0.113,0.112,IRON)
		g.pipe(exhaust+Y*1.237,exhaust+Y*1.355,0.142,0.142,TIRE)
		g.pipe(Vector3(1.205*side,2.672,-1.244),Vector3(1.205*side,2.766,-1.244),0.082,0.092,G.tone("d94c30" if side < 0 else "84e2c6",0.04))
	for j in range(3):
		g.box(Vector3(0,1.017,1.953+j*0.68),Vector3(2.319,0.196,0.612),TEAK)
		g.box(Vector3(0,1.126,1.953+j*0.68),Vector3(1.979,0.031,0.487),STEEL)
	g.pipe(Y*2.682,Y*4.09,0.085,0.048,STEEL)
	g.box(Y*3.531,Vector3(1.26,0.075,0.099),PALE)
	g.box(Y*4.117,Vector3(0.812,0.165,0.199),FRESH)
	g.pipe(Y*4.233,Y*4.99,0.018,0.011,IRON,6)
	g.oval(Y*4.98,Vector3.ONE*0.063,G.tone("ee6737",0.035))
	g.pipe(Vector3(0,2.694,-1.52),Vector3(0,2.856,-1.52),0.263,0.255,PALE,14)
	g.oval(Vector3(0,2.85,-1.52),Vector3(0.257,0.14,0.257),PALE,14)
	g.pipe(Vector3(0,0.912,-3.5),Vector3(0,1.229,-3.5),0.363,0.336,IRON)
	for j in 3:
		g.hoop(Vector3(0,1.049+j*0.051,-3.5),X*0.35,Z*0.35,0.033,CORD)
	g.box(Vector3(0,1.23,-3.5),Vector3(0.836,0.063,0.809),STEEL)
	_bob(g.spawn(self,mat,"Relief launch"),pos,angle,0.043)

func _lighter(pos,mat,stage):
	var g = G.new()
	_hull(g,[[-7.39,1.93,0.79],[-6.7,2.412,0.73],[6.71,2.412,0.73],[7.39,1.93,0.79]],BLUE)
	for side in [-1,1]:
		for j in [-1,1]:
			var p = Vector3(1.04*side,0.746,3.13*j)
			var paint = [RUST,"657265","b18145",STEEL][posmod(stage+j+(1 if side>0 else 0),4)]
			g.box(p+Y*0.755,Vector3(1.968,1.523,5.71),paint)
			for i in range(-11,12):
				g.box(p+Vector3(0,1.526,i*0.243),Vector3(1.901,0.039,0.088),Color(paint).darkened(0.22))
				g.box(p+Vector3(side*0.98,0.765,i*0.243),Vector3(0.067,1.502,0.069),Color(paint).darkened(0.21))
			for k in [-1,1]:
				g.box(p+Vector3(k*0.967,1.53,0),Vector3(0.087,0.072,5.68),STEEL)
				g.box(p+Vector3(0.33*k,0.78,2.877*j),Vector3(0.053,1.413,0.061),FRESH)
			g.box(p+Vector3(0,1.562,j*1.99),Vector3(0.99,0.016,0.43),PALE)
			g.box(p+Vector3(0,1.575,j*1.99),Vector3(0.87,0.012,0.124),IRON)
	_bob(g.spawn(self,mat,"Freight lighter"),pos,0.0,0.023)

func _service_dock(g,stage):
	var length = 8.79 if stage%2==0 else 6.93
	g.box(Vector3(0,0.267,0),Vector3(length*2,0.781,4.94),STEEL)
	g.box(Vector3(0,0.72,0),Vector3(length*2+0.15,0.198,5.0),"8b8d82")
	for i in range(-3,4):
		var post = Vector3(i*2.1,0.12,2.587)
		g.pipe(post-Y*0.493,post+Y*0.928,0.172,0.167,TEAK,10)
		g.pipe(post+Y*0.761,post+Y*0.951,0.193,0.19,AMBER,10)
		g.box(Vector3(i*2.1,0.827,2.115),Vector3(1.29,0.022,0.12),PALE)
		if i%2==0:
			g.hoop(post+X*0.76+Y*0.38,X*0.347,Y*0.347,0.117,TIRE,16)
	for i in range(-6,7,2):
		var p = Vector3(i,0.825,1.58)
		g.pipe(p,p+Y,0.043,0.039,AMBER,7)
	for y in [1.321,1.797]:
		g.pipe(Vector3(-6,y,1.58),Vector3(6,y,1.58),0.035,0.035,AMBER,7)
	if stage%2==1:
		for i in range(-2,3):
			var p = Vector3(i*2.576,0.727,-0.61)
			g.pipe(p,p+Y*0.41,1.057,1.057,IRON,20)
			g.pipe(p+Y*0.41,p+Y*1.851,0.829,0.829,"809297",18)
			g.pipe(p+Y*1.84,p+Y*1.996,0.953,0.936,STEEL,18)
			g.pipe(p+Y*1.96,p+Y*2.102,0.638,0.471,IRON,18)
			g.pipe(p+Y*2.044,p+Y*2.161,0.32,0.314,RUST,12)
			for n in range(12):
				var d = Vector3(cos(n*PI/6),0,sin(n*PI/6))
				g.pipe(p+d*0.896+Y*0.34,p+d*0.896+Y*1.888,0.071,0.071,STEEL,6)
			g.tube(PackedVector3Array([p+Y*1.238-Z*0.51,p+Y*1.238-Z*1.41,
				p+Y*0.923-Z*1.92,p-Y*0.625-Z*2.42]),0.255,RUST,10)
	else:
		for side in [-1,1]:
			g.box(Vector3(4.65*side,1.861,-0.61),Vector3(4.256,2.074,2.56),"6f756f")
			g.box(Vector3(4.65*side,2.952,-0.61),Vector3(4.321,0.158,2.631),IRON)
			for j in range(9):
				g.box(Vector3(4.65*side,3.037,-1.771+0.286*j),Vector3(4.227,0.033,0.11),STEEL)
			for j in 4:
				var p = Vector3(4.65*side-1.51+j,2.179,0.693)
				g.box(p,Vector3(0.892,0.792,0.063),G.tone("edb57b",0.04) if stage==2 else BLUE)
				g.box(p+Z*0.035,Vector3(0.052,0.818,0.041),IRON)
			var p = Vector3(0.94*side,0.864,-0.293)
			g.pipe(p,p+Y*1.48,0.66,0.646,STEEL,16)
			g.pipe(p+Y*1.48,p+Y*1.615,0.773,0.773,RUST,16)
			g.pipe(p+Y*1.602,p+Y*1.79,0.651,0.29,IRON,16)
