extends SceneTree
const Motion=preload("res://world/units/RouteMotion.gd")
const Layout=preload("res://world/units/MarkerLayout.gd")
func _initialize():
	var path=[[0,0],[100,0],[100,100],[200,100]]
	var curve=Motion.bake(path)
	if Motion.pose(curve,0).point!=Vector2.ZERO or Motion.pose(curve,1).point!=Vector2(200,100) or curve.length>=300:
		push_error("Rounded route changed endpoint or corner geometry")
		quit(1)
		return
	var previous=Motion.pose(curve,0)
	for i in range(1,1001):
		var current=Motion.pose(curve,i/1000.0)
		if current.point.distance_to(previous.point)>0.4 or absf(angle_difference(previous.angle,current.angle))>0.25:
			push_error("Vehicle motion jumps")
			quit(1)
			return
		previous=current
	if Motion.pose(Motion.bake([[1,2],[1,2]]),0.5).point!=Vector2(1,2):
		push_error("Stationary route is invalid")
		quit(1)
		return
	var tail=Motion.tail(curve,0.5)
	if tail[0].distance_to(Motion.pose(curve,0.5).point)>0.001 or tail[-1]!=Vector2(200,100):
		push_error("Remaining route differs from actual vehicle")
		quit(1)
		return
	var occupied=[]
	for point in [Vector2(180,200),Vector2(180,215),Vector2(180,230)]:
		var rect=Layout.place(point,Vector2(56,44),Rect2(6,6,400,580),occupied)
		for other in occupied:
			if rect.grow(2).intersects(other):
				push_error("Overlapping dispatch symbols")
				quit(1)
				return
		occupied.append(rect)
	print("NATIVE MOTION: rounded routes, remaining route, stationary vehicle and separated 56x44 markers")
	quit(0)
