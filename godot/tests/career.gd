extends SceneTree
const Career=preload("res://simulation/Career.gd")
const Shift=preload("res://simulation/ShiftSimulation.gd")
const Catalog=preload("res://data/GameCatalog.gd")
const SAVE="user://career-test.json"
func _initialize():
	call_deferred("run")

func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.new_game()
	var sim=game.sim
	var old=Shift.new(Catalog.load_catalog())
	assert(old.begin() and old.dispatch(1))
	old.tick()
	assert(old.save_game(SAVE))
	assert(sim.restore(SAVE) and sim.state.schema==2 and sim.state.calls[0].remaining==old.state.calls[0].remaining)
	assert(sim.restore("res://tests/web-v9.json"))
	assert(sim.state.minute==4 and sim.state.calls[0].status=="travel" and sim.state.calls[0].remaining==7)
	assert(sim.decode('{"version":9}').is_empty())
	assert(sim.decode('{"schema":2}').is_empty())
	sim.reset()
	for i in range(1,5):
		game.office(i)
		await process_frame
		await process_frame
	game.prep()
	var peak=0
	for day in range(1,1501):
		var s=sim.state
		for cr in s.crews:
			sim.maintain(int(cr.vehicle))
		for service in range(3):
			while s.stock[service]<40 and sim.procure(service):
				pass
		assert(sim.begin())
		for minute in range(480):
			peak=maxi(peak,s.calls.size())
			for c in s.calls.duplicate():
				if c.status=="new":
					sim.focus(c)
					for cr in s.crews:
						if sim.dispatch(cr.id):
							break
			sim.tick()
		assert(s.phase=="report")
		if day==1:
			assert(s.money==sim.catalog.reference.money and s.points==sim.catalog.reference.points)
			game.report()
			await process_frame
			game.next_day()
			assert(s.day==2)
			assert(sim.contract())
		else:
			assert(sim.next_day(),"Lost day %d money %d trust %d" % [day,s.money,sim.trust()])
		if day<10:
			assert(sim.save_game(SAVE) and sim.restore(SAVE))
		if sim.state.areas[int(sim.state.region)].size()<3:
			sim.expand(false)
		elif sim.expand(true):
			print("Area ",sim.state.areas.size()," day ",day)
			if sim.state.areas.size()==20:
				break
	assert(peak>=2)
	assert(sim.state.areas.size()==20)
	assert(sim.move(0,0) and sim.state.houses.size()==4)
	assert(sim.save_game(SAVE) and sim.restore(SAVE))
	print("CAREER PASSED")
	quit()
