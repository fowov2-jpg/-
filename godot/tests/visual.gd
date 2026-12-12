extends SceneTree
var game
var out_dir=""
var failures: Array[String]=[]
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
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	check(game.root.get_global_rect().end.y<=game.size.y+2 and game.root.get_global_rect().end.x<=game.size.x+2,"Root overflow: "+name)
	var result=root.get_texture().get_image().save_png(out_dir+"/"+name+".png")
	check(result==OK,"Could not save "+name)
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
	if node is Button and node.text==text and node.is_visible_in_tree():
		return node
	for child in node.get_children():
		var found=find_button(child,text)
		if found!=null:
			return found
	return null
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
func scroll_to_bottom(node: Node):
	if node is ScrollContainer:
		node.scroll_vertical=99999
		return
	for child in node.get_children():
		scroll_to_bottom(child)
func run():
	out_dir=OS.get_environment("GODOT_SCREEN_DIR")
	if out_dir.is_empty():
		quit(1)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await capture("01-menu")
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
	await click_button("Подготовить смену")
	check(game.screen_name=="prep","Preparation button failed")
	if not failures.is_empty():
		quit(1)
		return
	await capture("03-preparation")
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
	await capture("05-closeup")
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
		if not captured_return and game.sim.state.crews[1].status=="returning":
			captured_return=true
			game.refresh()
			await capture("05-completed")
			game.city.fit_dispatch()
			await capture("05-return")
	check(captured_inspection and captured_work and captured_return,"Missing phase evidence")
	game.report()
	await capture("06-report")
	scroll_to_bottom(game.view)
	await capture("06-report-scroll")
	print("Native UI flow complete" if DisplayServer.get_name()=="headless" else "Native scene capture complete", "; GUI/phase checks: ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
