extends RefCounted

const Data = preload("res://core/catalog.gd")
const Opposition = preload("res://core/opposition.gd")
const Board = preload("res://core/board.gd")
const FRIEND = 0
const FOE = 1
const ACTIONS = ["move","pulse","charge","skill","watch","brace","interact"]
var s = {}
var events = []
var _routes = {}

func start(c):
	var board = Board.new().generate(c.stage)
	var op = Data.OPS[c.stage]
	s = {"stage":c.stage, "sortie":c.sorties, "difficulty":c.difficulty,
		"mode":op.mode, "limit":op.limit + (3 if c.difficulty == 0 else 0),
		"round":1, "phase":FRIEND, "cursor":4, "result":"", "reason":"", "settled":false,
		"seed":maxi(1,(c.seed + 131*c.stage + c.sorties*977) % 2147483647),
		"units":[], "cells":board.cells, "sites":board.sites, "done":[], "progress":0,
		"carrier":-1, "return_zone":board.return_zone, "feed":[], "destroyed":0, "commands":[]}
	for i in c.squad.size():
		var member = c.roster[c.squad[i]]
		var spec = Data.stats(member,c.difficulty)
		var u = _make_unit(FRIEND, member.role, spec, board.spawns[i])
		u.name = member.name
		u.member = member.id
		u.perks = member.perks.duplicate()
		u.charges = spec.charges
		u.hp = spec.start_hp
		u.shield = spec.shield
	for pair in board.enemies:
		_add_enemy(pair[1],pair[0])
	_routes.clear()
	events.clear()
	_note("作戦開始　" + op.order)
	return self

func restore(state):
	s = state
	_routes.clear()
	events.clear()
	return self

func _make_unit(team, role, stats, pos):
	var unit = {"id":s.units.size(),"team":team,"role":role,"name":stats.name,"member":-1,
		"pos":pos,"hp":stats.hp,"max_hp":stats.hp,"pace":stats.pace,"range":stats.range,
		"aim":stats.aim,"power":stats.power,"perks":[],"ap":2,"kills":0,"work":0,
		"brace":false,"watch":0,"evade":0,"shield":0,"cool":0,"mark":0,"charges":0,"rescue":1,"chain":false}
	s.units.append(unit)
	return unit

func _add_enemy(role,pos):
	var u = _make_unit(FOE,role,Data.FOES[role],pos)
	u.aim += [-10,0,7][s.difficulty]
	u.hp += [-1,0,2][s.difficulty]
	u.max_hp = u.hp
	return u

func _note(message):
	s.feed.append(message)
	if s.feed.size() > 10:
		s.feed.pop_front()

func _random():
	s.seed = s.seed * 48271 % 2147483647
	return s.seed % 100

func living(team):
	return s.units.filter(func(u): return u.hp > 0 and u.team == team)

func occupant(pos,allow_down = false):
	var found = -1
	for u in s.units:
		if u.pos == pos:
			if u.hp > 0:
				return u.id
			if allow_down and u.team == FRIEND:
				found = u.id
	return found

func routes(id, action = "move"):
	var u = s.units[id]
	var budget = u.pace
	if action == "skill" and u.role == 0:
		budget = Data.slip_steps(u)
	var key = id * 100 + budget
	if not _routes.has(key):
		_routes[key] = Board.reach(s.cells,s.units,u.pos,budget)
	return _routes[key]

