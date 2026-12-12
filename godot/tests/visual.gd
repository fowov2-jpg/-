extends SceneTree
var game
var out_dir=""
var failures: Array[String]=[]
var requested_window=Vector2i.ZERO
var expected_logical=Vector2.ZERO
func _initialize():
	call_deferred("run")
func settle():
	for frame in range(4):
		await process_frame
func check(condition: bool,message: String):
	if not condition:
		failures.append(message)
		push_error(message)
func capture(name: String):
	await settle()
	check(game.root.get_global_rect().end.y<=game.size.y+2 and game.root.get_global_rect().end.x<=game.size.x+2,"Root overflow: "+name)
	if game.screen_name=="dispatch":
		check_navigation_labels(name)
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	var rendered=root.get_texture().get_image()
	if name=="05-bridge":
		check_bridge_paint(rendered)
	var result=rendered.save_png(out_dir+"/"+name+".png")
	check(result==OK,"Could not save "+name)
func check_bridge_paint(rendered: Image):
	# Real raster regression: a valid draw command still disappeared at .75
	# zoom without antialiasing. Sample the middle half of the actual bridge,
	# away from rails, banks and labels. Plain asphalt must not satisfy this.
	var bridge=game.sim.catalog.bridges[4]
	var center=Vector2(float(bridge.x),float(bridge.y))
	var direction=Vector2(cos(float(bridge.angle)),sin(float(bridge.angle)))
	var normal=Vector2(-direction.y,direction.x)
	var scale=Vector2(rendered.get_width()/game.size.x,rendered.get_height()/game.size.y)
	var paint_pixels={}
	for step in range(-10,11):
		var world=center+direction*(float(bridge.length)*0.025*step)
		for side in [-2,-1,0,1,2]:
			var point=(game.city.global_position+game.city.project(world)+normal*float(side)*0.5)*scale
			var pixel=Vector2i(floori(point.x),floori(point.y))
			if pixel.x<0 or pixel.y<0 or pixel.x>=rendered.get_width() or pixel.y>=rendered.get_height():
				continue
			var color=rendered.get_pixelv(pixel)
			if (color.r+color.g+color.b)/3.0>0.43:
				paint_pixels[pixel]=true
	check(paint_pixels.size()>=8,"Bridge center markings disappeared in the actual rendered image")
	print("Bridge raster paint pixels: ",paint_pixels.size())
func click_at(position: Vector2):
	var motion=InputEventMouseMotion.new()
	motion.position=position
	motion.global_position=position
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=position
		event.global_position=position
		root.push_input(event,true)
		await process_frame
	await settle()
func click_button(text: String):
	var found=find_button(game.view,text)
	if found==null:
		check(false,"Missing button: "+text)
		return
	await click_at(found.get_global_rect().get_center())
func find_button(node: Node,text: String):
	if node is Button and node.text.to_lower()==text.to_lower() and node.is_visible_in_tree():
		return node
	for child in node.get_children():
		var found=find_button(child,text)
		if found!=null:
			return found
	return null
func find_action(node: Node,action: String):
	if node is Button and str(node.get_meta("qa_action",""))==action and node.is_visible_in_tree():
		return node
	for child in node.get_children():
		var found=find_action(child,action)
		if found!=null:
			return found
	return null
func click_action(action: String):
	var found=find_action(game.view,action)
	if found==null:
		check(false,"Missing preparation action: "+action)
		return
	check(not found.disabled,"Preparation action unexpectedly disabled: "+action)
	check(found.size.x>=44 and found.size.y>=44,"Preparation touch target below 44px: "+action)
	var rect: Rect2=found.get_global_rect()
	check(Rect2(Vector2.ZERO,game.size).encloses(rect),"Preparation action is outside the screen: "+action)
	var ancestor=found.get_parent()
	while ancestor is Control:
		if ancestor.clip_contents:
			check(ancestor.get_global_rect().has_point(rect.get_center()),"Preparation action center is clipped: "+action)
		ancestor=ancestor.get_parent()
	await click_at(rect.get_center())
func click_crew(id: int):
	await settle()
	for unit in game.city.unit_layout():
		if int(unit.crew.id)==id:
			await click_at(game.city.global_position+unit.rect.get_center())
			return
	check(false,"Crew marker offscreen: "+str(id))
func check_incident_visible():
	var call=game.sim.state.calls[0]
	var p=game.city.project(game.city.vec(call.point))
	var available=Rect2(0,58,game.city.size.x,game.city.size.y-58-game.city.bottom_occlusion)
	check(available.has_point(p),"Incident hidden by controls/sheet: "+str(p)+" "+str(available))
func rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
func rendered_body(unit: Dictionary,shadow=false) -> PackedVector2Array:
	var source: Array=unit.model.art.rect
	var height: float=unit.length
	var width: float=height*float(source[2])/float(source[3])
	var origin: Vector2=unit.anchor+Vector2(1.4,2.0) if shadow else unit.anchor
	var transform=Transform2D(float(unit.pose.angle)+PI/2,origin)
	return PackedVector2Array([transform*Vector2(-width/2,-height/2),transform*Vector2(width/2,-height/2),transform*Vector2(width/2,height/2),transform*Vector2(-width/2,height/2)])
func check_detail_captions():
	var units=game.city.unit_layout()
	var captions=0
	for unit in units:
		if unit.chip:
			continue
		captions+=1
		var caption: Rect2=unit.caption_rect
		var name="B"+str(int(unit.crew.id)+1)
		check(caption.has_area(),"Missing detail caption: "+name)
		check(Rect2(Vector2.ZERO,game.city.size).encloses(caption),"Detail caption outside map: "+name)
		var padded=caption.grow(2.99)
		for other in units:
			var other_name="B"+str(int(other.crew.id)+1)
			if other.chip:
				check(not padded.intersects(other.rect),"Caption overlaps crew chip: "+name+" / "+other_name)
				continue
			# Independently reconstruct the actual rotated atlas rectangle.
			# The 44px touch rectangle is deliberately not a visual obstacle.
			for shadow in [false,true]:
				check(Geometry2D.intersect_polygons(rect_polygon(padded),rendered_body(other,shadow)).is_empty(),"Caption overlaps rendered body: "+name+" / "+other_name)
			if int(other.crew.id)==game.city.selected:
				var point: Vector2=other.anchor
				var closest=Vector2(clampf(point.x,caption.position.x,caption.end.x),clampf(point.y,caption.position.y,caption.end.y))
				check(closest.distance_to(point)>=float(other.length)*0.64+1.05+2.99,"Caption overlaps selected ring: "+name+" / "+other_name)
			if int(other.crew.id)!=int(unit.crew.id):
				check(not padded.intersects(other.caption_rect),"Neighbouring captions overlap: "+name+" / "+other_name)
		for overlay in game.city.get_parent().get_children():
			if overlay!=game.city and overlay is Control and overlay.is_visible_in_tree() and overlay.size.x>0 and overlay.size.y>0:
				var overlay_rect=Rect2(overlay.global_position-game.city.global_position,overlay.size)
				check(not padded.intersects(overlay_rect),"Caption overlaps a visible map control/sheet: "+name)
	check(captions>0,"Focused map did not exercise detail captions")
func check_navigation_labels(stage: String):
	var city=game.city
	var data=city.navigation_metadata()
	var units=city.unit_layout()
	check(data.roads.asphalt_width==46.0 and data.roads.curb_width==52.0,"City road width changed: "+stage)
	if city.zoom>=0.24:
		check(data.roads.marking_opacity>=0.99,"Road markings hidden at working zoom: "+stage)
	if stage=="04-dispatch":
		check(not data.addresses.is_empty(),"Initial dispatch has no real address labels")
	var seen={}
	for address in data.addresses:
		var id=int(address.home_id)
		check(not seen.has(id),"Duplicate house label: "+stage)
		seen[id]=true
		var matches=game.sim.catalog.homes.filter(func(home):return int(home.id)==id)
		check(matches.size()==1,"Address label belongs to no original house: "+stage)
		if matches.size()!=1:
			continue
		var home=matches[0]
		check(address.anchor_world.is_equal_approx(Vector2(home.x,home.y)),"House address was moved away from its original coordinates: "+stage)
		var rect: Rect2=address.rect
		check(Rect2(Vector2.ZERO,city.size).encloses(rect),"Address label outside map: "+stage)
		for other in data.addresses:
			if int(other.home_id)!=id:
				check(not rect.grow(2).intersects(other.rect),"House labels overlap: "+stage)
		for unit in units:
			check(not rect.intersects(unit.rect),"Address covers a vehicle touch target: "+stage)
			if not unit.chip:
				for shadow in [false,true]:
					check(Geometry2D.intersect_polygons(rect_polygon(rect),rendered_body(unit,shadow)).is_empty(),"Address covers a vehicle body: "+stage)
				check(not rect.intersects(unit.caption_rect),"Address covers a crew label: "+stage)
		for call in game.sim.state.calls:
			var point=city.project(city.vec(call.point))
			check(not rect.intersects(Rect2(point-Vector2(22,22),Vector2(44,44))),"Address covers a call touch target: "+stage)
		for overlay in city.get_parent().get_children():
			if overlay!=city and overlay is Control and overlay.is_visible_in_tree() and overlay.size.x>0 and overlay.size.y>0:
				check(not rect.intersects(Rect2(overlay.global_position-city.global_position,overlay.size)),"Address overlaps visible controls: "+stage)
