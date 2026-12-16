extends RefCounted

# Small deterministic arenas exercise both branches of every rank, including
# partial recovery, pulse reactions and turn-bound effects. No random hits
# are required to make the assertions true.
const Board = preload("res://core/board.gd")
const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Data = preload("res://core/catalog.gd")

static func _arena(role,perks):
	var c = Campaign.create()
	c.roster[role].perks = perks
	var b = Mission.new().start(c)
	for cell in b.s.cells:
		cell.level = 0
		cell.kind = "floor"
	for u in b.s.units:
		u.pos = Board.at(2+u.id,12 if u.team==0 else 1)
	b.s.units[role].pos = Board.at(5,7)
	return b

static func run(t):
	_formations(t)
	_runner(t)
	_anchor(t)
	_weaver(t)
	_shaper(t)

static func _formations(t):
	for level in 3:
		for mask in 8:
			var c = Campaign.create(100,level)
			for m in c.roster:
				for tier in 3:
					m.xp = Data.XP[tier]-1
					t.verify(not Campaign.promote(c,m.id,0),"promotion gated by XP")
					m.xp += 1
					t.verify(Campaign.promote(c,m.id,(mask>>tier)&1),"rank path %d" % mask)
				m.recover = int(mask%2==0)
				t.verify(not Campaign.promote(c,m.id,1),"three ranks only")
			var b = Mission.new().start(c)
			for i in 4:
				var spec = Data.stats(c.roster[i],level)
				var u = b.s.units[i]
				t.verify(u.max_hp==spec.hp and u.hp==spec.start_hp and u.aim==Data.ROLES[i].aim+6 and u.charges==spec.charges and u.pace==spec.pace,"statistics agree on deployment")
				t.verify(Data.skill_description(u)==Data.skill_description(c.roster[i]),"skill text follows rank")

static func _runner(t):
	var b = _arena(0,[0,0,0])
	var r = b.s.units[0]
	var foe = b.s.units[4]
	foe.pos = Board.at(6,4)
	foe.watch = 1
	t.verify(r.pace==8 and r.max_hp==13,"high tide improves stride and hull")
	t.verify(b.act(0,"skill",Board.at(11,7)) and r.ap==2 and foe.watch==1,"six steps bypass reaction")
	t.verify(r.cool==2 and not b.act(0,"skill",Board.at(10,7)),"relay shortens cooldown without a second use")
	b._begin_round()
	t.verify(r.cool==1,"relay pending on next round")
	b._begin_round()
	t.verify(r.cool==0,"relay ready on third round")
	b = _arena(0,[1,1,1])
	r = b.s.units[0]
	foe = b.s.units[4]
	foe.pos = Board.at(8,7)
	t.verify(not b.preview(0,"skill",Board.at(5,2)).legal,"unmodified slip range")
	t.verify(b.pulse_stats(r,foe).damage==4,"blind side vs open cell")
	b.s.cells[Board.at(7,7)].kind = "case"
	t.verify(b.pulse_stats(r,foe).damage==3,"blind side requires exposed cell")
	t.verify(b.act(0,"move",Board.at(5,6)) and r.evade==15,"afterimage on moving")
	r.aim = 180
	foe.hp = 1
	t.verify(b.act(0,"pulse",foe.pos) and r.ap==1 and r.chain,"first shutdown refunds one action")
	var second = b.s.units[5]
	second.pos = Board.at(6,5)
	second.hp = 1
	t.verify(b.act(0,"pulse",second.pos) and r.ap==0 and second.hp==0,"no duplicate refund")
	b._begin_round()
	t.verify(r.evade==0 and not r.chain,"afterimage and refund reset")
	r.hp = 1
	foe.hp = 1
	foe.pos = Board.at(5,5)
	t.verify(b.act(0,"charge",foe.pos) and r.hp==0 and r.ap==0,"no refunded action for disabled runner")

static func _anchor(t):
	var b = _arena(1,[0,0,0])
	var u = b.s.units[1]
	var foe = b.s.units[4]
	t.verify(u.max_hp==19,"reinforced hull")
	foe.pos = Board.at(5,4)
	t.verify(b.pulse_stats(u,foe).damage==4 and b.pulse_stats(u,foe,-1,true).damage==6,"horizon only on reaction")
	u.aim = 150
	foe.hp = 20
	t.verify(b.act(1,"watch",-1) and u.watch==2 and u.ap==0,"two reaction charges")
	b._move(foe,[Board.at(5,5),Board.at(5,6),Board.at(4,6)],false)
	t.verify(u.watch==0 and foe.hp==8,"both reactions spent, third step safe")
	b = _arena(1,[1,1,1])
	u = b.s.units[1]
	b.s.units[0].pos = Board.at(9,7)
	b.s.units[2].pos = Board.at(9,8)
	t.verify(u.shield==2 and b.act(1,"skill",-1),"standing barrier active")
	t.verify(u.shield==5 and b.s.units[0].shield==5 and b.s.units[2].shield==0,"widened dome and layered strength")
	b._begin_round()
	t.verify(u.shield==2 and b.s.units[0].shield==0,"passive barrier restored alone")