func pulse_stats(u, other, from = -1, reaction = false):
	if from < 0:
		from = u.pos
	var gap = Board.distance(from,other.pos)
	var high = s.cells[from].level - s.cells[other.pos].level
	var cover = Board.cover(s.cells, other.pos, from)
	var blocker = Board.trace(s.cells,from,other.pos)
	var defense = [0,22,40][cover] + (23 if other.brace else 0) + other.evade
	var bonus = 10 * signi(high) + (20 if other.mark > 0 else 0)
	var chance = u.aim - defense + bonus - int(maxf(0.0, gap-4.0)*2.0)
	if reaction:
		chance -= 7
	var damage = u.power + (1 if other.mark > 0 else 0)
	if u.team == FRIEND:
		if u.role == 0 and cover == 0 and Data.perk(u,0,1):
			damage += 1
		if u.role == 1 and reaction and Data.perk(u,0,0):
			damage += 2
		if u.role == 3 and other.mark > 0 and Data.perk(u,1,1):
			damage += 2
	var reason = ""
	if protected_core(other):
		reason = "管制核の保護膜が有効。両端末を接続"
	elif gap > u.range+0.001:
		reason = "有効範囲外　%d マスまで" % u.range
	elif blocker >= 0:
		reason = "射線なし　" + Board.NAMES[s.cells[blocker].kind]
	return {"legal":reason.is_empty(),"reason":reason,"target":other.id,"pos":other.pos,
		"chance":clampi(chance,10,100),"damage":damage,"cover":cover,"high":high,"blocker":blocker,
		"cost":1,"gap":gap,"cells":[other.pos]}

func protected_core(u):
	return s.mode == "final" and u.team == FOE and u.role == 3 and s.progress < 2

func action_name(u, action):
	match action:
		"move": return "移動"
		"pulse": return "パルス"
		"charge": return "破砕球"
		"watch": return "監視"
		"brace": return "防御"
		"skill": return Data.ROLES[u.role].skill
		"interact": return "回収" if s.mode == "carry" else "接続"
	return ""

func available(id,action):
	if s.result or s.phase != FRIEND:
		return "自軍フェーズ外"
	if id < 0 or id >= 4 or s.units[id].hp <= 0:
		return "行動可能な隊員を選択"
	var u = s.units[id]
	if action not in ACTIONS:
		return "不明な行動"
	if u.ap <= 0:
		return "行動点なし"
	if action == "skill" and u.cool > 0:
		return "再使用まで %d ターン" % u.cool
	if action == "charge" and u.charges <= 0:
		return "残数なし"
	if action == "interact" and site_near(u) < 0:
		return "操作できる端末か記録筒の隣に移動"
	return ""

func site_near(u):
	if s.mode not in ["link","relay","carry","final"] or s.carrier >= 0:
		return -1
	for i in s.sites.size():
		if i not in s.done and Board.steps(s.sites[i],u.pos) <= 1 and (s.mode != "relay" or i == s.progress):
			return i
	return -1

func _reject(reason):
	return {"legal":false,"reason":reason,"cells":[],"cost":0,"target":-1}

