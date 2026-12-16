extends RefCounted

# A checked, human-readable local save. No executable objects are deserialized.
const Data = preload("res://core/catalog.gd")
const Board = preload("res://core/board.gd")
const FORMAT = 1
var base = "user://campaign"
var notice = ""

func _init(path = "user://campaign"):
	base = path

func _integers(value):
	if value is float and is_finite(value) and absf(value)<9007199254740992.0 and floorf(value)==value:
		return int(value)
	if value is Dictionary:
		for key in value:
			value[key] = _integers(value[key])
	if value is Array:
		for k in value.size():
			value[k] = _integers(value[k])
	return value

func _decode(text):
	var parser = JSON.new()
	if parser.parse(text) != OK or not (parser.data is Dictionary):
		return {}
	var packed = parser.data
	if packed.get("format",0) != FORMAT or not (packed.get("body") is String):
		return {}
	if packed.body.sha256_text() != packed.get("sha256",""):
		return {}
	var content = JSON.new()
	if content.parse(packed.body) != OK or not (content.data is Dictionary):
		return {}
	var data = _integers(content.data)
	if not valid(data):
		return {}
	return data

# Reject incomplete structures before the renderer, controls or simulation
# see them, even if an interrupted migration produced a matching checksum.
# Unknown optional keys are preserved on a round trip.
func _integers_in(d,keys,minimum=0):
	for key in keys:
		var value = d.get(key)
		if not (value is int) or value<minimum:
			return false
	return true

func _squad(ids,count):
	if not (ids is Array) or ids.size()!=4:
		return false
	for i in ids:
		if not (i is int) or i<0 or i>=count or ids.count(i)!=1:
			return false
	return true

func _perks(items):
	if not (items is Array) or items.size()>Data.XP.size():
		return false
	for item in items:
		if not (item is int) or item not in [0,1]:
			return false
	return true

func _campaign_ok(c):
	if not (c is Dictionary) or not _integers_in(c,["version","seed","stage","sorties","difficulty","contracts"]):
		return false
	if c.version!=FORMAT or c.stage>=Data.OPS.size() or c.difficulty>2 or not (c.get("completed") is bool):
		return false
	var n = Data.NAMES.size()
	if not _squad(c.get("squad"),n) or not (c.get("roster") is Array) or c.roster.size()!=n:
		return false
	for i in n:
		var m = c.roster[i]
		if not (m is Dictionary) or not _integers_in(m,["id","role","xp","missions","kills","recover"]):
			return false
		if m.id!=i or m.role!=i%Data.ROLES.size() or m.recover>1 or not (m.get("name") is String):
			return false
		if not _perks(m.get("perks")):
			return false
	if not (c.get("record") is Array):
		return false
	for entry in c.record:
		if not (entry is Dictionary) or not _integers_in(entry,["stage","round"]):
			return false
		if entry.stage>=Data.OPS.size() or entry.round<1 or not _squad(entry.get("squad"),n):
			return false
		if not (entry.get("reward") is Array) or entry.reward.size()!=n:
			return false
		for gain in entry.reward:
			if not (gain is int) or gain<0:
				return false
	return true

func _units_ok(b,c):
	if b.units.size()<5 or b.cursor<4 or b.cursor>b.units.size():
		return false
	var occupied = {}
	for i in b.units.size():
		var u = b.units[i]
		if not (u is Dictionary) or not _integers_in(u,["id","pos","hp","max_hp","ap","role","team","shield","cool",
				"charges","mark","evade","watch","aim","power","pace","range","kills","work","rescue"]):
			return false
		if u.id!=i or u.pos>=Board.SIZE or u.team!=int(i>=4) or not (u.get("member") is int):
			return false
		if u.max_hp<1 or u.hp>u.max_hp or u.ap>2 or u.pace<1 or u.range<1:
			return false
		if not (u.get("brace") is bool) or not (u.get("chain") is bool) or not (u.get("name") is String):
			return false
		if not _perks(u.get("perks")) or not Board.walkable(b.cells[u.pos]):
			return false
		if u.hp>0:
			if occupied.has(u.pos):
				return false
			occupied[u.pos] = true
		if i<4:
			if u.member!=c.squad[i] or u.role!=c.roster[u.member].role or u.perks!=c.roster[u.member].perks:
				return false
		elif u.role>=Data.FOES.size() or u.member!=-1:
			return false
		if u.has("echo") and (u.team!=1 or u.role<2 or not (u.echo is int) or u.echo<0 or u.echo>=Board.SIZE):
			return false
	return b.mode!="final" or b.units[4].role==3

func _indices(items,limit):
	var seen = {}
	for k in items:
		if not (k is int) or k<0 or k>=limit or seen.has(k):
			return false
		seen[k] = true
	return true

