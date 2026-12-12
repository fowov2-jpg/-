extends Control
signal crew_selected(id: int)
signal incident_selected
var sim
const WORLD = preload("res://world/CityWorld.tscn")
var world_view: SubViewport
var world_scene
var camera_center=Vector2.INF
var camera_zoom=-1.0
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
var overview = false
var district_points = PackedVector2Array()
const COLORS = [Color("#61bce9"),Color("#eac477"),Color("#72cf9d")]
var old_fleet: Texture2D
func setup(model):
	sim = model
	setup_world()
	fleet = load("res://assets/fleet-reference.png")
	old_fleet=load("res://assets/fleet-atlas.webp")
	for id in sim.catalog.areas[0].groups[0].ids:
		var h=sim.catalog.homes[int(id)]
		district_points.append(Vector2(h.x,h.y))
	center = vec(sim.state.crews[0].point) + Vector2(0,100)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(on_resize)
	on_resize()
	queue_redraw()
func setup_world():
	var container=SubViewportContainer.new()
	container.mouse_filter=Control.MOUSE_FILTER_IGNORE
	container.stretch=true
	container.show_behind_parent=true
	add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_view=SubViewport.new()
	world_view.world_2d=World2D.new()
	world_view.disable_3d=true
	world_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	container.add_child(world_view)
	world_scene=WORLD.instantiate()
	world_view.add_child(world_scene)
	world_scene.setup(sim.catalog)
func on_resize():
	if sim==null or world_scene==null or size.x<2 or size.y<2:
		return
	zoom=maxf(zoom,minimum_zoom())
	clamp_camera()
	sync_camera(true)
	queue_redraw()
func minimum_zoom() -> float:
	return maxf(0.035,maxf(size.x/float(sim.catalog.width),size.y/float(sim.catalog.height)))
func sync_camera(force=false):
	if not is_instance_valid(world_scene):
		return
	if force or center!=camera_center or zoom!=camera_zoom:
		world_scene.set_view(center,zoom)
		camera_center=center
		camera_zoom=zoom
		world_view.render_target_update_mode=SubViewport.UPDATE_ONCE
func fit_points(points: PackedVector2Array, padding: float):
	if points.is_empty():
		return
	var bounds=Rect2(points[0],Vector2.ZERO)
	for p in points:
		bounds=bounds.expand(p)
	center=bounds.get_center()
	var available=Vector2(maxf(size.x,330),maxf(size.y,330))-Vector2(padding,padding)
	zoom=clampf(minf(available.x/maxf(100,bounds.size.x),available.y/maxf(100,bounds.size.y)),0.035,0.9)
	zoom=maxf(zoom,minimum_zoom())
	clamp_camera()
	queue_redraw()
func fit_area():
	fit_points(district_points,85)
func fit_dispatch():
	var points=PackedVector2Array()
	for cr in sim.state.crews:
		points.append(pose(cr).point)
	for c in sim.state.calls:
		points.append(vec(c.point))
	for h in sim.state.houses:
		var home=sim.catalog.homes[int(h.id)]
		points.append(Vector2(home.x,home.y))
	fit_points(points,115)
	zoom=maxf(minimum_zoom(),minf(zoom,0.55))
	clamp_camera()
	queue_redraw()
func vec(a) -> Vector2:
	return Vector2(float(a[0]),float(a[1]))
func project(p: Vector2) -> Vector2:
	return (p-center)*zoom+size/2
func change_zoom(f: float,anchor: Vector2):
	var world: Vector2 = center+(anchor-size/2)/zoom
	zoom = clampf(zoom*f,minimum_zoom(),1.25)
	center = world-(anchor-size/2)/zoom
	clamp_camera()
	queue_redraw()
func clamp_camera():
	var world=Vector2(sim.catalog.width,sim.catalog.height)
	var half=size/(2.0*zoom)
	center.x=world.x/2 if half.x*2>=world.x else clampf(center.x,half.x,world.x-half.x)
	center.y=world.y/2 if half.y*2>=world.y else clampf(center.y,half.y,world.y-half.y)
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
func marker(p: Vector2,service: int,critical: bool):
	var color=COLORS[service]
	draw_circle(p+Vector2(0,2),18,Color(0,0,0,.32))
	draw_circle(p,17,Color("#142835"))
	draw_arc(p,16,0,TAU,32,color,2.4,true)
	if service==0:
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-10),p+Vector2(-6,0),p+Vector2(-6,5),p+Vector2(0,8),p+Vector2(6,5),p+Vector2(6,0)]),color)
	elif service==1:
		draw_colored_polygon(PackedVector2Array([p+Vector2(2,-11),p+Vector2(-8,2),p+Vector2(-1,2),p+Vector2(-3,11),p+Vector2(8,-3),p+Vector2(1,-3)]),color)
	else:
		draw_line(p+Vector2(-7,7),p+Vector2(4,-4),color,4,true)
		draw_arc(p+Vector2(4,-4),5,0.1,PI*1.6,16,color,3,true)
	if critical:
		draw_circle(p+Vector2(12,-12),4,Color("#ec7770"))