func preview(id, action, pos):
	var error = available(id,action)
	if error:
		return _reject(error)
	var u = s.units[id]
	var p = {"legal":true,"reason":"","pos":pos,"cost":1,"cells":[pos],"target":-1}
	if action in ["watch","brace"]:
		p.cost = u.ap
		p.pos = u.pos
		p.cells = [u.pos]
		p.echo_blocked = echo_loss(u,u.pos) if action=="brace" else 0
		return p
	if action == "interact":
		p.site = site_near(u)
		p.pos = s.sites[p.site]
		p.cells = [p.pos]
		return p
	if action == "skill" and u.role == 1:
		p.pos = u.pos
		p.cells = Board.circle(u.pos,Data.dome_range(u))
		p.shield = Data.dome_strength(u)
		return p
	if pos < 0 or pos >= Board.SIZE:
		return _reject("マスを選択")
	if action == "move" or (action == "skill" and u.role == 0):
		if pos == u.pos:
			return _reject("移動先を選択")
		if not Board.walkable(s.cells[pos]):
			return _reject(Board.NAMES[s.cells[pos].kind] + "　通行不可")
		if occupant(pos) >= 0:
			return _reject("別のユニットがいます")
		var r = routes(id, action)
		if not r.cost.has(pos):
			return _reject("移動範囲外")
		p.path = Board.path(r,pos)
		p.effort = r.cost[pos]
		p.cost = 0 if action == "skill" else 1
		return p
	if action == "charge":
		var radius = Data.charge_range(u)
		if Board.distance(u.pos,pos) > radius:
			return _reject("到達範囲外　%d マスまで" % radius)
		p.cells = Board.circle(pos,1.45)
		p.damage = Data.charge_power(u)
		p.safe = Data.charge_safe(u)
		p.friendly = false
		p.breaks = 0
		p.hits = 0
		for k in p.cells:
			if Board.strength(s.cells[k]) > 0:
				p.breaks += 1
			var other_id = occupant(k)
			if other_id >= 0:
				var other = s.units[other_id]
				if other.team == FRIEND and not p.safe:
					p.friendly = true
				if other.team == FOE and not protected_core(other):
					p.hits += 1
		if not p.breaks and not p.hits:
			p.legal = false
			p.reason = "破壊できる遮蔽か敵機を範囲内に"
		return p
	var healer = action == "skill" and u.role == 2
	p.target = occupant(pos,healer)
	if p.target < 0:
		return _reject("味方を選択" if healer else "敵機を選択")
	var other = s.units[p.target]
	if healer:
		if other.team == FOE:
			return _reject("味方を選択")
		if other.hp >= other.max_hp:
			return _reject("すでに耐久最大")
		if other.hp <= 0 and (not Data.perk(u,2,1) or u.rescue <= 0):
			return _reject("復帰には緊急起動が必要")
		var extended = Data.perk(u,0,1)
		if Board.distance(u.pos,pos) > Data.repair_range(u):
			return _reject("修復範囲外")
		if not extended and Board.trace(s.cells,u.pos,pos) >= 0:
			return _reject("射線なし")
		p.heal = Data.repair_power(u)
		p.barrier = 3 if Data.perk(u,1,1) else 0
		p.revive = other.hp <= 0
		if Data.perk(u,0,0):
			p.cells = Board.circle(pos,2)
		return p
	if other.team != FOE:
		return _reject("敵機を選択")
	if action == "pulse":
		return pulse_stats(u,other)
	if Board.distance(u.pos,pos) > u.range or Board.trace(s.cells,u.pos,pos) >= 0:
		return _reject("範囲外または射線なし")
	if Data.perk(u,2,0):
		p.cells = Board.circle(pos,2)
	return p

# Arrival information is conditional on surviving the route. It does not
# spend a point, advance the observation clock or operate a terminal.
func arrival(id,pos,cost):
	var u = s.units[id].duplicate()
	u.pos = pos
	var projection = {"kind":"","ready":false}
	if s.mode=="carry" and s.carrier==id and pos in s.return_zone:
		projection.kind = "return"
	elif s.mode=="hold" and Board.distance(pos,s.sites[0])<=2.0:
		projection.kind = "hold"
	else:
		var site = site_near(u)
		if site>=0:
			projection.site = site
			projection.kind = "collect" if s.mode=="carry" else "connect"
			projection.ready = u.ap>cost
	return projection

# Read-only UI forecasts. Use exactly the action preview, line and reaction
# rules that will be evaluated when the user confirms. No dice are consumed.
func forecast(id, action, pos):
	var p = preview(id, action, pos)
	if p.has("path"):
		p.exposure = exposure(id, pos, p.path, action == "skill")
		p.arrival = arrival(id,pos,p.cost)
	elif action == "charge" and p.has("breaks"):
		_breach_preview(p)
	elif p.has("chance"):
		var victim = s.units[p.target]
		p.harm = mini(victim.hp, maxi(0, p.damage-victim.shield))
		p.absorbed = mini(p.damage, victim.shield)
	elif p.has("heal"):
		var patient = s.units[p.target]
		p.restored = mini(p.heal,patient.max_hp-patient.hp)
		p.added = maxi(0,p.barrier-patient.shield)
		p.secondary = 0
		for ally in living(FRIEND):
			if ally.id!=patient.id and ally.pos in p.cells:
				p.secondary += mini(2,ally.max_hp-ally.hp)
	elif action=="skill" and p.legal and s.units[id].role==3:
		p.tagged = 0
		p.interrupted = 0
		for target in living(FOE):
			if target.pos in p.cells:
				p.tagged += 1
				p.interrupted += int(target.has("echo") and not target.mark)
	return p

