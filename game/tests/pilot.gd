extends RefCounted

# Playtest client. It reads visible board state and submits ordinary commands.
# No RNG lookahead, teleportation, objective edits or direct damage.
const Navigation = preload("res://core/navigation.gd")
const Board = preload("res://core/board.gd")

static func choose(b):
	var s = b.s
	var id = b.next_ready()
	if id < 0:
		return [-1,"end",-1]
	var u = s.units[id]
	if s.mode=="carry" and s.carrier>=0 and id!=s.carrier:
		var carrier_route = Navigation.plan(b,s.carrier)
		if not carrier_route.is_empty() and carrier_route.blocked==id:
			for k in b.routes(id).cost:
				if k!=u.pos and k not in carrier_route.path:
					return [id,"move",k]
	if b.site_near(u) >= 0:
		return [id,"interact",-1]
	var foes = b.living(1)
	var best = [-1,"end",-1]
	var score = -999.0
	var targets = []
	if s.mode == "carry" and s.carrier == id:
		# Route around occupied exits and side passages, including routes
		# whose first move goes away from the retrieval zone.
		var course = Navigation.plan(b,id)
		if not course.is_empty() and course.next>=0:
			if u.role==0 and u.cool==0:
				var quick = b.routes(id,"skill")
				var landing = -1
				for k in course.path:
					if not quick.cost.has(k):
						break
					landing = k
				if landing>=0:
					return [id,"skill",landing]
			return [id,"move",course.next]
		targets = s.return_zone.filter(func(k):return b.occupant(k)<0)
	elif s.mode == "hold":
		targets = s.sites
	elif s.mode == "relay":
		targets = [s.sites[s.progress]]
	elif s.mode in ["link","final","carry"] and s.carrier == -1:
		for i in s.sites.size():
			if i not in s.done:
				targets.append(s.sites[i])
	var need = not targets.is_empty()
	if not need:
		for f in foes:
			if not b.protected_core(f):
				targets.append(f.pos)
	if targets.size() > 1:
		targets.sort_custom(func(a,c): return Board.distance(a,u.pos) < Board.distance(c,u.pos))
	var goal = targets[0] if targets.size() else u.pos
	var field = Board.reach(s.cells,[],goal,60)
	var now = field.cost.get(u.pos,40)
	var staying = s.mode == "hold" and Board.distance(u.pos,goal) <= 2.0
	if u.role == 2 and u.cool == 0:
		for ally in b.living(0):
			if ally.max_hp - ally.hp >= 4 and b.preview(id,"skill",ally.pos).legal:
				return [id,"skill",ally.pos]
	if u.role == 1 and u.cool == 0 and s.round > 1:
		var useful = 0
		for ally in b.living(0):
			if Board.distance(u.pos,ally.pos) <= 2.0 and ally.shield == 0:
				useful += 1
		if useful >= 2:
			return [id,"skill",-1]
	for foe in foes:
		var p = b.preview(id,"pulse",foe.pos)
		if p.legal:
			var worth = 10.0 + p.chance * 0.65 + (30.0 if foe.hp <= p.damage else 0.0) + (35.0 if foe.role == 3 else 0.0)
			if worth > score:
				best = [id,"pulse",foe.pos]
				score = worth
		if u.charges > 0:
			for k in Board.circle(foe.pos,1.45):
				var blast = b.preview(id,"charge",k)
				if not blast.legal or blast.friendly or blast.hits == 0:
					continue
				var worth = 51.0 * blast.hits + blast.breaks*0.8 + (18.0 if foe.hp <= blast.damage else 0.0)
				if worth > score:
					best = [id,"charge",k]
					score = worth
	var action = "skill" if u.role == 0 and u.cool == 0 else "move"
	if not staying:
		for k in b.routes(id,action).cost:
			if k == u.pos:
				continue
			var after = field.cost.get(k,40)
			var progress = now - after
			if progress < 1:
				continue
			var worth = progress * 4.0
			if action == "skill":
				worth += 45.0
			if need:
				worth += 39.0
				if s.mode == "carry" and s.carrier == id:
					worth += 70.0
				if after <= (0 if s.mode == "carry" and s.carrier == id else 1):
					worth += 28.0
			for f in foes:
				if Board.distance(k,f.pos) <= 7.0:
					worth += 3.0 * Board.cover(s.cells,k,f.pos)
			if worth > score:
				best = [id,action,k]
				score = worth
	if score < 0:
		best = [id, "brace" if staying or foes.is_empty() else "watch",-1]
	return best

static func play(b):
	var count = 0
	while b.s.result.is_empty() and count < 400:
		count += 1
		if b.s.phase == 1:
			b.enemy_step()
		else:
			var command = choose(b)
			var accepted = b.end_turn() if command[1] == "end" else b.act(command[0],command[1],command[2])
			if not accepted:
				printerr("Rejected pilot action ",command)
				break
	return b.s.result == "win"