func click_shifted_caption(id: int):
	for unit in game.city.unit_layout():
		if int(unit.crew.id)==id and not unit.chip:
			var caption: Rect2=unit.caption_rect
			check(unit.caption_displaced,"Regression did not exercise a shifted caption")
			check(not unit.rect.has_point(caption.get_center()),"Caption click still falls inside the old vehicle touch target")
			await click_at(game.city.global_position+caption.get_center())
			return
	check(false,"Missing caption for real GUI click: "+str(id))
func scroll_to_bottom(node: Node):
	if node is ScrollContainer:
		node.scroll_vertical=99999
		return
	for child in node.get_children():
		scroll_to_bottom(child)
func configure_headless_window() -> bool:
	if DisplayServer.get_name()!="headless":
		return true
	# The headless display backend ignores CLI window sizing and starts at
	# 64x64. Set the test Window after initialization, retaining the game's
	# canvas scaling/aspect rules rather than testing an accidental square UI.
	var parts=OS.get_environment("GODOT_TEST_RESOLUTION").split("x")
	if parts.size()==2:
		requested_window=Vector2i(int(parts[0]),int(parts[1]))
	check(requested_window.x>0 and requested_window.y>0,"Headless visual test requires GODOT_TEST_RESOLUTION=WIDTHxHEIGHT")
	if requested_window.x<=0 or requested_window.y<=0:
		return false
	root.size=requested_window
	var base: Vector2i=root.content_scale_size
	check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,"Headless viewport expectation must match the game's aspect rule")
	if requested_window.x*base.y>base.x*requested_window.y:
		expected_logical=Vector2(floorf(float(requested_window.x)*base.y/requested_window.y),base.y)
	else:
		expected_logical=Vector2(base.x,floorf(float(requested_window.y)*base.x/requested_window.x))
	return true
