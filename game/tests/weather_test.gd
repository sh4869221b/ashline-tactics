extends RefCounted

const Board = preload("res://core/board.gd")
const Berth = preload("res://view/berth.gd")
const Weather = preload("res://view/weather.gd")

static func run(test):
	var grid = Board.new().generate(1)
	var cells = grid.cells
	var field = Weather._surface_map(cells)
	var all_correct = true
	var rims = true
	for i in Board.SIZE:
		var v = Board.point(i)
		var cell = cells[i]
		var data = field.get_pixelv(v)
		var h = Weather.SEA if cell.kind=="pool" else Board.STEP*cell.level+Board.height_of(cell)
		if absf(data.r*7.0+Weather.SEA-h)>0.03 or (data.g>0.5)!=cell.inside:
			all_correct = false
		var pos = Board.world(cells,i)
		if v.y==0 and not is_same(cell,Berth.shore_cell(cells,0,pos.x)): rims = false
		if v.x==0 and not is_same(cell,Berth.shore_cell(cells,1,-pos.z)): rims = false
		if v.y==Board.D-1 and not is_same(cell,Berth.shore_cell(cells,2,-pos.x)): rims = false
		if v.x==Board.W-1 and not is_same(cell,Berth.shore_cell(cells,3,pos.z)): rims = false
	test.verify(rims,"each rotated quay follows its actual edge")
	test.verify(all_correct,"rain respects relief, pools, walls and interiors")
	test.verify(Berth.shore_cell(cells,0,0.0).kind == "pool","canal clear at north bank")
	var lamp = Board.at(2,2)
	var floor_y = cells[lamp].level*Board.STEP
	var value = field.get_pixel(2,2).r*7.0+Weather.SEA
	test.verify(value > floor_y+2.2,"rain falls on raised pillar")
	cells[lamp].kind = "rubble"
	var changed = Weather._surface_map(cells)
	test.verify(absf(changed.get_pixel(2,2).r*7.0+Weather.SEA-floor_y)<0.03,"rain falls through destroyed cover")
