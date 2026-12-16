extends RefCounted

const Campaign = preload("res://core/campaign.gd")
const Mission = preload("res://core/battle.gd")
const Board = preload("res://core/board.gd")
const Data = preload("res://core/catalog.gd")

static func run(t):
	for stage in Data.OPS.size():
		var c = Campaign.create()
		c.stage = stage
		var b = Mission.new().start(c)
		var before = b.s.duplicate(true)
		for i in 4:
			for kind in ["pulse","skill","move","charge","watch"]:
				var choices = b.aim_choices(i,kind)
				var direct = kind=="pulse" or (kind=="skill" and i in [2,3])
				var expected = 0
				if direct:
					for u in b.s.units:
						var p = b.forecast(i,kind,u.pos)
						if p.legal and p.target==u.id:
							expected += 1
							t.verify(choices.has(u.id) and choices[u.id]==p,"direct command and list agree")
				t.verify(choices.size()==expected,"exhaustive legal choices at deployment")
		t.verify(b.s==before,"selector never consumes AP, cooldown or a hit roll")
	var c = Campaign.create()
	c.roster[2].perks = [1,1,1]
	var b = Mission.new().start(c)
	for k in b.s.cells:
		k.level = 0
		k.kind = "floor"
	for u in b.s.units:
		u.pos = Board.at(2+u.id,6)
	var friend = b.s.units[0]
	friend.hp -= 1
	var down = b.s.units[1]
	down.hp = 0
	down.ap = 0
	var keeper = b.s.units[2]
	var selections = b.aim_choices(2,"skill")
	t.verify(selections.keys()==[1,0] and selections[1].revive,"emergency patient precedes ordinary repairs")
	keeper.rescue = 0
	t.verify(b.aim_choices(2,"skill").keys()==[0],"spent rescue is no longer offered")
	keeper.rescue = 1
	var foe = b.s.units[4]
	foe.pos = down.pos
	t.verify(b.aim_choices(2,"skill").keys()==[0],"occupied cell never revives into a live machine")
	foe.pos = Board.at(6,6)
	var next = b.s.units[5]
	next.echo = friend.pos
	var tags = b.aim_choices(3,"skill")
	t.verify(tags.keys()[0]==next.id and tags[next.id].interrupted==1,"prioritize a resonance interruption")
	b.s.units[3].cool = 1
	t.verify(b.aim_choices(3,"skill").is_empty(),"cooling down")
	foe.hp = 0
	t.verify(not b.aim_choices(2,"pulse").has(foe.id),"cannot target wreckage")
	b.s.units[2].ap = 0
	t.verify(b.aim_choices(2,"pulse").is_empty(),"no actions left")
