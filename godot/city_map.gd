extends Control
signal crew_selected(id: int)
signal incident_selected
var sim
const WORLD = preload("res://world/CityWorld.tscn")
const Worksite = preload("res://world/units/Worksite.gd")
const Motion = preload("res://world/units/RouteMotion.gd")
const Layout = preload("res://world/units/MarkerLayout.gd")
const Addresses = preload("res://world/AddressLabels.gd")
var address_labels=Addresses.new()
var curves: Dictionary={}
var marker_styles: Dictionary={}
var role_textures: Array[Texture2D]=[]
var base_icon: Texture2D=preload("res://assets/ui/base.svg")
const DETAIL_ZOOM=0.68
# Fleet art uses the same scale while parked, driving and working. This keeps
# its full body inside the authored road width, including passing a parked van.
const MAP_VEHICLE_SCALE=0.75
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
var bottom_occlusion=0.0
var district_points = PackedVector2Array()
var parking_bays = PackedVector2Array()
const COLORS = [Color("#61bce9"),Color("#eac477"),Color("#72cf9d")]
var old_fleet: Texture2D
func setup(model):
	sim = model
	setup_world()
	fleet = load("res://assets/fleet-reference.png")
	old_fleet=load("res://assets/fleet-atlas.webp")
	address_labels.setup(sim.catalog.homes)
	for crew in sim.catalog.initial.crews:
		parking_bays.append(vec(crew.point))
	for icon_name in ["water","power","repair"]:
		role_textures.append(load("res://assets/ui/"+icon_name+".svg"))
	for id in sim.catalog.areas[int(sim.state.region)].groups[int(sim.state.district)].ids:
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
	world_view.transparent_bg=true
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
	if overview:
		return 0.035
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
	if points.is_empty() or size.x<2 or size.y<2:
		return
	var bounds=Rect2(points[0],Vector2.ZERO)
	for p in points:
		bounds=bounds.expand(p)
	var usable=Rect2(0,112,size.x,maxf(140,size.y-112-bottom_occlusion)) if not overview else Rect2(Vector2.ZERO,size)
	var available=usable.size-Vector2(padding,padding)
	zoom=clampf(minf(available.x/maxf(100,bounds.size.x),available.y/maxf(100,bounds.size.y)),minimum_zoom(),0.85)
	center=bounds.get_center()-(usable.get_center()-size/2)/zoom
	clamp_camera()
	queue_redraw()
func fit_area():
	fit_points(district_points,82)
func fit_dispatch():
	var points=PackedVector2Array()
	for cr in sim.state.crews:
		points.append(pose(cr).point)
	for c in sim.state.calls:
		points.append(vec(c.point))
		if c.status in ["new","travel"]:
			for point in c.out:
				points.append(vec(point))
	fit_points(points,85)
	zoom=maxf(minimum_zoom(),minf(zoom,0.65))
	clamp_camera()
	queue_redraw()
func ensure_visible(point: Vector2, padding=30.0):
	var usable=Rect2(32,110,maxf(44,size.x-96),maxf(70,size.y-124-bottom_occlusion))
	var projected=project(point)
	var desired=Vector2(clampf(projected.x,usable.position.x+padding,usable.end.x-padding),clampf(projected.y,usable.position.y+padding,usable.end.y-padding))
	center+=(projected-desired)/zoom
	clamp_camera()
	queue_redraw()
func focus_unit(id: int):
	if id<0 or id>=sim.state.crews.size():
		return
	zoom=0.82
	center=pose(sim.state.crews[id]).point+Vector2(0,bottom_occlusion/(2*zoom))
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
	if overview:
		# District centering must not be pushed to the city edge by a tall phone.
		center.x=clampf(center.x,0.0,float(sim.catalog.width))
		center.y=clampf(center.y,0.0,float(sim.catalog.height))
		return
	var world=Vector2(sim.catalog.width,sim.catalog.height)
	var half=size/(2.0*zoom)
	center.x=world.x/2 if half.x*2>=world.x else clampf(center.x,half.x,world.x-half.x)
	center.y=world.y/2 if half.y*2>=world.y else clampf(center.y,half.y,world.y-half.y)
func cached_curve(path: Array) -> Dictionary:
	var key=JSON.stringify(path)
	if not curves.has(key):
		if curves.size()>24:
			curves.clear()
		curves[key]=Motion.bake_road(path,parking_bays)
	return curves[key]
