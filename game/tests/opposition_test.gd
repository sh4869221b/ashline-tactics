extends RefCounted

const O = preload("res://core/opposition.gd")
const Board = preload("res://core/board.gd")
const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Data = preload("res://core/catalog.gd")

static func run(test):
	for level in 3:
		for stage in Data.OPS.size():
			var c = Campaign.create(77,level)
			c.stage = stage
			var b = Mission.new().start(c)
			var original = b.s.duplicate(true)
			var arrivals_valid = true
			for round_id in range(2,b.s.limit+1):
				var seen = []
				for item in O.arrivals(b.s,round_id):
					if item.pos in seen or not Board.walkable(b.s.cells[item.pos]) or item.role not in range(Data.FOES.size()):
						arrivals_valid = false
					seen.append(item.pos)
			test.verify(arrivals_valid,"distinct arrival pads")
			var foe = b.s.units[4]
			var intent = O.plan(b,foe)
			test.verify(b.s==original and O.plan(b,foe)==intent,"predictable read-only opposition")
			test.verify(b.routes(foe.id).cost.has(intent.pos),"reachable station for the machine")
			if intent.target>=0:
				test.verify(b.pulse_stats(foe,b.s.units[intent.target],intent.pos).legal,"no action beyond a wall")
			if stage==5:
				test.verify(intent.pos==foe.pos,"protected core remains on its platform")
	var campaign = Campaign.create()
	campaign.stage = 2
	var scenario = Mission.new().start(campaign)
	var pads = scenario.incoming()
	test.verify(pads.size()==2 and scenario.s.round==1,"an entire turn to see the arriving wave")
	var original_size = scenario.s.units.size()
	scenario.s.units[0].pos = pads[0].pos
	scenario.end_turn()
	scenario._begin_round()
	test.verify(scenario.s.units.size()==original_size+1,"one blocked pad")
	test.verify(scenario.occupant(pads[0].pos)==0,"no displacement")
	var arrival = scenario.s.units[-1]
	test.verify(arrival.pos==pads[1].pos and arrival.role==pads[1].role,"correct incoming class")
	test.verify(scenario.s.phase==0 and scenario.s.round==2,"response before a reinforcement acts")
	test.verify(O.arrivals(scenario.s,scenario.s.limit+1).is_empty(),"nothing beyond the limit")

	# The nearest right turn in a cul-de-sac is not always toward the target.
	var maze = Board.new().generate(0)
	for cell in maze.cells:
		cell.kind = "floor"
		cell.level = 0
	maze.rect(4,0,1,9,"wall")
	maze.rect(6,3,4,7,"floor",1)
	var point = Board.at(7,3)
	var field = O.approach(maze.cells,[{"pos":point}])
	for start in [Board.at(3,2),Board.at(3,8),Board.at(9,7),Board.at(10,7)]:
		var expected = Board.reach(maze.cells,[],start,99).cost[point]
		test.verify(field.get(start,-1)==expected,"reverse field includes detours and directed climbs")
	test.verify(field[Board.at(3,3)]<field[Board.at(3,2)],"move around the sealed flank")
