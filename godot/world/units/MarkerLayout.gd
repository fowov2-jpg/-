extends RefCounted
# Screen-space map symbols may move a short distance from their true anchor.
# The real vehicle position never changes; a leader links the symbol to it.
static func place(anchor: Vector2,extent: Vector2,bounds: Rect2,occupied: Array) -> Rect2:
	var candidates=[Vector2.ZERO,Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1),Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1),Vector2(-2,0),Vector2(2,0),Vector2(0,-2),Vector2(0,2)]
	var best=Rect2(anchor-extent/2,extent)
	var score=INF
	for delta in candidates:
		var p=anchor+Vector2(delta.x*(extent.x+7),delta.y*(extent.y+7))-extent/2
		p.x=clampf(p.x,bounds.position.x,maxf(bounds.position.x,bounds.end.x-extent.x))
		p.y=clampf(p.y,bounds.position.y,maxf(bounds.position.y,bounds.end.y-extent.y))
		var rect=Rect2(p,extent)
		var overlaps=0.0
		for other in occupied:
			if rect.grow(3).intersects(other):
				var intersection=rect.grow(3).intersection(other)
				overlaps+=intersection.size.x*intersection.size.y+100.0
		var cost=rect.get_center().distance_squared_to(anchor)+overlaps*200.0
		if cost<score:
			best=rect
			score=cost
	return best