# Only the explicit unit-targeting tools use the selector. Cache this
# ordered set in the UI until a command or a new selection changes it.
func aim_choices(id,action):
	var choices = {}
	if available(id,action): return choices
	var role = s.units[id].role
	if action!="pulse" and not (action=="skill" and role in [2,3]):
		return choices
	var tending = action=="skill" and role==2
	var ordinary = {}
	for unit in s.units:
		if (unit.team==FRIEND)!=tending: continue
		var p = forecast(id,action,unit.pos)
		if not p.legal or p.target!=unit.id: continue
		# A living unit standing over a fallen suit has priority on its cell.
		if p.get("revive",false) or p.get("interrupted",0)>0:
			choices[unit.id] = p
		else:
			ordinary[unit.id] = p
	choices.merge(ordinary)
	return choices

func exposure(id, pos, path = [], silent = false):
	var u = s.units[id].duplicate()
	var threats = []
	var reactions = []
	var available_targets = []
	var echoes = 0
	var grazes = [0,0,0]
	if not path.is_empty() and u.role == 0 and Data.perk(u,1,1):
		u.evade = 15
	for guard in living(FOE):
		var left = guard.watch
		if left and not silent:
			for cell in path:
				u.pos = cell
				var hit = pulse_stats(guard,u,-1,true)
				if hit.legal:
					reactions.append({"source":guard.id,"pos":cell,"chance":hit.chance,"damage":hit.damage})
					left -= 1
					if left <= 0:
						break
		u.pos = pos
		var incoming = pulse_stats(guard,u)
		if guard.has("echo"):
			var hit = echo_power(guard,pos,s.cells)
			if hit>0:
				grazes[incoming.cover] += 1
				echoes += hit
				threats.append({"source":guard.id,"chance":100,"cover":incoming.cover,"damage":hit,"echo":true})
		elif incoming.legal:
			grazes[incoming.cover] += 1
			threats.append({"source":guard.id,"chance":incoming.chance,"cover":incoming.cover,"damage":incoming.damage})
		var outgoing = pulse_stats(u,guard)
		if outgoing.legal:
			available_targets.append({"id":guard.id,"chance":outgoing.chance})
	return {"threats":threats,"reactions":reactions,"targets":available_targets,"cover":grazes,
		"echo":echoes,"loss":mini(u.hp,maxi(0,echoes-u.shield))}

func _breach_preview(p):
	p.broken = []
	p.casualties = []
	p.opened = 0
	p.exposed = 0
	var after = s.cells.duplicate()
	var disabled = []
	for k in p.cells:
		if Board.strength(s.cells[k]) > 0:
			p.broken.append(k)
			after[k] = after[k].duplicate()
			after[k].kind = "rubble"
		var id = occupant(k)
		if id < 0: continue
		var victim = s.units[id]
		if protected_core(victim) or (p.safe and victim.team == FRIEND): continue
		var harm = mini(victim.hp,maxi(0,p.damage-victim.shield))
		p.casualties.append({"id":id,"hp":harm,"shield":mini(victim.shield,p.damage)})
		if harm == victim.hp:
			disabled.append(id)
	if p.broken.is_empty(): return
	for ally in living(FRIEND):
		if ally.id in disabled: continue
		for foe in living(FOE):
			if foe.id in disabled: continue
			var gap = Board.distance(ally.pos,foe.pos)
			if gap > maxf(ally.range,foe.range) and not foe.has("echo"): continue
			if Board.trace(after,ally.pos,foe.pos) >= 0: continue
			var opened = Board.trace(s.cells,ally.pos,foe.pos) >= 0
			if opened and gap <= ally.range and not protected_core(foe):
				p.opened += 1
			if foe.has("echo"):
				if echo_power(foe,ally.pos,after)>echo_power(foe,ally.pos,s.cells):
					p.exposed += 1
			elif gap <= foe.range and (opened or Board.cover(after,ally.pos,foe.pos) < Board.cover(s.cells,ally.pos,foe.pos)):
				p.exposed += 1