func run():
	out_dir=OS.get_environment("GODOT_SCREEN_DIR")
	if out_dir.is_empty():
		quit(1)
		return
	if not configure_headless_window():
		quit(1)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await capture("01-menu")
	print("Native UI viewport: ",game.size,"; window: ",root.size)
	if DisplayServer.get_name()=="headless":
		check(root.size==requested_window,"Headless window ignored requested resolution: "+str(requested_window))
		check(game.size.is_equal_approx(expected_logical),"Headless logical viewport mismatch: actual "+str(game.size)+" expected "+str(expected_logical))
	await click_button("Настройки")
	check(game.screen_name=="settings","Settings button failed")
	if not failures.is_empty():
		quit(1)
		return
	await capture("01-settings")
	game.menu()
	await settle()
	await click_button("Новая игра")
	check(game.screen_name=="district","New game button failed")
	if not failures.is_empty():
		quit(1)
		return
	await capture("02-district")
	await click_button("Области")
	await capture("02-areas")
	game.district()
	await settle()
	await click_button("Перейти к подготовке")
	check(game.screen_name=="prep","Preparation button failed")
	if not failures.is_empty():
		quit(1)
		return
	await capture("03-preparation")
	await click_action("prep_edit_crew_0")
	await capture("03-crew-editor")
	await click_action("prep_remove_employee_0")
	check(game.sim.state.crews[0].members.map(func(id):return int(id))==[1],"Real employee-removal button did not change the crew")
	check(game.sim.employee_crew(0)==-1,"Removed employee did not become available")
	check(game.sim.state.phase=="prep","Employee editing started the shift")
	await capture("03-crew-incomplete")
	await click_action("prep_close_editor")
	var start=find_button(game.view,"Начать смену")
	check(start!=null and start.disabled,"Incomplete crew did not disable the real start button")
	var money_before=game.sim.state.money
	# A disabled control is also backed by a controller/engine guard.
	game.start_game()
	await settle()
	check(game.screen_name=="prep" and game.sim.state.phase=="prep" and game.sim.state.money==money_before,"Blocked start changed the shift or credited contracts")
	await capture("03-preparation-blocked")
	await click_action("prep_edit_crew_0")
	var invalid=find_action(game.view,"prep_assign_employee_2_crew_0")
	if invalid!=null:
		check(invalid.disabled,"Wrong-specialty employee assignment is enabled")
	await click_action("prep_assign_employee_0_crew_0")
	var restored_members=game.sim.state.crews[0].members.map(func(id):return int(id))
	restored_members.sort()
	check(restored_members==[0,1],"Real reassignment button did not complete the crew")
	await capture("03-crew-assigned")
	await click_action("prep_close_editor")
	start=find_button(game.view,"Начать смену")
	check(start!=null and not start.disabled,"Restored complete crew did not re-enable shift start")
	for id in [1,2]:
		game.view.choose_crew(id)
		await capture("03-preparation-b"+str(id+1))
	scroll_to_bottom(game.view)
	await capture("03-preparation-scroll")
	game.select_prep_tab(1)
	await capture("03-personnel")
	scroll_to_bottom(game.view)
	await capture("03-personnel-scroll")
	game.select_prep_tab(2)
	await capture("03-materials")
	game.select_prep_tab(0)
	await settle()
	game.classic_map=true
	await click_button("Начать смену")
	check(game.screen_name=="dispatch","Start shift button failed")
	await settle()
	check(game.city.size.y/game.size.y>=0.77,"Map below 77% collapsed")
	print("Dispatch map ratio: ",game.city.size.y/game.size.y)
	await capture("04-dispatch")
	var call=game.sim.state.calls[0]
	var units=game.city.unit_layout()
	check(units.size()==3,"Initial vehicles not all visible")
	for i in range(units.size()):
		for j in range(i+1,units.size()):
			check(not units[i].rect.intersects(units[j].rect),"Vehicle symbols overlap")
	await click_crew(0)
	check(game.view.selected==0,"Real vehicle GUI click failed")
	await click_at(game.city.global_position+game.city.project(game.city.vec(call.point)))
	check(call.status=="new","Wrong crew dispatched")
	await settle()
	check_incident_visible()
	await click_crew(1)
	check(game.view.selected==1,"Matching vehicle GUI click failed")
	await capture("04-incident-ready")
	await click_at(game.city.global_position+game.city.project(game.city.vec(call.point)))
	check(call.status=="travel","Two-tap dispatch failed")
	game.sim.tick()
	game.refresh()
	await capture("05-vehicle-enroute")
	await click_at(game.view.rack_buttons[1].get_global_rect().get_center())
	check(game.view.selected==1,"Busy crew cannot be selected")
	game.view.close_call()
	await capture("05-map-expanded")
	game.view.focus_selected()
	await settle()
	check_detail_captions()
	# B1's old label crossed B2's selection ring in this exact closeup. Click
	# its shifted label outside the body touch target, then restore B2's view.
	await click_shifted_caption(0)
	check(game.view.selected==0,"Shifted caption GUI click did not select its crew")
	game.view.select_crew(1)
	game.view.close_call()
	await settle()
	game.view.focus_selected()
	await capture("05-closeup")
	check_detail_captions()
	# The road renderer also changed bridge decks/rails. Inspect an actual
	# authored river crossing, not only the starting residential streets.
	var previous_center: Vector2=game.city.center
	var previous_zoom: float=game.city.zoom
	var bridge=game.sim.catalog.bridges[4]
	game.city.zoom=0.75
	game.city.center=Vector2(float(bridge.x),float(bridge.y))+Vector2(0,game.city.bottom_occlusion/(2.0*game.city.zoom))
	game.city.clamp_camera()
	game.city.sync_camera(true)
	game.city.queue_redraw()
	await capture("05-bridge")
	check(not game.city.navigation_metadata().roads.bridges.is_empty(),"Bridge screenshot did not exercise an original bridge")
	game.city.center=previous_center
	game.city.zoom=previous_zoom
	game.city.clamp_camera()
	game.city.sync_camera(true)
	game.city.queue_redraw()
	var captured_inspection=false
	var captured_work=false
	var captured_return=false
	for i in range(479):
		if not game.sim.state.calls.is_empty() and game.sim.state.calls[0].status=="new":
			game.sim.dispatch(int(game.sim.state.calls[0].service))
		game.sim.tick()
		if not captured_inspection and call.status=="inspection" and not game.sim.state.calls.is_empty():
			captured_inspection=true
			game.view.call_open=true
			game.refresh()
			game.city.fit_dispatch()
			await settle()
			game.view.keep_incident_visible()
			await capture("05-inspection")
		if not captured_work and call.status=="repair" and not game.sim.state.calls.is_empty():
			captured_work=true
			game.view.call_open=true
			game.refresh()
			await capture("05-repair")
			game.sim.tick()
			game.sim.tick()
			game.refresh()
			game.view.close_call()
			game.city.focus_unit(1)
			await capture("05-worksite-closeup")
			check_detail_captions()
		if not captured_return and game.sim.state.crews[1].status=="returning":
			captured_return=true
			game.refresh()
			await capture("05-completed")
			check_detail_captions()
			game.city.fit_dispatch()
			await capture("05-return")
	check(captured_inspection and captured_work and captured_return,"Missing phase evidence")
	game.report()
	await capture("06-report")
	scroll_to_bottom(game.view)
	await capture("06-report-scroll")
	print("Native UI flow complete" if DisplayServer.get_name()=="headless" else "Native scene capture complete", "; GUI/phase checks: ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
