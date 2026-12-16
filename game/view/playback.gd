extends RefCounted

# A presentation-only view of a resolved command. No bookmarks, camera
# poses or deferred HUD changes are ever serialized into the campaign.
var bookmark = {}
var units = []
var cancelled = false
var skipped = false
var headline = ""
var detail = ""
var friendly = false
var motion_tween
var pans = 0

func begin(w,options):
	bookmark = {}
	units = []
	skipped = options.speed==2
	cancelled = false
	headline = ""
	detail = ""
	pans = 0
	if options.follow and not skipped:
		bookmark = {"focus":w.target_focus,"zoom":w.target_zoom}

func remember(b):
	if not skipped:
		units = b.s.units.duplicate(true)

func visible_units(b):
	return b.s.units if units.is_empty() else units

func interrupt():
	skipped = true
	if motion_tween and motion_tween.is_valid():
		motion_tween.set_speed_scale(24.0)

func manual():
	cancelled = true

func finish(w):
	if not bookmark.is_empty() and not cancelled:
		w.target_focus = bookmark.focus
		w.target_zoom = bookmark.zoom
	bookmark = {}
	units = []
	motion_tween = null
	headline = ""
	detail = ""

static func unit_name(u):
	return u.name if u.team==0 else "%s %02d" % [u.name,u.id-3]

func cue(event,b):
	var u = b.s.units[event.id]
	friendly = u.team==0
	headline = unit_name(u)
	detail = ""
	match event.type:
		"move":
			detail = "スリップ" if event.silent else "移動"
			detail += "　 %d マス" % event.path.size()
		"fire":
			headline += "　→　"+unit_name(b.s.units[event.target])
			detail = ("監視反応" if event.reaction else "パルス")+"　 命中 %d%%" % event.chance
			if event.reaction and event.id<units.size():
				units[event.id].watch = maxi(0,units[event.id].watch-1)
		"hurt":
			# The rules resolve instantly. Leave health bars at their previous
			# values until the matching impact is actually shown.
			if event.id<units.size():
				var shown = units[event.id]
				shown.hp = maxi(0,shown.hp-event.amount)
				shown.shield = maxi(0,shown.shield-event.shield)
			detail = "耐久 −%d" % event.amount
			if event.shield: detail += "　 障壁 −%d" % event.shield
			if event.down: detail += "　 機能停止"
		"burst":
			detail = "破砕球　 遮蔽 %d 箇所が崩壊" % event.broken.size()
		"echo":
			detail = "反響波を解除" if event.muted else "反響波"
		_:
			detail = event.get("label","")
			if event.type in ["support","stance","telegraph"]:
				units = b.s.units.duplicate(true)

# Project critical points into camera space. Fit both ends of a long
# action and leave the top and bottom interface strips clear. Keep the
# original bearing, pitch and zoom when the action is already visible.
static func framing(points,focus,zoom,yaw,pitch,fov,aspect):
	if points.is_empty(): return {}
	var right = Vector3(cos(yaw),0,-sin(yaw))
	var back = Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var up = back.cross(right)
	var basis = Basis(right,up,back).transposed()
	var tan_half = tan(deg_to_rad(fov)*0.5)
	var box = AABB(points[0],Vector3.ZERO)
	var inside = true
	for point in points:
		box = box.expand(point)
		var v = basis*(point-focus)
		var half = zoom*0.5-v.z*tan_half
		if half<=0.0 or absf(v.x)>half*aspect*0.77 or absf(v.y)>half*0.665:
			inside = false
	if inside: return {}
	var center = box.get_center()
	var size = zoom
	for point in points:
		var v = basis*(point-center)
		var reach = maxf(absf(v.x)/(aspect*0.745),absf(v.y)/0.635)
		size = maxf(size,2.0*(v.z*tan_half+reach)+0.43)
	return {"focus":center,"zoom":minf(46.0,size)}

func frame(w,list,area):
	if bookmark.is_empty() or cancelled or skipped:
		return false
	var cells = {}
	for event in list:
		if event.type=="stance": continue
		if event.has("from"):
			cells[event.from] = true
		if event.has("pos"):
			cells[event.pos] = true
		if event.type=="move":
			cells[event.start] = true
			for k in event.path: cells[k] = true
		if event.type in ["echo","telegraph","support"] and w.rigs.has(event.id):
			cells[w.battle.s.units[event.id].pos] = true
	var points = []
	for k in cells:
		points.append(w.location(k))
		points.append(w.location(k)+Vector3.UP*2.58)
	var plan = framing(points,w.target_focus,w.target_zoom,w.target_yaw,w.pitch,w.cam.fov,area.x/area.y)
	if plan.is_empty():
		return false
	w.target_focus = plan.focus
	w.target_zoom = plan.zoom
	pans += 1
	return true
