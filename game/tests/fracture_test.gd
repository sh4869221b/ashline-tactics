extends RefCounted

const Board = preload("res://core/board.gd")
const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Book = preload("res://core/archive.gd")
const Port = preload("res://view/world.gd")
const Props = preload("res://view/fixtures.gd")

static func _geometry(test,kind,v,join_end):
	var mesh = Props.make("rubble",v,null,join_end,kind)
	var bounds = mesh.get_aabb()
	var label = kind+" "+str(v)+" corner "+str(join_end)
	var arrays = mesh.surface_get_arrays(0)
	var normals = arrays[Mesh.ARRAY_NORMAL]
	var verts = arrays[Mesh.ARRAY_VERTEX]
	var ids = arrays[Mesh.ARRAY_INDEX]
	var ok = true
	for i in range(0,ids.size(),3):
		var a = verts[ids[i]]
		var b = verts[ids[i+1]]
		var c = verts[ids[i+2]]
		var n = (c-a).cross(b-a)
		if not n.is_finite() or n.length_squared()<1e-16 or n.dot(normals[ids[i]])<=0.0:
			printerr("Inverted debris ",label," ",i)
			ok = false
			break
	test.verify(ok,"fracture mesh "+label)
	var extent = Board.TILE*0.5
	var fits = bounds.end.x<=extent and bounds.end.z<=extent and bounds.position.x>=-extent and bounds.position.z>=-extent
	if not fits or bounds.end.y>=0.55:
		printerr("Remnant bounds ",label," ",bounds)
	test.verify(fits and bounds.end.y<0.55,"debris stays inside its tile and below cover "+label)
	for p in verts:
		if Vector2(p.x,p.z).length()<0.326 and p.y>0.118:
			printerr("Blocked path ",label," ",p)
			ok = false
			break
	test.verify(ok,"centre clear "+label)

static func _contact(test):
	var fx = preload("res://view/effects.gd").new()
	var plan = Board.new().generate(1)
	var deck = plan.cells
	fx.deck = deck
	var raised = Board.world(deck,Board.at(2,3))
	var pool = Board.world(deck,Board.at(7,0))
	var lower = Board.world(deck,Board.at(6,0))
	var high = Board.world(deck,Board.at(5,0))
	var block = Board.at(11,2)
	test.verify(is_equal_approx(fx.floor_height(deck,raised),Board.STEP),"impact follows elevation")
	test.verify(is_equal_approx(fx.floor_height(deck,pool),fx.SEA),"impact reaches waterline")
	test.verify(is_equal_approx(fx.floor_height(deck,Vector3(300,0,-80)),fx.SEA),"outside the pier")
	test.verify(is_equal_approx(fx.floor_height(deck,Board.world(deck,block)),Board.height_of(deck[block])),"intact fixture top")
	deck[block].kind = "rubble"
	test.verify(is_zero_approx(fx.floor_height(deck,Board.world(deck,block))),"shattered fixture at ground level")
	var piece = Node3D.new()
	var f = {"obj":piece,"rest":0.05,"spark":false,"spin":Vector3.ONE,"velocity":Vector3(-4,-0.3,0)}
	piece.position = lower.lerp(high,0.499)
	piece.position.y = 0.52
	fx._advance(f,0.01)
	test.verify(f.velocity.x>0.0 and piece.position.y<0.59,"a cliff turns a low fragment back")
	piece.position = pool+Vector3.UP*0.26
	f.velocity = Vector3.DOWN
	var alive = true
	for i in 90:
		alive = fx._advance(f,1.0/90.0)
		if not alive: break
	test.verify(not alive,"sinks on contact")
	piece.position = raised+Vector3.UP*0.156
	f.velocity = Vector3.DOWN*1.45
	var bounced = false
	for i in 12:
		fx._advance(f,1.0/90.0)
		if f.velocity.y>0.0:
			bounced = true
			break
	test.verify(bounced and piece.position.y>=Board.STEP+0.049,"raised deck rebound")
	piece.free()
	fx.free()

static func run(test):
	_contact(test)
	for kind in Board.BLOCKS+Board.SHORT:
		for v in 4:
			_geometry(test,kind,v,0)
			if kind=="wall":
				_geometry(test,kind,v,-1)
				_geometry(test,kind,v,1)
	var book = Book.new("user://fracture-unused")
	var c = Campaign.create()
	var b = Mission.new().start(c)
	var k = Board.at(7,8)
	var plan = b.forecast(3,"charge",k)
	test.verify(plan.legal and not b.s.cells[k].has("former"),"preview does not change construction")
	test.verify(b.act(3,"charge",k) and b.s.cells[k].get("former")=="wall","local wall material survives")
	test.verify(book.valid({"campaign":c,"battle":b.s}),"accept material")
	var port = Port.new()
	port.battle = b
	var prior = b.s.cells[k].duplicate()
	b.s.cells[k].erase("former")
	test.verify(port._remnant(b.s.cells[k],k)=="wall" and not b.s.cells[k].has("former"),"read original wall on a preview save")
	test.verify(book.valid({"campaign":c,"battle":b.s}),"keep old format")
	b.s.cells[k].former = "pool"
	test.verify(not book.valid({"campaign":c,"battle":b.s}),"no invalid source material")
	b.s.cells[k] = prior
	test.verify(Board.reach(b.s.cells,b.s.units,b.s.units[3].pos,20).cost.has(k) and Board.strength(prior)==0,"walk remains available through the broken wall")
	port.free()