func caption_at(p: Vector2,text: String,color: Color):
	var font=ThemeDB.fallback_font
	var w=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+10
	var box=Rect2(p-Vector2(w/2,10),Vector2(w,20))
	draw_rect(box,Color("#142633e8"))
	draw_rect(box,color,false,1)
	draw_string(font,p+Vector2(-w/2+5,4),text,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#edf3ee"))
func _draw():
	if sim == null or not is_instance_valid(world_scene):
		return
	sync_camera()
	var screen=Rect2(Vector2.ZERO,size)
	if overview:
		var hull=Geometry2D.convex_hull(district_points)
		var boundary=PackedVector2Array()
		for q in hull:
			boundary.append(project(q))
		if boundary.size()>3:
			var fill_points=boundary.duplicate()
			if fill_points[0]==fill_points[-1]:
				fill_points.remove_at(fill_points.size()-1)
			draw_colored_polygon(fill_points,Color(0.20,0.66,0.44,0.16))
			draw_polyline(boundary,Color("#72cf9d"),2.2,true)
		for p in district_points:
			draw_circle(project(p),2.3,Color("#c1d5ca"))
		for house in sim.state.houses:
			var home=sim.catalog.homes[int(house.id)]
			var p=project(Vector2(home.x,home.y))
			draw_circle(p,6,Color("#142e2a"))
			draw_circle(p,3.8,Color("#83e7a9"))
		caption_at(project(Vector2(sim.catalog.areas[0].groups[0].x,sim.catalog.areas[0].groups[0].y)),"УЮТНЫЙ • 3 ДОГОВОРА",Color("#72cf9d"))
		return
	var font = ThemeDB.fallback_font
	for house in sim.state.houses:
		var h: Dictionary = sim.catalog.homes[int(house.id)]
		var p = project(Vector2(h.x,h.y))
		draw_circle(p,5,Color("#142e2a"))
		draw_circle(p,3,Color("#80d9b2"))
	for c in sim.state.calls:
		var p = project(vec(c.point))
		var eligible=selected>=0 and sim.reason(selected)==""
		var color=COLORS[int(c.service)]
		if c.status == "travel" or c.status == "repair" or eligible:
			var pts = PackedVector2Array()
			for v in c.out:
				pts.append(project(vec(v)))
			if pts.size()>1:
				draw_polyline(pts,Color("#0c1d2c"),6.0,true)
				draw_polyline(pts,color if c.status!="new" else Color(color.r,color.g,color.b,0.66),3.0,true)
		if eligible:
			draw_circle(p,26,Color(0.36,0.85,0.61,0.18))
			draw_arc(p,23,0,TAU,40,Color("#9aeab9"),2.0,true)
		marker(p,int(c.service),c.priority>=3 or sim.state.minute>c.due)
		if zoom>0.22:
			caption_at(p+Vector2(0,-30),str(maxi(0,int(c.due-sim.state.minute)))+" мин",COLORS[int(c.service)])
	for cr in sim.state.crews:
		var pp = pose(cr)
		var p = project(pp.point)
		var v: Dictionary = sim.state.vehicles[int(cr.vehicle)]
		var model: Dictionary = sim.catalog.models.filter(func(m):return m.id==v.model)[0]
		var a: Array = model.art.rect
		var l = clampf(model.length*zoom,18,100)
		var w = l*float(a[2])/float(a[3])
		if int(cr.id)==selected:
			draw_circle(p,maxf(19,l*.6),Color("#6bdeb738"))
			draw_arc(p,maxf(19,l*.6),0,TAU,32,Color("#8cedbc"),2,true)
		draw_set_transform(p,float(pp.angle)+PI/2)
		draw_texture_rect_region(fleet if model.art.kind=="topdown" else old_fleet,Rect2(-w/2,-l/2,w,l),Rect2(a[0],a[1],a[2],a[3]))
		draw_set_transform(Vector2.ZERO)
		var side=1 if int(cr.id)%2==0 else -1
		var tag=p+Vector2(side*(w/2+17),0)
		draw_line(p+Vector2(side*w/2,0),tag-Vector2(side*12,0),COLORS[int(cr.service)],1,true)
		caption_at(tag,"Б"+str(int(cr.id)+1),COLORS[int(cr.service)])
func tap(p: Vector2):
	if overview:
		return
	# After selection, an incident wins an overlapping hit. Otherwise
	# the nearest actual vehicle is selected without moving its world point.
	if selected>=0:
		for c in sim.state.calls:
			if p.distance_to(project(vec(c.point))) < 25:
				incident_selected.emit()
				return
	var nearest = -1
	var distance = 24.0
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
			var previous_mid: Vector2=(old[0]+old[1])/2
			var new_mid: Vector2=(now[0]+now[1])/2
			if before>1:
				change_zoom(now[0].distance_to(now[1])/before,previous_mid)
				center-=(new_mid-previous_mid)/zoom
				clamp_camera()
				queue_redraw()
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
