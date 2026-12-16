extends RefCounted

const Campaign = preload("res://core/campaign.gd")
const Battle = preload("res://core/battle.gd")
const Book = preload("res://core/archive.gd")
const Board = preload("res://core/board.gd")

static func _pack(data):
	var text = JSON.stringify(data)
	return JSON.stringify({"format":Book.FORMAT,"body":text,"sha256":text.sha256_text()})

static func run(test):
	var c = Campaign.create()
	c.stage = 5
	var b = Battle.new().start(c)
	var base = "user://test-invalid-"+str(OS.get_process_id())
	var store = Book.new(base)
	var state = {"campaign":c,"battle":b.s}
	test.verify(not store.present() and store.save(c,b.s) and store.present(),"distinguish unused record")
	var original = FileAccess.get_file_as_string(base+".json")
	var cases = [
		[["campaign","roster",0,"xp"],0.5],
		[["campaign","roster",7,"name"],null],
		[["campaign","roster",3,"perks"],[1,1,2]],
		[["campaign","record"],[{"stage":3}]],
		[["campaign","completed"],1],
		[["campaign","squad"],[0,1,1,2]],
		[["battle","difficulty"],2],
		[["battle","cells",3,"axis"],"east"],
		[["battle","cells",0,"inside"],[]],
		[["battle","cells",0,"kind"],"missing"],
		[["battle","cells",1,"join_end"],{}],
		[["battle","units",1,"pos"],b.s.units[0].pos],
		[["battle","units",4,"role"],1],
		[["battle","units",5,"hp"],-1],
		[["battle","units",4,"echo"],Board.SIZE],
		[["battle","units",1,"echo"],4],
		[["battle","units",2,"perks"],[0]],
		[["battle","units",3,"ap"],true],
		[["battle","sites"],[0,-1]],
		[["battle","done"],[0,0]],
		[["battle","feed"],[true]],
		[["battle","commands"],[[5,"move",0]]],
		[["battle","carrier"],8],
		[["battle","cursor"],100],
		[["battle","round"],0],
		[["battle","mode"],"carry"]
	]
	for entry in cases:
		var data = state.duplicate(true)
		var node = data
		var keys = entry[0]
		for i in keys.size()-1:
			node = node[keys[i]]
		node[keys[-1]] = entry[1]
		var rejected = store._decode(_pack(data)).is_empty()
		test.verify(rejected and not store.save(data.campaign,data.battle),"reject misplaced value "+str(keys))
	test.verify(original==FileAccess.get_file_as_string(base+".json"),"validation failures never replace a working save")
	var future = state.duplicate(true)
	future.campaign["optional_note"] = "new"
	test.verify(store._decode(_pack(future)) == future,"additive fields survive")
	var corrupt = FileAccess.open(base+".json",FileAccess.WRITE)
	corrupt.store_string(_pack({"campaign":null,"battle":{}}))
	corrupt.close()
	test.verify(store.read_save().is_empty() and store.present() and store.notice!="","do not mistake an unreadable record for empty")
	var candidate = FileAccess.open(base+".new",FileAccess.WRITE)
	candidate.store_string(original)
	candidate.close()
	test.verify(store.read_save()==state and store.notice!="","last fully written candidate is recoverable")
	var fresh = Campaign.create(105)
	test.verify(store.save(fresh) and store._read(base+".bak")==state,"preserve the recovered candidate as backup")
	test.verify(store.read_save().campaign==fresh and store.notice.is_empty(),"new primary after recovery")
	for ext in [".json",".bak",".new"]:
		if FileAccess.file_exists(base+ext):
			DirAccess.remove_absolute(base+ext)
