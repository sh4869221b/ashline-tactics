extends SceneTree

# Optional long playtest. Each of the 70 possible rosters plays the full
# campaign in order, stopping on defeat. No scenario jumps or RNG peeking.
# Vary seating and promotion paths on the next pass. Check every position
# and load a JSON copy mid-mission. A loss is a balance sample, while an
# invalid command, state, or save is an error.
# XOR each rank with a separate bit. The first two passes reproduce the
# alternating choices used by earlier tests. Eight passes cover all eight
# rank paths for a fixed seat, even when the seating order changes.
const BRANCH_MASKS = [0,7,2,5,4,3,1,6]
const Campaign = preload("res://core/campaign.gd")
const Mission = preload("res://core/battle.gd")
const Pilot = preload("res://tests/pilot.gd")
const Data = preload("res://core/catalog.gd")
const Book = preload("res://core/archive.gd")

var archive = Book.new("user://matrix-unused")
var error = ""
var checked = 0
var reloads = 0

func _ready_groups():
	var groups = []
	for a in 5:
		for b in range(a+1,6):
			for c in range(b+1,7):
				for d in range(c+1,8):
					groups.append([a,b,c,d])
	return groups

func _position(c,b,midpoint):
	var state = {"campaign":c,"battle":b.s}
	if not archive.valid(state):
		error = "rejected live state after "+str(b.s.commands.back() if b.s.commands.size() else "setup")
		return false
	checked += 1
	if midpoint:
		var text = JSON.stringify(state)
		var envelope = {"format":Book.FORMAT,"body":text,"sha256":text.sha256_text()}
		var copy = archive._decode(JSON.stringify(envelope))
		if copy!=state:
			error = "JSON reload mismatch"
			return false
		b.restore(copy.battle)
		reloads += 1
	return true

func _operation(c):
	var b = Mission.new().start(c)
	var reloaded = false
	var count = 0
	while b.s.result=="":
		count += 1
		var midpoint = not reloaded and (b.s.phase==1 or count>4)
		if count>500:
			error = "operation did not terminate"
			return b
		if not _position(c,b,midpoint):
			return b
		reloaded = reloaded or midpoint
		if b.s.phase == 1:
			if not b.enemy_step():
				error = "opposition stalled"
				return b
		else:
			var command = Pilot.choose(b)
			var accepted = b.end_turn() if command[1]=="end" else b.act(command[0],command[1],command[2])
			if not accepted:
				error = "unavailable command "+str(command)
				return b
	_position(c,b,not reloaded)
	return b

func _team(group,index,level,pass_id):
	var seed_value = 47033+index*1319+pass_id*21701
	var c = Campaign.create(seed_value,level)
	for i in 4:
		var id = group[(i+pass_id+index)%4]
		if not Campaign.switch_member(c,i,id):
			error = "could not select roster"
			return
	var record = {"level":level,"seed":seed_value,"crew":c.squad.duplicate(),"stages":[]}
	for stage in Data.OPS.size():
		if c.stage!=stage:
			error = "incorrect progression"
			return
		var b = _operation(c)
		if error:
			printerr("level ",level," seed ",seed_value," team ",c.squad," stage ",stage+1," turn ",b.s.round)
			return
		var fields = {"won":b.s.result=="win","turns":b.s.round,"alive":b.living(0).size(),
			"changes":b.s.destroyed,"actions":b.s.commands.size(),"progress":b.s.progress}
		record.stages.append(fields)
		if not fields.won:
			record.loss = "time" if b.living(0).size() else "squad"
			break
		if Campaign.resolve(c,b.s).size()!=c.roster.size():
			error = "invalid settlement"
			return
		for m in c.roster:
			if Data.ready_for_promotion(m):
				var flip = (BRANCH_MASKS[pass_id%8] >> m.perks.size()) & 1
				var choice = (flip+index+m.id+m.perks.size())%2
				if not Campaign.promote(c,m.id,choice):
					error = "unable to promote"
					return
		if not archive.valid({"campaign":c,"battle":{}}):
			error = "invalid base record"
			return
	if c.completed == record.has("loss"):
		error = "completion mismatch"
		return
	record.paths = c.squad.map(func(id): return c.roster[id].perks)
	print("CREW ",JSON.stringify(record))

func _initialize():
	var args = OS.get_cmdline_user_args()
	var passes = int(args[0]) if args.size() else 1
	var groups = _ready_groups()
	if groups.size()!=70 or passes<1:
		quit(2)
		return
	for pass_id in passes:
		for level in 3:
			for i in groups.size():
				_team(groups[i],i,level,pass_id)
				if error:
					printerr(error)
					quit(1)
					return
	print("ASHLINE_MATRIX_OK ",passes*groups.size()*3," campaigns ",checked," positions ",reloads," reloads")
	quit()
