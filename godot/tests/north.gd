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
	var c=s.calls[0]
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
	for n in range(150):
		if s.cursor>=2:
			break
		game.sim.tick()
	game.view.refresh()
	await settle()
	check(s.calls.size()==1 and s.calls[0].kind=="leak","Missing second incident")
	await click_at(game.city.global_position+game.city.marker(s.calls[0]))
	await capture("07-leak")
	check(game.view.ticket,"Second marker failed")
	print("NORTH FLOW ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