func path_pose(path: Array,t: float) -> Dictionary:
	return Motion.pose(cached_curve(path),t)
func pose(cr: Dictionary) -> Dictionary:
	if cr.status == "returning":
		return path_pose(cr.return_path,1.0-(cr.return_remaining-fraction)/cr.return_total)
	for c in sim.state.calls:
		if cr.id == c.get("crew",c.service) and c.status!="new":
			if cr.status == "travel":
				return path_pose(c.out,1.0-(c.remaining-fraction)/c.total)
			if cr.status in ["inspection","repair"]:
				return path_pose(c.out,1.0)
	return {"point":vec(cr.point),"angle":-PI/2}
func rounded_box(rect: Rect2,color: Color,border: Color=Color.TRANSPARENT,radius=7):
	var key=str(color)+":"+str(border)+":"+str(radius)
	if not marker_styles.has(key):
		var stylebox=StyleBoxFlat.new()
		stylebox.bg_color=color
		stylebox.border_color=border
		stylebox.set_border_width_all(1 if border.a>0 else 0)
		stylebox.set_corner_radius_all(radius)
		marker_styles[key]=stylebox
	draw_style_box(marker_styles[key],rect)
func caption_extent(text: String) -> Vector2:
	var font=ThemeDB.fallback_font
	return Vector2(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+14,20)
func caption_at(p: Vector2,text: String,color: Color):
	var font=ThemeDB.fallback_font
	var extent=caption_extent(text)
	var box=Rect2(p-extent/2,extent)
	rounded_box(box,Color("#122630ee"),Color.TRANSPARENT,5)
	draw_string(font,p+Vector2(-extent.x/2+7,4),text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)
func marker(p: Vector2,call: Dictionary,eligible: bool):
	var service=int(call.service)
	var color=COLORS[service]
	var overdue=sim.state.minute>call.due
	var border=Color("#ed827a") if overdue else color
	if eligible:
		draw_circle(p,25,Color("#78dab52c"))
		draw_arc(p,24,0,TAU,40,Color("#a0efbe"),2.0,true)
	draw_circle(p+Vector2(0,3),19,Color(0,0,0,.30))
	draw_circle(p,18,Color("#142a36"))
	draw_arc(p,17,0,TAU,40,border,2.1,true)
	draw_texture_rect(role_textures[service],Rect2(p-Vector2(10,10),Vector2(20,20)),false)
	if call.status in ["inspection","repair"]:
		var done=clampf(1.0-(sim.stage_remaining(call)-fraction)/maxf(1.0,sim.stage_total(call)),0.0,1.0)
		if done>0:
			draw_arc(p,21,-PI/2,-PI/2+TAU*done,40,Color("#8be1b1"),3.0,true)
	elif call.status=="new":
		var minutes=int(call.due-sim.state.minute)
		caption_at(p+Vector2(0,-30),str(absi(minutes))+" мин"+(" !" if minutes<0 else ""),border)
func route_line(points: PackedVector2Array,color: Color,preview=false):
	if points.size()<2:
		return
	var projected=PackedVector2Array()
	for v in points:
		projected.append(project(v))
	if preview:
		for i in range(1,projected.size()):
			draw_dashed_line(projected[i-1],projected[i],Color("#102630"),5,7,true)
			draw_dashed_line(projected[i-1],projected[i],color,2.5,7,true)
	else:
		draw_polyline(projected,Color("#13242d"),6.0,true)
		draw_polyline(projected,color,3.0,true)
func vehicle_model(cr: Dictionary) -> Dictionary:
	var v=sim.state.vehicles[int(cr.vehicle)]
	for model in sim.catalog.models:
		if model.id==v.model:
			return model
	return sim.catalog.models[0]
func body_bounds(p: Vector2,model: Dictionary,length: float,angle: float) -> Rect2:
	var source: Array=model.art.rect
	var half=Vector2(length*float(source[2])/float(source[3]),length)/2
	var heading=angle+PI/2
	var result=Rect2(p,Vector2.ZERO)
	for corner in [Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y),Vector2(-half.x,half.y)]:
		result=result.expand(p+corner.rotated(heading))
	# Include the small rendered shadow, not the unrelated 44px touch target.
	return result.merge(Rect2(result.position+Vector2(1.4,2.0),result.size))
