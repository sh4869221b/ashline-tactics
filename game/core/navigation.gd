extends RefCounted

# A route is a read-only suggestion for the current snapshot. No simulated
# command is sent and no future positions or random results are consulted.
const Board = preload("res://core/board.gd")
const MAX_COST = Board.SIZE*2

static func _stations(b):
	var goals = {}
	var s = b.s
	if s.carrier>=0:
		for k in s.return_zone:
			goals[k] = "帰還帯"
	elif s.mode=="hold":
		for k in Board.circle(s.sites[0],2):
			if Board.walkable(s.cells[k]):
				goals[k] = "観測範囲"
	else:
		for i in s.sites.size():
			if i in s.done or (s.mode=="relay" and i!=s.progress):
				continue
			var label = "記録筒" if s.mode=="carry" else "端末 "+["A","B","C"][i]
			for k in [s.sites[i]]+Board.adjacent(s.sites[i]):
				if Board.walkable(s.cells[k]) and not goals.has(k):
					goals[k] = label
	return goals

static func _line(b,u,k):
	for foe in b.living(1):
		if b.s.mode=="final" and foe.role!=3:
			continue
		if Board.distance(k,foe.pos)<=u.range and b.pulse_stats(u,foe,k).legal:
			return foe.name+"への射線"
	return ""

static func _best(b,u,units,goals):
	var field = Board.reach(b.s.cells,units,u.pos,MAX_COST)
	var k = -1
	var label = ""
	var cost = MAX_COST+1
	for pos in field.cost:
		if field.cost[pos]>=cost: continue
		var name = _line(b,u,pos) if goals.is_empty() else goals.get(pos,"")
		if name:
			k = pos
			cost = field.cost[pos]
			label = name
			if cost==0:
				break
	if k<0:
		return {}
	var route = Board.path(field,k)
	var first = -1
	var stop = -1
	for step in route:
		var occupant = b.occupant(step)
		if occupant>=0:
			stop = occupant
			break
		if field.cost[step]<=u.pace and u.ap>0:
			first = step
	return {"id":u.id,"start":u.pos,"label":label,"goal":k,"next":first,
		"cost":cost,"path":route,"blocked":stop}

static func plan(b,id):
	var s = b.s
	if s.result!="" or s.phase!=0 or id<0 or id>=4:
		return {}
	if s.carrier>=0:
		id = s.carrier
	var u = s.units[id]
	if u.hp<=0:
		return {}
	var goals = _stations(b)
	# A longer way around a crewmate beats a line that requires them to
	# move. If all paths are occupied, mark the first obstruction.
	for units in [s.units,b.living(1),[]]:
		var course = _best(b,u,units,goals)
		if not course.is_empty():
			return course
	return {}