func act(id,action,pos):
	events = []
	var p = preview(id,action,pos)
	if not p.legal:
		return false
	var u = s.units[id]
	s.commands.append([id,action,pos])
	u.ap -= p.cost
	if action == "skill":
		u.cool = Data.stats(u).cool
	match action:
		"move": _move(u,p.path,false)
		"pulse": _fire(u,s.units[p.target],false)
		"charge": _charge(u,p)
		"skill":
			match u.role:
				0: _move(u,p.path,true)
				1:
					for ally in living(FRIEND):
						if ally.pos in p.cells:
							ally.shield = maxi(p.shield,ally.shield)
					events.append({"type":"support","id":id,"pos":u.pos,"label":"防護 ＋%d" % p.shield,"cells":p.cells})
				2:
					var other = s.units[p.target]
					if other.hp == 0:
						u.rescue -= 1
						other.ap = 0
						_routes.clear()
					for ally in s.units:
						if ally.team != FRIEND or ally.pos not in p.cells:
							continue
						if ally.id == other.id:
							ally.hp = mini(ally.max_hp,ally.hp+p.heal)
							ally.shield = maxi(ally.shield,p.barrier)
						elif ally.hp > 0:
							ally.hp = mini(ally.max_hp,ally.hp+2)
					events.append({"type":"support","id":id,"pos":p.pos,"label":"再接続","cells":p.cells})
				3:
					for foe in living(FOE):
						if foe.pos in p.cells:
							foe.mark = maxi(foe.mark,Data.tag_turns(u))
					events.append({"type":"support","id":id,"pos":p.pos,"label":"共鳴","cells":p.cells})
			_note(u.name + "　" + action_name(u,action))
		"watch":
			u.watch = 2 if u.role == 1 and Data.perk(u,2,0) else 1
			_note(u.name + "　監視開始")
			events.append({"type":"stance","id":id,"pos":u.pos,"label":"監視"})
		"brace":
			u.brace = true
			_note(u.name + "　防御態勢")
			events.append({"type":"stance","id":id,"pos":u.pos,"label":"防御"})
		"interact":
			u.work += 1
			if s.mode == "carry":
				s.carrier = u.id
				s.progress = 1
			else:
				s.done.append(p.site)
				s.progress = s.done.size()
			_note(u.name + "　" + action_name(u,action) + "完了")
			events.append({"type":"support","id":id,"pos":p.pos,"label":action_name(u,action),"cells":[p.pos]})
	_evaluate()
	return true

func _move(u, path, silent):
	var segment = []
	var start_pos = u.pos
	_routes.clear()
	if u.team == FRIEND and u.role == 0 and Data.perk(u,1,1):
		u.evade = 15
	for pos in path:
		u.pos = pos
		segment.append(pos)
		if silent:
			continue
		for guard in s.units:
			if guard.hp <= 0 or guard.team == u.team or guard.watch == 0 or u.hp == 0:
				continue
			if pulse_stats(guard,u,-1,true).legal:
				if not segment.is_empty():
					events.append({"type":"move","id":u.id,"start":start_pos,"path":segment,"silent":false})
					start_pos = pos
					segment = []
				guard.watch -= 1
				_fire(guard,u,true)
		if u.hp == 0:
			return
	if not segment.is_empty():
		events.append({"type":"move","id":u.id,"start":start_pos,"path":segment,"silent":silent})

func _fire(u,other,reaction):
	var p = pulse_stats(u,other,-1,reaction)
	if not p.legal:
		return
	var hit = _random() < p.chance
	events.append({"type":"fire","id":u.id,"pos":other.pos,"from":u.pos,
		"hit":hit,"target":other.id,"reaction":reaction,"chance":p.chance})
	_note(("%s　" % ("反応" if reaction else "照射")) + u.name + " → " + other.name + ("　%d%%" % p.chance) + (" 命中" if hit else " 回避"))
	if hit:
		_damage(u,other,p.damage)

