extends MeshInstance3D

# Adjacent legal transitions share a continuous stair. A blocked edge has
# no flight until the cover at that edge collapses, just like the path map.
const Board = preload("res://core/board.gd")
const G = preload("res://view/geometry.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
const STEEL = "454f51"
const IRON = "29373d"
const RUN = 0.154
const RISES = 6
const CAP = 0.024
const WORN = "c6aa7a"
var revision = -1

static func _connects(cells,v,n,h):
	var from = Board.at(v.x,v.y)
	var to = Board.at(v.x+n.x,v.y+n.y)
	return from>=0 and to>=0 and cells[from].level==h and cells[to].level==h-1 \
		and Board.walkable(cells[from]) and Board.walkable(cells[to])

static func flights(cells):
	var all = []
	for k in Board.SIZE:
		var h = cells[k].level
		if h<=0 or not Board.walkable(cells[k]):
			continue
		var tile = Board.point(k)
		for n in Board.NEIGHBORS:
			var side = Vector2i(n.y,-n.x)
			if not _connects(cells,tile,n,h) or _connects(cells,tile-side,n,h):
				continue
			var length = 1
			while _connects(cells,tile+side*length,n,h):
				length += 1
			all.append({"first":k,"down":n,"across":side,"tiles":length})
	return all

func sync(state):
	if state.destroyed==revision:
		return
	revision = state.destroyed
	var g = G.new()
	for path in flights(state.cells):
		var n = path.down
		var count = path.tiles
		var center = Board.world(state.cells,path.first)
		var advance = Vector3(n.x,0,n.y)
		var across = Vector3(n.y,0,-n.x)
		center += advance*Board.TILE*0.5+across*Board.TILE*(count-1)*0.5
		g.frame(center,atan2(n.x,n.y))
		_flight(g,count,state.stage)
	mesh = g.mesh() if not g.verts.is_empty() else null

func _flight(g,count,stage):
	var width = Board.TILE*count - 0.39
	var rise = Board.STEP/float(RISES)
	var run = RUN
	var tone = ["8e918d","626e72","777a72","8c928e","947964","838993"][stage]
	for i in RISES-1:
		var h = Board.STEP - rise*(i+1)
		var z = (0.5+i)*run
		var tread = Vector3(0,-Board.STEP+h,z)
		g.box(tread-Y*h*0.5,Vector3(width-0.015,h,run+0.002),STEEL)
		g.box(tread,Vector3(width,CAP*2.0,run+0.009),tone)
		g.box(tread+Y*0.026+Z*0.048,Vector3(width-0.052,0.006,0.028),WORN if i in [0,4] else IRON)
		for j in range(1,count):
			var x = Board.TILE*(j-count*0.5)
			g.box(tread+Vector3(x,0.0245,0),Vector3(0.029,0.003,run-0.019),STEEL)
	var band = width*0.5+0.024
	for sign_x in [-1,1]:
		var foot = Vector3(sign_x*band,-Board.STEP,0.814)
		var top = Vector3(sign_x*band,-0.031,0.006)
		g.beam(top,foot,0.091,0.122,IRON)
		g.beam(top+Y*0.038,foot+Y*0.038,0.093,0.051,STEEL)
		for fix in [top.lerp(foot,0.145),top.lerp(foot,0.854)]:
			g.box(fix+Y*0.062,Vector3(0.108,0.062,0.086),WORN)
