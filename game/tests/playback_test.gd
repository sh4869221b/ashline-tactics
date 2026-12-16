extends RefCounted

const Playback = preload("res://view/playback.gd")
const Campaign = preload("res://core/campaign.gd")
const Mission = preload("res://core/battle.gd")

static func run(t):
	var poses = 0
	for aspect in [1.33333,1.6,16.0/9.0,2.37,3.55]:
		for turn in 8:
			var yaw = deg_to_rad(18.0+45.0*turn)
			var pitch = deg_to_rad(53.5)
			for shift in [0.0,1.15,-1.15]:
				var a = Vector3(2.35,0,2.35)
				var b = a+Vector3(7*2.05,shift,-5*2.05)
				var points = [a,b,a+Vector3.UP*2.58,b+Vector3.UP*2.58]
				var plan = Playback.framing(points,Vector3(-12,0,12),7.6,yaw,pitch,31.0,aspect)
				t.verify(plan and plan.zoom>=7.6 and plan.zoom<=46.0,"zoom bounds at aspect "+str(aspect))
				if not plan: continue
				var settled = Playback.framing(points,plan.focus,plan.zoom,yaw,pitch,31.0,aspect)
				t.verify(settled.is_empty(),"both endpoints framed without oscillation")
				poses += 1
	var b = Mission.new().start(Campaign.create())
	var playback = Playback.new()
	var opts = {"follow":true,"speed":0}
	var w = {"target_focus":Vector3(-8,2,3),"target_zoom":11.0}
	var focus = w.target_focus
	playback.begin(w,opts)
	w.target_focus = Vector3(4,1,-7)
	w.target_zoom = 21.0
	playback.finish(w)
	t.verify(w.target_focus==focus and w.target_zoom==11.0,"player framing restored")
	playback.begin(w,opts)
	playback.manual()
	w.target_zoom = 15.0
	playback.finish(w)
	t.verify(w.target_zoom==15.0,"manual adjustment has priority")
	opts.follow = false
	playback.begin(w,opts)
	t.verify(not playback.frame(w,[],Vector2(1600,900)) and playback.bookmark.is_empty(),"optional tracking")
	var guard = b.s.units[4]
	var ally = b.s.units[0]
	ally.shield = 2
	playback.remember(b)
	b._damage(guard,ally,3)
	b._damage(guard,ally,2)
	var saved = b.s.duplicate(true)
	var card = playback.visible_units(b)[0]
	t.verify(card.hp==8 and card.shield==2 and ally.hp==5,"defer damage for presentation")
	playback.cue(b.events[0],b)
	t.verify(card.hp==7 and card.shield==0,"first impact updates visible shield and health")
	playback.cue(b.events[1],b)
	t.verify(card.hp==5 and b.s==saved,"next impact changes presentation only")
	playback.interrupt()
	playback.finish(w)
	t.verify(playback.units.is_empty() and playback.skipped and b.s==saved,"skip preserves the resolved command")
	print("ASHLINE_CAMERA_OK ",poses," views")