func _goals_ok(b):
	var sizes = {"clear":0,"link":2,"hold":1,"carry":1,"relay":3,"final":2}
	if b.sites.size()!=sizes[b.mode] or not _indices(b.sites,Board.SIZE) or not _indices(b.done,b.sites.size()):
		return false
	if not _indices(b.return_zone,Board.SIZE) or not (b.get("carrier") is int):
		return false
	for k in b.sites+b.return_zone:
		if not Board.walkable(b.cells[k]):
			return false
	if b.mode=="carry":
		if b.return_zone.is_empty() or b.carrier< -1 or b.carrier>=4 or not b.done.is_empty():
			return false
		return b.progress==int(b.carrier>=0) and (b.carrier<0 or b.units[b.carrier].hp>0)
	if b.carrier!=-1:
		return false
	if b.mode=="hold":
		return b.progress<=3
	if b.mode=="relay" and b.done!=range(b.done.size()):
		return false
	return b.progress==b.done.size()

func _records_ok(b):
	for line in b.feed:
		if not (line is String):
			return false
	for command in b.commands:
		if not (command is Array) or command.size()!=3 or not (command[0] is int) or not (command[2] is int):
			return false
		if command[1]=="end":
			if command[0]!=-1 or command[2]!=-1:
				return false
		elif command[0]<0 or command[0]>=4 or command[2]< -1 or command[2]>=Board.SIZE:
			return false
		elif command[1] not in ["move","pulse","charge","skill","watch","brace","interact"]:
			return false
	return true

func valid(data):
	if not (data is Dictionary):
		return false
	var c = data.get("campaign")
	var b = data.get("battle")
	if not _campaign_ok(c) or not (b is Dictionary):
		return false
	if b.is_empty():
		return true
	if not _integers_in(b,["stage","sortie","seed","progress","difficulty","phase","cursor","limit","round","destroyed"]):
		return false
	if b.stage!=c.stage or b.sortie!=c.sorties or b.difficulty!=c.difficulty or b.get("mode")!=Data.OPS[c.stage].mode:
		return false
	if b.phase>1 or b.limit<1 or b.round<1 or b.round>b.limit+1:
		return false
	if b.get("result") not in ["","win","loss"] or not (b.get("reason") is String) or not (b.get("settled") is bool):
		return false
	for key in ["units","cells","sites","done","return_zone","commands","feed"]:
		if not (b.get(key) is Array):
			return false
	if b.cells.size()!=Board.SIZE:
		return false
	for cell in b.cells:
		if not (cell is Dictionary) or not _integers_in(cell,["axis","level"]):
			return false
		if not (cell.get("inside") is bool) or not (cell.get("kind") is String) or not Board.NAMES.has(cell.kind):
			return false
		if cell.has("former") and (cell.kind!="rubble" or cell.former not in Board.BLOCKS+Board.SHORT):
			return false
		if cell.level>2 or cell.axis>3 or cell.get("join_end",0) not in [-1,0,1]:
			return false
	return _units_ok(b,c) and _goals_ok(b) and _records_ok(b)

func present():
	for suffix in [".json",".new",".bak"]:
		if FileAccess.file_exists(base+suffix):
			return true
	return false

func _read(path):
	if not FileAccess.file_exists(path):
		return {}
	var file = FileAccess.open(path,FileAccess.READ)
	if file == null:
		return {}
	if file.get_length() > 8388608:
		file.close()
		return {}
	var text = file.get_as_text()
	file.close()
	return _decode(text)

func read_save():
	notice = ""
	var primary = _read(base+".json")
	if not primary.is_empty():
		return primary
	for suffix in [".new",".bak"]:
		var recovered = _read(base+suffix)
		if not recovered.is_empty():
			notice = "予備データから復旧しました"
			return recovered
	if present():
		notice = "保存データを読み込めません。新規開始する前にファイルを確認してください。"
	return {}

func save(campaign,battle = {}):
	notice = "保存できません。空き容量と書き込み権限を確認してください"
	var state = {"campaign":campaign,"battle":battle}
	if not valid(state):
		notice = "整合性エラーのため、以前の保存データを維持しました"
		return false
	var body = JSON.stringify(state)
	var packed = JSON.stringify({"format":FORMAT,"body":body,"sha256":body.sha256_text()})
	var tmp = base+".new"
	var main = base+".json"
	var backup = base+".bak"
	# A crash may have left only a verified .new. Never truncate the
	# record that read_save() recovered while trying to save it again.
	if FileAccess.file_exists(tmp) and _read(main).is_empty() and not _read(tmp).is_empty():
		if DirAccess.rename_absolute(tmp,backup) != OK:
			return false
	var file = FileAccess.open(tmp,FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(packed)
	file.flush()
	var ok = file.get_error() == OK
	file.close()
	if not ok or _read(tmp).is_empty():
		return false
	if not _read(main).is_empty() and DirAccess.rename_absolute(main,backup) != OK:
		return false
	if DirAccess.rename_absolute(tmp,main) != OK:
		return false
	notice = ""
	return true
