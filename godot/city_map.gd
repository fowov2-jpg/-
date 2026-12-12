extends Control
signal crew_selected(id: int)
signal incident_selected
var sim
var textures: Array = []
var fleet: Texture2D
var center = Vector2(2140,1600)
var zoom = 0.30
var selected = -1
var fingers: Dictionary = {}
var gesture = false
var down_at = Vector2.ZERO
var last = Vector2.ZERO
var mouse_down = false
var fraction = 0.0
func setup(model):
	sim = model
	for name in sim.catalog.art:
		textures.append(load("res://assets/districts/"+name))
	fleet = load("res://assets/fleet-reference.png")
	center = vec(sim.state.crews[0].point) + Vector2(0,100)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()
func vec(a) -> Vector2:
	return Vector2(float(a[0]),float(a[1]))
func project(p: Vector2) -> Vector2:
	return (p-center)*zoom+size/2
func change_zoom(f: float,anchor: Vector2):
	var world: Vector2 = center+(anchor-size/2)/zoom
	zoom = clampf(zoom*f,0.035,1.25)
	center = world-(anchor-size/2)/zoom
	clamp_camera()
	queue_redraw()
func clamp_camera():
	center.x = clampf(center.x,0,sim.catalog.width)
	center.y = clampf(center.y,0,sim.catalog.height)
func path_pose(path: Array,t: float) -> Dictionary:
	var length = 0.0
	for i in range(1,path.size()):
		length += vec(path[i-1]).distance_to(vec(path[i]))
	var remain = length*clampf(t,0,1)
	for i in range(1,path.size()):
		var a = vec(path[i-1])
		var b = vec(path[i])
		var d = a.distance_to(b)
		if d > 0 and remain <= d:
			return {"point":a.lerp(b,remain/d),"angle":(b-a).angle()}
		remain -= d
	return {"point":vec(path[-1]),"angle":-PI/2}
func pose(cr: Dictionary) -> Dictionary:
	if cr.status == "returning":
		return path_pose(cr.return_path,1.0-(cr.return_remaining-fraction)/cr.return_total)
	if not sim.state.calls.is_empty():
		var c: Dictionary = sim.state.calls[0]
		if cr.service == c.service:
			if cr.status == "travel":
				return path_pose(c.out,1.0-(c.remaining-fraction)/c.total)
			if cr.status == "repair":
				return path_pose(c.out,1.0)
	return {"point":vec(cr.point),"angle":-PI/2}
func region(tex: Texture2D,dst: Rect2,src: Rect2):
	var scale = Vector2(tex.get_width()/1536.0,tex.get_height()/1024.0)
	draw_texture_rect_region(tex,dst,Rect2(src.position*scale,src.size*scale))
