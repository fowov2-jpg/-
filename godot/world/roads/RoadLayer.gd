extends Node2D
var catalog: Dictionary={}
var detailed=false
var xs: Array=[]
var ys: Array=[]
func setup(data: Dictionary):
	catalog=data
	# These axes are exactly the original city-layout.js road axes.
	for i in range(17):
		xs.append(i*708.0)
	for i in range(8):
		ys.append(i*874.0)
		ys.append(i*874.0+434.0)
	ys.append(float(catalog.height))
	queue_redraw()
func set_detail(enabled: bool):
	if detailed!=enabled:
		detailed=enabled
		queue_redraw()
func _draw():
	if catalog.is_empty():
		return
	for x in xs:
		var p=Vector2(x,0)
		var q=Vector2(x,catalog.height)
		draw_line(p,q,Color("#607675"),52)
		draw_line(p,q,Color("#30464f"),46)
		if detailed:
			draw_dashed_line(p,q,Color("#809597"),2.0,16.0,true)
	for y in ys:
		var p=Vector2(0,y)
		var q=Vector2(catalog.width,y)
		draw_line(p,q,Color("#607675"),52)
		draw_line(p,q,Color("#30464f"),46)
		if detailed:
			draw_dashed_line(p,q,Color("#809597"),2.0,16.0,true)
	if detailed:
		for x in xs:
			for y in ys:
				var p=Vector2(x,y)
				draw_rect(Rect2(p-Vector2(23,23),Vector2(46,46)),Color("#30464f"))
				for k in range(-16,17,5):
					for side in [-1,1]:
						draw_rect(Rect2(p+Vector2(k,side*29),Vector2(3,8)),Color("#a5b8b5"))
						draw_rect(Rect2(p+Vector2(side*29,k),Vector2(8,3)),Color("#a5b8b5"))
	for b in catalog.bridges:
		draw_set_transform(Vector2(b.x,b.y),float(b.angle))
		draw_rect(Rect2(-b.length/2,-26,b.length,52),Color("#849b99"))
		draw_rect(Rect2(-b.length/2,-22,b.length,44),Color("#3d555c"))
		draw_set_transform(Vector2.ZERO)
