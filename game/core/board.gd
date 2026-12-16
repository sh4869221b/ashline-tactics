extends RefCounted

# Coordinates are integer cell IDs throughout gameplay, saves, AI and rendering.
const W = 16
const D = 14
const SIZE = W * D
const STEP = 1.15
const TILE = 2.05
const BLOCKS = ["wall","pillar","freight"]
const SHORT = ["barrier","case","planter"]
const NAMES = {"wall":"建物の壁","pillar":"支柱","freight":"貨物庫","barrier":"防潮柵",
	"case":"資材箱","planter":"植栽枡","rubble":"瓦礫","floor":"舗装路","pool":"水路"}
const DEPLOY = [[5,12],[7,12],[8,12],[10,12]]
const NEIGHBORS = [Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]
var cells = []
var enemies = []
var sites = []
var return_zone = []
var spawns = []

static func at(x,z):
	return x + z * W if x >= 0 and x < W and z >= 0 and z < D else -1

static func point(id):
	return Vector2i(id % W, id / W)

static func distance(a,b):
	return Vector2(point(a) - point(b)).length()

static func steps(a,b):
	var delta = (point(a) - point(b)).abs()
	return delta.x + delta.y

static func adjacent(id):
	var list = []
	var v = point(id)
	for n in NEIGHBORS:
		var k = at(v.x+n.x, v.y+n.y)
		if k >= 0:
			list.append(k)
	return list

static func circle(id,radius):
	var result = []
	var p = point(id)
	var extent = ceili(radius)
	for z in range(maxi(0,p.y-extent),mini(D,p.y+extent+1)):
		for x in range(maxi(0,p.x-extent),mini(W,p.x+extent+1)):
			var pos = at(x,z)
			if distance(id,pos) <= radius+0.001:
				result.append(pos)
	return result

static func walkable(cell):
	return cell.kind == "floor" or cell.kind == "rubble"

static func strength(cell):
	return 2 if cell.kind in BLOCKS else (1 if cell.kind in SHORT else 0)

static func height_of(cell):
	match cell.kind:
		"wall": return 3.25
		"freight": return 2.45
		"pillar": return 2.9
		"barrier": return 1.04
		"case": return 1.09
		"planter": return 0.97
		"pool": return -1.7
	return 0.0

static func world(cells_array, id):
	var p = point(id)
	return Vector3((p.x-(W-1)*0.5)*TILE, cells_array[id].level*STEP, (p.y-(D-1)*0.5)*TILE)

# Cover is directional. Facing diagonally may qualify for either adjacent edge.
static func cover(c, defender, source):
	if source == defender:
		return 0
	var delta = point(source) - point(defender)
	var best = 0
	for n in NEIGHBORS:
		var p = point(defender) + n
		var k = at(p.x,p.y)
		if k < 0 or strength(c[k]) == 0:
			continue
		if Vector2(delta).normalized().dot(Vector2(n)) < 0.51:
			continue
		best = maxi(best, edge_grade(c,defender,k,source))
	return best

static func edge_grade(c, defender, k, source = -1):
	if k < 0 or strength(c[k]) == 0:
		return 0
	var height = height_of(c[k]) + (c[k].level - c[defender].level)*STEP
	if source >= 0 and c[source].level > c[defender].level:
		height -= 0.65
	return 2 if height > 1.56 else (1 if height > 0.55 else 0)

# Follow the segment between cell centers, crossing every edge exactly.
# A shared denominator (twice the product of the spans) keeps all crossing
# times integral, including simultaneous X and Z crossings at grid corners.
const EYE = 1.55
const TOLERANCE = 0.01

static func _top(c, k):
	return c[k].level * STEP + height_of(c[k])

static func trace(c, origin, target):
	if origin == target:
		return -1
	var d = point(target) - point(origin)
	var dx = maxi(1, absi(d.x))
	var dz = maxi(1, absi(d.y))
	var scale = 2 * dx * dz
	var sx = signi(d.x)
	var sz = signi(d.y) * W
	var edge_x = dz if sx else scale + 1
	var edge_z = dx if sz else scale + 1
	var start_y = c[origin].level * STEP + EYE
	var slope = (c[target].level - c[origin].level) * STEP / float(scale)
	var current = origin
	var entry = 0
	while current != target:
		var edge = mini(edge_x, edge_z)
		if current != origin:
			# Test the lowest point of the ray in this cell, in both directions.
			var low = start_y + (entry if slope >= 0 else edge) * slope
			if _top(c, current) > low + TOLERANCE:
				if strength(c[current]) != 2:
					return current
				var first = steps(current, origin) == 1 and _can_peek(c, origin, current)
				var last = steps(current, target) == 1 and _can_peek(c, target, current)
				if not first and not last:
					return current
		if edge_x == edge_z:
			# Grazing one exposed corner is legal. Two solid corners touching
			# at the same point must not form a gap through a sealed building.
			var height = start_y + edge * slope + TOLERANCE
			if _top(c, current + sx) > height and _top(c, current + sz) > height:
				return current + sx
		if edge_x == edge:
			current += sx
			edge_x += 2 * dz
		if edge_z == edge:
			current += sz
			edge_z += 2 * dx
		entry = edge
	return -1

