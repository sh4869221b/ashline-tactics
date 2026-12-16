extends RefCounted

const Board = preload("res://core/board.gd")
const Actor = preload("res://view/actor.gd")
const Travel = preload("res://view/travel.gd")
const Steps = preload("res://view/steps.gd")
const A = Board.TILE
const H = Board.STEP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const Y = Vector3.UP

static func run(t):
	var sets = [
		[Vector3.ZERO,X*A,X*A+Z*A,Z*A],
		[Vector3.ZERO,-Z*A,-Z*(2*A),-Z*(3*A),-Z*(4*A)],
		[Vector3.ZERO,-Z*A+Y*H,-Z*2*A+Y*H,-Z*3*A],
		[Vector3.ZERO,X*A+Y*H,X*A+Y*H+Z*A,X*A*2+Z*A],
		[Vector3.ZERO,X*A,X*A+Y*H-Z*A,Y*H-Z*A]]
	for points in sets:
		for machine in [false,true]:
			for silent in [true,false]:
				var path = Travel.new().build(points,silent,machine,-0.321)
				t.verify(path.sample(0.0).center==points[0] and path.sample(path.seconds).center.distance_to(points[-1])<0.00001,"endpoints match the tactical board")
				var previous = path.sample(0.0)
				var smooth = true
				var confined = true
				for i in range(1,481):
					var p = path.sample(path.seconds*i/480.0)
					if p.center.distance_to(previous.center)>0.061 or not p.center.is_finite() or not is_finite(p.angle): smooth = false
					var closest = INF
					for j in points.size()-1:
						var origin = points[j]
						var delta = points[j+1]-origin
						origin.y = 0
						delta.y = 0
						var flat = Vector3(p.center.x,0,p.center.z)
						var foot = Geometry3D.get_closest_point_to_segment(flat,origin,origin+delta)
						closest = minf(closest,foot.distance_to(flat))
					if closest>0.21: confined = false
					previous = p
				t.verify(confined and smooth,"smoothed bends stay within the allowed path")
	for ascending in [false,true]:
		var high = Vector3.ZERO+Y*H
		var low = Z*A
		var path = Travel.new().build([low,high] if ascending else [high,low],false,false,0.0)
		for i in Steps.RISES-1:
			var distance = A*0.5+(i+0.5)*Steps.RUN
			var y = Travel._ground(path.segments[0],A-distance if ascending else distance,true)
			var expected = H*(1.0-float(i+1)/Steps.RISES)+Steps.CAP
			t.verify(absf(y-expected)<0.00001,"boot meets tread height")
	var suit = Actor.new().setup({"id":0,"role":0,"team":0,"hp":9},null)
	var slip = 0.0
	var penetration = 0.0
	var contacts = 0
	var floor_delta = 0.0
	var max_jump = 0.0
	for points in [sets[1],sets[2]]:
		var path = Travel.new().build(points,false,false,0.0)
		var last = [null,null]
		var previous = [null,null]
		for i in range(0,1001):
			var time = path.seconds*i/1000.0
			suit.advance(time,path,null)
			var state = suit.stride
			var seg = path.segments.back()
			for item in path.segments:
				if time<item.start+item.duration:
					seg = item
					break
			for j in 2:
				var leg = suit.limbs[j]
				var foot = suit.transform*leg[0].transform*leg[1].transform*leg[3].transform
				var ankle = foot.origin
				var sole = ankle.y-0.113
				var ground = Travel._ground(seg,-ankle.z+seg.a.z,true)
				if previous[j]!=null:
					max_jump = maxf(max_jump,previous[j].distance_to(ankle))
				previous[j] = ankle
				if state.amount>0.999:
					penetration = maxf(penetration,ground-sole)
				if state.feet[j].x<0.0001 and state.amount>0.99999:
					contacts += 1
					if last[j]!=null:
						slip = maxf(slip,last[j].distance_to(ankle))
					floor_delta = maxf(floor_delta,absf(sole-ground))
					last[j] = ankle
				else:
					last[j] = null
		suit.finish_step()
		t.verify(not suit.stride and not suit.motion,"idle pose restored after last step")
	t.verify(contacts>880,"sampled stance phases")
	t.verify(slip<0.001,"firm contact in world space")
	t.verify(floor_delta<0.002,"support foot reaches level paving and stairs")
	t.verify(penetration<0.002,"ankle stays above treads")
	t.verify(max_jump<0.06,"continuous boot placement")
	print("ASHLINE_FOOT_CONTACT samples=%d slip=%.6f gap=%.6f penetration=%.6f jump=%.6f" % [contacts,slip,floor_delta,penetration,max_jump])
	suit.free()
