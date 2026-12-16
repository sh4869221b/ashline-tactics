extends RefCounted

const Board = preload("res://core/board.gd")
const Steps = preload("res://view/steps.gd")

static func _edges(cells):
	var result = []
	for k in Board.SIZE:
		if not Board.walkable(cells[k]):
			continue
		for j in Board.adjacent(k):
			if Board.walkable(cells[j]) and cells[k].level==cells[j].level+1:
				result.append(Vector2i(k,j))
	result.sort()
	return result

static func run(test):
	for index in 6:
		var cells = Board.new().generate(index).cells
		for clear in [false,true]:
			if clear:
				for cell in cells:
					if Board.strength(cell)>0:
						cell.kind = "rubble"
			var expected = _edges(cells)
			var actual = []
			var flights = Steps.flights(cells)
			for span in flights:
				for j in span.tiles:
					var p = Board.point(span.first)+span.across*j
					var q = p+span.down
					actual.append(Vector2i(Board.at(p.x,p.y),Board.at(q.x,q.y)))
			actual.sort()
			test.verify(actual==expected,"exact stair coverage at district "+str(index))
			test.verify(flights.size()<=actual.size(),"group adjacent entrances")
