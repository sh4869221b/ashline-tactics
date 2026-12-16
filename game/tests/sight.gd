extends RefCounted

const Board = preload("res://core/board.gd")
const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")

static func run(test):
	var pairs = 0
	for op in 6:
		var map = Board.new().generate(op)
		var discrepancies = 0
		for origin in Board.SIZE:
			if not Board.walkable(map.cells[origin]): continue
			for dest in range(origin+1, Board.SIZE):
				if not Board.walkable(map.cells[dest]): continue
				var there = Board.trace(map.cells,origin,dest) < 0
				var back = Board.trace(map.cells,dest,origin) < 0
				if there != back:
					discrepancies += 1
				pairs += 1
		test.verify(discrepancies == 0,"reciprocal lines across district "+str(op+1))
	print("ASHLINE_SIGHT_PAIRS ",pairs)
	var b = Mission.new().start(Campaign.create())
	for cell in b.s.cells:
		cell.kind = "floor"
		cell.level = 0
	var c = b.s.cells
	var a = Board.at(1,1)
	var corner = Board.at(4,4)
	var d = Board.at(8,8)
	c[corner+1].kind = "wall"
	test.verify(Board.trace(c,a,d) < 0, "one open corner")
	c[corner+Board.W].kind = "wall"
	test.verify(Board.trace(c,a,d) >= 0 and Board.trace(c,d,a) >= 0,"two touching solid corners")
	c[corner+1].kind = "floor"
	c[corner+Board.W].kind = "floor"
	c[Board.at(2,0)].level = 1
	c[Board.at(2,4)].kind = "planter"
	c[Board.at(2,4)].level = 1
	test.verify(Board.trace(c,Board.at(2,0),Board.at(2,7)) == Board.at(2,4),"sloped line meets far edge")
	c[Board.at(2,4)].kind = "rubble"
	test.verify(Board.trace(c,Board.at(2,7),Board.at(2,0)) < 0,"no residual cover after collapse")
	var active = b.s.units[0]
	var foe = b.s.units[4]
	active.pos = Board.at(7,9)
	foe.pos = Board.at(7,4)
	foe.watch = 1
	for extra in b.s.units.slice(5):
		extra.hp = 0
	var stop = Board.at(7,7)
	var step = Board.at(7,8)
	c[Board.at(7,6)].kind = "case"
	var before = b.s.duplicate(true)
	var normal = b.forecast(0,"move",stop)
	var slip = b.forecast(0,"skill",stop)
	test.verify(normal.exposure.reactions.size() == 1 and normal.exposure.reactions[0].pos == step, "reaction at first visible cell")
	test.verify(slip.exposure.reactions.is_empty(), "slip avoids watch")
	test.verify(normal.exposure.cover == [0,1,0] and normal.exposure.targets.size() == 1,"cover against actual threat")
	test.verify(before == b.s,"forecast is read-only")
	test.verify(b.act(0,"move",stop) and foe.watch == 0, "reaction triggered")
	var shots = b.events.filter(func(e): return e.type == "fire")
	test.verify(shots.size() == 1 and shots[0].chance == normal.exposure.reactions[0].chance and shots[0].pos == step, "reaction matches preview")
	var worker = b.s.units[3]
	worker.pos = Board.at(6,9)
	for x in range(5,10):
		c[Board.at(x,6)].kind = "wall"
	active.shield = 2
	var center = Board.at(7,6)
	before = b.s.duplicate(true)
	var charge = b.forecast(3,"charge",center)
	test.verify(charge.legal and charge.friendly and charge.broken.size() == 3,"charge includes nearby ally")
	test.verify(charge.casualties.size() == 1 and charge.casualties[0].shield == 2,"shield consumption")
	test.verify(charge.opened > 0 and charge.exposed > 0,"new lines predicted for each side")
	test.verify(before == b.s,"breach calculation leaves board and dice intact")
	var hp = active.hp
	test.verify(b.act(3,"charge",center),"breach dispatched")
	test.verify(hp-active.hp == charge.casualties[0].hp and active.shield == 0,"friendly impact matches")
	test.verify(b.exposure(0,stop).cover == [1,0,0],"exposed after demolition")
