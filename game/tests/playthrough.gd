extends SceneTree

const Campaign = preload("res://core/campaign.gd")
const Mission = preload("res://core/battle.gd")
const Pilot = preload("res://tests/pilot.gd")
const Data = preload("res://core/catalog.gd")
const Book = preload("res://core/archive.gd")

func _initialize():
	var args = OS.get_cmdline_user_args()
	var seed_value = int(args[0]) if args.size() else 9137
	var setting = int(args[1]) if args.size()>1 else 1
	var c = Campaign.create(seed_value,setting)
	var book = Book.new("user://test-traversal-" + str(OS.get_process_id()))
	var wins = 0
	var commands = 0
	for stage in Data.OPS.size():
		if c.stage != stage:
			print("Prior mission failed. Continuing in isolated scenario.")
			c.stage = stage
		var b = Mission.new().start(c)
		var win = Pilot.play(b)
		print("stage=%d %s round=%d commands=%d standing=%d wrecked=%d progress=%d" % [stage+1,b.s.result,b.s.round,b.s.commands.size(),b.living(0).size(),b.s.destroyed,b.s.progress])
		commands += b.s.commands.size()
		if win:
			wins += 1
			Campaign.resolve(c,b.s)
			for m in c.roster:
				if Data.ready_for_promotion(m):
					Campaign.promote(c,m.id,(m.role + m.perks.size()) % 2)
			if not book.save(c):
				printerr(book.notice)
				quit(2)
				return
			c = Book.new(book.base).read_save().campaign
	for ext in [".json",".bak",".new"]:
		if FileAccess.file_exists(book.base + ext):
			DirAccess.remove_absolute(book.base + ext)
	print("WINS %d/%d commands=%d ranks=%s" % [wins,Data.OPS.size(),commands,str(c.roster.slice(0,4).map(func(x):return x.perks.size()))])
	if wins == Data.OPS.size() and c.completed:
		print("ASHLINE_CAMPAIGN_OK")
		quit()
	else:
		quit(1)
