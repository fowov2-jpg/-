extends SceneTree
const Shift = preload("res://shift.gd")
func _initialize():
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://data/first_shift.json"))
	if not catalog is Dictionary:
		push_error("Catalog missing")
		quit(1)
		return
	var prep=Shift.new(catalog)
	var cash=prep.state.money
	if not prep.procure(0) or prep.state.stock[0]!=60 or prep.state.money!=cash-28000:
		push_error("Original procurement price mismatch")
		quit(1)
		return
	prep.state.vehicles[0].fuel=80
	prep.state.vehicles[0].condition=90
	cash=prep.state.money
	if not prep.maintain(0) or prep.state.money!=cash-2450 or prep.state.vehicles[0].fuel!=100 or prep.state.vehicles[0].condition!=100:
		push_error("Original maintenance price mismatch")
		quit(1)
		return
	print("Prep purchasing and maintenance verified")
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
	if sim.state.money!=catalog.reference.money or sim.state.points!=catalog.reference.points:
		push_error("Balance or career points diverged from reference")
		quit(1)
		return
	for i in range(3):
		if sim.state.vehicles[i].fuel!=catalog.reference.vehicles[i].fuel or sim.state.vehicles[i].condition!=catalog.reference.vehicles[i].condition:
			push_error("Fleet state diverged from reference")
			quit(1)
			return
	var trust=0.0
	for h in sim.state.houses:
		trust+=h.trust
	if roundi(trust/sim.state.houses.size())!=catalog.reference.trust:
		push_error("Trust diverged from reference")
		quit(1)
		return
	print("NATIVE SMOKE: three repairs, specialization, stock, fuel, condition, trust, money and points match reference")
	print("Native balance: ",sim.state.money,"; reference: ",catalog.reference.money)
	quit(0)