static func _weaver(t):
	var b = _arena(2,[0,0,0])
	var u = b.s.units[2]
	var ally = b.s.units[1]
	var near = b.s.units[0]
	var down = b.s.units[3]
	ally.pos = Board.at(7,7)
	near.pos = Board.at(8,7)
	down.pos = Board.at(7,8)
	ally.hp = 1
	near.hp -= 1
	down.hp = 0
	var p = b.forecast(2,"skill",ally.pos)
	t.verify(p.legal and p.restored==8 and p.secondary==1 and not p.added,"capped secondary repair forecast")
	t.verify(b.act(2,"skill",ally.pos) and ally.hp==9 and near.hp==near.max_hp and down.hp==0,"deep repair chains only on live allies")
	t.verify(u.cool==1 and not b.act(2,"skill",ally.pos),"short cycle once per turn")
	b._begin_round()
	t.verify(u.cool==0 and not b.preview(2,"skill",down.pos).legal,"no revive without emergency start")
	b.s.cells[Board.at(6,7)].kind = "wall"
	b.s.cells[Board.at(7,7)].kind = "wall"
	ally.pos = Board.at(9,7)
	near.pos = Board.at(10,7)
	t.verify(not b.preview(2,"skill",ally.pos).legal,"standard repair needs line of sight")
	b = _arena(2,[1,1,1])
	u = b.s.units[2]
	ally = b.s.units[1]
	ally.hp = 0
	ally.ap = 0
	ally.pos = Board.at(14,7)
	b.s.cells[Board.at(8,7)].kind = "wall"
	t.verify(not b.preview(2,"skill",ally.pos).legal,"remote repair capped at eight")
	ally.pos = Board.at(13,7)
	p = b.forecast(2,"skill",ally.pos)
	t.verify(p.legal and p.revive and p.restored==5 and p.added==3,"revive and seal through obstruction")
	t.verify(b.act(2,"skill",ally.pos) and ally.hp==5 and ally.ap==0 and ally.shield==3 and u.rescue==0,"revived without fresh actions")
	b._begin_round()
	t.verify(ally.ap==2 and ally.shield==0,"revived operator rejoins next round")
	b._begin_round()
	b._damage(b.s.units[4],ally,5)
	t.verify(ally.hp==0 and not b.preview(2,"skill",ally.pos).legal,"one revival per operation")

static func _shaper(t):
	var b = _arena(3,[0,0,0])
	var u = b.s.units[3]
	var foe = b.s.units[4]
	var other = b.s.units[5]
	foe.pos = Board.at(9,7)
	other.pos = Board.at(9,5)
	other.echo = u.pos
	var p = b.forecast(3,"skill",foe.pos)
	t.verify(u.charges==3 and p.tagged==2 and p.interrupted==1,"extra sphere and spreading tag forecast")
	t.verify(b.act(3,"skill",foe.pos) and foe.mark==2 and other.mark==2 and b.echo_sources().is_empty(),"sustained tag stops secondary echo")
	b._begin_round()
	t.verify(foe.mark==1 and other.mark==1,"second tagged round")
	b._begin_round()
	t.verify(not foe.mark and not other.mark,"tag expires")
	b = _arena(3,[1,1,1])
	u = b.s.units[3]
	foe = b.s.units[4]
	foe.pos = Board.at(6,7)
	foe.mark = 2
	foe.hp = 9
	t.verify(b.act(3,"skill",foe.pos) and foe.mark==2,"weaker second tag never shortens first")
	t.verify(b.pulse_stats(u,foe).damage==6 and b.pulse_stats(b.s.units[2],foe).damage==4,"focus bonus belongs to its owner")
	p = b.forecast(3,"charge",foe.pos)
	t.verify(p.safe and not p.friendly and p.damage==6 and p.cells.size()==9,"controlled resonance forecast")
	t.verify(b.act(3,"charge",foe.pos) and u.hp==u.max_hp and foe.hp==3 and u.charges==1,"polarity protects squad, bonus applies to machine")
