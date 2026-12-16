extends Node3D

const Machine = preload("res://view/machine.gd")
const Gear = preload("res://view/gear.gd")
const G = preload("res://view/geometry.gd")
const Data = preload("res://core/catalog.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const FABRIC = "303b41"
const LINING = "20282e"
const STRAP = "4b524f"
const BOOTS = "21272b"
const TRIM = "889294"
const BONE = "d7d9cf"
const GLASS = "102c3c"
const BLACK = "19242a"
var mat
var meshes = {}
var team = 0
var role = 0
var tone = Color.WHITE
var paint = Color.WHITE
var bulk = 1.0
var torso
var helmet
var crown
var guarded = false
var charging = false
var limbs = []
var arms = []
var gait = 0.0
var motion = 0.0
var stride = {}
var last_beat = -1
var windup = 0.0
var impact = 0.0
var crouch = 0.0
var disabled = false
var at_cover = false
var clock = 0.0
var facing = 0.0
var actor_id = 0
var service = 0
var grade = 0
var on_display = false

func setup(unit,material,library = {}):
	mat = material
	actor_id = unit.id
	team = unit.team
	role = unit.role
	var kind = Vector2i(team,role)
	if not library.has(kind):
		library[kind] = {}
	meshes = library[kind]
	clock = float(unit.id)*4.37
	name = "Operator%d" % actor_id if team == 0 else "Machine%d" % actor_id
	torso = Node3D.new()
	add_child(torso)
	helmet = Node3D.new()
	torso.add_child(helmet)
	if team == 0:
		service = maxi(0,unit.get("member",actor_id))+1
		grade = unit.get("perks",[]).size()
		_operator()
	else:
		_machine()
	disabled = unit.hp <= 0
	facing = (0.12*(unit.id%4-1.5) if team == 0 else PI+0.32*sin(clock))
	rotation.y = facing
	_animate(0)
	return self

# Rigid parts share immutable vertex buffers. Poses, transforms and
# weather-dependent materials belong to the current instance.
func _mount(parent,tag,make_part,side = 0):
	var key = tag+str(side)
	if not meshes.has(key):
		meshes[key] = make_part.call() if not side else make_part.call(side)
	var obj = MeshInstance3D.new()
	obj.mesh = meshes[key]
	obj.material_override = mat
	obj.name = tag
	parent.add_child(obj)

func _operator():
	tone = Color(Data.ROLES[role].tone)
	paint = [Color("526f72"),Color("756a57"),Color("aab7b3"),Color("5c6071")][role]
	bulk = [0.95,1.13,0.99,1.05][role]
	_mount(torso,"Harness",_harness)
	_mount(torso,"Insignia%dG%d"%[service,grade],_insignia)
	_mount(helmet,"Visor"+("B" if service>4 else "A"),_head)
	helmet.position = Vector3(0,0.603,-0.038)
	helmet.scale = Vector3.ONE*0.938
	for side in [-1,1]:
		_leg(side)
		_arm(side)

func _harness():
	var b = bulk
	var g = G.new()
	# Flexible pressure layer and articulated waist.
	g.lathe(Vector3.ZERO,[[-0.105,0.135*b,0.107],[-0.055,0.185*b,0.13],[0.04,0.176*b,0.14],
		[0.19,0.156*b,0.12],[0.38,0.22*b,0.147,-0.01],[0.515,0.226*b,0.133,-0.015],
		[0.57,0.128,0.103]],FABRIC,18)
	for j in 3:
		g.lathe(Vector3.ZERO,[[0.075+j*0.055,0.168*b,0.14],[0.12+j*0.055,0.172*b,0.142]],"39454a",14)
	g.lathe(Vector3.ZERO,[[0.19,0.169*b,0.157,-0.01],[0.235,0.184*b,0.17,-0.008],
		[0.41,0.237*b,0.175,-0.016],[0.53,0.23*b,0.145,-0.01],[0.57,0.142*b,0.12]],paint,12)
	g.lathe(Vector3.ZERO,[[0.025,0.19*b,0.151],[0.094,0.184*b,0.148]],LINING,16)
	g.box(Vector3(0,0.06,-0.149),Vector3(0.09,0.063,0.029),G.tone(TRIM,0.33))
	g.box(Vector3(0,0.06,-0.165),Vector3(0.049,0.032,0.009),BLACK)
	Gear.harness(g,role,paint,tone,bulk)
	# Sealed collar and fabric neck protector.
	g.pipe(Y*0.495,Y*0.673,0.1,0.084,LINING,18)
	g.lathe(Vector3.ZERO,[[0.524,0.157,0.131],[0.56,0.168,0.149],[0.605,0.153,0.14]],
		tone.darkened(0.46) if role == 0 else FABRIC,18)
	g.pipe(Y*0.596,Y*0.611,0.134,0.133,tone.darkened(0.18),18)
	_pack(g)
	return g.mesh()

func _pack(g):
	# A sealed power pack with a different profile for each field specialty.
	var w = [0.26,0.40,0.32,0.35][role]
	var depth = [0.12,0.21,0.18,0.19][role]
	var h = [0.31,0.46,0.36,0.43][role]
	g.box(Vector3(0,0.345,0.153+depth*0.35),Vector3(w,h,depth),LINING)
	g.box(Vector3(0,0.36,0.17+depth*0.48),Vector3(w*0.94,h*0.9,depth*0.91),paint)
	for side in [-1,1]:
		var x = side*w*0.405
		g.box(Vector3(x,0.36,0.17+depth),Vector3(0.029,h*0.97,0.043),STRAP)
		g.box(Vector3(x,0.43,0.2+depth),Vector3(0.031,0.057,0.011),TRIM)
		if role in [1,2]:
			g.pipe(Vector3(side*w*0.57,0.193,0.225),Vector3(side*w*0.57,0.545,0.225),0.058,0.058,paint,10)
			for y in [0.21,0.49]:
				g.pipe(Vector3(side*w*0.57,y,0.225),Vector3(side*w*0.57,y+0.026,0.225),0.064,0.064,STRAP,10)
	if role == 2:
		g.box(Vector3(0,0.368,0.18+depth),Vector3(0.055,0.162,0.012),"386791")
		g.box(Vector3(0,0.368,0.18+depth),Vector3(0.162,0.055,0.012),"386791")
	else:
		for j in 4:
			g.box(Vector3(0,0.25+j*0.027,0.18+depth),Vector3(w*0.48,0.014,0.016),BLACK)
	if role == 3:
		for side in [-1,1]:
			var p = Vector3(0.085*side,0.55,0.2)
			g.oval(p,Vector3(0.081,0.081,0.081),G.tone("594969",0.23))
			g.pipe(p-Y*0.013,p+Y*0.013,0.086,0.086,G.tone(tone,0.03))
	if role == 0:
		g.pipe(Vector3(0.114,0.425,0.22),Vector3(0.147,0.797,0.25),0.012,0.006,BLACK)
	g.box(Vector3(0,0.44,0.182+depth),Vector3(w*0.47,0.028,0.015),G.tone(tone,0.03))

func _insignia():
	var g = G.new()
	Gear.serial(g,Vector3(0.068,0.427,-0.232),0.034,service,Gear.PALE)
	# One raised gold pip per qualification, below the service number.
	for j in grade:
		g.box(Vector3(0.085-0.017*j,0.400,-0.232),Vector3(0.013,0.006,0.003),G.tone("edb566",0.25))
	return g.mesh()

func _head():
	var g = G.new()
	var shell = paint if service<=4 else paint.lightened(0.32)
	Gear.hood(g,role,shell,tone)
	return g.mesh()

func _leg(side):
	var hip = Node3D.new()
	add_child(hip)
	hip.position = Vector3(0.108*side,0.881,side*0.077)
	var knee = Node3D.new()
	hip.add_child(knee)
	knee.position = Vector3(0.052*side,-0.409,-0.065)
	var foot = Node3D.new()
	knee.add_child(foot)
	foot.position = Vector3(0.03*side,-0.358,0.076)
	limbs.append([hip,knee,side,foot])
	_mount(hip,"Trouser",_trouser,side)
	_mount(knee,"Shin",_shin,side)
	_mount(foot,"Boot",_boot)

func _trouser(side):
	var g = G.new()
	var thigh = Vector3(0.052*side,-0.409,-0.065)
	g.pipe(Vector3.ZERO,thigh,0.117*bulk,0.087,FABRIC,13)
	for f in [0.44,0.74]:
		g.pipe(thigh*f,thigh*(f+0.081),0.111*bulk,0.108*bulk,STRAP,12)
	g.box(thigh*0.54+X*0.081*side,Vector3(0.081,0.184,0.161),paint.darkened(0.11),Basis(Z,0.11*side))
	g.box(thigh*0.5+X*0.126*side,Vector3(0.02,0.043,0.143),STRAP)
	return g.mesh()

func _shin(side):
	var g = G.new()
	var ankle = Vector3(0.03*side,-0.358,0.076)
	g.pipe(Vector3.ZERO,ankle,0.088,0.069,FABRIC,12)
	g.oval(Vector3(0,-0.022,-0.061),Vector3(0.101,0.112,0.079),paint,10)
	g.box(Vector3(0,-0.166,-0.048),Vector3(0.132,0.179,0.074),paint.darkened(0.13),Basis(X,-0.15))
	g.pipe(ankle*0.7,ankle*0.81,0.084,0.082,STRAP)
	return g.mesh()

func _boot():
	var g = G.new()
	g.oval(Vector3(0,-0.035,-0.044),Vector3(0.086,0.077,0.147),BOOTS)
	g.panel(Vector3(0,-0.087,-0.052),Vector3(0.162,0.044,0.289),BLACK,0.013,0.004)
	g.panel(Vector3(0,-0.046,-0.15),Vector3(0.154,0.053,0.092),LINING,0.014,0.004)
	for i in 5:
		g.box(Vector3(0,-0.106,-0.158+i*0.054),Vector3(0.151,0.013,0.025),BOOTS)
		g.box(Vector3(0,0.022-i*0.008,-0.042-i*0.015),Vector3(0.115,0.009,0.008),STRAP)
	return g.mesh()

func _arm(side):
	var shoulder = Node3D.new()
	torso.add_child(shoulder)
	shoulder.position = Vector3(0.224*bulk*side,0.457,-0.018)
	_mount(shoulder,"Sleeve",_sleeve,side)
	var elbow = Node3D.new()
	elbow.position = Vector3(0.049*side,-0.282,0.028)
	shoulder.add_child(elbow)
	_mount(elbow,"Cuff",_cuff,side)
	arms.append([shoulder,side,elbow])

func _sleeve(side):
	var g = G.new()
	var elbow = Vector3(0.049*side,-0.282,0.028)
	g.pipe(Vector3.ZERO,elbow,0.094*bulk,0.082,FABRIC,12)
	g.oval(Vector3(0.022*side,-0.033,0),Vector3(0.099*bulk,0.11*bulk,0.125*bulk),G.tone(paint,0.56),16)
	g.pipe(elbow*0.48,elbow*0.55,0.102*bulk,0.099*bulk,tone,16)
	g.oval(elbow,Vector3(0.086,0.09,0.095),LINING,12)
	Gear.shoulder_patch(g,side,elbow,bulk,paint,tone)
	return g.mesh()

func _cuff(side):
	var g = G.new()
	var elbow = Vector3.ZERO
	var hand = Vector3(-0.133*side,-0.081,-0.29)
	g.pipe(elbow,hand,0.088,0.062,FABRIC,12)
	g.pipe(elbow.lerp(hand,0.23),elbow.lerp(hand,0.77),0.09,0.078,paint,12)
	g.pipe(elbow.lerp(hand,0.76),elbow.lerp(hand,0.88),0.078,0.073,LINING,12)
	Gear.gauntlet(g,side,hand,paint,tone)
	return g.mesh()

func _machine():
	bulk = Machine.WIDTH[role]
	tone = Color("ff5238")
	paint = Machine.enamel(role)
	_mount(torso,"Chassis",Machine.shell.bind(role))
	_mount(helmet,"Optics",Machine.optics.bind(role))
	helmet.position = Machine.FRONT[role]
	torso.scale = Vector3.ONE*bulk
	crown = Node3D.new()
	torso.add_child(crown)
	_mount(crown,"Beacon",Machine.crown.bind(role))
	var count = 6 if role >= 2 else 4
	for i in count:
		var pivot = Node3D.new()
		add_child(pivot)
		_mount(pivot,"Suspension",Machine.arm.bind(role))
		var knee = Node3D.new()
		pivot.add_child(knee)
		knee.position = X*Machine.UPPER[role]
		_mount(knee,"Linkage",Machine.link.bind(role))
		var foot = Node3D.new()
		knee.add_child(foot)
		foot.position = X*Machine.LOWER[role]
		_mount(foot,"Pad",Machine.pad.bind(role))
		var angle = TAU*(i+(0.5 if count==4 else 0.0))/count
		limbs.append([pivot,angle,1 if i%2 else -1,knee,foot])

func _fleet_pose(dt,breath):
	var speed = clampf(motion,0.0,1.0)
	# The stationary controller rotates on its base. Its moorings keep
	# their orientation even while its optics track a new target.
	torso.position.y = Machine.HEIGHT[role]*bulk+breath-0.034*absf(sin(gait))*speed
	torso.rotation.x = -0.093*speed+impact*0.23
	helmet.rotation.y = sin(clock*1.45)*0.234*(1.0-windup)
	helmet.rotation.x = sin(clock*0.83)*0.089*(1.0-windup)
	match role:
		0:
			crown.rotation.y = clock*1.517
		1:
			crown.position.y = 0.025*speed
		2:
			crown.position.y = 0.108+sin(clock*8.66)*0.025 if charging else 0.0
		3:
			crown.rotation.y += dt*(2.38 if charging else (0.861 if guarded else 0.234))
			crown.position.y = move_toward(crown.position.y,0.097 if guarded else -0.148,dt*0.98)
	var high = Machine.UPPER[role]
	var low = Machine.LOWER[role]
	for l in limbs:
		var hinge = l[0]
		var angle = l[1]-rotation.y if role==3 and guarded else l[1]
		var radial = Basis(Y,angle)*X
		hinge.position = torso.position+torso.basis*(radial*0.251)
		var lift = maxf(0.0,cos(gait)*l[2])*speed
		var stride = -sin(gait)*l[2]*speed*0.253
		var goal = radial*Machine.RADIUS[role]+Y*(Machine.PADS+lift*0.173)+Z*stride
		var reach = goal-hinge.position/bulk
		var distance = clampf(reach.length(),absf(high-low)+0.001,high+low-0.001)
		var bend = acos(clampf((distance*distance-high*high-low*low)/(2.0*high*low),-1.0,1.0))
		var tilt = atan2(reach.y,Vector2(reach.x,reach.z).length())+atan2(low*sin(bend),high+low*cos(bend))
		var yaw = atan2(-reach.z,reach.x)
		hinge.basis = (Basis(Y,yaw)*Basis(Z,tilt)).scaled(Vector3.ONE*bulk)
		l[3].rotation.z = -bend
		l[4].rotation.z = bend-tilt

func advance(time,travel,sound):
	stride = travel.sample(time)
	position = stride.center
	facing = stride.angle
	rotation.y = facing
	gait = stride.phase
	motion = stride.amount
	if sound and not sound.quiet and not travel.slip and floori(stride.cadence)!=last_beat and time<travel.seconds:
		last_beat = floori(stride.cadence)
		var cue = stride.footfall if team==0 else ["glide","servo","heavy","heavy"][role]
		sound.cue_at(cue,get_viewport().get_camera_3d(),position)
	_animate(0)

func finish_step():
	stride = {}
	last_beat = -1
	motion = 0.0
	_animate(0)

func look_at_world(target):
	var delta = target - position
	if delta.length_squared() > 0.02:
		facing = atan2(-delta.x,-delta.z)

func _process(delta):
	_animate(delta)

func _animate(dt):
	clock += dt
	if stride.is_empty(): gait += dt*17.0*motion
	rotation.y = lerp_angle(rotation.y,facing,minf(1.0,dt*17.0))
	windup = move_toward(windup,0.0,dt*1.9)
	impact = move_toward(impact,0.0,dt*4.5)
	if disabled:
		rotation.x = lerpf(rotation.x,-1.24,minf(1.0,dt*8.0))
		scale = scale.lerp(Vector3.ONE*0.57,minf(1.0,dt*6.0))
		return
	rotation.x = 0
	scale = Vector3.ONE
	var breath = sin(clock*2.1)*0.008
	if team == 0:
		var speed = clampf(motion,0.0,1.0)
		var step = sin(gait)*speed
		crouch = move_toward(crouch,1.0 if at_cover and speed < 0.1 and windup < 0.2 else 0.0,dt*4.0)
		var incline = stride.get("slope",0.0)
		var bob = 0.877+breath-speed*0.097+absf(step)*0.038-0.268*crouch
		if not stride.is_empty():
			# Keep both ankle targets within a physical leg length. The hip
			# sinks while the trailing foot is still on the lower tread.
			for i in 2:
				var f = stride.feet[i]
				var depth = (f.z-(i*2-1)*0.045)*speed
				var limit = sqrt(maxf(0.1,0.776*0.776-depth*depth))
				bob = minf(bob,0.116+f.y*speed+limit)
		torso.position.y = bob
		torso.position.z = crouch*0.128
		torso.rotation = Vector3(-0.071-speed*(0.21+incline*0.087)-0.31*crouch+impact*0.3,
			step*0.11+sin(clock*0.72)*0.019,impact*0.16+speed*cos(gait)*0.038)
		helmet.rotation = Vector3(0.084+crouch*0.29+speed*0.12,sin(clock*0.83)*0.087-step*0.045,0)
		if on_display:
			helmet.rotation.x -= 0.092+0.058*sin(clock*0.64)
			helmet.rotation.y += 0.12
		for l in limbs:
			var hip = l[0]
			var knee = l[1]
			var side = l[2]
			var foot = l[3]
			hip.position.y = torso.position.y-0.003
			hip.position.z = side*0.045+0.12*crouch
			# Two-link sagittal IK. Both soles stay planted when taking cover.
			var lift = maxf(0.0,cos(gait)*side)*speed
			var ankle_y = 0.113 + lift*0.183
			var ankle_z = side*(0.069+0.081*crouch)-step*side*0.295
			if not stride.is_empty():
				var footfall = stride.feet[1 if side>0 else 0]
				lift = footfall.x*speed
				ankle_y = 0.113+footfall.y*speed
				ankle_z = lerpf(side*(0.069+0.081*crouch),footfall.z,speed)
			var y = hip.position.y-ankle_y
			var z = hip.position.z-ankle_z
			var upper = 0.41413
			var lower = 0.36599
			var reach = clampf(sqrt(y*y+z*z),0.135,upper+lower-0.0001)
			var bend = acos(clampf((reach*reach-upper*upper-lower*lower)/(2.0*upper*lower),-1.0,1.0))
			var upper_angle = atan2(z,y)+atan2(lower*sin(bend),upper+lower*cos(bend))
			hip.rotation.x = upper_angle-atan2(0.065,0.409)
			knee.rotation.x = -bend+atan2(0.065,0.409)+atan2(0.076,0.358)
			# Cancel both sagittal rotations before yawing the toe out.
			var flat = -(hip.rotation.x+knee.rotation.x)-lift*0.24
			foot.basis = Basis(X,flat)*Basis(Y,-side*0.11)
		for arm in arms:
			var s = arm[1]
			var joint = arm[0]
			# Opposite arm and leg lead together. Forearm flexion is
			# independent of the shoulder and less pronounced at rest.
			arm[2].rotation.x = -0.34*(1.0-speed)*(1.0-windup)+speed*(0.08+0.31*step*s)-0.67*windup
			arm[2].rotation.y = 0.13*s*speed
			joint.rotation.x = step*s*0.63+windup*(0.83 if s>0 else 0.36)+0.062+sin(clock*1.8+s)*0.017
			joint.rotation.z = s*(0.024+speed*0.11+0.15*crouch)
			joint.rotation.y = s*(0.165+0.15*crouch+windup*0.23)
			if on_display:
				arm[2].rotation = Vector3.ZERO
				joint.rotation.x = (-0.49 if s>0 else 0.39)+sin(clock*1.72+s)*0.024
				joint.rotation.y = 0.02 if s>0 else -0.46
				joint.rotation.z = s*0.056
			elif speed < 0.01:
				joint.rotation.x -= (0.18 if s>0 else 0.31)*(1.0-windup)
	else:
		_fleet_pose(dt,breath)
