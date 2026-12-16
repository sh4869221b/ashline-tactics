extends RefCounted

# Machine decisions use only the public field state and the same line and
# movement rules as the crew. Planning does not roll or advance the RNG.
const Board = preload("res://core/board.gd")

# The round number is the next CREW turn. Arrivals can be targeted for an
# entire turn before they act. Occupied pads never displace a unit.
static func arrivals(s,turn):
	if turn > s.limit:
		return []
	var easy = s.difficulty==0
	var hard = s.difficulty==2
	var points = []
	match s.mode:
		"link":
			if hard and turn==3:
				points = [[0,5,1],[15,2,0]]
		"hold":
			var start = 3 if easy else 2
			if turn in [start,start+2,start+4]:
				points = [[1,0,1 if turn<=4 else 0],[14,1,0 if easy else 1]]
			if hard and turn==3:
				points = [[15,10,1],[0,9,0]]
		"carry":
			if turn==5 or (turn==3 and not easy):
				points = [[0,10,1 if turn==3 else 0],[15,10,1 if turn==3 else 0]]
			if hard and turn==4:
				points = [[2,3,2]]
		"relay":
			if not easy and turn==4:
				points = [[0,2,1],[15,3,0]]
			if hard and turn in [3,6]:
				points = [[15,7,1],[0,12,0]]
		"final":
			if turn==3 and not easy:
				points = [[0,3,0],[15,3,0]]
			if turn==5 and hard:
				points = [[0,8,1],[15,8,1]]
	var zone = []
	for spec in points:
		var k = Board.at(spec[0],spec[1])
		if k >= 0 and Board.walkable(s.cells[k]):
			zone.append({"pos":k,"role":spec[2]})
	return zone

# Reverse search from all current crew positions. The climb is charged in
# the direction the machine will travel. This prevents oscillating in front
# of the same sealed wall when the way around it starts by moving away.
static func approach(cells,targets):
	var steps = {}
	var queue = []
	for member in targets:
		steps[member.pos] = 0
		queue.append(member.pos)
	var cursor = 0
	while cursor < queue.size():
		var near = queue[cursor]
		cursor += 1
		for k in Board.adjacent(near):
			if not Board.walkable(cells[k]):
				continue
			var rise = cells[near].level-cells[k].level
			if absi(rise)>1:
				continue
			var effort = steps[near]+1+maxi(0,rise)
			if effort >= steps.get(k,99999):
				continue
			steps[k] = effort
			queue.append(k)
	return steps

static func _incoming(b,u,r,guards):
	var watched = {}
	for guard in guards:
		if not guard.watch:
			continue
		var moving = u.duplicate()
		for k in r.cost:
			if k==u.pos or Board.distance(k,guard.pos)>guard.range:
				continue
			moving.pos = k
			var f = b.pulse_stats(guard,moving,-1,true)
			if not f.legal:
				continue
			watched[k] = maxf(watched.get(k,0.0),f.chance*0.01*f.damage)
	return watched

static func _avoid(r,watched,k):
	var risk = 0.0
	while k != r.start:
		risk = maxf(risk,watched.get(k,0.0))
		k = r.parent[k]
	return risk

static func _value(b,u,foe,k,stats):
	var score = stats.chance*0.64
	var bonus = [0.25,1.0,1.23][b.s.difficulty]
	if foe.id==b.s.carrier:
		score += 19.0*bonus
	if b.s.mode=="hold" and Board.distance(foe.pos,b.s.sites[0])<=2:
		score += 14.0*bonus
	var damage = maxi(0,stats.damage-foe.shield)
	if damage >= foe.hp:
		score += 11.0*bonus
	elif damage==0:
		score -= 14.0*bonus
	match u.role:
		0:
			# Patrol drones prefer high perches at the edge of a lane.
			score += b.s.cells[k].level*4.2 - absf(stats.gap-5.7)*1.48
		1:
			# Pursuers look for an exposed side, particularly on a carrier.
			score += (11.5 if stats.cover==0 else 0.0) - stats.gap*2.13
		2:
			# Shells guard the nearest uncompleted station or observation lamp.
			score -= absf(stats.gap-4.6)
			var distance = 6.0
			for i in b.s.sites.size():
				if i not in b.s.done:
					distance = minf(distance,Board.distance(k,b.s.sites[i]))
			score -= distance*1.61
		3:
			score += b.s.cells[k].level*3.0 - absf(stats.gap-6.0)
	return score

static func plan(b,u):
	var crew = b.living(0)
	var routes = b.routes(u.id)
	var scores = {}
	var best = {"pos":u.pos,"target":-1}
	var high = -INF
	var caution = [0.0,1.0,1.45][b.s.difficulty]
	var watched = _incoming(b,u,routes,crew) if caution else {}
	for k in routes.cost:
		if b.protected_core(u) and k!=u.pos:
			continue
		var cover = 0
		var exposed = 0
		var chance = -INF
		var target = -1
		for member in crew:
			var gap = Board.distance(k,member.pos)
			if gap>maxi(u.range,member.range):
				continue
			var f = b.pulse_stats(u,member,k)
			if f.blocker < 0 and gap<=member.range:
				var grade = Board.cover(b.s.cells,k,member.pos)
				cover += grade
				exposed += int(grade==0)
			if not f.legal:
				continue
			var value = _value(b,u,member,k,f)
			if value>chance:
				target = member.id
				chance = value
		var defense = mini(4,cover)*2.94 - exposed*2.82
		defense *= [1.0,0.38,1.34,0.91][u.role]
		if not watched.is_empty():
			defense -= _avoid(routes,watched,k)*3.67
		scores[k] = defense*caution-routes.cost[k]*0.43
		if target>=0 and chance+scores[k]>high:
			high = chance+scores[k]
			best.pos = k
			best.target = target
	if best.target<0 and not b.protected_core(u):
		var distance = approach(b.s.cells,crew)
		for k in scores:
			if not distance.has(k):
				continue
			var value = -distance[k]*6.0 + scores[k]*0.58
			if value>high:
				high = value
				best.pos = k
	return best