func unit_layout() -> Array:
	var list=[]
	var occupied=[]
	var screen=Rect2(Vector2.ZERO,size)
	for c in sim.state.calls:
		var p=project(vec(c.point))
		occupied.append(Rect2(p-Vector2(25,44),Vector2(50,66)))
	# Keep the floating time and map tools clear at normal map zoom.
	occupied.append(Rect2(0,0,202,58))
	occupied.append(Rect2(size.x-60,0,60,158))
	if bottom_occlusion>0:
		occupied.append(Rect2(0,size.y-bottom_occlusion,size.x,bottom_occlusion))
	var bounds=Rect2(6,6,maxf(60,size.x-12),maxf(50,size.y-12-bottom_occlusion))
	for cr in sim.state.crews:
		var pp=pose(cr)
		var p=project(pp.point)
		if not screen.grow(8).has_point(p):
			continue
		var model=vehicle_model(cr)
		var l=clampf(model.length*MAP_VEHICLE_SCALE*zoom,18,105)
		var use_chip=zoom<DETAIL_ZOOM or model.art.kind!="topdown"
		var rect=Rect2(p-Vector2(22,22),Vector2(44,44))
		if use_chip:
			rect=Layout.place(p,Vector2(56,44),bounds,occupied)
			occupied.append(rect)
		else:
			rect=Rect2(p-Vector2(maxf(22,l/2),maxf(22,l/2)),Vector2(maxf(44,l),maxf(44,l)))
		var body=rect if use_chip else body_bounds(p,model,l,float(pp.angle))
		var ring=Rect2()
		if not use_chip and int(cr.id)==selected:
			var radius=l*0.64+1.05
			ring=Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2)
		list.append({"crew":cr,"pose":pp,"anchor":p,"rect":rect,"model":model,"length":l,"chip":use_chip,"body_rect":body,"ring_rect":ring,"caption_rect":Rect2(),"caption_displaced":false})
	# Chips retain their existing placement. Detail captions are placed only
	# after every actual body/ring is known, so a later unit cannot cover one.
	var caption_occupied=occupied.duplicate()
	for unit in list:
		if not unit.chip:
			caption_occupied.append(unit.body_rect)
			if unit.ring_rect.has_area():
				caption_occupied.append(unit.ring_rect)
	for c in sim.state.calls:
		var point=project(vec(c.point))
		caption_occupied.append(Rect2(point-Vector2(25,25),Vector2(50,50)))
		if c.status=="new":
			var minutes=int(c.due-sim.state.minute)
			var extent=caption_extent(str(absi(minutes))+" мин"+(" !" if sim.state.minute>c.due else ""))
			caption_occupied.append(Rect2(point-Vector2(0,30)-extent/2,extent))
	# Read actual overlay bounds as well, including a visible result toast.
	# They are sibling controls of the map; no world coordinates are changed.
	if get_parent()!=null:
		for overlay in get_parent().get_children():
			if overlay!=self and overlay is Control and overlay.is_visible_in_tree() and overlay.size.x>0 and overlay.size.y>0:
				caption_occupied.append(Rect2(overlay.global_position-global_position,overlay.size))
	for unit in list:
		if unit.chip:
			continue
		var visual: Rect2=unit.body_rect
		if unit.ring_rect.has_area():
			visual=visual.merge(unit.ring_rect)
		var extent=caption_extent("Б"+str(int(unit.crew.id)+1))
		var preferred=Vector2(unit.anchor.x,visual.end.y+4+extent.y/2)
		var caption=Layout.place(preferred,extent,bounds,caption_occupied)
		unit.caption_rect=caption
		unit.caption_displaced=caption.get_center().distance_to(preferred)>1.0
		caption_occupied.append(caption)
	return list
func draw_unit_leader(unit: Dictionary):
	if unit.chip:
		var point: Vector2=unit.anchor
		var target: Vector2=unit.rect.get_center()
		if target.distance_to(point)>5:
			var color=COLORS[int(unit.crew.service)]
			draw_line(point,target,Color("#152a32"),4,true)
			draw_line(point,target,color,1.6,true)
			draw_circle(point,4,Color("#142b34"))
			draw_circle(point,2.5,color)
		return
	if not unit.caption_displaced:
		return
	var box: Rect2=unit.caption_rect
	var point: Vector2=unit.anchor
	var target=Vector2(clampf(point.x,box.position.x,box.end.x),clampf(point.y,box.position.y,box.end.y))
	draw_line(point,target,Color("#152a32"),2.6,true)
	draw_line(point,target,Color(COLORS[int(unit.crew.service)],0.72),1.0,true)
