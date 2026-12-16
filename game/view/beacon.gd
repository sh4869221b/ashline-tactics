extends Node3D

# Distinct silhouettes for each objective. The service mechanisms all fit
# to the far side of a tile, leaving its center clear for a crew member.
const G = preload("res://view/geometry.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const IRON = "263037"
const STEEL = "48555a"
const NICKEL = "9ea9a4"
const CREAM = "d0caba"
const COPPER = "a16746"
const PAINT = "d7963f"
const BLACK = "151e24"
const LINE = "202a30"
const LENS = "98c6c3"
const AMBER = "ffad38"
const GREEN = "57deb4"
const ORIGIN = Vector3(0.27,0,-0.571)
var height = 1.24
var channel
var idle
var switched
var rotor
var lamp
var style
var is_done = false

func build(mode,index,material):
	style = mode
	var body = G.new()
	var task = G.new()
	var done = G.new()
	_plinth(body)
	for pair in [[task,AMBER],[done,GREEN]]:
		var color = G.tone(pair[1],0.046)
		var g = pair[0]
		for side in [-1,1]:
			g.box(Vector3(0.816*side,0.032,0.41),Vector3(0.046,0.019,0.38),color)
			g.box(Vector3(0.727*side,0.032,0.60),Vector3(0.222,0.019,0.048),color)
		g.box(ORIGIN+Vector3(0,0.136,0.238),Vector3(0.353,0.038,0.027),color)
	match mode:
		"hold":
			height = 1.86
			_lantern(body,task,material)
		"carry":
			height = 0.89
			_container(body)
		"relay":
			height = 1.56
			_valve(body,task,done)
		_:
			height = 1.48
			_console(body,task,done,index,mode=="final")
	body.spawn(self,material,"Service cabinet")
	idle = task.spawn(self,material,"Attention")
	switched = done.spawn(self,material,"Online")
	if mode=="carry":
		channel = capsule(material)
		channel.position = ORIGIN+Y*0.582
		add_child(channel)
	set_status(false,false)
	return self

func set_status(complete,carried):
	visible = not carried
	is_done = complete
	idle.visible = not complete
	switched.visible = complete
	if rotor:
		rotor.visible = not complete
	if lamp:
		lamp.visible = not complete

func _process(delta):
	if rotor and not is_done:
		rotor.rotation.y += delta*1.16

func _plinth(g):
	g.box(Vector3(0,0.013,0),Vector3(1.68,0.029,1.28),IRON)
	for j in 13:
		g.box(Vector3(-0.751+0.125*j,0.028,0),
			Vector3(0.078,0.009,1.205),STEEL if j%2==0 else "596668")
	for side in [-1,1]:
		g.box(Vector3(0.824*side,0.031,-0.15),Vector3(0.064,0.021,1.023),NICKEL)
		g.box(Vector3(0.849*side,0.045,-0.73),Vector3(0.147,0.089,0.286),IRON)
		for z in [-0.794,-0.678]:
			var p = Vector3(0.848*side,0.089,z)
			g.pipe(p,p+Y*0.025,0.038,0.038,NICKEL,6)
	g.panel(ORIGIN+Y*0.102,Vector3(0.865,0.183,0.46),IRON,0.052,0.017)
	g.panel(ORIGIN+Y*0.211,Vector3(0.814,0.074,0.423),STEEL,0.027,0.011)

func _console(g,task,done,index,last):
	var accent = COPPER if last else PAINT
	var p = ORIGIN
	g.panel(p+Y*0.575,Vector3(0.61,0.785,0.357),NICKEL,0.065,0.019)
	g.panel(p+Vector3(0,0.61,0.181),Vector3(0.481,0.446,0.039),STEEL,0.037,0.008)
	for j in 6:
		g.box(p+Vector3(0,0.489+j*0.043,0.21),Vector3(0.293,0.019,0.022),IRON)
	var panel = p+Vector3(0,1.116,0.027)
	var tilt = Basis(X,-0.21)
	g.panel(panel,Vector3(0.824,0.69,0.319),IRON,0.076,0.029,tilt)
	g.panel(panel+tilt.z*0.156,Vector3(0.687,0.558,0.044),STEEL,0.045,0.013,tilt)
	g.panel(panel+tilt.z*0.187+tilt.y*0.04,Vector3(0.584,0.342,0.037),BLACK,0.027,0.006,tilt)
	for item in [[task,AMBER],[done,GREEN]]:
		var status = G.tone(item[1],0.033)
		var screen = item[0]
		var center = panel+tilt.z*0.211+tilt.y*0.04
		for j in 7:
			var h = 0.06+float((index+3*j)%6)*0.031
			screen.box(center+tilt.x*(-0.208+j*0.069)+tilt.y*(h*0.5-0.113),Vector3(0.032,h,0.011),status,tilt)
		screen.box(panel+tilt.z*0.184-tilt.y*0.195,Vector3(0.193,0.023,0.018),status,tilt)
		screen.box(p+Vector3(0,1.488,-0.072),Vector3(0.408,0.052,0.073),status)
	for side in [-1,1]:
		g.box(panel+X*0.411*side,Vector3(0.072,0.525,0.333),accent,tilt)
		g.cable(p+Vector3(0.34*side,0.88,-0.052),p+Vector3(0.588*side,-0.037,0.284),p+Vector3(0.346*side,0.152,0.113),0.032,LINE)
		if last:
			var tower = p+Vector3(0.514*side,0.218,-0.052)
			g.pipe(tower,tower+Y*1.361,0.091,0.091,STEEL)
			for j in 7:
				var a = tower+Y*(0.15+j*0.145)
				g.pipe(a,a+Y*0.091,0.124,0.124,COPPER,12)
			task.pipe(tower+Y*1.301,tower+Y*1.39,0.111,0.106,G.tone(AMBER,0.024))
			done.pipe(tower+Y*1.301,tower+Y*1.39,0.111,0.106,G.tone(GREEN,0.024))
		for k in 3:
			g.box(panel+tilt.z*0.196-tilt.y*0.189+X*side*(0.155+k*0.057),Vector3(0.034,0.052,0.018),accent,tilt)

func _lantern(g,task,material):
	var p = ORIGIN
	g.pipe(p+Y*0.241,p+Y*1.098,0.187,0.144,STEEL,16)
	for i in 5:
		var hub = p+Y*(0.284+i*0.141)
		g.pipe(hub,hub+Y*0.082,0.194-i*0.006,0.194-i*0.006,PAINT if i%2 else CREAM,14)
	g.pipe(p+Y*1.004,p+Y*1.151,0.194,0.369,IRON,18)
	g.pipe(p+Y*1.151,p+Y*1.197,0.381,0.381,COPPER,18)
	var glass = G.tone("ffce70",0.052)
	for j in 6:
		var lens = p+Y*(1.214+j*0.074)
		task.pipe(lens,lens+Y*0.064,0.274,0.29,glass,24)
		g.pipe(lens-Y*0.01,lens,0.283,0.279,LENS,22)
	for i in 6:
		var r = Vector3(cos(TAU*i/6),0,sin(TAU*i/6))*0.349
		g.pipe(p+r+Y*1.168,p+r+Y*1.679,0.018,0.018,STEEL,6)
	g.pipe(p+Y*1.657,p+Y*1.7,0.406,0.399,IRON,20)
	g.pipe(p+Y*1.70,p+Y*1.798,0.38,0.099,COPPER,18)
	g.pipe(p+Y*1.79,p+Y*1.849,0.082,0.076,STEEL)
	var hood = G.new()
	for j in range(-3,4):
		var a = j*0.246
		var d = Vector3(sin(a),0,cos(a))
		hood.box(d*0.311,Vector3(0.08,0.43,0.042),PAINT,Basis(Y,a))
	rotor = hood.spawn(self,material,"Fresnel shutter",false)
	rotor.position = p+Y*1.429
	lamp = OmniLight3D.new()
	lamp.light_color = Color("ffb367")
	lamp.omni_range = 7.42
	lamp.light_energy = 4.28
	lamp.position = p+Vector3(0,1.41,0.34)
	add_child(lamp)

func _container(g):
	g.panel(ORIGIN+Y*0.322,Vector3(0.803,0.24,0.463),NICKEL,0.057,0.015)
	g.panel(ORIGIN+Vector3(0,0.614,-0.244),Vector3(0.802,0.505,0.106),STEEL,0.031,0.015,Basis(X,-0.16))
	for x in [-0.292,0.292]:
		g.panel(ORIGIN+Vector3(x,0.49,0),Vector3(0.089,0.183,0.419),IRON,0.025,0.011)

static func capsule(material):
	var g = G.new()
	g.pipe(X*-0.266,X*0.266,0.128,0.128,PAINT,18)
	for sign_x in [-1,1]:
		g.pipe(X*sign_x*0.246,X*sign_x*0.284,0.151,0.15,STEEL,16)
		g.pipe(X*sign_x*0.284,X*sign_x*0.319,0.148,0.113,BLACK,14)
		g.pipe(X*sign_x*0.149,X*sign_x*0.178,0.131,0.134,G.tone("a3fff2",0.024),16)
	for j in 8:
		var a = j*TAU/8
		var p = Vector3(0,cos(a),sin(a))*0.128
		g.box(p,Vector3(0.241,0.015,0.031),IRON,Basis(X,a))
	g.box(Vector3(0,0,0.136),Vector3(0.207,0.074,0.029),CREAM)
	var obj = MeshInstance3D.new()
	obj.name = "Record cylinder"
	obj.mesh = g.mesh(material)
	return obj

func _valve(g,task,done):
	var p = ORIGIN
	g.pipe(p+Y*0.21,p+Y*1.15,0.173,0.152,COPPER,16)
	for j in [0.31,0.77,1.066]:
		g.pipe(p+Y*j,p+Y*(j+0.079),0.246,0.236,STEEL,16)
	for j in range(8):
		var a = j*TAU/8
		var q = p+Vector3(cos(a),0,sin(a))*0.193
		g.pipe(q+Y*0.76,q+Y*0.879,0.022,0.022,NICKEL,6)
	var dial = p+Vector3(0,1.29,0.081)
	g.pipe(dial-Z*0.155,dial+Z*0.091,0.263,0.279,IRON,20)
	g.pipe(dial+Z*0.091,dial+Z*0.112,0.247,0.247,CREAM,20)
	for j in range(-5,6):
		var dir = Vector3(sin(j*0.416),cos(j*0.416),0)
		g.pipe(dial+dir*0.172+Z*0.121,dial+dir*0.231+Z*0.121,0.011,0.011,STEEL,5)
	task.beam(dial+Z*0.13,dial+Vector3(-0.158,0.071,0.13),0.024,0.025,"cf5130")
	done.beam(dial+Z*0.13,dial+Vector3(0.121,0.101,0.13),0.024,0.025,"168e86")
	var wheel = p+Vector3(0,0.686,0.26)
	g.pipe(wheel-Z*0.25,wheel+Z*0.069,0.074,0.063,IRON,10)
	g.hoop(wheel,X*0.281,Y*0.281,0.041,PAINT,24)
	for j in 6:
		var dir = Vector3(sin(TAU*j/6),cos(TAU*j/6),0)
		g.pipe(wheel,wheel+dir*0.29,0.021,0.021,PAINT)
	task.pipe(wheel+Z*0.071,wheel+Z*0.081,0.044,0.045,G.tone(AMBER,0.04))
	done.pipe(wheel+Z*0.071,wheel+Z*0.081,0.044,0.045,G.tone(GREEN,0.04))
