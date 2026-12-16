extends RefCounted

const Data = preload("res://core/catalog.gd")

static func create(seed_value = 9137, difficulty = 1):
	var c = {"version":1, "seed":seed_value, "difficulty":difficulty, "stage":0, "sorties":0,
		"squad":[0,1,2,3], "roster":[], "record":[], "completed":false, "contracts":0}
	for i in Data.NAMES.size():
		c.roster.append({"id":i, "name":Data.NAMES[i], "role":i % 4, "xp":0, "perks":[],
			"missions":0, "kills":0, "recover":0})
	return c

static func switch_member(c, slot, id):
	if slot < 0 or slot >= c.squad.size() or id < 0 or id >= c.roster.size():
		return false
	var old = c.squad.find(id)
	if old >= 0:
		c.squad[old] = c.squad[slot]
	c.squad[slot] = id
	return true

static func promote(c, id, choice):
	if id < 0 or id >= c.roster.size() or choice not in [0,1]:
		return false
	var member = c.roster[id]
	if not Data.ready_for_promotion(member):
		return false
	member.perks.append(choice)
	return true

static func resolve(c, s):
	# A result is settled once. Failed deployments cannot be farmed for XP.
	if s.result != "win" or s.get("settled",false) or s.stage != c.stage or s.sortie != c.sorties:
		return []
	s.settled = true
	var report = []
	for member in c.roster:
		var slot = c.squad.find(member.id)
		var award = 28
		if slot >= 0:
			var unit = s.units[slot]
			award = 70 + unit.kills * 8 + unit.work * 9 + (8 if unit.hp > 0 else 0)
			member.missions += 1
			member.kills += unit.kills
			member.recover = 1 if unit.hp <= 0 else 0
		else:
			member.recover = 0
		member.xp += award
		report.append(award)
	c.record.append({"stage":c.stage,"round":s.round,"squad":c.squad.duplicate(),"reward":report})
	c.sorties += 1
	if c.completed:
		c.contracts += 1
	elif c.stage == Data.OPS.size() - 1:
		c.completed = true
	else:
		c.stage += 1
	return report