func _damage(source,other,amount):
	if other.hp == 0 or protected_core(other):
		return
	var absorbed = mini(amount,other.shield)
	other.shield -= absorbed
	var damage = mini(other.hp,amount-absorbed)
	other.hp -= damage
	events.append({"type":"hurt","id":other.id,"pos":other.pos,"amount":damage,"shield":absorbed,"down":other.hp == 0})
	if other.hp == 0:
		other.ap = 0
		other.watch = 0
		other.brace = false
		_note(other.name + "　機能停止")
		if source.team != other.team:
			source.kills += 1
			if source.team == FRIEND and source.hp>0 and source.role == 0 and Data.perk(source,2,1) and not source.chain and s.phase == FRIEND:
				source.ap = mini(2,source.ap+1)
				source.chain = true
		if s.carrier == other.id:
			s.sites[0] = other.pos
			s.carrier = -1
			s.progress = 0
			_note("記録筒を落とした")
		_routes.clear()

func _charge(u,p):
	u.charges -= 1
	var broken = []
	for k in p.cells:
		if Board.strength(s.cells[k]) > 0:
			s.cells[k].former = s.cells[k].kind
			s.cells[k].kind = "rubble"
			broken.append(k)
	s.destroyed += broken.size()
	_routes.clear()
	events.append({"type":"burst","id":u.id,"from":u.pos,"pos":p.pos,"broken":broken,"cells":p.cells})
	_note("%s　破砕球　遮蔽 %d 箇所が崩壊" % [u.name,broken.size()])
	for other in s.units:
		if other.pos in p.cells and not (p.safe and other.team == FRIEND):
			_damage(u,other,p.damage)

func _evaluate():
	if not s.result.is_empty():
		return
	if living(FRIEND).is_empty():
		s.result = "loss"
		s.reason = "全隊員が行動不能"
		return
	var won = false
	match s.mode:
		"clear": won = living(FOE).is_empty()
		"link","relay": won = s.progress == s.sites.size()
		"hold": won = s.progress >= 3
		"carry": won = s.carrier >= 0 and s.units[s.carrier].pos in s.return_zone
		"final": won = s.progress >= 2 and s.units[4].hp == 0
	if won:
		s.result = "win"
		s.reason = Data.OPS[s.stage].order
	elif s.round > s.limit:
		s.result = "loss"
		s.reason = "作戦時間を超過"

func end_turn():
	if s.phase == FOE or not s.result.is_empty():
		return false
	s.commands.append([-1,"end",-1])
	events = []
	for u in living(FRIEND):
		u.ap = 0
	for u in living(FOE):
		u.brace = false
		u.watch = 0
	s.phase = FOE
	s.cursor = 4
	_note("第 %d ターン　警備機が行動" % s.round)
	return true

# AI uses the same movement, directional cover, sight and damage as the squad.
# It can fire once per activation. Unengaged machines close distance or watch.
func enemy_step():
	events = []
	if s.phase != FOE or not s.result.is_empty():
		return false
	while s.cursor < s.units.size():
		var u = s.units[s.cursor]
		s.cursor += 1
		if u.hp <= 0:
			continue
		_enemy_action(u)
		_evaluate()
		return true
	_begin_round()
	return true

# A shell or core holds its next activation on a visible set of cells.
# The field is stationary. Moving out, cover, defense and tags have the
# same effect in the forecast, when saving and when the field resolves.
func echo_sources():
	return s.units.filter(func(u): return u.team==FOE and u.hp>0 and u.has("echo") and not u.mark)

func echo_power(source, pos, cells):
	if not source.has("echo") or source.mark or source.hp==0:
		return 0
	if Board.distance(source.echo,pos) > (1.45 if source.role==3 else 1.0):
		return 0
	if not Board.walkable(cells[pos]) or Board.trace(cells,source.pos,pos)>=0:
		return 0
	var cover = Board.cover(cells,pos,source.pos)
	if cover==2:
		return 0
	return (4 if source.role==3 else 3) + int(s.difficulty==2) - 2*cover

