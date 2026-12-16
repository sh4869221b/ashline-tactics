extends RefCounted

const Course = preload("res://core/navigation.gd")
const Board = preload("res://core/board.gd")
const Battle = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Pilot = preload("res://tests/pilot.gd")

static func _follow(test,b,id):
	var snap = b.s.duplicate(true)
	var c = Course.plan(b,id)
	if c.is_empty():
		test.verify(false,"no course on stage "+str(b.s.stage))
		return
	test.verify(b.s==snap,"guide spends no AP or dice")
	var current = c.start
	var steps = 0
	var clear = true
	for k in c.path:
		if k not in Board.adjacent(current) or not Board.walkable(b.s.cells[k]) or b.occupant(k)>=0:
			clear = false
		var rise = b.s.cells[k].level-b.s.cells[current].level
		if absi(rise)>1:
			clear = false
		steps += 1+maxi(0,rise)
		current = k
	test.verify(c.blocked<0 and clear and c.goal==current and c.cost==steps,"valid course through live board "+str(b.s.stage))
	if c.next>=0:
		test.verify(b.preview(c.id,"move",c.next).legal,"first move can be confirmed")
	if b.s.mode in ["link","hold","relay","carry","final"]:
		test.verify(not b.arrival(id,c.goal,1).kind.is_empty(),"station reachable on arrival")
	else:
		var u = b.s.units[id]
		test.verify(b.living(1).any(func(foe):return b.pulse_stats(u,foe,c.goal).legal),"line from end cell")

static func run(test):
	for i in 6:
		var c = Campaign.create()
		c.stage = i
		var b = Battle.new().start(c)
		for who in 4:
			_follow(test,b,who)
	var c = Campaign.create()
	c.stage = 3
	var b = Battle.new().start(c)
	var s = b.s
	for u in b.living(1): u.hp = 0
	s.carrier = 2
	s.progress = 1
	for id in 4:
		s.units[id].pos = [209,186,170,187][id]
		s.units[id].ap = 2 if id==2 else 0
	var away = Course.plan(b,0)
	test.verify(away.id==2 and away.goal in s.return_zone and away.blocked<0,"follow carrier even with another selection")
	test.verify(186 not in away.path and not away.path.is_empty(),"reroute around occupied direct path")
	var turn = 0
	while not s.result and turn<4:
		var cmd = Pilot.choose(b)
		if cmd[0]!=2 or not b.act(cmd[0],cmd[1],cmd[2]):
			break
		if not s.units[2].ap:
			s.units[2].ap = 2
		turn += 1
	test.verify(s.result=="win","take a detour when direct path is blocked")

	b = Battle.new().start(c)
	s = b.s
	s.carrier = 0
	s.progress = 1
	for u in b.living(1): u.hp = 0
	for k in Board.SIZE:
		s.cells[k].kind = "wall"
		s.cells[k].level = 0
	for z in range(7,13):
		s.cells[Board.at(7,z)].kind = "floor"
	s.units[0].pos = Board.at(7,7)
	s.units[1].pos = Board.at(7,9)
	s.cells[Board.at(8,9)].kind = "floor"
	var closed = Course.plan(b,0)
	test.verify(closed.blocked==1 and closed.next==Board.at(7,8),"identify occupied passage")
	test.verify(b.act(1,"move",Board.at(8,9)) and Course.plan(b,0).blocked<0,"teammate can clear the way")
	s.cells[Board.at(7,10)].kind = "wall"
	test.verify(Course.plan(b,0).is_empty(),"no path through an intact wall")
	s.cells[Board.at(7,10)].kind = "rubble"
	test.verify(not Course.plan(b,0).is_empty(),"breach reopens route")
