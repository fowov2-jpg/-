extends "res://tests/visual.gd"

func capture(name:String):
	await settle()
	check(game.root.get_global_rect().end.y<=game.size.y+2 and game.root.get_global_rect().end.x<=game.size.x+2,"Root overflow: "+name)
	print(name," ",game.root.size)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(out_dir+"/"+name+".png")==OK,name)

func run():
	out_dir=OS.get_environment("GODOT_SCREEN_DIR")
	if not configure_headless_window():
		quit(1)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await capture("01-menu")
	await click_button("Новая игра")
	await capture("02-district")
	await click_button("Перейти к подготовке")
	await capture("03-crews")
	await click_button("Начать смену")
	await capture("04-north")
	var s=game.sim.state
	var endpoints=[]
	var samples=0
	for home in game.sim.group().ids:
		var path=game.city.route(home)
		var end=path.get_point_position(path.point_count-1)
		check(not endpoints.has(end),"Duplicated curb stop")
		endpoints.append(end)
		for p in path.get_baked_points():
			var distance=INF
			for e in game.city.EDGES:
				var a=game.city.JUNCTIONS[e[0]]
				var b=game.city.JUNCTIONS[e[1]]
				distance=minf(distance,p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
			if distance>14:
				check(false,"Off road "+str(p))
				break
			samples+=1
	print("Road samples ",samples," stops ",endpoints.size())
	var c=s.calls[0]
	check(s.calls.size()==3,"Expected 3 jobs")
	check(c.kind=="leak","Priority order")
	var original=game.city
	var pos=game.city.global_position+game.city.marker(c)
	await click_at(pos)
	check(game.view.ticket,"North map pin did not open ticket")
	if not game.view.ticket:
		quit(1)
		return
	await capture("05-request")
	await click_at(game.view.action.get_global_rect().get_center())
	check(c.status=="travel","Ticket did not dispatch")
	game.view.set_speed(0)
	for minute in range(floori(c.total*0.6)):
		game.sim.tick()
	game.view.refresh()
	await capture("06-trip")
	check(game.city==original,"Map replaced")
	var second=s.calls[1]
	await click_at(game.city.global_position+game.city.marker(second))
	check(game.view.ticket and s.calls[0].id==second.id,"Second marker failed")
	await capture("07-leak")
	await click_at(game.view.action.get_global_rect().get_center())
	game.view.set_speed(0)
	check(second.status=="travel","Second dispatch failed")
	var third=s.calls.filter(func(job):return job.status=="new")[0]
	await click_at(game.city.global_position+game.city.marker(third))
	check(game.view.ticket,"Third marker failed")
	await click_at(game.view.action.get_global_rect().get_center())
	game.view.set_speed(0)
	check(third.status=="travel","Third dispatch failed")
	check(game.sim.save_game() and game.sim.restore(),"Cannot restore three simultaneous trips")
	game.dispatch_screen()
	await settle()
	for minute in range(50):
		game.sim.tick()
		game.view.refresh()
	check(game.sim.state.calls.is_empty() and game.sim.state.results.size()==3,"Repairs incomplete")
	check(game.sim.state.crews.all(func(cr):return cr.status=="idle"),"Crews did not return")
	await settle()
	await click_at(game.view.strip.get_global_rect().get_center())
	check(game.screen_name=="report","Could not finish day")
	print("NORTH FLOW ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