static func _can_peek(c, near, block):
	var d = point(block) - point(near)
	var side = Vector2i(d.y,-d.x)
	for sign_dir in [-1,1]:
		var p = point(near) + side * sign_dir
		var neighbor = at(p.x,p.y)
		var q = p + d
		var corner = at(q.x,q.y)
		if neighbor < 0 or corner < 0 or not walkable(c[neighbor]):
			continue
		if c[neighbor].level == c[near].level and strength(c[corner]) < 2 and _top(c,corner) <= c[near].level * STEP + EYE:
			return true
	return false

# Positive edge costs allow re-expanding a cheaper path found later.
static func reach(c, units, start, budget):
	var blocked = {}
	for unit in units:
		if unit.hp > 0 and unit.pos != start:
			blocked[unit.pos] = true
	var cost = {start:0}
	var parent = {}
	var queue = [start]
	var index = 0
	while index < queue.size():
		var id = queue[index]
		index += 1
		if cost[id] >= budget:
			continue
		for k in adjacent(id):
			if blocked.has(k) or not walkable(c[k]):
				continue
			var rise = c[k].level - c[id].level
			if absi(rise) > 1:
				continue
			var effort = cost[id] + 1 + maxi(0,rise)
			if effort > budget or effort >= cost.get(k,9999):
				continue
			cost[k] = effort
			parent[k] = id
			queue.append(k)
	return {"cost":cost,"parent":parent,"start":start}

static func path(routes, dest):
	var result = []
	if not routes.cost.has(dest):
		return result
	var current = dest
	while current != routes.start:
		result.push_front(current)
		current = routes.parent[current]
	return result

func rect(x,z,w,d,kind,level = -1):
	for j in range(z,z+d):
		for i in range(x,x+w):
			var cell = cells[at(i,j)]
			cell.kind = kind
			if level >= 0:
				cell.level = level

func house(x,z,w,d,doors):
	var floor_level = cells[at(x+w/2,z+d/2)].level
	for j in range(d):
		for i in range(w):
			var cell = cells[at(x+i,z+j)]
			cell.inside = true
			cell.level = floor_level
			if (i == 0 or j == 0 or i == w-1 or j == d-1) and not [i,j] in doors:
				cell.kind = "wall"
				cell.axis = 0 if j == 0 or j == d-1 else 1
				if (i == 0 or i == w-1) and cell.axis == 0:
					cell.join_end = 1 if j == 0 else -1

func scatter(items):
	for entry in items:
		var cell = cells[at(entry[0],entry[1])]
		cell.kind = entry[2]
		cell.axis = entry[3] if entry.size() > 3 else 0

func post(objectives, hostiles):
	for pair in objectives:
		sites.append(at(pair[0],pair[1]))
	for triplet in hostiles:
		enemies.append([at(triplet[0],triplet[1]),triplet[2]])

