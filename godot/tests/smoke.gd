extends SceneTree
const Shift = preload("res://shift.gd")
func _initialize():
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://data/first_shift.json"))
	if not catalog is Dictionary:
		push_error("Catalog missing")
		quit(1)
		return
	var sim=Shift.new(catalog)
	sim.begin()
	if sim.dispatch(0) or not sim.dispatch(1):
		push_error("Specialization check failed")
		quit(1)
		return
	for i in range(480):
		if not sim.state.calls.is_empty() and sim.state.calls[0].status=="new":
			sim.dispatch(int(sim.state.calls[0].service))
		sim.tick()
	if sim.state.phase!="report" or sim.state.results.size()!=3 or not sim.state.results.all(func(r): return r.success and not r.late):
		push_error("First shift failed: "+str(sim.state))
		quit(1)
		return
	if sim.state.stock!=catalog.reference.stock:
		push_error("Material stock diverged from reference")
		quit(1)
		return
	print("NATIVE SMOKE: three repairs, specialization and material totals")
	print("Native balance: ",sim.state.money,"; reference: ",catalog.reference.money," (achievement parity not implemented)")
	quit(0)
