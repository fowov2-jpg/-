extends SceneTree
var game
var out_dir = ""
func _initialize():
	call_deferred("run")
func capture(name: String):
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	if game.root.get_global_rect().end.y>game.size.y+2 or game.root.get_global_rect().end.x>game.size.x+2:
		push_error("Root layout overflow: "+name+" "+str(game.root.get_global_rect())+" viewport "+str(game.size))
		quit(1)
		return
	var im = root.get_texture().get_image()
	var result = im.save_png(out_dir+"/"+name+".png")
	if result!=OK:
		push_error("Could not save screenshot "+name)
func run():
	out_dir=OS.get_environment("GODOT_SCREEN_DIR")
	if out_dir.is_empty():
		quit(1)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await capture("01-menu")
	game.new_game()
	await capture("02-district")
	game.prep()
	await capture("03-preparation")
	game.select_prep_tab(1)
	await capture("03-personnel")
	game.select_prep_tab(2)
	await capture("03-materials")
	game.select_prep_tab(0)
	game.start_game()
	await process_frame
	await process_frame
	if game.city.size.y/game.size.y<0.70:
		push_error("Map area below 70% in collapsed mode: "+str(game.city.size.y/game.size.y))
		quit(1)
		return
	print("Dispatch map ratio: ",game.city.size.y/game.size.y)
	await capture("04-dispatch")
	var call=game.sim.state.calls[0]
	game.select_crew(0)
	game.city.tap(game.city.project(game.city.vec(call.point)))
	if call.status!="new":
		push_error("Wrong crew was dispatched")
		quit(1)
		return
	game.select_crew(1)
	await capture("04-incident-ready")
	game.city.tap(game.city.project(game.city.vec(call.point)))
	if call.status!="travel":
		push_error("Two-tap dispatch did not assign crew")
		quit(1)
		return
	game.sim.tick()
	game.refresh()
	await capture("05-vehicle-enroute")
	game.toggle_call()
	await capture("05-map-expanded")
	for i in range(479):
		if not game.sim.state.calls.is_empty() and game.sim.state.calls[0].status=="new":
			game.sim.dispatch(int(game.sim.state.calls[0].service))
		game.sim.tick()
	game.report()
	await capture("06-report")
	print("Native scene capture complete")
	quit(0)