func _draw():
	if sim == null or textures.is_empty():
		return
	var tw: float = sim.catalog.tile_width
	var th: float = sim.catalog.tile_height
	var screen = Rect2(Vector2.ZERO,size)
	for i in range(sim.catalog.layouts.size()):
		var layout: Dictionary = sim.catalog.layouts[i]
		var point = project(Vector2(i%8*tw,floori(i/8.0)*th))
		var dst = Rect2(point,Vector2(tw,th)*zoom)
		if not screen.intersects(dst):
			continue
		if layout.river != null:
			if layout.river.flip:
				draw_set_transform(point+Vector2(tw*zoom,0),0,Vector2(-1,1))
				region(textures[int(layout.kind)],Rect2(Vector2.ZERO,dst.size),Rect2(60,76,tw,th))
				draw_set_transform(Vector2.ZERO)
			else:
				region(textures[int(layout.kind)],dst,Rect2(60,76,tw,th))
		else:
			for q in range(4):
				var y = 434 if q>=2 else 0
				var x = (q%2)*708
				var h = 440 if q>=2 else 434
				region(textures[int(layout.quarters[q])],Rect2(point+Vector2(x,y)*zoom,Vector2(708,h)*zoom),Rect2(60+x,76+y,708,h))
	# Existing road axes (not decorative parking rectangles).
	for i in range(17):
		var x = i*708.0
		draw_line(project(Vector2(x,0)),project(Vector2(x,sim.catalog.height)),Color("#585f60"),maxf(1,46*zoom))
	for i in range(8):
		for dy in [0,434,874]:
			var y = i*874+dy
			draw_line(project(Vector2(0,y)),project(Vector2(sim.catalog.width,y)),Color("#585f60"),maxf(1,46*zoom))
	for b in sim.catalog.bridges:
		var p = project(Vector2(b.x,b.y))
		draw_set_transform(p,float(b.angle))
		draw_rect(Rect2(-b.length*zoom/2,-25*zoom,b.length*zoom,50*zoom),Color("#687174"))
		draw_set_transform(Vector2.ZERO)
	var font = ThemeDB.fallback_font
	for house in sim.state.houses:
		var h: Dictionary = sim.catalog.homes[int(house.id)]
		var p = project(Vector2(h.x,h.y))
		draw_circle(p,4,Color("#80d9b2"))
	for c in sim.state.calls:
		var p = project(vec(c.point))
		if c.status == "travel" or c.status == "repair":
			var pts = PackedVector2Array()
			for v in c.out:
				pts.append(project(vec(v)))
			if pts.size()>1:
				draw_polyline(pts,Color("#68c8ed"),3.0,true)
		draw_circle(p,18,Color("#162b3b"))
		draw_arc(p,18,0,TAU,32,Color("#f2c56f"),2,true)
		draw_string(font,p+Vector2(-5,5),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#ffdb91"))
	for cr in sim.state.crews:
		var pp = pose(cr)
		var p = project(pp.point)
		var v: Dictionary = sim.state.vehicles[int(cr.vehicle)]
		var model: Dictionary = sim.catalog.models.filter(func(m):return m.id==v.model)[0]
		var a: Array = model.art.rect
		var l = clampf(model.length*zoom,19,100)
		var w = l*float(a[2])/float(a[3])
		if int(cr.id)==selected:
			draw_circle(p,maxf(19,l*.6),Color("#6bdeb780"))
		draw_set_transform(p,float(pp.angle)+PI/2)
		draw_texture_rect_region(fleet,Rect2(-w/2,-l/2,w,l),Rect2(a[0],a[1],a[2],a[3]))
		draw_set_transform(Vector2.ZERO)
		draw_string(font,p+Vector2(13,-9),"Б"+str(int(cr.id)+1),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
func tap(p: Vector2):
	var nearest = -1
	var distance = 25.0
	for cr in sim.state.crews:
		var d = p.distance_to(project(pose(cr).point))
		if d < distance:
			nearest = int(cr.id)
			distance = d
	if nearest >= 0:
		crew_selected.emit(nearest)
		return
	for c in sim.state.calls:
		if p.distance_to(project(vec(c.point))) < 32:
			incident_selected.emit()
			return
func _gui_input(event):
	if sim == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
			if fingers.size()==1:
				down_at=event.position
				gesture=false
			else:
				gesture=true
		else:
			fingers.erase(event.index)
			if fingers.is_empty() and not gesture and event.position.distance_to(down_at)<12:
				tap(event.position)
		accept_event()
	elif event is InputEventScreenDrag and fingers.has(event.index):
		if fingers.size() == 2:
			var old = fingers.values()
			var before: float = old[0].distance_to(old[1])
			fingers[event.index]=event.position
			var now = fingers.values()
			if before>1:
				change_zoom(now[0].distance_to(now[1])/before,(now[0]+now[1])/2)
		else:
			fingers[event.index]=event.position
			if event.position.distance_to(down_at)>12:
				gesture=true
			if gesture:
				center-=event.relative/zoom
				clamp_camera()
				queue_redraw()
		accept_event()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			change_zoom(1.15,event.position)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			change_zoom(1/1.15,event.position)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			mouse_down=event.pressed
			if mouse_down:
				down_at=event.position
			elif event.position.distance_to(down_at)<12:
				tap(event.position)
		accept_event()
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and mouse_down:
		center-=event.relative/zoom
		clamp_camera()
		queue_redraw()