func echo_loss(member,pos):
	if member.brace:
		return 0
	var total = 0
	for source in echo_sources():
		total += echo_power(source,pos,s.cells)
	return mini(member.hp,maxi(0,total-member.shield))

# Do not spend an activation announcing a field entirely absorbed by
# full cover. Resolve ties in favor of the machine's current target.
func _echo_target(source,preferred):
	if source.role<2 or source.mark>1:
		return -1
	var probe = source.duplicate()
	probe.mark = 0
	var chosen = -1
	var best = 0
	var crew = living(FRIEND)
	for member in crew:
		if not pulse_stats(source,member).legal:
			continue
		probe.echo = member.pos
		var damage = 0
		for nearby in crew:
			damage += echo_power(probe,nearby.pos,s.cells)
		if damage>best or (damage>0 and damage==best and member.pos==preferred):
			best = damage
			chosen = member.pos
	return chosen

func _prepare_echo(source,center):
	if source.role<2 or s.round>=s.limit or living(FRIEND).is_empty():
		return
	source.echo = center
	events.append({"type":"telegraph","id":source.id,"pos":center,"label":"反響波を予告"})
	_note(source.name+"　反響波を予告。範囲外へ退避")

func _echo(u):
	var pos = u.echo
	var broken = u.mark>0
	events.append({"type":"echo","id":u.id,"pos":pos,"muted":broken,
		"radius":3.12 if u.role==3 else 2.58})
	if broken:
		_note("共鳴タグが反響波を解除")
	else:
		_note(u.name+"　反響波")
		for ally in living(FRIEND):
			var value = echo_power(u,ally.pos,s.cells)
			if value>0:
				if ally.brace:
					_note(ally.name+"　防御で無効化")
				else:
					_damage(u,ally,value)
	u.erase("echo")

func _enemy_action(u):
	if living(FRIEND).is_empty():
		return
	if u.has("echo"):
		_echo(u)
		return
	var intent = Opposition.plan(self,u)
	if intent.pos != u.pos:
		_move(u,Board.path(routes(u.id),intent.pos),false)
	if u.hp <= 0:
		return
	if intent.target >= 0:
		var other = s.units[intent.target]
		_fire(u,other,false)
		var center = _echo_target(u,other.pos)
		if center>=0:
			_prepare_echo(u,center)
	else:
		u.watch = 1
		events.append({"type":"stance","id":u.id,"pos":u.pos,"label":"監視"})

func incoming():
	return Opposition.arrivals(s,s.round+1)

func _begin_round():
	if s.mode == "hold":
		for ally in living(FRIEND):
			if Board.distance(ally.pos,s.sites[0]) <= 2.0:
				s.progress += 1
				_note("観測灯を確保　%d / 3" % s.progress)
				break
		_evaluate()
		if s.result:
			return
	s.round += 1
	_evaluate()
	if s.result:
		return
	_reinforce(Opposition.arrivals(s,s.round))
	for u in living(FRIEND):
		u.ap = 2
		u.brace = false
		u.evade = 0
		u.watch = 0
		u.chain = false
		u.shield = 2 if u.role == 1 and Data.perk(u,2,1) else 0
		u.cool = maxi(0,u.cool-1)
	for u in living(FOE):
		u.mark = maxi(0,u.mark-1)
	s.phase = FRIEND
	_routes.clear()
	_note("第 %d ターン　自軍" % s.round)

func _reinforce(points):
	for pad in points:
		var pos = pad.pos
		if occupant(pos) < 0 and Board.walkable(s.cells[pos]):
			var u = _add_enemy(pad.role,pos)
			events.append({"type":"arrival","id":u.id,"pos":pos,"label":"増援"})
			_note("新たな警備機が出現")

func goal():
	return Data.goal(s.mode,s.progress,living(FOE).size())

func next_ready(after = -1):
	for i in 4:
		var who = (after+1+i) % 4
		var u = s.units[who]
		if u.hp > 0 and u.ap > 0:
			return who
	return -1
