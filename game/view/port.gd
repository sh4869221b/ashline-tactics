extends RefCounted

const Board = preload("res://core/board.gd")
const Berth = preload("res://view/berth.gd")
const G = preload("res://view/geometry.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const STEEL = "495658"
const IRON = "29373d"
const RUST = "a05d3d"
const CONCRETE = "838883"
const WORN = "bca97e"
const YELLOW = "d7a451"
var rng = RandomNumberGenerator.new()

# The signature is based on the actual saved terrain, including older maps.
# Clearing a wall or obstacle never changes the elevation or the embedded steps.
static func signature(state):
	var cells = PackedInt32Array([state.stage])
	for cell in state.cells:
		cells.append(cell.level*4 + 2*int(cell.inside) + int(cell.kind=="pool"))
	return cells

func create(parent,state,road,mat,water):
	rng.seed = state.stage*2457+420
	var deck = G.new()
	var details = G.new()
	for k in Board.SIZE:
		var p = Board.world(state.cells,k)
		var cell = state.cells[k]
		if cell.kind == "pool":
			continue
		var surface = "757e7f"
		var tile = Board.point(k)
		var street = (tile.x in [7,8,9,10]) if state.stage%2 == 0 else (tile.y in [5,6,7])
		if street:
			surface = "565e60"
		if cell.inside:
			surface = "857e71"
		if cell.level > 0:
			surface = "93938a"
		var c = Color(surface).darkened(rng.randf_range(0.0,0.075))
		var depth = maxf(0.25,p.y+2.55)
		deck.box(p-Y*depth*0.5,Vector3(Board.TILE-0.003,depth,Board.TILE-0.003),c)
		if cell.inside:
			details.box(p+Y*0.003,Vector3(2.026,0.01,2.026),c.lightened(rng.randf_range(0.01,0.07)))
		elif street:
			_stripe(details,p,tile,state.stage)
		elif rng.randf() < 0.13:
			_grate(details,p)
		if rng.randf() < 0.35:
			_cracks(details,p)
		for n in Board.NEIGHBORS:
			var j = Board.at(tile.x+n.x,tile.y+n.y)
			var border = j < 0 or state.cells[j].kind == "pool"
			if not border and state.cells[j].level >= cell.level:
				continue
			var q = p+Vector3(n.x,0,n.y)*1.027
			details.frame(q,atan2(n.x,n.y))
			if border:
				details.box(Vector3(0,0.03,-0.085),Vector3(2.047,0.083,0.175),CONCRETE)
				details.box(Vector3(0,-0.25,0.052),Vector3(2.02,0.19,0.108),STEEL)
				details.box(Vector3(0,-1.16,0.052),Vector3(2.04,0.12,0.11),RUST)
				for i in [-0.87,-0.39,0.09,0.57]:
					details.box(Vector3(i,0.079,-0.084),Vector3(0.247,0.014,0.155),YELLOW)
				if border and j >= 0 and k%3 == 0:
					details.pipe(Vector3(0,-1.75,0.10),Vector3(0,0.14,0.10),0.127,0.137,IRON,10)
					details.pipe(Vector3(0,0.14,0.10),Vector3(0,0.20,0.10),0.137,0.137,YELLOW,10)
			else:
				details.box(Vector3(0,-0.055,0.006),Vector3(2.044,0.114,0.11),WORN)
				if cell.level - state.cells[j].level == 1:
					# A solid flight, flush with the lower slab. Thin nosings catch
					# the light, lateral stringers follow the same rise and run.
					var rise = Board.STEP/6.0
					for i in 5:
						var h = Board.STEP - rise*(i+1)
						var tread = Vector3(0,-Board.STEP+h*0.5,0.067+i*0.134)
						details.box(tread,Vector3(1.003,h,0.135),STEEL)
						details.box(tread+Y*h*0.5,Vector3(1.023,0.038,0.147),CONCRETE)
						details.box(tread+Y*(h*0.5+0.02)+Z*0.048,Vector3(0.987,0.004,0.025),WORN)
					for sign_x in [-1,1]:
						details.beam(Vector3(sign_x*0.523,-0.012,0.002),
							Vector3(sign_x*0.523,-Board.STEP,0.733),0.062,0.136,IRON)
			details.frame()
	deck.spawn(parent,road,"Raised quay")
	details.spawn(parent,mat,"Street furniture")
	var sea = G.new()
	sea.box(-Y*1.445,Vector3(450,0.2,450),"336676")
	sea.spawn(parent,water,"Harbour",false)
	_skyline(parent,mat,state)
	var berth = Berth.new()
	parent.add_child(berth)
	berth.build(state,mat)

func _stripe(g,p,tile,index):
	var horizontal = index%2 == 1
	var lane = tile.y if horizontal else tile.x
	var block = tile.x if horizontal else tile.y
	g.frame(p,PI/2 if horizontal else 0.0)
	var first = 5 if horizontal else 7
	if lane == first or lane == (7 if horizontal else 10):
		var side = -1 if lane == first else 1
		g.box(Vector3(0.753*side,0.001,0),Vector3(0.071,0.012,2.035),WORN)
		g.box(Vector3(0.94*side,0.017,0),Vector3(0.093,0.028,2.037),CONCRETE)
		if block%3 == 0:
			for j in 5:
				g.box(Vector3(0.367*side,0.0005,-0.73+j*0.34),Vector3(0.4,0.013,0.075),"aba992",Basis(Y,0.49*side))
	if lane == first+1 and block%2 == 0:
		for step in [-1,1]:
			g.box(Vector3((0 if horizontal else 0.91)+step*0.058,0.001,0),Vector3(0.061,0.014,1.26),"c3bba0")
	if block in [3,11]:
		for j in 3:
			g.box(Vector3(-0.73+j*0.68,0.004,0),Vector3(0.299,0.012,1.13),"b2b1a1")
	g.frame()

func _grate(g,p):
	var center = p+Vector3(0.16,0.01,-0.12)
	g.box(center,Vector3(0.816,0.023,0.579),IRON)
	for j in 9:
		g.box(center+Vector3(-0.37+j*0.092,0.014,0),Vector3(0.044,0.018,0.564),STEEL)
	for j in [-1,1]:
		g.box(center+Vector3(0,0.012,j*0.28),Vector3(0.842,0.028,0.044),STEEL)

func _cracks(g,p):
	var a = p+Vector3(rng.randf_range(-0.86,0.6),0.0003,rng.randf_range(-0.87,0.61))
	for j in 5:
		var b = a+Vector3(rng.randf_range(-0.095,0.22),0,rng.randf_range(-0.095,0.206))
		g.beam(a,b,rng.randf_range(0.011,0.027),0.008,"424547")
		a = b

func _mains(g,side,cells):
	var pipe_h = -0.71 if side%2 == 0 else -0.97
	var count = Board.W if side%2 == 0 else Board.D
	var start = -1
	for i in range(count+1):
		var along = (i-(count-1)*0.5)*Board.TILE
		var open = i == count or Berth.shore_cell(cells,side,along).kind == "pool"
		if not open:
			if start < 0:
				start = i
			var bracket = Vector3(along,pipe_h,0)
			g.pipe(bracket-X*0.068,bracket+X*0.073,0.318,0.318,RUST,12)
			g.box(bracket+Vector3(0,-0.241,0.87),Vector3(0.174,0.127,1.692),IRON)
			g.beam(bracket-Y*0.31,bracket+Vector3(0,-0.808,1.71),0.058,0.059,IRON)
		elif start >= 0:
			var first = Vector3((start-count*0.5)*Board.TILE+0.42,pipe_h,0)
			var end = Vector3((i-count*0.5)*Board.TILE-0.42,pipe_h,0)
			var bend = PackedVector3Array([first+Z*1.79,first+Z*0.42,
				first+Vector3(0.135,0,0.135),first+X*0.422,
				end-X*0.422,end+Vector3(-0.135,0,0.135),end+Z*0.42,end+Z*1.79])
			g.tube(bend,0.277,STEEL,12)
			start = -1

func _skyline(parent,mat,state):
	var stage = state.stage
	var g = G.new()
	for side in 4:
		var yaw = side*PI*0.5
		var a = Basis(Y,yaw)
		var border = 14.35 if side%2 == 0 else 16.4
		g.frame(a*Vector3(0,0,-border-1.7),yaw)
		_mains(g,side,state.cells)
		for j in range(-5,6):
			var w = rng.randf_range(6.0,10.5)
			var height = rng.randf_range(8.0,24.0)
			var p = a*Vector3(j*10.5+rng.randf_range(-1.2,1.2),-1.6,-rng.randf_range(55,76))
			g.frame(p,yaw)
			_tower(g,w,height)
		if (side+stage)%2 == 0:
			g.frame(a*Vector3(-11.0,-1.5,-border-15.5),yaw)
			_crane(g)
		if side == 0 or side == 3:
			for j in 3:
				g.frame(a*Vector3(10.1+j*5.0,-1.5,-border-13.3-j*2.0),yaw)
				_silo(g,6.0+j*2.5)
		if side == 0:
			g.frame(a*Vector3(0,0,-border-23.0),yaw)
			_viaduct(g)
	g.frame()
	g.spawn(parent,mat,"Industrial district",false)

func _tower(g,w,h):
	var concrete = ["68767d","717974","737577","858a88","596871"][rng.randi()%5]
	g.box(Y*h*0.5,Vector3(w,h,7.5),concrete)
	g.box(Y*(h+0.15),Vector3(w+0.3,0.37,7.64),STEEL)
	g.box(Vector3(0,h+0.75,0),Vector3(w*0.56,1.55,3.7),concrete)
	for j in range(1,int(h/2.7)+1):
		g.box(Vector3(0,j*2.61,3.771),Vector3(w*0.91,0.832,0.071),"374d59")
		g.box(Vector3(0,j*2.61-0.49,3.82),Vector3(w,0.123,0.167),STEEL)
		if rng.randf() < 0.46:
			g.box(Vector3(rng.randf_range(-w*0.31,w*0.31),j*2.61+0.1,3.82),
				Vector3(w*0.153,0.54,0.088),G.tone("c69b65",0.043))
	for j in 5:
		g.box(Vector3(w*(-0.4+0.2*j),h*0.5,3.85),Vector3(0.121,h,0.22),concrete)
	if rng.randf() < 0.55:
		g.pipe(Y*h,Y*(h+5.0),0.122,0.051,IRON)
		g.oval(Y*(h+5.0),Vector3.ONE*0.114,G.tone("f37858",0.036),7,4)

func _crane(g):
	var color = "b26642"
	for side in [-1,1]:
		for z in [-1,1]:
			g.beam(Vector3(side*3.8,0,z*2.4),Vector3(side*1.26,9.6,z*1.4),0.61,0.66,color)
		g.beam(Vector3(side*1.26,9.6,0),Vector3(-1.3,17.9,0),0.34,0.39,color)
	g.box(Y*9.6,Vector3(6.7,1.4,4.54),STEEL)
	g.box(Vector3(1.26,10.58,1.88),Vector3(2.15,2.12,1.79),YELLOW)
	g.box(Vector3(1.26,10.9,2.8),Vector3(1.996,0.84,0.13),"334955")
	for z in [-0.68,0.68]:
		for h in [12.0,13.17]:
			g.beam(Vector3(-6.2,h,z),Vector3(14.4,h+3.4,z),0.205,0.211,color)
		for i in 16:
			var a = Vector3(-6.2+i*1.28,12.0+i*0.2125+(i%2)*1.17,z)
			g.beam(a,a+Vector3(1.28,0.2125+(1 if i%2==0 else -1)*1.17,0),0.108,0.11,color)
		g.beam(Vector3(-1.3,17.9,z),Vector3(14.4,16.57,z),0.058,0.058,IRON)
		g.beam(Vector3(-1.3,17.9,z),Vector3(-6.2,13.17,z),0.058,0.058,IRON)
	g.box(Vector3(-5.075,11.5,0),Vector3(2.8,2.89,2.5),CONCRETE)
	g.beam(Vector3(12,15.41,0),Vector3(12,8.2,0),0.056,0.054,IRON)
	g.box(Vector3(12,8.1,0),Vector3(0.5,0.51,0.36),YELLOW)

func _silo(g,h):
	g.pipe(Vector3.ZERO,Y*h,2.11,2.074,"898e8a",20)
	g.pipe(Y*h,Y*(h+0.71),2.1,0.78,STEEL,20)
	for f in [0.1,0.4,0.73,0.95]:
		g.pipe(Y*(h*f),Y*(h*f+0.14),2.132,2.132,RUST,20)
	for x in [-0.29,0.29]:
		g.pipe(Vector3(x,0,2.18),Vector3(x,h+0.45,2.18),0.051,0.051,IRON,6)
	for j in int(h*2.2):
		g.box(Vector3(0,j*0.46,2.18),Vector3(0.62,0.058,0.055),STEEL)

func _viaduct(g):
	g.box(Y*5.2,Vector3(123,1.42,4.62),CONCRETE)
	g.box(Y*5.91,Vector3(124,0.25,4.99),STEEL)
	for i in range(-5,6):
		g.box(Vector3(i*10,1.22,0),Vector3(1.76,7.2,2.12),CONCRETE)
		g.box(Vector3(i*10,4.01,0),Vector3(3.18,1.24,3.0),CONCRETE)
		g.box(Vector3(i*10,7.2,2.28),Vector3(0.095,2.44,0.096),STEEL)
		g.box(Vector3(i*10,8.46,2.28),Vector3(0.66,0.079,0.15),G.tone("ffbf7c",0.045))
	for j in 2:
		g.box(Vector3(0,6.28+j*0.43,2.29),Vector3(123,0.067,0.12),IRON)
