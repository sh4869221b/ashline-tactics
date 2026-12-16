extends RefCounted

const Book = preload("res://core/archive.gd")
const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Board = preload("res://core/board.gd")

static func run(test):
	var c = Campaign.create(55889)
	var store = Book.new("user://test-ashline-" + str(OS.get_process_id()))
	Campaign.switch_member(c,1,5)
	c.roster[5].xp = 191
	Campaign.promote(c,5,1)
	Campaign.promote(c,5,0)
	var b = Mission.new().start(c)
	b.act(3,"charge",Board.at(9,7))
	test.verify(store.save(c,b.s),"write battle state")
	var reload = Book.new(store.base).read_save()
	test.verify(reload.campaign == c and reload.battle == b.s,"exact save round-trip")
	var next = Mission.new().restore(reload.battle)
	for copy in [b,next]:
		copy.end_turn()
		while copy.s.phase == 1 and not copy.s.result:
			copy.enemy_step()
	test.verify(b.s == next.s,"same AI and dice after restarts")
	test.verify(store.save(c,b.s),"rotate save")
	var broken = FileAccess.open(store.base+".json",FileAccess.WRITE)
	broken.store_string("truncated")
	broken.close()
	var backup = store.read_save()
	test.verify(not backup.is_empty() and backup.battle.round == 1 and store.notice != "", "backup after truncated save")
	test.verify(store.save(c,b.s),"recover from corrupt primary")
	var bad = c.duplicate(true)
	bad.squad[0] = bad.squad[1]
	test.verify(not store.save(bad),"reject invalid saves")
	test.verify(store.read_save().campaign.squad == c.squad,"intact after failed write")
	for ext in [".json",".bak",".new"]:
		if FileAccess.file_exists(store.base + ext):
			DirAccess.remove_absolute(store.base + ext)

	for stage in range(1,6):
		c.stage = stage
		b = Mission.new().start(c)
		var s = b.s
		if s.mode == "hold":
			s.units[0].pos = s.sites[0]
			for i in 3:
				b._begin_round()
		else:
			if s.mode == "relay":
				s.units[0].pos = s.sites[2]
				test.verify(not b.act(0,"interact",-1),"relay enforces sequence")
			if s.mode == "final":
				b._damage(s.units[0],s.units[4],99)
				test.verify(s.units[4].hp == s.units[4].max_hp,"core locked")
			for i in s.sites.size():
				s.units[i].pos = s.sites[i]
				test.verify(b.act(i,"interact",-1),"interact objective")
			if s.mode == "carry":
				b._damage(s.units[4],s.units[0],99)
				test.verify(s.carrier == -1 and s.sites[0] == s.units[0].pos,"carrier drops capsule")
				s.units[1].pos = s.sites[0]
				test.verify(b.act(1,"interact",-1) and s.carrier == 1,"recover dropped capsule")
				s.units[1].pos = s.return_zone[0]
				b._evaluate()
			if s.mode == "final":
				b._damage(s.units[1],s.units[4],99)
				b._evaluate()
		test.verify(b.s.result == "win","objective win stage %d" % stage)
		test.verify(Campaign.resolve(c,b.s).size() == 8,"resolve stage %d" % stage)
	test.verify(c.completed,"campaign credits reached")
