extends RefCounted

const Board = preload("res://core/board.gd")
const Battle = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Book = preload("res://core/archive.gd")

static func _stage():
	var c = Campaign.create()
	c.stage = 2
	var b = Battle.new().start(c)
	for cell in b.s.cells:
		cell.kind = "floor"
		cell.level = 0
	for u in b.living(1):
		if u.role == 2:
			u.pos = Board.at(7,4)
		else:
			u.hp = 0
	b.s.units[0].pos = Board.at(7,9)
	b.s.units[1].pos = Board.at(8,9)
	b.s.units[2].pos = Board.at(7,10)
	b.s.units[3].pos = Board.at(4,8)
	return b

static func run(test):
	var b = _stage()
	var source = b.living(1)[0]
	var unit = b.s.units[0]
	var k = unit.pos
	b._prepare_echo(source,k)
	test.verify(source.echo == k and b.echo_sources().size()==1,"stationary field")
	test.verify(b.echo_loss(unit,k)==3 and b.echo_loss(unit,Board.at(6,10))==0,"cross shape and safe diagonal")
	test.verify(b.forecast(0,"move",Board.at(6,9)).exposure.loss==3,"destination loss forecast")
	test.verify(b._echo_target(source,k)==k,"prefer the best threatened group")
	var old_hp = unit.hp
	var other = b.s.units[1]
	other.shield = 2
	test.verify(b.echo_loss(other,other.pos)==1,"shield reduces predicted harm")
	var tile = b.s.cells[Board.at(7,8)]
	tile.kind = "case"
	test.verify(b.echo_loss(unit,k)==1,"half cover weakens echo")
	tile.kind = "wall"
	test.verify(b.echo_loss(unit,k)==0,"full cover cancels echo")
	var isolated = _stage()
	for i in [1,2,3]:
		isolated.s.units[i].hp = 0
	isolated.s.cells[Board.at(7,8)].kind = "wall"
	test.verify(isolated._echo_target(isolated.living(1)[0],k)==-1,"skip useless telegraph against full cover")
	tile.kind = "floor"
	test.verify(b.preview(0,"brace",k).echo_blocked==3,"preview before committing defense")
	test.verify(b.act(0,"brace",k) and b.echo_loss(unit,k)==0,"defense cancels echo")
	b._enemy_action(source)
	test.verify(unit.hp==old_hp and other.hp==other.max_hp-1 and other.shield==0,"damage matches warning")
	test.verify(not source.has("echo") and b.echo_sources().is_empty(),"expended instead of a second action")

	b = _stage()
	source = b.living(1)[0]
	b._prepare_echo(source,b.s.units[0].pos)
	test.verify(b.act(3,"skill",source.pos),"tag active echo")
	test.verify(b.echo_sources().is_empty(),"marked source stops warning")
	b._enemy_action(source)
	test.verify(b.s.units[2].hp==b.s.units[2].max_hp and not source.has("echo"),"tag interrupts field")
	b._prepare_echo(source,b.s.units[0].pos)
	source.mark = 0
	b._damage(b.s.units[3],source,99)
	test.verify(b.echo_sources().is_empty(),"stopped source cannot emit")

	var c = Campaign.create(9137)
	c.stage = 5
	b = Battle.new().start(c)
	source = b.s.units[4]
	b._prepare_echo(source,b.s.units[0].pos)
	var base = "user://test-wave-"+str(OS.get_process_id())
	var book = Book.new(base)
	test.verify(book.save(c,b.s),"save in anticipation of an effect")
	var recovered = book.read_save()
	test.verify(recovered.battle.units[4].echo==source.echo,"restart with identical target")
	var loaded = Battle.new().restore(recovered.battle)
	for copy in [b,loaded]:
		copy.end_turn()
		copy.enemy_step()
	test.verify(loaded.s == b.s,"no reroll or double execution")
	for ext in [".json",".bak",".new"]:
		if FileAccess.file_exists(base+ext):
			DirAccess.remove_absolute(base+ext)
