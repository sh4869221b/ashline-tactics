extends SceneTree

const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Board = preload("res://core/board.gd")
const Layout = preload("res://view/port.gd")
const Data = preload("res://core/catalog.gd")
var checks = 0
var failures = 0

func _initialize():
	layouts()
	breach()
	roles()
	var manual = preload("res://view/field_guide.gd").new()
	manual.keyboard(KEY_2)
	for i in 5:
		var value = manual.diagram.preview
		verify(value.legal==(i!=2),"manual line of sight case "+str(i))
		verify(value.chance==[51,33,33,73,73][i],"manual faithfully reports changes in cover")
		manual.keyboard(KEY_E)
	verify(manual.example==0 and manual.page==1,"manual navigation wraps")
	preload("res://tests/perks_test.gd").run(self)
	preload("res://tests/target_test.gd").run(self)
	results()
	preload("res://tests/rig_test.gd").run(self)
	preload("res://tests/weather_test.gd").run(self)
	preload("res://tests/audio_test.gd").run(self)
	preload("res://tests/opposition_test.gd").run(self)
	preload("res://tests/echo_test.gd").run(self)
	preload("res://tests/steps_test.gd").run(self)
	preload("res://tests/travel_test.gd").run(self)
	preload("res://tests/playback_test.gd").run(self)
	preload("res://tests/beacon_test.gd").run(self)
	preload("res://tests/sight.gd").run(self)
	preload("res://tests/progress.gd").run(self)
	preload("res://tests/archive_test.gd").run(self)
	preload("res://tests/arrival_test.gd").run(self)
	preload("res://tests/fracture_test.gd").run(self)
	preload("res://tests/navigation_test.gd").run(self)
	preload("res://tests/settings_test.gd").run(self)
	finish()

func verify(ok, title):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",title)

func finish():
	if failures > 0:
		printerr("%d / %d checks failed" % [failures, checks])
	else:
		print("ASHLINE_TESTS_OK %d" % checks)
	quit(1 if failures else 0)

func layouts():
	for index in Data.OPS.size():
		var c = Campaign.create()
		c.stage = index
		var b = Mission.new().start(c)
		var s = b.s
		verify(s.cells.size() == Board.SIZE,"terrain size")
		var signature = Layout.signature(s)
		var alternate = s.duplicate(true)
		for cell in alternate.cells:
			if Board.strength(cell)>0:
				cell.kind = "rubble"
		verify(signature == Layout.signature(alternate),"destruction leaves the underlying deck")
		alternate.cells[0].level += 1
		verify(signature != Layout.signature(alternate),"elevation invalidates the landscape")
		alternate.cells[0].level -= 1
		alternate.cells[0].kind = "pool"
		verify(signature != Layout.signature(alternate),"waterline invalidates the landscape")
		var seen = []
		var r = Board.reach(s.cells,[],s.units[0].pos,200)
		for u in s.units:
			verify(u.pos not in seen,"unique deployment")
			seen.append(u.pos)
			verify(r.cost.has(u.pos), "deployment reachable stage %d unit %d" % [index,u.id])
		for k in s.sites:
			verify(r.cost.has(k),"objective reachable %d" % index)
		var counter = 0
		while s.result.is_empty() and counter < 300:
			if s.phase == 0:
				b.end_turn()
			else:
				b.enemy_step()
			counter += 1
		verify(s.result == "loss","idle squad loses %d" % index)
		verify(Campaign.resolve(c,s).is_empty(),"no XP on failure")

func breach():
	var b = Mission.new().start(Campaign.create())
	var s = b.s
	for cell in s.cells:
		cell.level = 0
		cell.kind = "floor"
	var u = s.units[3]
	var foe = s.units[4]
	u.pos = Board.at(8,10)
	foe.pos = Board.at(8,5)
	var wall = Board.at(8,6)
	for x in range(5,12):
		s.cells[Board.at(x,6)].kind = "wall"
	verify(Board.cover(s.cells,foe.pos,u.pos) == 2, "full cover")
	verify(Board.cover(s.cells,foe.pos,Board.at(3,5)) == 0, "flank")
	verify(not b.preview(u.id,"pulse",foe.pos).legal, "solid wall blocks ray")
	verify(not b.routes(u.id).cost.has(wall), "no path through wall")
	var info = b.preview(u.id,"charge",wall)
	verify(info.legal and info.breaks == 3,"accurate destructible forecast")
	verify(b.act(u.id,"charge",wall), "charge fires")
	verify(s.cells[wall].kind == "rubble" and s.cells[wall+2].kind == "wall","local damage")
	verify(Board.cover(s.cells,foe.pos,u.pos) == 0,"cover removed")
	verify(b.routes(u.id).cost.has(wall),"new route opened")
	verify(b.preview(u.id,"pulse",foe.pos).legal,"line opened")
	verify(not b.act(u.id,"move",foe.pos),"cannot overlap")
	s.cells[wall].kind = "case"
	var half = b.preview(u.id,"pulse",foe.pos)
	verify(half.legal and half.cover == 1,"half cover")
	s.cells[u.pos].level = 1
	var high = b.preview(u.id,"pulse",foe.pos)
	verify(high.chance > half.chance,"height advantage")

func roles():
	var b = Mission.new().start(Campaign.create())
	var s = b.s
	verify(b.act(0,"skill",Board.at(5,11)) and s.units[0].ap == 2,"free slip")
	verify(not b.act(0,"skill",Board.at(5,12)),"cooldown")
	verify(b.act(1,"skill",-1) and s.units[2].shield == 3,"protect")
	s.units[1].hp -= 5
	verify(b.act(2,"skill",s.units[1].pos) and s.units[1].hp == s.units[1].max_hp,"repair")
	s.units[4].pos = Board.at(10,11)
	verify(b.act(3,"skill",s.units[4].pos) and s.units[4].mark == 1,"resonance")
	verify(b.act(0,"watch",-1) and s.units[0].ap == 0,"watch consumes AP")
	verify(b.act(1,"brace",-1) and s.units[1].brace,"brace")
	verify(s.units[3].charges == 2,"class loadout")
	verify(not b.act(0,"move",Board.at(4,11)),"AP gate")
	verify(b.end_turn() and not b.end_turn(),"turn transition")
	verify(not b.act(2,"brace",-1),"no play during enemy turn")
	while s.phase == 1 and s.result.is_empty():
		b.enemy_step()
	verify(s.round == 2 and s.units[1].shield == 0 and s.units[4].mark == 0,"status expiry")

func results():
	var c = Campaign.create()
	verify(Campaign.switch_member(c,0,4),"reserve")
	var b = Mission.new().start(c)
	verify(b.s.units[0].name == Data.NAMES[4],"deployment follows squad")
	for foe in b.living(1):
		foe.hp = 0
	b._evaluate()
	verify(b.s.result == "win","clear")
	var gains = Campaign.resolve(c,b.s)
	verify(gains[4] >= 70 and c.stage == 1,"XP and next mission")
	verify(Campaign.resolve(c,b.s).is_empty(),"no double settlement")
	verify(Campaign.promote(c,4,1),"choose branch")
	verify(not Campaign.promote(c,4,0),"cannot double promote")
	verify(Mission.new().start(c).s.units[0].perks == [1],"perks deployed")
