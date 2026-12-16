extends RefCounted

const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Pilot = preload("res://tests/pilot.gd")
const Board = preload("res://core/board.gd")

static func run(test):
	var c = Campaign.create()
	c.stage = 3
	# The closest point in the return zone is occupied by a crewmate.
	for index in 2:
		var b = Mission.new().start(c)
		var s = b.s
		var cells = [[181,200,199,197],[186,210,191,202]][index]
		s.carrier = 0
		s.progress = 1
		for i in 4:
			s.units[i].pos = cells[i]
		s.units[0].cool = index
		var before = s.duplicate(true)
		var command = Pilot.choose(b)
		var p = b.forecast(command[0],command[1],command[2])
		test.verify(p.legal and p.get("arrival",{}).get("kind")=="return","any reachable open exit")
		test.verify(before==s,"exit forecast is read-only")
		test.verify(b.act(command[0],command[1],command[2]) and s.result=="win","finish around a blocked return point")
	for stage in [1,2,3,4,5]:
		c.stage = stage
		var b = Mission.new().start(c)
		var s = b.s
		var u = s.units[0]
		var pos = s.sites[0]
		var expected = ["","connect","hold","collect","connect","connect"][stage]
		var a = b.arrival(0,pos,1)
		test.verify(a.kind==expected,"objective on arrival "+str(stage))
		if stage==2:
			test.verify(b.arrival(0,Board.at(7,7),1).kind=="hold" and b.arrival(0,Board.at(7,8),1).kind=="","observation radius")
		else:
			test.verify(a.ready,"AP left for interaction")
			u.ap = 1
			test.verify(not b.arrival(0,pos,1).ready and b.arrival(0,pos,0).ready,"free movement retains interaction")
		if stage==3:
			s.carrier = 2
			test.verify(b.arrival(0,s.return_zone[0],1).kind=="","only the carrier can extract")
		if stage==4:
			test.verify(b.arrival(0,s.sites[1],1).kind=="","inactive relay is not indicated")
			s.done = [0]
			s.progress = 1
			test.verify(b.arrival(0,s.sites[1],1).kind=="connect","relay available after switching")
