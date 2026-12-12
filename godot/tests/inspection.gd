extends SceneTree
const Shift=preload("res://simulation/ShiftSimulation.gd")
const Catalog=preload("res://data/GameCatalog.gd")
const SAVE="user://inspection-native-test.json"
var failures: Array[String]=[]

func check(condition: bool,message: String):
	if not condition:
		failures.append(message)

func trust_for(sim,home_id) -> float:
	for house in sim.state.houses:
		if house.id==home_id:
			return float(house.trust)
	return 0.0

func finish_first(sim,limit: int):
	while sim.state.results.is_empty() and sim.state.minute<limit:
		sim.tick()

func _initialize():
	var data=Catalog.load_catalog()
	if data.is_empty():
		quit(1)
		return
	var sim=Shift.new(data)
	sim.begin()
	var call=sim.state.calls[0]
	var service=int(call.service)
	var initial_stock=int(sim.state.stock[service])
	var initial_trust=trust_for(sim,call.home)
	var initial_money=float(sim.state.money)
	check(sim.dispatch(service),"First assignment failed")
	var travel=int(call.remaining)
	var expected_completion=int(sim.state.minute)+travel+int(call.work_minutes)
	for i in range(travel):
		sim.tick()
	check(call.status=="inspection" and sim.state.crews[service].status=="inspection","Arrival did not start inspection")
	check(sim.stage_total(call)>0 and sim.stage_total(call)<call.work_minutes,"Inspection does not fit inside the original work duration")
	check(call.total==call.work_minutes and call.remaining==call.work_minutes,"Inspection added time to the original work countdown")
	check(sim.stage_remaining(call)==sim.stage_total(call),"Initial inspection timer is wrong")
	check(sim.state.stock[service]==initial_stock-int(call.quantity),"Materials were not reserved once on arrival")
	var legacy_state=sim.state.duplicate(true)
	check(sim.save_game(SAVE),"Inspection save failed")
	var loaded=Shift.new(data)
	check(loaded.restore(SAVE),"Inspection restore failed")
	check(loaded.state.calls[0].status=="inspection","Inspection phase was lost on restore")
	check(loaded.stage_remaining(loaded.state.calls[0])==sim.stage_remaining(call),"Inspection countdown was lost on restore")
	var inspection=int(sim.stage_total(call))
	for i in range(inspection):
		sim.tick()
		loaded.tick()
	check(call.status=="repair" and sim.state.crews[service].status=="repair","Inspection did not transition to repair")
	check(call.remaining==call.work_minutes-inspection,"Inspection did not consume the existing work budget")
	check(sim.stage_total(call)==call.remaining,"Repair phase-local timer is wrong")
	check(sim.state.stock[service]==initial_stock-int(call.quantity),"Materials were charged twice at the phase transition")
	finish_first(sim,expected_completion+2)
	finish_first(loaded,expected_completion+2)
	check(sim.state.results.size()==1 and loaded.state.results.size()==1,"First job did not finish after inspection")
	if sim.state.results.size()==1 and loaded.state.results.size()==1:
		var result=sim.state.results[0]
		var replay=loaded.state.results[0]
		check(result.completed_minute==expected_completion,"Inspection changed the original completion minute")
		check(replay.completed_minute==result.completed_minute and replay.net==result.net and replay.damage==result.damage,"Restored inspection changed completion or payout")
		check(result.reward==call.reward and result.net==result.reward-result.damage,"Completion receipt has incorrect reward or net")
		check(absf(float(sim.state.money)-initial_money-float(result.net))<0.000001,"Completion receipt does not match the money transaction")
		check(absf(float(result.trust_delta)-(trust_for(sim,call.home)-initial_trust))<0.000001,"Completion receipt does not match the actual trust change")
		check(loaded.state.stock[service]==sim.state.stock[service],"Restored inspection charged a different material amount")
		check(loaded.state.vehicles[service].fuel==sim.state.vehicles[service].fuel,"Restored inspection charged fuel twice")

	# Exact Dev4 field shape at arrival: repair is already in progress, materials
	# have been reserved, and neither the call nor results carry Dev5 metadata.
	legacy_state.calls[0].status="repair"
	legacy_state.calls[0].erase("inspection_minutes")
	legacy_state.crews[service].status="repair"
	var legacy_writer=Shift.new(data)
	legacy_writer.state=legacy_state
	check(legacy_writer.save_game(SAVE),"Legacy-shape save failed")
	var legacy=Shift.new(data)
	check(legacy.restore(SAVE),"Dev4 repair save was rejected")
	check(legacy.state.calls[0].status=="repair" and not legacy.state.calls[0].has("inspection_minutes"),"Dev4 repair save was restarted through inspection")
	check(legacy.stage_total(legacy.state.calls[0])==legacy.state.calls[0].total,"Dev4 repair progress was reinterpreted")
	legacy.tick()
	check(legacy.state.calls[0].status=="repair","Dev4 repair entered inspection after restore")
	finish_first(legacy,expected_completion+2)
	check(legacy.state.results.size()==1,"Dev4 repair could not finish")
	if legacy.state.results.size()==1 and sim.state.results.size()==1:
		var result=legacy.state.results[0]
		check(result.completed_minute==expected_completion and result.net==sim.state.results[0].net,"Dev4 repair completion or economy changed")
		check(legacy.state.stock[service]==sim.state.stock[service],"Dev4 repair reserved materials a second time")
		for key in ["reward","net","completed_minute","trust_delta"]:
			result.erase(key)
		check(legacy.save_game(SAVE),"Legacy result save failed")
		var old_results=Shift.new(data)
		check(old_results.restore(SAVE),"Dev4 result without receipt fields was rejected")
		check(not old_results.state.results[0].has("net"),"Legacy receipt values were invented")

	# Actual trust receipts must reflect clamping at the legal bounds.
	for starting_trust in [0.0,99.5,100.0]:
		var bounded=Shift.new(data)
		bounded.begin()
		var bounded_call=bounded.state.calls[0]
		for house in bounded.state.houses:
			if house.id==bounded_call.home:
				house.trust=starting_trust
		bounded.complete(bounded_call,true)
		check(absf(float(bounded.state.results[0].trust_delta)-(trust_for(bounded,bounded_call.home)-starting_trust))<0.000001,"Trust receipt ignored clamping")
	var failed=Shift.new(data)
	failed.begin()
	var failed_call=failed.state.calls[0]
	failed_call.damage=1.5
	var failure_money=float(failed.state.money)
	failed.complete(failed_call,false)
	var failure=failed.state.results[0]
	check(failure.reward==0 and failure.net==-570 and failed.state.money==failure_money-570,"Failed job receipt does not match its damage charge")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if not failures.is_empty():
		for error in failures:
			push_error(error)
		quit(1)
		return
	print("NATIVE INSPECTION: unchanged completion and economy, single material reservation, phase/save replay, Dev4 repair/result compatibility, exact financial and trust receipts")
	quit(0)