func draw_unit_caption(unit: Dictionary):
	if not unit.chip:
		caption_at(unit.caption_rect.get_center(),"Б"+str(int(unit.crew.id)+1),COLORS[int(unit.crew.service)])
func address_obstacles(units: Array) -> Dictionary:
	var rects=[Rect2(0,0,202,58),Rect2(size.x-60,0,60,158)]
	var hidden_anchors=rects.duplicate()
	var segments=[]
	if bottom_occlusion>0:
		rects.append(Rect2(0,size.y-bottom_occlusion,size.x,bottom_occlusion))
		hidden_anchors.append(Rect2(0,size.y-bottom_occlusion,size.x,bottom_occlusion))
	for unit in units:
		# Both painted geometry and the minimum touch target take precedence.
		rects.append(unit.rect)
		rects.append(Rect2(unit.anchor-Vector2(24,24),Vector2(48,48)))
		for key in ["body_rect","ring_rect","caption_rect"]:
			if unit[key].has_area():
				rects.append(unit[key])
		if unit.chip and unit.rect.get_center().distance_to(unit.anchor)>5:
			segments.append([unit.anchor,unit.rect.get_center()])
		elif not unit.chip and unit.caption_displaced:
			var box: Rect2=unit.caption_rect
			var target=Vector2(clampf(unit.anchor.x,box.position.x,box.end.x),clampf(unit.anchor.y,box.position.y,box.end.y))
			segments.append([unit.anchor,target])
	for call in sim.state.calls:
		var point=project(vec(call.point))
		rects.append(Rect2(point-Vector2(27,27),Vector2(54,54)))
		if call.status=="new":
			var minutes=int(call.due-sim.state.minute)
			var extent=caption_extent(str(absi(minutes))+" мин"+(" !" if sim.state.minute>call.due else ""))
			rects.append(Rect2(point-Vector2(0,30)-extent/2,extent))
		var eligible=selected>=0 and sim.reason(selected)==""
		if eligible:
			append_address_route(segments,cached_curve(call.out).points)
		elif call.status=="travel":
			append_address_route(segments,Motion.tail(cached_curve(call.out),1.0-(call.remaining-fraction)/maxf(1.0,call.total)))
		if call.status in ["inspection","repair"]:
			var parked=project(pose(sim.state.crews[int(call.get("crew",call.service))]).point)
			rects.append(Rect2(parked,point-parked).abs().grow(22))
	for crew in sim.state.crews:
		if crew.status=="returning":
			append_address_route(segments,Motion.tail(cached_curve(crew.return_path),1.0-(crew.return_remaining-fraction)/maxf(1.0,crew.return_total)))
	if get_parent()!=null:
		for overlay in get_parent().get_children():
			if overlay!=self and overlay is Control and overlay.is_visible_in_tree() and overlay.size.x>0 and overlay.size.y>0:
				var box=Rect2(overlay.global_position-global_position,overlay.size)
				rects.append(box)
				hidden_anchors.append(box)
	return {"rects":rects,"segments":segments,"hidden_anchors":hidden_anchors}
func append_address_route(segments: Array,points: PackedVector2Array):
	for i in range(1,points.size()):
		segments.append([project(points[i-1]),project(points[i])])
func address_layout(units: Array) -> Array:
	var obstacles=address_obstacles(units)
	return address_labels.layout(self,obstacles.rects,obstacles.segments,obstacles.hidden_anchors)
func navigation_metadata() -> Dictionary:
	var units=unit_layout()
	return {"addresses":address_layout(units),"address_obstacles":address_obstacles(units),
		"roads":world_scene.roads.render_metadata() if is_instance_valid(world_scene) else {}}
func vehicle_texture(model: Dictionary) -> Texture2D:
	return fleet if model.art.kind=="topdown" else old_fleet