func generate(index):
	for k in SIZE:
		cells.append({"kind":"floor","level":0,"axis":0,"inside":false})
	for p in DEPLOY:
		spawns.append(at(p[0],p[1]))
	match index:
		0:
			rect(0,0,4,6,"floor",1)
			rect(12,7,4,6,"floor",1)
			house(3,5,5,4,[[2,3],[4,1],[1,0]])
			house(11,1,4,4,[[1,3],[0,2]])
			scatter([[1,8,"freight",1],[1,9,"freight",1],[3,10,"case"],[5,10,"barrier"],
				[7,11,"case"],[9,10,"barrier"],[10,10,"barrier"],[12,8,"planter"],
				[13,11,"case"],[9,7,"case"],[10,6,"barrier"],[2,4,"planter"],
				[5,2,"freight"],[6,2,"freight"],[8,4,"barrier"],[13,6,"pillar"],[10,2,"case"]])
			post([],[[9,6,0],[3,4,0],[12,3,1],[7,2,0]])
		1:
			rect(0,0,6,5,"floor",1)
			rect(10,4,6,6,"floor",1)
			rect(7,0,2,5,"pool")
			rect(7,8,2,3,"pool")
			house(1,5,5,5,[[3,4],[2,0],[4,2]])
			house(10,5,5,5,[[1,4],[0,1],[4,2]])
			scatter([[4,11,"barrier"],[10,11,"case"],[6,9,"barrier",1],[9,7,"barrier",1],
				[2,2,"pillar"],[4,4,"case"],[11,2,"freight"],[12,2,"freight"],[14,4,"case"],
				[1,10,"planter"],[5,1,"barrier"],[6,5,"pillar"],[12,7,"case"]])
			post([[2,3],[13,5]],[[4,6,0],[10,3,1],[2,1,0],[14,7,0],[9,2,2]])
		2:
			rect(5,3,6,6,"floor",1)
			rect(6,4,4,3,"floor",2)
			house(0,2,4,6,[[3,3],[2,5]])
			house(12,3,4,6,[[0,1],[1,5],[2,0]])
			scatter([[2,10,"case"],[3,10,"case"],[5,9,"barrier"],[7,10,"planter"],
				[10,9,"barrier"],[12,11,"pillar"],[14,10,"case"],[5,5,"barrier",1],
				[10,6,"barrier",1],[6,3,"case"],[8,4,"barrier"],[10,1,"freight"],
				[5,1,"freight"],[7,8,"case"],[14,5,"case"],[2,4,"case"]])
			post([[7,5]],[[2,7,1],[12,4,1],[9,1,2],[6,2,0],[14,2,0]])
		3:
			rect(0,0,16,4,"floor",1)
			rect(0,7,6,2,"pool")
			rect(10,7,6,2,"pool")
			house(5,0,6,4,[[2,3],[5,2],[0,1]])
			house(1,9,4,4,[[2,0],[3,1]])
			house(11,9,4,4,[[1,0],[0,2]])
			scatter([[6,10,"barrier"],[9,10,"barrier"],[7,7,"freight",1],[8,6,"case"],
				[10,5,"barrier"],[5,5,"barrier"],[3,4,"pillar"],[12,4,"pillar"],
				[1,1,"freight"],[13,1,"case"],[6,2,"case"],[2,6,"case"],[13,6,"barrier"]])
			post([[8,1]],[[3,5,0],[12,5,0],[6,1,2],[9,3,1],[13,2,1],[1,3,0]])
			for k in range(5,11):
				return_zone.append(at(k,12))
				return_zone.append(at(k,13))
		4:
			rect(0,4,5,7,"floor",1)
			rect(11,3,5,7,"floor",1)
			rect(6,0,4,4,"floor",1)
			rect(6,6,4,2,"pool")
			house(1,1,4,4,[[2,3],[3,1]])
			house(11,9,5,4,[[0,2],[2,0]])
			house(6,8,4,3,[[1,2],[3,1],[0,1]])
			scatter([[4,10,"case"],[3,8,"barrier"],[4,6,"freight",1],[7,5,"barrier"],
				[11,5,"pillar"],[12,7,"case"],[14,7,"case"],[10,2,"case"],[2,6,"planter"],
				[8,3,"pillar"],[6,2,"case"],[14,1,"freight"],[10,11,"barrier"]])
			post([[1,7],[7,1],[14,5]],[[1,5,1],[3,2,2],[8,2,0],[6,5,0],[14,4,2],[10,7,1],[12,2,0]])
		_:
			rect(0,0,16,4,"floor",1)
			rect(5,0,6,3,"floor",2)
			rect(0,5,3,4,"floor",1)
			rect(13,5,3,4,"floor",1)
			house(3,3,4,5,[[1,4],[3,1],[0,2]])
			house(9,3,4,5,[[2,4],[0,1],[3,2]])
			scatter([[1,9,"case"],[3,10,"barrier"],[5,10,"barrier"],[7,9,"freight"],
				[8,9,"freight"],[10,10,"barrier"],[12,10,"barrier"],[14,9,"case"],
				[7,6,"case"],[8,4,"barrier"],[1,4,"pillar"],[14,4,"pillar"],
				[4,1,"case"],[11,1,"case"],[5,2,"barrier"],[10,2,"barrier"]])
			post([[1,6],[14,6]],[[7,1,3],[2,6,1],[13,6,1],[5,5,0],[10,5,0],[7,3,2],[12,2,0],[3,2,0]])
	for k in spawns + sites:
		cells[k].kind = "floor"
	for pair in enemies:
		cells[pair[0]].kind = "floor"
	return self
