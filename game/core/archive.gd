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
	if value is float:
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

func valid(data):
	var c = data.get("campaign")
	var b = data.get("battle")
	if not (c is Dictionary) or not (b is Dictionary):
		return false
	if not c.has_all(["version","seed","stage","sorties","roster","squad","record","difficulty","completed","contracts"]):
		return false
	if c.version != FORMAT or c.stage not in range(Data.OPS.size()) or c.difficulty not in [0,1,2]:
		return false
	if not (c.squad is Array) or not (c.roster is Array) or c.squad.size() != 4 or c.roster.size() != Data.NAMES.size():
		return false
	for slot in c.squad:
		if slot not in range(c.roster.size()) or c.squad.count(slot) != 1:
			return false
	for i in c.roster.size():
		var m = c.roster[i]
		if not (m is Dictionary) or not m.has_all(["id","role","xp","name","perks","missions","kills","recover"]):
			return false
		if m.id != i or m.role != i % 4 or not (m.perks is Array) or m.perks.size() > Data.XP.size():
			return false
		for choice in m.perks:
			if choice not in [0,1]:
				return false
	if b.is_empty():
		return true
	if not b.has_all(["stage","sortie","seed","cells","units","sites","done","return_zone","mode","progress","carrier",
			"difficulty","phase","cursor","result","reason","settled","limit","round","commands","feed","destroyed"]):
		return false
	if b.stage != c.stage or b.sortie != c.sorties or b.mode != Data.OPS[b.stage].mode or b.phase not in [0,1]:
		return false
	if not (b.cells is Array) or b.cells.size() != Board.SIZE or not (b.units is Array) or b.units.size() < 4:
		return false
	for cell in b.cells:
		if not (cell is Dictionary) or not cell.has_all(["level","kind","axis","inside"]):
			return false
		if not Board.NAMES.has(cell.kind) or cell.level not in [0,1,2]:
			return false
	for i in b.units.size():
		var u = b.units[i]
		if not (u is Dictionary) or not u.has_all(["id","pos","hp","max_hp","ap","role","team","perks","shield","cool",
				"charges","brace","mark","evade","watch","aim","power","pace","range","kills","work","name","member","chain","rescue"]):
			return false
		if u.id != i or u.pos not in range(Board.SIZE) or u.role not in range(4) or u.team != int(i >= 4):
			return false
		if u.has("echo") and (u.team!=1 or u.role<2 or u.echo not in range(Board.SIZE)):
			return false
		if i < 4 and u.member != c.squad[i]:
			return false
	return true

func _read(path):
	if not FileAccess.file_exists(path):
		return {}
	var file = FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > 8388608:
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
	if FileAccess.file_exists(base+".json") or FileAccess.file_exists(base+".bak"):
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