func draw_unit(unit: Dictionary):
	var cr: Dictionary=unit.crew
	var id=int(cr.id)
	var p: Vector2=unit.anchor
	var color=COLORS[int(cr.service)]
	var active=id==selected
	var rect: Rect2=unit.rect
	var a: Array=unit.model.art.rect
	var src=Rect2(a[0],a[1],a[2],a[3])
	var tex=vehicle_texture(unit.model)
	var font=ThemeDB.fallback_font
	var code="Б"+str(id+1)
	var status_color=Color("#8bd5b0") if cr.status=="idle" else (Color("#efbc70") if cr.status in ["inspection","repair"] else color)
	if unit.chip:
		rounded_box(Rect2(rect.position+Vector2(0,3),rect.size),Color(0,0,0,0.24),Color.TRANSPARENT,9)
		rounded_box(rect,Color("#20463c") if active else Color("#142a36"),Color("#9be6ba") if active else Color("#577177"),9)
		var h=33.0
		var w=minf(22,h*src.size.x/src.size.y)
		var display_h=w*src.size.y/src.size.x
		draw_texture_rect_region(tex,Rect2(rect.position+Vector2(15-w/2,22-display_h/2),Vector2(w,display_h)),src)
		draw_string(font,rect.position+Vector2(29,18),code,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#e7f2f1"))
		draw_circle(rect.position+Vector2(35,31),3.3,status_color)
		draw_line(rect.position+Vector2(6,8),rect.position+Vector2(6,36),color,2.0,true)
	else:
		var l: float=unit.length
		var w=l*src.size.x/src.size.y
		if active:
			draw_circle(p,l*0.64,Color("#7bdca52c"))
			draw_arc(p,l*0.64,0,TAU,40,Color("#8ee8b4"),2.1,true)
		var dst=Rect2(-w/2,-l/2,w,l)
		var heading=float(unit.pose.angle)+PI/2
		draw_set_transform(p+Vector2(1.4,2.0),heading)
		draw_texture_rect_region(tex,dst,src,Color(0,0,0,.32))
		draw_set_transform(p,heading)
		draw_texture_rect_region(tex,dst,src)
		if cr.status in ["travel","inspection","repair"]:
			var blink=0.45+0.55*absf(sin((sim.state.minute+fraction)*TAU))
			draw_circle(Vector2(0,-l*.17),maxf(1.8,l*.045),Color(1.0,0.75,0.30,blink))
		draw_set_transform(Vector2.ZERO)
func draw_base():
	var p=Vector2.ZERO
	var all_away=true
	for cr in sim.state.crews:
		p+=vec(cr.point)
		if cr.status=="idle":
			all_away=false
	if not all_away or sim.state.crews.is_empty():
		return
	p=project(p/sim.state.crews.size())
	draw_circle(p,14,Color("#183640"))
	draw_texture_rect(base_icon,Rect2(p-Vector2(9,9),Vector2(18,18)),false)
func _draw():
	if sim==null or not is_instance_valid(world_scene):
		return
	sync_camera()
	if not overview:
		street_life()
	if overview:
		var hull=Geometry2D.convex_hull(district_points)
		var boundary=PackedVector2Array()
		for q in hull:
			boundary.append(project(q))
		if boundary.size()>3:
			var fill_points=boundary.duplicate()
			if fill_points[0]==fill_points[-1]:
				fill_points.remove_at(fill_points.size()-1)
			draw_colored_polygon(fill_points,Color(0.22,0.62,0.44,0.11))
			draw_polyline(boundary,Color("#83c9a3"),1.7,true)
		for p in district_points:
			draw_circle(project(p),2.0,Color("#b4c5bc"))
		for house in sim.state.houses:
			var home=sim.catalog.homes[int(house.id)]
			var p=project(Vector2(home.x,home.y))
			draw_circle(p,5.5,Color("#16342d"))
			draw_circle(p,3.5,Color("#9ce6b9"))
		var g=sim.catalog.areas[int(sim.state.region)].groups[int(sim.state.district)]
		caption_at(project(Vector2(g.x,g.y)),g.name.to_upper()+" · "+str(sim.state.houses.size())+"/"+str(int(g.capacity)),Color("#a7e6bc"))
		return
	for house in sim.state.houses:
		var h: Dictionary=sim.catalog.homes[int(house.id)]
		var p=project(Vector2(h.x,h.y))
		draw_circle(p,4.7,Color("#193932"))
		draw_circle(p,2.7,Color("#9cdbb8"))
	draw_base()
	for cr in sim.state.crews:
		if cr.status=="returning":
			var t=1.0-(cr.return_remaining-fraction)/maxf(1.0,cr.return_total)
			var tail=Motion.tail(cached_curve(cr.return_path),t)
			route_line(tail,Color("#819f9a"))
	for c in sim.state.calls:
		var eligible=selected>=0 and sim.reason(selected)==""
		var color=COLORS[int(c.service)]
		if eligible:
			route_line(cached_curve(c.out).points,color,true)
		elif c.status=="travel":
			route_line(Motion.tail(cached_curve(c.out),1.0-(c.remaining-fraction)/maxf(1.0,c.total)),color)
	var units=unit_layout()
	address_labels.draw_labels(self,address_layout(units))
	for unit in units:
		draw_unit_leader(unit)
	# Every connector stays behind all symbols, including symbols drawn earlier
	# in crew order. A displaced B3 must not paint over B2's body or label.
	for c in sim.state.calls:
		marker(project(vec(c.point)),c,selected>=0 and sim.reason(selected)=="")
	for unit in units:
		draw_unit(unit)
	for call in sim.state.calls:
		if call.status in ["inspection","repair"]:
			Worksite.draw_site(self,sim.state.crews[int(call.get("crew",call.service))],call)
	for unit in units:
		draw_unit_caption(unit)
func tap(p: Vector2):
	if overview:
		return
	if selected>=0:
		for c in sim.state.calls:
			if p.distance_to(project(vec(c.point)))<25:
				sim.focus(c)
				incident_selected.emit()
				return
	var units=unit_layout()
	for unit in units:
		if (unit.chip and unit.rect.has_point(p)) or (not unit.chip and unit.caption_rect.has_point(p)):
			crew_selected.emit(int(unit.crew.id))
			return
	for c in sim.state.calls:
		if p.distance_to(project(vec(c.point)))<25:
			sim.focus(c)
			incident_selected.emit()
			return
	var nearest=-1
	var distance=24.0
	for unit in units:
		var d=p.distance_to(unit.anchor)
		if d<distance or (unit.rect.has_point(p) and nearest<0):
			nearest=int(unit.crew.id)
			distance=d
	if nearest>=0:
		crew_selected.emit(nearest)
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

# The backdrop uses the same world coordinates and paused clock as the crews.
func street_life():
	var t=sim.state.minute+fraction
	var w=sim.catalog.weather.id
	var shade=0.12*(1.0-sin(t*PI/480.0))
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.03,0.11,0.2,shade))
	if zoom>0.23:
		for i in range(17):
			var x=i*708.0
			if absf(x-center.x)>size.x/(2*zoom)+50:
				continue
			for j in range(14):
				var travel=fposmod(j*510+i*73+t*(48+i%4),float(sim.catalog.height))
				var p=project(Vector2(x-10,travel))
				if not Rect2(Vector2.ZERO,size).grow(25).has_point(p):
					continue
				var length=26*zoom
				var a=sim.catalog.models[4].art
				var rect=Rect2(a.rect[0],a.rect[1],a.rect[2],a.rect[3])
				var dims=Vector2(length*rect.size.x/rect.size.y,length)
				draw_texture_rect_region(fleet,Rect2(p-dims/2,dims),rect,Color(0.78,0.82,0.83,0.9))
		if zoom>=0.55:
			for i in range(15):
				var y=floori(i/2.0)*874.0+434.0*(i%2)+31
				if absf(y-center.y)>size.y/(2*zoom)+30:
					continue
				for j in range(24):
					var p=project(Vector2(fposmod(j*510+i*201+t*8,sim.catalog.width),y))
					if Rect2(Vector2.ZERO,size).has_point(p):
						Worksite.draw_prop(self,"worker-2-"+str(int(t*4)%4),p,12*zoom,PI/2)
	if w=="rain" or w=="cold":
		for i in range(82):
			var pos=Vector2(fposmod(i*83.61-t*23,maxf(size.x,1)),fposmod(i*49.39+t*(265 if w=="rain" else 35),maxf(size.y,1)))
			if w=="rain":
				draw_line(pos,pos+Vector2(-1,6),Color(0.8,0.92,1,0.21),1,true)
			else:
				draw_circle(pos,1.4,Color(1,1,1,0.62))
	elif w=="wind":
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.72,0.8,0.86,0.09))
